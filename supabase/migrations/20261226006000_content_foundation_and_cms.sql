-- Task 013D.1/D.2. Guarded CMS, localized revisions, scheduled releases, fallback, and partners.
SET LOCAL search_path = pg_catalog;

-- 1. Repair fk_d03_1 so content_revision.content_locale_id references content_locale(content_locale_id).
ALTER TABLE ldc_content.content_revision DROP CONSTRAINT IF EXISTS fk_d03_1;
ALTER TABLE ldc_content.content_revision
    ADD CONSTRAINT fk_d03_1 FOREIGN KEY (content_locale_id)
    REFERENCES ldc_content.content_locale (content_locale_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

-- 2. Add editorial slug/versioning and media lifecycle metadata columns if not yet present.
ALTER TABLE ldc_content.content_item
    ADD COLUMN IF NOT EXISTS slug text,
    ADD COLUMN IF NOT EXISTS updated_at timestamptz;

CREATE UNIQUE INDEX IF NOT EXISTS uk_d01_slug
    ON ldc_content.content_item (slug)
    WHERE slug IS NOT NULL;

ALTER TABLE ldc_content.content_revision
    ADD COLUMN IF NOT EXISTS version_number bigint NOT NULL DEFAULT 1;

CREATE UNIQUE INDEX IF NOT EXISTS uk_d03_locale_version
    ON ldc_content.content_revision (content_locale_id, version_number);

ALTER TABLE ldc_content.media_asset
    ADD COLUMN IF NOT EXISTS storage_bucket text NOT NULL DEFAULT 'ldc-quarantine',
    ADD COLUMN IF NOT EXISTS mime_type text NOT NULL DEFAULT 'application/octet-stream',
    ADD COLUMN IF NOT EXISTS sha256_digest text,
    ADD COLUMN IF NOT EXISTS scan_status text NOT NULL DEFAULT 'unavailable',
    ADD COLUMN IF NOT EXISTS quarantine_reason text,
    ADD COLUMN IF NOT EXISTS approval_ref text,
    ADD COLUMN IF NOT EXISTS retention_policy_ref text,
    ADD COLUMN IF NOT EXISTS legal_hold boolean NOT NULL DEFAULT false;

-- 3. Ensure CMS & Media permissions exist in ldc_identity.permission.
INSERT INTO ldc_identity.permission (permission_designation, permission_description, permitted_operation, resource_scope)
VALUES
    ('content.edit', 'Edit CMS drafts, revisions, partners, and albums', 'write', 'content'),
    ('content.publish', 'Approve, schedule, publish, and archive CMS releases', 'publish', 'content'),
    ('media.manage', 'Manage private media quarantine, scan, clearance, and cleanup', 'write', 'media'),
    ('consent.manage', 'Manage media subject consent, withdrawals, and publication reviews', 'write', 'consent')
ON CONFLICT (permission_designation) DO NOTHING;

-- 4. Create login-less ldc_content_owner and ldc_content_api schema.
CREATE ROLE ldc_content_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_content_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_content_api AUTHORIZATION ldc_content_owner;

GRANT USAGE ON SCHEMA ldc_content, ldc_shared, ldc_identity, ldc_event, ldc_finance TO ldc_content_owner;
GRANT USAGE ON DOMAIN ldc_shared.language_code TO ldc_content_owner;

-- Least-privilege table access for ldc_content_owner.
GRANT SELECT, INSERT, UPDATE ON
    ldc_content.content_item,
    ldc_content.content_locale,
    ldc_content.content_revision,
    ldc_content.content_release,
    ldc_content.album_placement,
    ldc_content.media_asset,
    ldc_content.media_subject,
    ldc_content.depiction,
    ldc_content.consent_grant,
    ldc_content.consent_withdrawal,
    ldc_content.publication_review,
    ldc_content.partner,
    ldc_content.sponsorship,
    ldc_content.album_access_grant,
    ldc_content.release_schedule_approval,
    ldc_content.profile_image_assignment,
    ldc_content.release_wording,
    ldc_content.release_related_article,
    ldc_content.release_embed,
    ldc_content.consent_asset_scope,
    ldc_content.consent_release_scope,
    ldc_content.consent_evidence
TO ldc_content_owner;

GRANT DELETE ON
    ldc_content.album_placement,
    ldc_content.media_asset
TO ldc_content_owner;

GRANT SELECT ON ldc_content.sponsorship_movement TO ldc_content_owner;
GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_content_owner;
GRANT SELECT (person_id) ON ldc_identity.person TO ldc_content_owner;
GRANT SELECT (event_id) ON ldc_event.event TO ldc_content_owner;
GRANT SELECT (financial_movement_id, status) ON ldc_finance.financial_movement TO ldc_content_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_content.content_item', 'ldc_content.content_locale', 'ldc_content.content_revision',
        'ldc_content.content_release', 'ldc_content.album_placement', 'ldc_content.media_asset',
        'ldc_content.media_subject', 'ldc_content.depiction', 'ldc_content.consent_grant',
        'ldc_content.consent_withdrawal', 'ldc_content.publication_review', 'ldc_content.partner',
        'ldc_content.sponsorship', 'ldc_content.album_access_grant', 'ldc_content.release_schedule_approval',
        'ldc_content.profile_image_assignment', 'ldc_content.release_wording',
        'ldc_content.release_related_article', 'ldc_content.release_embed',
        'ldc_content.consent_asset_scope', 'ldc_content.consent_release_scope',
        'ldc_content.consent_evidence'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY content_api_select ON %s FOR SELECT TO ldc_content_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY content_api_insert ON %s FOR INSERT TO ldc_content_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY content_api_update ON %s FOR UPDATE TO ldc_content_owner USING (true)', tab);
    END LOOP;
    EXECUTE 'CREATE POLICY content_api_delete_placement ON ldc_content.album_placement FOR DELETE TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_delete_asset ON ldc_content.media_asset FOR DELETE TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_select_sponsorship_mov ON ldc_content.sponsorship_movement FOR SELECT TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_select_actor ON ldc_shared.historical_actor FOR SELECT TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_select_person ON ldc_identity.person FOR SELECT TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_select_event ON ldc_event.event FOR SELECT TO ldc_content_owner USING (true)';
    EXECUTE 'CREATE POLICY content_api_select_fin_mov ON ldc_finance.financial_movement FOR SELECT TO ldc_content_owner USING (true)';
END;
$policies$;

-- Reuse shared audit, idempotency, identity, and leadership interfaces.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_content_owner;
GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text),
    ldc_service.completed_identity_request(text, uuid, uuid, jsonb),
    ldc_service.complete_identity_request(text, uuid, uuid, jsonb, uuid)
