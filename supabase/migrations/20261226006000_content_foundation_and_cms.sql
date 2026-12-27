-- Task 013D.1/D.2. Guarded CMS, localized revisions, scheduled releases, fallback, and partners.
SET LOCAL search_path = pg_catalog;

-- 1. Repair fk_d03_1 so content_revision.content_locale_id references content_locale(content_locale_id).
-- Preserve the as-recorded link. Unresolved rows stay outside release projections
-- until a documented locale determination is recorded by the migration authority.
ALTER TABLE ldc_content.content_revision ADD COLUMN original_locale_reference uuid;
UPDATE ldc_content.content_revision SET original_locale_reference = content_locale_id;
ALTER TABLE ldc_content.content_revision ALTER COLUMN content_locale_id DROP NOT NULL;
ALTER TABLE ldc_content.content_revision DROP CONSTRAINT IF EXISTS fk_d03_1;
UPDATE ldc_content.content_revision r SET content_locale_id = NULL
WHERE NOT EXISTS (SELECT FROM ldc_content.content_locale l WHERE l.content_locale_id = r.content_locale_id);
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
    ADD COLUMN version_number bigint;
WITH numbered AS (
    SELECT content_revision_id, row_number() OVER (
        PARTITION BY content_locale_id ORDER BY recorded_at, content_revision_id
    ) AS version FROM ldc_content.content_revision WHERE content_locale_id IS NOT NULL
)
UPDATE ldc_content.content_revision r SET version_number = numbered.version
FROM numbered WHERE numbered.content_revision_id = r.content_revision_id;
ALTER TABLE ldc_content.content_revision ADD CONSTRAINT revision_locale_version CHECK (
    (content_locale_id IS NOT NULL AND version_number IS NOT NULL AND version_number > 0) OR
    (original_locale_reference IS NOT NULL AND content_locale_id IS NULL AND version_number IS NULL)
);
CREATE TABLE ldc_content.revision_locale_decision (
    content_revision_id uuid PRIMARY KEY REFERENCES ldc_content.content_revision,
    content_locale_id uuid NOT NULL REFERENCES ldc_content.content_locale,
    authority_reference text NOT NULL CHECK (length(trim(authority_reference)) > 0),
    recorded_by name NOT NULL DEFAULT session_user,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
REVOKE ALL ON ldc_content.revision_locale_decision FROM PUBLIC, anon, authenticated, service_role;
CREATE FUNCTION ldc_content.apply_locale_decision() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog AS $$
BEGIN
    PERFORM 1 FROM ldc_content.content_locale WHERE content_locale_id=NEW.content_locale_id FOR UPDATE;
    UPDATE ldc_content.content_revision SET content_locale_id=NEW.content_locale_id,
        version_number=(SELECT coalesce(max(version_number),0)+1 FROM ldc_content.content_revision
                        WHERE content_locale_id=NEW.content_locale_id)
    WHERE content_revision_id=NEW.content_revision_id AND content_locale_id IS NULL;
    IF NOT FOUND THEN RAISE EXCEPTION 'Revision does not need a locale determination'; END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER resolve_revision_locale AFTER INSERT ON ldc_content.revision_locale_decision
FOR EACH ROW EXECUTE FUNCTION ldc_content.apply_locale_decision();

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

ALTER TABLE ldc_content.partner ADD starts_on date, ADD ends_on date,
    ADD CONSTRAINT cms_partner_validity CHECK (starts_on IS NULL OR ends_on IS NULL OR starts_on<=ends_on);

-- 3. Ensure CMS & Media permissions exist in ldc_identity.permission.
INSERT INTO ldc_identity.permission (permission_designation, capability_name, permitted_operation, resource_scope)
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

END;
$policies$;

-- Reuse shared audit, idempotency, identity, and leadership interfaces.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_content_owner;
GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text, text),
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
           WHERE g->>'permission' = p_perm AND g->>'scope'=split_part(p_perm,'.',1)
             AND g->>'operation'=CASE WHEN p_perm='content.publish' THEN 'publish' ELSE 'write' END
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
    IF (p_operation IN ('content.schedule_release','content.approve_schedule','content.publish_release',
            'content.archive_release','media.record_scan','media.release_asset','media.soft_delete','media.cleanup',
            'consent.resolve_review') OR EXISTS (
                SELECT FROM jsonb_array_elements(v_actor->'grants') g WHERE (g->>'privileged')::boolean
            ) AND p_operation NOT IN ('album.read','album.index','profile_image.get','profile_image.assets','consent.mine','asset.issue','asset.redeem','release.media'))
       AND p_identity->>'aal' IS DISTINCT FROM 'aal2' THEN
        RAISE EXCEPTION USING ERRCODE='42501', MESSAGE='forbidden';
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
        PERFORM ldc_service.write_audit(p_person_id,'content.actor_registered','person',p_person_id,
            gen_random_uuid(),'first_content_use','signed_current_actor');
        SELECT historical_actor_id INTO STRICT v_actor_id FROM ldc_shared.historical_actor WHERE person_id=p_person_id;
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
    v_rev record;
    v_related jsonb;
    v_embeds jsonb;