TO ldc_content_owner;
RESET ROLE;

SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_content_owner;
GRANT EXECUTE ON FUNCTION
    ldc_access.current_actor(text, uuid, text, bigint, text),
    ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text)
TO ldc_content_owner;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_content_owner;
GRANT EXECUTE ON FUNCTION ldc_identity_api.public_leadership() TO ldc_content_owner;
RESET ROLE;

-- 5. Guarded ldc_content_api CMS functions.
SET LOCAL ROLE ldc_content_owner;
REVOKE ALL ON SCHEMA ldc_content_api FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime;
GRANT USAGE ON SCHEMA ldc_content_api TO ldc_app_runtime;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

CREATE FUNCTION ldc_content_api.parse_uuid(p_value text) RETURNS uuid
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_value ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN p_value::uuid END
$$;

CREATE FUNCTION ldc_content_api.has_permission(p_actor jsonb, p_perm text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT COALESCE((p_actor->>'student_verified')::boolean, false)
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(COALESCE(p_actor->'grants', '[]'::jsonb)) g
           WHERE g->>'permission' = p_perm
       )
$$;

CREATE FUNCTION ldc_content_api.resolve_verified_actor(p_identity jsonb, p_operation text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
BEGIN
    IF p_identity IS NULL OR NOT ldc_access.valid_identity_command(
        p_identity->>'issuer',
        ldc_content_api.parse_uuid(p_identity->>'subject'),
        p_identity->>'email',
        (p_identity->>'epoch')::bigint,
        p_identity->>'proof',
        p_operation,
        (p_identity->>'confirmed')::bigint,
        p_identity->>'aal',
        p_identity->>'assurance'
    ) THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'unauthorized';
    END IF;
    v_actor := ldc_access.current_actor(
        p_identity->>'issuer',
        ldc_content_api.parse_uuid(p_identity->>'subject'),
        p_identity->>'email',
        (p_identity->>'epoch')::bigint,
        p_identity->>'proof'
    );
    IF v_actor IS NULL OR ldc_content_api.parse_uuid(v_actor->>'person_id') IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
    END IF;
    RETURN v_actor;
END;
$$;

CREATE FUNCTION ldc_content_api.ensure_historical_actor(p_person_id uuid, p_label text DEFAULT 'content') RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor_id uuid;
BEGIN
    SELECT h.historical_actor_id INTO v_actor_id
    FROM ldc_shared.historical_actor h
    WHERE h.person_id = p_person_id
    ORDER BY h.historical_actor_id
    LIMIT 1;
    IF v_actor_id IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'actor_not_found';
    END IF;
    RETURN v_actor_id;
END;
$$;

CREATE FUNCTION ldc_content_api.language_direction(p_lang text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_lang = 'ar' THEN 'rtl' ELSE 'ltr' END
$$;

CREATE FUNCTION ldc_content_api.public_content(
    p_slug text,
    p_language text DEFAULT 'en',
    p_at timestamptz DEFAULT statement_timestamp()
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_item ldc_content.content_item%ROWTYPE;
    v_release ldc_content.content_release%ROWTYPE;
    v_rev ldc_content.content_revision%ROWTYPE;
    v_chosen_lang text;
    v_try_lang text;
    v_related jsonb;
    v_embeds jsonb;
BEGIN
    SELECT * INTO v_item FROM ldc_content.content_item WHERE slug = p_slug;
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    SELECT r.* INTO v_release
    FROM ldc_content.content_release r
    WHERE r.content_item_id = v_item.content_item_id
      AND r.stage = 'published'
      AND r.visibility = 'public'
      AND r.archived_at IS NULL
      AND (r.published_at IS NULL OR r.published_at <= p_at)
    ORDER BY r.published_at DESC NULLS LAST, r.content_release_id DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    -- Fallback across pinned wording in this release only.
    FOREACH v_try_lang IN ARRAY ARRAY[COALESCE(NULLIF(p_language, ''), 'en'), 'en', 'fr', 'ar'] LOOP
        IF v_try_lang NOT IN ('en', 'fr', 'ar') THEN
            CONTINUE;
        END IF;
        SELECT rev.* INTO v_rev
        FROM ldc_content.release_wording rw
        JOIN ldc_content.content_revision rev ON rev.content_revision_id = rw.content_revision_id
        JOIN ldc_content.content_locale loc ON loc.content_locale_id = rev.content_locale_id
        WHERE rw.content_release_id = v_release.content_release_id
          AND loc.language_code::text = v_try_lang
        LIMIT 1;
        IF FOUND THEN
            v_chosen_lang := v_try_lang;
            EXIT;
        END IF;
    END LOOP;

    IF v_chosen_lang IS NULL THEN
        RETURN NULL;
    END IF;

    -- Related articles: only those that currently have a published public release.
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'content_item_id', ci.content_item_id,
        'slug', ci.slug,
        'content_kind', ci.content_kind
    ) ORDER BY ci.slug), '[]'::jsonb)
    INTO v_related
    FROM ldc_content.release_related_article rra
    JOIN ldc_content.content_item ci ON ci.content_item_id = rra.content_item_id
    WHERE rra.content_release_id = v_release.content_release_id
      AND EXISTS (
          SELECT 1 FROM ldc_content.content_release rr
          WHERE rr.content_item_id = ci.content_item_id
            AND rr.stage = 'published'
            AND rr.visibility = 'public'
            AND rr.archived_at IS NULL
            AND (rr.published_at IS NULL OR rr.published_at <= p_at)
      );

    -- Embedded cleared public assets only.
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'media_asset_id', ma.media_asset_id,
        'media_kind', ma.media_kind,
        'mime_type', ma.mime_type
    ) ORDER BY ma.media_asset_id), '[]'::jsonb)
    INTO v_embeds
    FROM ldc_content.release_embed re
    JOIN ldc_content.media_asset ma ON ma.media_asset_id = re.media_asset_id
    WHERE re.content_release_id = v_release.content_release_id
      AND ma.clearance = 'cleared'
      AND ma.classification = 'public'
      AND ma.soft_deleted_at IS NULL
      AND ma.purged_at IS NULL
      AND ma.withdrawn_at IS NULL;

    RETURN jsonb_build_object(
        'content_item_id', v_item.content_item_id,
        'slug', v_item.slug,
        'content_kind', v_item.content_kind,
        'section_purpose', v_item.section_purpose,
        'release_id', v_release.content_release_id,
        'featured', v_release.featured,
        'published_at', v_release.published_at,
        'language', v_chosen_lang,
        'direction', ldc_content_api.language_direction(v_chosen_lang),
        'title', v_rev.title,
        'summary', v_rev.summary,
        'body', v_rev.body,
        'display_caption', v_rev.display_caption,
        'related_articles', v_related,
        'embeds', v_embeds
    );
END;
$$;

CREATE FUNCTION ldc_content_api.public_partners() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'partner_id', p.partner_id,
        'recognized_name', p.recognized_name,
        'relationship_description', p.relationship_description,
        'partner_standing', p.partner_standing,
        'sponsorships', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'sponsorship_id', s.sponsorship_id,
                'contribution_description', s.contribution_description,
                'starts_on', s.starts_on,
                'ends_on', s.ends_on,
                'authorized_movement_refs', COALESCE((
                    SELECT jsonb_agg(sm.financial_movement_id ORDER BY sm.financial_movement_id)
                    FROM ldc_content.sponsorship_movement sm
                    JOIN ldc_finance.financial_movement fm ON fm.financial_movement_id = sm.financial_movement_id
                    WHERE sm.sponsorship_id = s.sponsorship_id AND fm.status = 'posted'
                ), '[]'::jsonb)
            ) ORDER BY s.starts_on DESC NULLS LAST, s.sponsorship_id)
            FROM ldc_content.sponsorship s
            WHERE s.partner_id = p.partner_id
        ), '[]'::jsonb)
    ) ORDER BY p.recognized_name), '[]'::jsonb)
    FROM ldc_content.partner p
    WHERE p.partner_standing = 'active'
$$;

CREATE FUNCTION ldc_content_api.public_leadership() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT ldc_identity_api.public_leadership()
$$;