BEGIN
    p_at:=statement_timestamp();
    SELECT * INTO v_item FROM ldc_content.content_item WHERE slug = p_slug AND (content_kind<>'partner_presentation'
        OR EXISTS(SELECT FROM ldc_content.partner p WHERE p.partner_id=ldc_content.content_item.partner_id AND partner_standing='active' AND (p.starts_on IS NULL OR p.starts_on<=current_date) AND (p.ends_on IS NULL OR p.ends_on>=current_date)));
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

    -- Rank each authorized pin once, even when the requested language is also a fallback.
    SELECT rev.title, rev.summary, rev.body, rev.display_caption, loc.language_code::text AS language
    INTO v_rev
    FROM ldc_content.release_wording rw
    JOIN ldc_content.content_revision rev USING (content_revision_id)
    JOIN ldc_content.content_locale loc USING (content_locale_id)
    WHERE rw.content_release_id = v_release.content_release_id
      AND loc.content_item_id = v_item.content_item_id AND loc.language_code::text IN ('en','fr','ar')
    ORDER BY array_position(ARRAY[p_language,'en','fr','ar'], loc.language_code::text), rev.content_revision_id
    LIMIT 1;
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    -- Historical pins awaiting locale adjudication cannot supply a visible article.
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'content_item_id', ci.content_item_id,
        'slug', ci.slug,
        'content_kind', ci.content_kind
    ) ORDER BY ci.slug), '[]'::jsonb)
    INTO v_related
    FROM ldc_content.release_related_article rra
    JOIN ldc_content.content_item ci ON ci.content_item_id = rra.content_item_id
    WHERE rra.content_release_id = v_release.content_release_id AND ci.content_kind = 'article'
      AND ci.slug IS NOT NULL
      AND EXISTS (
          SELECT 1 FROM ldc_content.content_release rr
          JOIN ldc_content.release_wording rw USING (content_release_id)
          JOIN ldc_content.content_revision rev USING (content_revision_id)
          JOIN ldc_content.content_locale loc USING (content_locale_id)
          WHERE rr.content_item_id = ci.content_item_id
            AND loc.content_item_id = ci.content_item_id AND loc.language_code::text IN ('en','fr','ar')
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
      AND ldc_content_api.asset_is_usable(ma.media_asset_id,p_at)
      AND ldc_content_api.subject_consent_valid(ma.media_asset_id,v_release.content_release_id,p_at)
      AND ma.purpose='site_media'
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
        'language', v_rev.language,
        'direction', ldc_content_api.language_direction(v_rev.language),
        'title', v_rev.title,
        'summary', v_rev.summary,
        'body', v_rev.body,
        'display_caption', v_rev.display_caption,
        'related_articles', v_related,
        'embeds', v_embeds
    );
END;
$$;