CREATE FUNCTION ldc_content_api.command(
    p_identity jsonb,
    p_operation text,
    p_body jsonb,
    p_correlation uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_actor jsonb;
    v_person_id uuid;
    v_actor_id uuid;
    v_now timestamptz := clock_timestamp();
    v_id uuid;
    v_item_id uuid;
    v_locale_id uuid;
    v_rev_id uuid;
    v_release_id uuid;
    v_version bigint;
    v_lang text;
    v_src ldc_content.content_revision%ROWTYPE;
    v_rel ldc_content.content_release%ROWTYPE;
    v_sched ldc_content.release_schedule_approval%ROWTYPE;
    v_result jsonb;
BEGIN
    v_actor := ldc_content_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
    v_actor_id := ldc_content_api.ensure_historical_actor(v_person_id);

    IF p_operation IN ('content.upsert_item', 'content.add_revision', 'content.restore_revision',
                       'content.list_revisions', 'content.create_release', 'content.upsert_partner',
                       'content.upsert_sponsorship', 'content.preview_release') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'content.edit')
           AND NOT ldc_content_api.has_permission(v_actor, 'content.publish') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSIF p_operation IN ('content.schedule_release', 'content.approve_schedule',
                          'content.publish_release', 'content.archive_release') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'content.publish') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSE
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
    END IF;

    IF p_operation = 'content.upsert_item' THEN
        v_item_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'content_item_id'), gen_random_uuid());
        INSERT INTO ldc_content.content_item (
            content_item_id, content_kind, created_at, updated_at, section_purpose, slug, event_id, partner_id
        ) VALUES (
            v_item_id,
            p_body->>'content_kind',
            v_now,
            v_now,
            p_body->>'section_purpose',
            p_body->>'slug',
            ldc_content_api.parse_uuid(p_body->>'event_id'),
            ldc_content_api.parse_uuid(p_body->>'partner_id')
        )
        ON CONFLICT (content_item_id) DO UPDATE SET
            section_purpose = EXCLUDED.section_purpose,
            slug = COALESCE(EXCLUDED.slug, ldc_content.content_item.slug),
            updated_at = v_now;

        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'content_item', v_item_id, p_correlation, 'item_saved');
        RETURN jsonb_build_object('content_item_id', v_item_id, 'slug', p_body->>'slug', 'content_kind', p_body->>'content_kind');

    ELSIF p_operation = 'content.add_revision' THEN
        v_item_id := ldc_content_api.parse_uuid(p_body->>'content_item_id');
        v_lang := p_body->>'language';
        IF v_item_id IS NULL OR v_lang NOT IN ('en', 'fr', 'ar') THEN
            RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
        END IF;

        SELECT content_locale_id INTO v_locale_id
        FROM ldc_content.content_locale
        WHERE content_item_id = v_item_id AND language_code = v_lang::ldc_shared.language_code;

        IF v_locale_id IS NULL THEN
            v_locale_id := gen_random_uuid();
            INSERT INTO ldc_content.content_locale (content_locale_id, first_prepared_at, content_item_id, language_code)
            VALUES (v_locale_id, v_now, v_item_id, v_lang::ldc_shared.language_code);
        END IF;

        SELECT COALESCE(MAX(version_number), 0) + 1 INTO v_version
        FROM ldc_content.content_revision
        WHERE content_locale_id = v_locale_id;

        v_rev_id := gen_random_uuid();
        INSERT INTO ldc_content.content_revision (
            content_revision_id, recorded_at, change_summary, localized_version_id,
            title, body, summary, display_caption, content_locale_id, editor_actor_id, version_number
        ) VALUES (
            v_rev_id, v_now, p_body->>'change_summary', gen_random_uuid(),
            p_body->>'title', p_body->>'body', p_body->>'summary', p_body->>'display_caption',
            v_locale_id, v_actor_id, v_version
        );

        PERFORM ldc_service.write_audit(v_person_id, 'create', 'content_revision', v_rev_id, p_correlation, v_lang);
        RETURN jsonb_build_object(
            'content_revision_id', v_rev_id,
            'content_locale_id', v_locale_id,
            'language', v_lang,
            'version_number', v_version,
            'title', p_body->>'title'
        );

    ELSIF p_operation = 'content.restore_revision' THEN
        SELECT * INTO v_src FROM ldc_content.content_revision
        WHERE content_revision_id = ldc_content_api.parse_uuid(p_body->>'source_revision_id');
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        SELECT COALESCE(MAX(version_number), 0) + 1 INTO v_version
        FROM ldc_content.content_revision
        WHERE content_locale_id = v_src.content_locale_id;

        v_rev_id := gen_random_uuid();
        INSERT INTO ldc_content.content_revision (
            content_revision_id, recorded_at, change_summary, restoration_note, localized_version_id,
            title, body, summary, display_caption, content_locale_id, restored_from_revision_id,
            editor_actor_id, version_number
        ) VALUES (
            v_rev_id, v_now, COALESCE(p_body->>'change_summary', 'Restored prior revision'),
            p_body->>'restoration_note', gen_random_uuid(),
            v_src.title, v_src.body, v_src.summary, v_src.display_caption,
            v_src.content_locale_id, v_src.content_revision_id, v_actor_id, v_version
        );

        PERFORM ldc_service.write_audit(v_person_id, 'restore', 'content_revision', v_rev_id, p_correlation, 'restored');
        RETURN jsonb_build_object(
            'content_revision_id', v_rev_id,
            'restored_from_revision_id', v_src.content_revision_id,
            'version_number', v_version,
            'title', v_src.title
        );

    ELSIF p_operation = 'content.list_revisions' THEN
        v_item_id := ldc_content_api.parse_uuid(p_body->>'content_item_id');
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'content_revision_id', r.content_revision_id,
            'language', l.language_code::text,
            'version_number', r.version_number,
            'title', r.title,
            'recorded_at', r.recorded_at,
            'restored_from_revision_id', r.restored_from_revision_id
        ) ORDER BY r.recorded_at DESC, r.version_number DESC), '[]'::jsonb)
        INTO v_result
        FROM ldc_content.content_revision r
        JOIN ldc_content.content_locale l ON l.content_locale_id = r.content_locale_id
        WHERE l.content_item_id = v_item_id;
        RETURN v_result;

    ELSIF p_operation = 'content.create_release' THEN
        v_item_id := ldc_content_api.parse_uuid(p_body->>'content_item_id');
        v_release_id := gen_random_uuid();
        INSERT INTO ldc_content.content_release (
            content_release_id, stage, featured, visibility, content_item_id, publisher_actor_id
        ) VALUES (
            v_release_id, 'draft', COALESCE((p_body->>'featured')::boolean, false),
            COALESCE(p_body->>'visibility', 'public'), v_item_id, v_actor_id
        );

        INSERT INTO ldc_content.release_wording (content_release_id, content_revision_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'revision_ids', '[]'::jsonb)) elem;

        INSERT INTO ldc_content.release_related_article (content_release_id, content_item_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'related_article_ids', '[]'::jsonb)) elem;

        INSERT INTO ldc_content.release_embed (content_release_id, media_asset_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'embed_asset_ids', '[]'::jsonb)) elem;

        PERFORM ldc_service.write_audit(v_person_id, 'create', 'content_release', v_release_id, p_correlation, 'draft');
        RETURN jsonb_build_object('content_release_id', v_release_id, 'stage', 'draft');

    ELSIF p_operation = 'content.schedule_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        -- Invalidate any prior schedule approvals on this release or item when rescheduling.
        UPDATE ldc_content.release_schedule_approval
        SET invalidated_at = v_now
        WHERE content_release_id = v_release_id AND invalidated_at IS NULL;

        UPDATE ldc_content.content_release
        SET stage = 'scheduled', scheduled_for = (p_body->>'scheduled_for')::timestamptz, publisher_actor_id = v_actor_id
        WHERE content_release_id = v_release_id;

        PERFORM ldc_service.write_audit(v_person_id, 'schedule', 'content_release', v_release_id, p_correlation, 'scheduled');
        RETURN jsonb_build_object('content_release_id', v_release_id, 'stage', 'scheduled', 'scheduled_for', p_body->>'scheduled_for');

    ELSIF p_operation = 'content.approve_schedule' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id FOR UPDATE;
        IF NOT FOUND OR v_rel.stage <> 'scheduled' OR v_rel.scheduled_for IS NULL THEN
            RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'conflict';
        END IF;

        -- D032: Independent approver required if publisher_actor_id is set.
        IF v_rel.publisher_actor_id IS NOT NULL AND v_rel.publisher_actor_id = v_actor_id THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'self_approval_denied';
        END IF;

        v_id := gen_random_uuid();
        INSERT INTO ldc_content.release_schedule_approval (
            release_schedule_approval_id, content_release_id, approver_actor_id, approved_at, scheduled_for
        ) VALUES (
            v_id, v_release_id, v_actor_id, v_now, v_rel.scheduled_for
        );

        PERFORM ldc_service.write_audit(v_person_id, 'approve', 'release_schedule_approval', v_id, p_correlation, 'approved');
        RETURN jsonb_build_object('release_schedule_approval_id', v_id, 'content_release_id', v_release_id, 'approved_at', v_now);

    ELSIF p_operation = 'content.publish_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        IF v_rel.stage = 'scheduled' THEN
            SELECT * INTO v_sched FROM ldc_content.release_schedule_approval
            WHERE content_release_id = v_release_id AND invalidated_at IS NULL
            ORDER BY approved_at DESC LIMIT 1;
            IF NOT FOUND THEN
                RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'schedule_approval_required';
            END IF;
        END IF;

        -- Archive previous published releases for the same item.
        UPDATE ldc_content.content_release
        SET stage = 'archived', archived_at = v_now
        WHERE content_item_id = v_rel.content_item_id AND stage = 'published' AND content_release_id <> v_release_id;

        UPDATE ldc_content.content_release
        SET stage = 'published', published_at = COALESCE(published_at, v_now), publisher_actor_id = v_actor_id
        WHERE content_release_id = v_release_id;

        PERFORM ldc_service.write_audit(v_person_id, 'publish', 'content_release', v_release_id, p_correlation, 'published');
        RETURN jsonb_build_object('content_release_id', v_release_id, 'stage', 'published', 'published_at', v_now);

    ELSIF p_operation = 'content.archive_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        UPDATE ldc_content.content_release
        SET stage = 'archived', archived_at = v_now
        WHERE content_release_id = v_release_id;
        PERFORM ldc_service.write_audit(v_person_id, 'archive', 'content_release', v_release_id, p_correlation, 'archived');
        RETURN jsonb_build_object('content_release_id', v_release_id, 'stage', 'archived', 'archived_at', v_now);

    ELSIF p_operation = 'content.preview_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        SELECT jsonb_build_object(
            'content_release_id', v_rel.content_release_id,
            'content_item_id', v_rel.content_item_id,
            'stage', v_rel.stage,
            'visibility', v_rel.visibility,
            'scheduled_for', v_rel.scheduled_for,
            'wording', COALESCE((
                SELECT jsonb_agg(jsonb_build_object(
                    'content_revision_id', rev.content_revision_id,
                    'language', loc.language_code::text,
                    'direction', ldc_content_api.language_direction(loc.language_code::text),
                    'version_number', rev.version_number,
                    'title', rev.title,
                    'summary', rev.summary,
                    'body', rev.body
                ) ORDER BY loc.language_code::text)
                FROM ldc_content.release_wording rw
                JOIN ldc_content.content_revision rev ON rev.content_revision_id = rw.content_revision_id
                JOIN ldc_content.content_locale loc ON loc.content_locale_id = rev.content_locale_id
                WHERE rw.content_release_id = v_rel.content_release_id
            ), '[]'::jsonb)
        ) INTO v_result;
        RETURN v_result;

    ELSIF p_operation = 'content.upsert_partner' THEN
        v_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'partner_id'), gen_random_uuid());
        INSERT INTO ldc_content.partner (partner_id, recognized_name, relationship_description, partner_standing)
        VALUES (v_id, p_body->>'recognized_name', p_body->>'relationship_description', COALESCE(p_body->>'partner_standing', 'active'))
        ON CONFLICT (partner_id) DO UPDATE SET
            recognized_name = EXCLUDED.recognized_name,
            relationship_description = EXCLUDED.relationship_description,
            partner_standing = EXCLUDED.partner_standing;
        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'partner', v_id, p_correlation, 'partner_saved');
        RETURN jsonb_build_object('partner_id', v_id, 'recognized_name', p_body->>'recognized_name');

    ELSIF p_operation = 'content.upsert_sponsorship' THEN
        v_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'sponsorship_id'), gen_random_uuid());
        INSERT INTO ldc_content.sponsorship (sponsorship_id, contribution_description, starts_on, ends_on, partner_id)
        VALUES (
            v_id,
            p_body->>'contribution_description',
            (p_body->>'starts_on')::date,
            (p_body->>'ends_on')::date,
            ldc_content_api.parse_uuid(p_body->>'partner_id')
        )
        ON CONFLICT (sponsorship_id) DO UPDATE SET
            contribution_description = EXCLUDED.contribution_description,
            starts_on = EXCLUDED.starts_on,
            ends_on = EXCLUDED.ends_on;
        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'sponsorship', v_id, p_correlation, 'sponsorship_saved');
        RETURN jsonb_build_object('sponsorship_id', v_id, 'partner_id', p_body->>'partner_id');
    END IF;

    RETURN NULL;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_content_api.public_content(text, text, timestamptz),
    ldc_content_api.public_partners(),
    ldc_content_api.public_leadership(),
    ldc_content_api.command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;
RESET ROLE;