CREATE FUNCTION ldc_content_api.public_partners(p_language text DEFAULT 'en') RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'partner_id', p.partner_id,
        'recognized_name', profile.f->>'title',
        'relationship_description', profile.f->>'summary',
        'profile',profile.f,
        'partner_standing', p.partner_standing,
        'sponsorships', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'sponsorship_id', s.sponsorship_id,
                'contribution_description', 'Sponsor',
                'starts_on', s.starts_on,
                'ends_on', s.ends_on
            ) ORDER BY s.starts_on DESC NULLS LAST, s.sponsorship_id)
            FROM ldc_content.sponsorship s
            WHERE s.partner_id = p.partner_id AND (s.starts_on IS NULL OR s.starts_on<=current_date)
                AND (s.ends_on IS NULL OR s.ends_on>=current_date)
        ), '[]'::jsonb)
    ) ORDER BY p.recognized_name), '[]'::jsonb)
    FROM ldc_content.partner p
    CROSS JOIN LATERAL (SELECT f FROM ldc_content.content_item i
        CROSS JOIN LATERAL ldc_content_api.public_content(i.slug,p_language) f
        WHERE i.partner_id=p.partner_id AND i.content_kind='partner_presentation' AND f IS NOT NULL
        ORDER BY f->>'published_at' DESC,i.slug LIMIT 1) profile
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
    v_key uuid:=(p_identity->>'request_key')::uuid;
    v_cached jsonb;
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

    IF p_operation='album.index' THEN RETURN ldc_content_api.album_index(p_identity,p_body->>'language'); END IF;
    IF p_operation='workspace.read' THEN
        RETURN ldc_content_api.workspace(v_actor);
    END IF;
    IF p_operation IN ('content.upsert_item', 'content.add_revision', 'content.restore_revision',
                       'content.list_revisions', 'content.create_release', 'content.upsert_partner',
                       'content.upsert_sponsorship', 'content.preview_release') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'content.edit') THEN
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

    IF p_operation NOT IN ('content.list_revisions','content.preview_release') THEN
        v_cached:=ldc_content_api.receipt_lookup(p_operation,v_person_id,v_key,p_body);
        IF v_cached IS NOT NULL THEN RETURN v_cached; END IF;
    END IF;
    IF p_operation IN ('content.approve_schedule','content.schedule_release','content.archive_release','content.publish_release') THEN
        PERFORM 1 FROM ldc_content.content_item i JOIN ldc_content.content_release r USING(content_item_id)
        WHERE r.content_release_id=(p_body->>'content_release_id')::uuid FOR UPDATE OF i;
    END IF;
    IF p_operation = 'content.upsert_item' THEN
        IF p_body->>'content_kind'='section' AND coalesce(p_body->>'section_purpose','') NOT IN
            ('home','mission','objectives','contact','about') THEN
            RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='invalid_input';
        END IF;
        v_item_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'content_item_id'), gen_random_uuid());
        IF (p_body->>'content_kind'='partner_presentation') IS DISTINCT FROM (p_body->>'partner_id' IS NOT NULL)
            OR (p_body->>'event_id' IS NOT NULL AND p_body->>'content_kind'<>'album') THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
        IF p_body->>'event_id' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM ldc_content_api.event_album_authority
            WHERE event_id=(p_body->>'event_id')::uuid AND editor_person_id=v_person_id AND starts_at<=v_now AND expires_at>v_now AND revoked_at IS NULL)
            THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
        PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=v_item_id FOR UPDATE;
        IF EXISTS(SELECT FROM ldc_content.content_item i JOIN ldc_content.content_release r USING(content_item_id)
            WHERE i.content_item_id=v_item_id AND r.stage IN ('scheduled','published') AND
            (i.content_kind,i.section_purpose,i.event_id,i.partner_id) IS DISTINCT FROM
            (p_body->>'content_kind',p_body->>'section_purpose',(p_body->>'event_id')::uuid,(p_body->>'partner_id')::uuid)) THEN
            RAISE EXCEPTION USING ERRCODE='40001',MESSAGE='conflict';
        END IF;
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
            content_kind=excluded.content_kind,event_id=excluded.event_id,partner_id=excluded.partner_id,
            section_purpose = EXCLUDED.section_purpose,
            slug = COALESCE(EXCLUDED.slug, ldc_content.content_item.slug),
            updated_at = v_now;

        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'content_item', v_item_id, p_correlation, 'item_saved', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_item_id', v_item_id, 'slug', p_body->>'slug', 'content_kind', p_body->>'content_kind'));

    ELSIF p_operation = 'content.add_revision' THEN
        IF concat_ws(' ',p_body->>'title',p_body->>'summary',p_body->>'body',p_body->>'display_caption') ~ '<[[:space:]]*/?[[:alpha:]][^>]*>' THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
        v_item_id := ldc_content_api.parse_uuid(p_body->>'content_item_id');
        v_lang := p_body->>'language';
        IF v_item_id IS NULL OR v_lang NOT IN ('en', 'fr', 'ar') THEN
            RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
        END IF;

        PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=v_item_id FOR UPDATE;
        SELECT content_locale_id INTO v_locale_id
        FROM ldc_content.content_locale
        WHERE content_item_id = v_item_id AND language_code = v_lang::ldc_shared.language_code;

        IF v_locale_id IS NULL THEN
            v_locale_id := gen_random_uuid();
            INSERT INTO ldc_content.content_locale (content_locale_id, first_prepared_at, content_item_id, language_code)
            VALUES (v_locale_id, v_now, v_item_id, v_lang::ldc_shared.language_code);
        END IF;

        PERFORM 1 FROM ldc_content.content_locale WHERE content_locale_id=v_locale_id FOR UPDATE;
        SELECT COALESCE(MAX(version_number), 0) + 1 INTO v_version
        FROM ldc_content.content_revision
        WHERE content_locale_id = v_locale_id;
        IF (p_body->>'expected_version')::bigint <> v_version - 1 THEN
            RAISE EXCEPTION USING ERRCODE='40001', MESSAGE='conflict';
        END IF;

        v_rev_id := gen_random_uuid();
        INSERT INTO ldc_content.content_revision (
            content_revision_id, recorded_at, change_summary, localized_version_id,
            title, body, summary, display_caption, content_locale_id, editor_actor_id, version_number
        ) VALUES (
            v_rev_id, v_now, p_body->>'change_summary', gen_random_uuid(),
            p_body->>'title', p_body->>'body', p_body->>'summary', p_body->>'display_caption',
            v_locale_id, v_actor_id, v_version
        );

        PERFORM ldc_service.write_audit(v_person_id, 'create', 'content_revision', v_rev_id, p_correlation, v_lang, 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object(
            'content_revision_id', v_rev_id,
            'content_locale_id', v_locale_id,
            'language', v_lang,
            'version_number', v_version,
            'title', p_body->>'title'
        ));

    ELSIF p_operation = 'content.restore_revision' THEN
        SELECT * INTO v_src FROM ldc_content.content_revision
        WHERE content_revision_id = ldc_content_api.parse_uuid(p_body->>'source_revision_id');
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        IF v_src.content_locale_id IS NULL THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='locale_decision_required'; END IF;
        PERFORM 1 FROM ldc_content.content_locale WHERE content_locale_id=v_src.content_locale_id FOR UPDATE;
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

        PERFORM ldc_service.write_audit(v_person_id, 'restore', 'content_revision', v_rev_id, p_correlation, 'restored', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object(
            'content_revision_id', v_rev_id,
            'restored_from_revision_id', v_src.content_revision_id,
            'version_number', v_version,
            'title', v_src.title
        ));

    ELSIF p_operation = 'content.list_revisions' THEN
        v_item_id := ldc_content_api.parse_uuid(p_body->>'content_item_id');
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'content_revision_id', r.content_revision_id,
            'language', l.language_code::text,
            'version_number', r.version_number,
            'title', r.title, 'body',r.body,'summary',r.summary,'display_caption',r.display_caption,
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
        PERFORM 1 FROM ldc_content.content_item WHERE content_item_id=v_item_id FOR UPDATE;
        INSERT INTO ldc_content.content_release (
            base_release_id, content_release_id, stage, featured, visibility, content_item_id, publisher_actor_id
        ) VALUES (
            (SELECT content_release_id FROM ldc_content.content_release WHERE content_item_id=v_item_id
                AND stage='published' AND archived_at IS NULL ORDER BY published_at DESC NULLS LAST,content_release_id DESC LIMIT 1),
            v_release_id, 'draft', COALESCE((p_body->>'featured')::boolean, false),
            COALESCE(p_body->>'visibility', 'public'), v_item_id, v_actor_id
        );

        IF EXISTS (
            SELECT 1 FROM jsonb_array_elements_text(p_body->'revision_ids') pin(id)
            LEFT JOIN ldc_content.content_revision r ON r.content_revision_id=pin.id::uuid
            LEFT JOIN ldc_content.content_locale l USING(content_locale_id)
            GROUP BY l.content_item_id,l.language_code
            HAVING l.content_item_id IS DISTINCT FROM v_item_id OR count(*)>1
        ) OR jsonb_array_length(coalesce(p_body->'revision_ids','[]')) NOT BETWEEN 1 AND 3 THEN
            RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='invalid_input';
        END IF;
        IF EXISTS (SELECT FROM jsonb_array_elements_text(p_body->'embed_asset_ids') t(id)
            LEFT JOIN ldc_content.media_asset a ON a.media_asset_id=id::uuid
            WHERE a.purpose IS DISTINCT FROM 'site_media' OR NOT ldc_content_api.asset_is_usable(a.media_asset_id)
               OR (p_body->>'visibility'='public' AND a.classification<>'public')) THEN
            RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='invalid_input';
        END IF;
        IF EXISTS (SELECT FROM jsonb_array_elements_text(p_body->'related_article_ids') t(id)
            LEFT JOIN ldc_content.content_item ci ON ci.content_item_id=id::uuid
            WHERE ci.content_kind IS DISTINCT FROM 'article' OR ci.content_item_id=v_item_id) THEN
            RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='invalid_input';
        END IF;
        INSERT INTO ldc_content.release_wording (content_release_id, content_revision_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'revision_ids', '[]'::jsonb)) elem;

        -- Keep previously published language pins unless this draft supplies a replacement.
        INSERT INTO ldc_content.release_wording(content_release_id,content_revision_id)
        SELECT v_release_id,w.content_revision_id FROM ldc_content.content_release old
        JOIN ldc_content.release_wording w USING(content_release_id)
        JOIN ldc_content.content_revision r USING(content_revision_id)
        JOIN ldc_content.content_locale previous_locale ON previous_locale.content_locale_id=r.content_locale_id
        WHERE old.content_item_id=v_item_id AND old.stage='published' AND old.archived_at IS NULL
          AND previous_locale.content_item_id=v_item_id AND old.visibility=coalesce(p_body->>'visibility','public')
          AND NOT (coalesce(p_body->'omit_languages','[]'::jsonb) ? previous_locale.language_code::text)
          AND NOT EXISTS (SELECT FROM ldc_content.release_wording selected
              JOIN ldc_content.content_revision n USING(content_revision_id)
              WHERE selected.content_release_id=v_release_id AND n.content_locale_id=r.content_locale_id);
        INSERT INTO ldc_content.release_related_article (content_release_id, content_item_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'related_article_ids', '[]'::jsonb)) elem;

        INSERT INTO ldc_content.release_embed (content_release_id, media_asset_id)
        SELECT v_release_id, (elem)::uuid
        FROM jsonb_array_elements_text(COALESCE(p_body->'embed_asset_ids', '[]'::jsonb)) elem;

        PERFORM ldc_service.write_audit(v_person_id, 'create', 'content_release', v_release_id, p_correlation, 'draft', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_release_id', v_release_id, 'stage', 'draft'));

    ELSIF p_operation = 'content.schedule_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        IF v_rel.stage NOT IN ('draft','scheduled') OR (p_body->>'scheduled_for')::timestamptz<=v_now THEN
            RAISE EXCEPTION USING ERRCODE='22023', MESSAGE='conflict';
        END IF;
        PERFORM ldc_content_api.fence_schedules(v_rel.content_item_id,v_release_id);
        UPDATE ldc_content.release_schedule_approval SET invalidated_at=v_now
          WHERE content_release_id=v_release_id AND invalidated_at IS NULL;
        UPDATE ldc_content.content_release SET stage='scheduled', scheduled_for=(p_body->>'scheduled_for')::timestamptz,
            publisher_actor_id=v_actor_id, schedule_issuer=p_identity->>'issuer' WHERE content_release_id=v_release_id;
        PERFORM ldc_service.write_audit(v_person_id, 'schedule', 'content_release', v_release_id, p_correlation, 'scheduled', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_release_id', v_release_id, 'stage', 'scheduled', 'scheduled_for', p_body->>'scheduled_for'));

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

        SELECT * INTO v_sched FROM ldc_content.release_schedule_approval
        WHERE content_release_id=v_release_id AND approver_actor_id=v_actor_id AND invalidated_at IS NULL AND scheduled_for=v_rel.scheduled_for
        ORDER BY approved_at LIMIT 1;
        IF FOUND THEN RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,
            jsonb_build_object('release_schedule_approval_id',v_sched.release_schedule_approval_id,'content_release_id',v_release_id,'approved_at',v_sched.approved_at)); END IF;
        v_id := gen_random_uuid();
        INSERT INTO ldc_content.release_schedule_approval (
            release_schedule_approval_id, content_release_id, approver_actor_id, approved_at, scheduled_for
        ) VALUES (
            v_id, v_release_id, v_actor_id, v_now, v_rel.scheduled_for
        );

        PERFORM ldc_service.write_audit(v_person_id, 'approve', 'release_schedule_approval', v_id, p_correlation, 'approved', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('release_schedule_approval_id', v_id, 'content_release_id', v_release_id, 'approved_at', v_now));

    ELSIF p_operation = 'content.publish_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id = v_release_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        PERFORM ldc_content_api.publish_locked(v_release_id,v_actor_id,p_correlation);
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_release_id', v_release_id, 'stage', 'published', 'published_at', v_now));

    ELSIF p_operation = 'content.archive_release' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        UPDATE ldc_content.release_schedule_approval SET invalidated_at=v_now
          WHERE content_release_id=v_release_id AND invalidated_at IS NULL;
        UPDATE ldc_content.content_release SET stage='archived',archived_at=v_now WHERE content_release_id=v_release_id;
        IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='not_found'; END IF;
        PERFORM ldc_service.write_audit(v_person_id, 'archive', 'content_release', v_release_id, p_correlation, 'archived', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_release_id', v_release_id, 'stage', 'archived', 'archived_at', v_now));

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
        INSERT INTO ldc_content.partner (partner_id, recognized_name, relationship_description, partner_standing,starts_on,ends_on)
        VALUES (v_id, p_body->>'recognized_name', p_body->>'relationship_description', COALESCE(p_body->>'partner_standing', 'active'),(p_body->>'starts_on')::date,(p_body->>'ends_on')::date)
        ON CONFLICT (partner_id) DO UPDATE SET
            recognized_name = EXCLUDED.recognized_name,
            relationship_description = EXCLUDED.relationship_description,
            partner_standing = EXCLUDED.partner_standing, starts_on=EXCLUDED.starts_on, ends_on=EXCLUDED.ends_on;
        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'partner', v_id, p_correlation, 'partner_saved', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('partner_id', v_id, 'recognized_name', p_body->>'recognized_name'));

    ELSIF p_operation = 'content.upsert_sponsorship' THEN
        IF (p_body->>'ends_on')::date < (p_body->>'starts_on')::date OR EXISTS (
            SELECT FROM ldc_content.sponsorship WHERE sponsorship_id=(p_body->>'sponsorship_id')::uuid
            AND partner_id<>(p_body->>'partner_id')::uuid) THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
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
        IF p_body->>'movement_id' IS NOT NULL THEN
            IF NOT ldc_finance_api.sponsorship_authorized((p_body->>'partner_id')::uuid,(p_body->>'movement_id')::uuid,v_person_id)
               OR NOT EXISTS(SELECT FROM ldc_content.sponsorship WHERE sponsorship_id=v_id AND partner_id=(p_body->>'partner_id')::uuid) THEN
                RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden';
            END IF;
            INSERT INTO ldc_content.sponsorship_movement VALUES(v_id,(p_body->>'movement_id')::uuid) ON CONFLICT DO NOTHING;
        END IF;
        PERFORM ldc_service.write_audit(v_person_id, 'upsert', 'sponsorship', v_id, p_correlation, 'sponsorship_saved', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('sponsorship_id', v_id, 'partner_id', p_body->>'partner_id'));
    END IF;

    RETURN NULL;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_content_api.public_content(text, text, timestamptz),
    ldc_content_api.public_partners(text),
    ldc_content_api.public_leadership(),
    ldc_content_api.command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;
RESET ROLE;
