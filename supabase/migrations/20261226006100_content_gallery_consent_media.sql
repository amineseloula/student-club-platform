-- Task 013D.3. Guarded galleries, album access grants, consent, withdrawals, and media lifecycle.
SET LOCAL search_path = pg_catalog;

SET LOCAL ROLE ldc_content_owner;

CREATE FUNCTION ldc_content_api.asset_is_usable(p_asset_id uuid, p_at timestamptz DEFAULT statement_timestamp()) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1
        FROM ldc_content.media_asset ma
        WHERE ma.media_asset_id = p_asset_id
          AND ma.clearance = 'cleared'
          AND ma.scan_status = 'clean'
          AND ma.soft_deleted_at IS NULL
          AND ma.purged_at IS NULL
          AND ma.withdrawn_at IS NULL
          AND NOT EXISTS (
              SELECT 1
              FROM ldc_content.publication_review pr
              WHERE pr.reviewed_asset_id = ma.media_asset_id
                AND pr.disposition IN ('pending', 'removed')
          )
    )
$$;

CREATE FUNCTION ldc_content_api.subject_consent_valid(
    p_asset_id uuid,
    p_release_id uuid DEFAULT NULL,
    p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT NOT EXISTS (
        SELECT 1
        FROM ldc_content.depiction d
        WHERE d.media_asset_id = p_asset_id
          AND NOT EXISTS (
              SELECT 1
              FROM ldc_content.consent_grant cg
              WHERE cg.media_subject_id = d.media_subject_id
                AND cg.granted_at <= p_at
                AND (cg.valid_until IS NULL OR p_at < cg.valid_until)
                AND (
                    EXISTS (SELECT 1 FROM ldc_content.consent_asset_scope cas
                            WHERE cas.consent_grant_id = cg.consent_grant_id AND cas.media_asset_id = p_asset_id)
                    OR (p_release_id IS NOT NULL AND EXISTS (
                        SELECT 1 FROM ldc_content.consent_release_scope crs
                        WHERE crs.consent_grant_id = cg.consent_grant_id AND crs.content_release_id = p_release_id
                    ))
                )
                AND NOT EXISTS (
                    SELECT 1 FROM ldc_content.consent_withdrawal cw
                    WHERE cw.consent_grant_id = cg.consent_grant_id AND cw.withdrawn_at <= p_at
                )
          )
    )
$$;

CREATE FUNCTION ldc_content_api.album_read(
    p_identity jsonb,
    p_release_id uuid,
    p_at timestamptz DEFAULT statement_timestamp()
) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE
    v_rel ldc_content.content_release%ROWTYPE;
    v_actor jsonb;
    v_person_id uuid;
    v_items jsonb;
BEGIN
    SELECT * INTO v_rel
    FROM ldc_content.content_release
    WHERE content_release_id = p_release_id
      AND stage = 'published'
      AND archived_at IS NULL
      AND (published_at IS NULL OR published_at <= p_at);

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    IF v_rel.visibility <> 'public' THEN
        v_actor := ldc_content_api.resolve_verified_actor(p_identity, 'album.read');
        v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
        IF NOT ldc_content_api.has_permission(v_actor, 'content.edit')
           AND NOT ldc_content_api.has_permission(v_actor, 'content.publish')
           AND NOT EXISTS (
               SELECT 1 FROM ldc_content.album_access_grant g
               WHERE g.content_release_id = v_rel.content_release_id
                 AND g.person_id = v_person_id
                 AND g.starts_at <= p_at
                 AND (g.ends_at IS NULL OR p_at < g.ends_at)
                 AND g.revoked_at IS NULL
           ) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    END IF;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'album_placement_id', ap.album_placement_id,
        'display_order', ap.display_order,
        'is_cover', ap.is_cover,
        'caption', ap.caption,
        'media_asset_id', ma.media_asset_id,
        'media_kind', ma.media_kind,
        'mime_type', ma.mime_type
    ) ORDER BY ap.display_order), '[]'::jsonb)
    INTO v_items
    FROM ldc_content.album_placement ap
    JOIN ldc_content.media_asset ma ON ma.media_asset_id = ap.media_asset_id
    WHERE ap.content_release_id = v_rel.content_release_id
      AND ldc_content_api.asset_is_usable(ma.media_asset_id, p_at)
      AND ldc_content_api.subject_consent_valid(ma.media_asset_id, v_rel.content_release_id, p_at);

    RETURN jsonb_build_object(
        'content_release_id', v_rel.content_release_id,
        'content_item_id', v_rel.content_item_id,
        'visibility', v_rel.visibility,
        'items', v_items
    );
END;
$$;

CREATE FUNCTION ldc_content_api.media_command(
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
    v_asset_id uuid;
    v_grant_id uuid;
    v_subject_id uuid;
    v_release_id uuid;
    v_withdrawal_id uuid;
    v_asset ldc_content.media_asset%ROWTYPE;
    v_grant ldc_content.consent_grant%ROWTYPE;
    v_ref_count bigint;
BEGIN
    v_actor := ldc_content_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
    v_actor_id := ldc_content_api.ensure_historical_actor(v_person_id);

    IF p_operation = 'media.register_quarantine' THEN
        -- Any active verified account may register quarantine metadata for their own upload.
        NULL;
    ELSIF p_operation IN ('media.record_scan', 'media.release_asset', 'media.soft_delete', 'media.cleanup') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'media.manage') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSIF p_operation IN ('album.set_placements', 'album.grant_access', 'album.revoke_access') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'content.edit')
           AND NOT ldc_content_api.has_permission(v_actor, 'content.publish') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSIF p_operation IN ('subject.upsert', 'subject.depict', 'consent.grant', 'consent.list_reviews', 'consent.resolve_review') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'consent.manage') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSIF p_operation = 'consent.withdraw' THEN
        -- Allowed for consent.manage or the subject themselves.
        NULL;
    ELSE
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
    END IF;

    IF p_operation = 'media.register_quarantine' THEN
        v_asset_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'media_asset_id'), gen_random_uuid());
        INSERT INTO ldc_content.media_asset (
            media_asset_id, purpose, media_kind, measured_size, classification, clearance,
            approval_standing, submitted_at, supplier_actor_id, object_version_ref,
            storage_bucket, mime_type, sha256_digest, scan_status, retention_policy_ref
        ) VALUES (
            v_asset_id,
            p_body->>'purpose',
            COALESCE(p_body->>'media_kind', 'image'),
            COALESCE((p_body->>'measured_size')::bigint, 0),
            COALESCE(p_body->>'classification', 'private'),
            'quarantined',
            'pending',
            v_now,
            v_actor_id,
            p_body->>'object_version_ref',
            'ldc-quarantine',
            COALESCE(p_body->>'mime_type', 'application/octet-stream'),
            p_body->>'sha256_digest',
            'unavailable',
            p_body->>'retention_policy_ref'
        );
        PERFORM ldc_service.write_audit(v_person_id, 'upload', 'media_asset', v_asset_id, p_correlation, p_body->>'purpose');
        RETURN jsonb_build_object('media_asset_id', v_asset_id, 'clearance', 'quarantined', 'storage_bucket', 'ldc-quarantine');

    ELSIF p_operation = 'media.record_scan' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        SELECT * INTO v_asset FROM ldc_content.media_asset WHERE media_asset_id = v_asset_id FOR UPDATE;
        IF NOT FOUND OR v_asset.soft_deleted_at IS NOT NULL THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        UPDATE ldc_content.media_asset
        SET scan_status = p_body->>'scan_status',
            quarantine_reason = CASE WHEN p_body->>'scan_status' = 'rejected' THEN COALESCE(p_body->>'reason', 'scan_rejected') ELSE NULL END
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'scan', 'media_asset', v_asset_id, p_correlation, p_body->>'scan_status');
        RETURN jsonb_build_object('media_asset_id', v_asset_id, 'scan_status', p_body->>'scan_status');

    ELSIF p_operation = 'media.release_asset' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        SELECT * INTO v_asset FROM ldc_content.media_asset WHERE media_asset_id = v_asset_id FOR UPDATE;
        IF NOT FOUND OR v_asset.soft_deleted_at IS NOT NULL THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        IF v_asset.scan_status <> 'clean' THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'quarantine_clearance_required';
        END IF;
        UPDATE ldc_content.media_asset
        SET clearance = 'cleared',
            approval_standing = 'approved',
            approval_ref = p_body->>'approval_ref',
            storage_bucket = COALESCE(p_body->>'target_bucket', 'ldc-' || replace(v_asset.purpose, '_', '-'))
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'release', 'media_asset', v_asset_id, p_correlation, 'cleared');
        RETURN jsonb_build_object('media_asset_id', v_asset_id, 'clearance', 'cleared');

    ELSIF p_operation = 'media.soft_delete' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        UPDATE ldc_content.media_asset
        SET soft_deleted_at = COALESCE(soft_deleted_at, v_now)
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'soft_delete', 'media_asset', v_asset_id, p_correlation, 'soft_deleted');
        RETURN jsonb_build_object('media_asset_id', v_asset_id, 'soft_deleted_at', v_now);

    ELSIF p_operation = 'media.cleanup' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        SELECT * INTO v_asset FROM ldc_content.media_asset WHERE media_asset_id = v_asset_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        IF v_asset.soft_deleted_at IS NULL OR v_asset.legal_hold OR COALESCE((p_body->>'retention_allows')::boolean, false) IS NOT TRUE THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'cleanup_blocked';
        END IF;
        SELECT (
            (SELECT count(*) FROM ldc_content.album_placement WHERE media_asset_id = v_asset_id)
            + (SELECT count(*) FROM ldc_content.release_embed WHERE media_asset_id = v_asset_id)
            + (SELECT count(*) FROM ldc_content.profile_image_assignment WHERE media_asset_id = v_asset_id AND ended_at IS NULL)
            + (SELECT count(*) FROM ldc_content.consent_evidence WHERE media_asset_id = v_asset_id)
        ) INTO v_ref_count;
        IF v_ref_count > 0 THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'asset_in_use';
        END IF;
        UPDATE ldc_content.media_asset SET purged_at = v_now WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'cleanup', 'media_asset', v_asset_id, p_correlation, 'purged');
        RETURN jsonb_build_object('media_asset_id', v_asset_id, 'purged_at', v_now);

    ELSIF p_operation = 'album.set_placements' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        DELETE FROM ldc_content.album_placement WHERE content_release_id = v_release_id;
        INSERT INTO ldc_content.album_placement (
            album_placement_id, display_order, is_cover, caption, content_release_id, media_asset_id
        )
        SELECT gen_random_uuid(), (elem->>'display_order')::bigint,
               COALESCE((elem->>'is_cover')::boolean, false),
               elem->>'caption', v_release_id, (elem->>'media_asset_id')::uuid
        FROM jsonb_array_elements(COALESCE(p_body->'placements', '[]'::jsonb)) elem;
        PERFORM ldc_service.write_audit(v_person_id, 'set_placements', 'content_release', v_release_id, p_correlation, 'updated');
        RETURN jsonb_build_object('content_release_id', v_release_id, 'updated', true);

    ELSIF p_operation = 'album.grant_access' THEN
        v_id := gen_random_uuid();
        INSERT INTO ldc_content.album_access_grant (
            album_access_grant_id, content_release_id, person_id, issuer_actor_id,
            starts_at, ends_at, authority_evidence
        ) VALUES (
            v_id,
            ldc_content_api.parse_uuid(p_body->>'content_release_id'),
            ldc_content_api.parse_uuid(p_body->>'person_id'),
            v_actor_id,
            COALESCE((p_body->>'starts_at')::timestamptz, v_now),
            (p_body->>'ends_at')::timestamptz,
            COALESCE(p_body->>'authority_evidence', 'board_grant')
        );
        PERFORM ldc_service.write_audit(v_person_id, 'grant', 'album_access_grant', v_id, p_correlation, 'granted');
        RETURN jsonb_build_object('album_access_grant_id', v_id);

    ELSIF p_operation = 'album.revoke_access' THEN
        v_id := ldc_content_api.parse_uuid(p_body->>'album_access_grant_id');
        UPDATE ldc_content.album_access_grant SET revoked_at = v_now WHERE album_access_grant_id = v_id;
        PERFORM ldc_service.write_audit(v_person_id, 'revoke', 'album_access_grant', v_id, p_correlation, 'revoked');
        RETURN jsonb_build_object('album_access_grant_id', v_id, 'revoked_at', v_now);

    ELSIF p_operation = 'subject.upsert' THEN
        v_subject_id := COALESCE(ldc_content_api.parse_uuid(p_body->>'media_subject_id'), gen_random_uuid());
        INSERT INTO ldc_content.media_subject (media_subject_id, protected_designation, representation_basis, person_id)
        VALUES (
            v_subject_id,
            p_body->>'protected_designation',
            p_body->>'representation_basis',
            ldc_content_api.parse_uuid(p_body->>'person_id')
        )
        ON CONFLICT (media_subject_id) DO UPDATE SET
            protected_designation = EXCLUDED.protected_designation,
            representation_basis = EXCLUDED.representation_basis;
        RETURN jsonb_build_object('media_subject_id', v_subject_id);

    ELSIF p_operation = 'subject.depict' THEN
        v_id := gen_random_uuid();
        INSERT INTO ldc_content.depiction (depiction_id, identified_at, identification_basis, media_subject_id, media_asset_id)
        VALUES (
            v_id, v_now, COALESCE(p_body->>'identification_basis', 'editorial_tagging'),
            ldc_content_api.parse_uuid(p_body->>'media_subject_id'),
            ldc_content_api.parse_uuid(p_body->>'media_asset_id')
        )
        ON CONFLICT (media_asset_id, media_subject_id) DO NOTHING;
        RETURN jsonb_build_object('depiction_id', v_id);

    ELSIF p_operation = 'consent.grant' THEN
        v_grant_id := gen_random_uuid();
        INSERT INTO ldc_content.consent_grant (
            consent_grant_id, granted_at, evidence_description, authorized_purpose, publication_scope, valid_until, media_subject_id
        ) VALUES (
            v_grant_id, v_now, p_body->>'evidence_description', p_body->>'authorized_purpose',
            p_body->>'publication_scope', (p_body->>'valid_until')::timestamptz,
            ldc_content_api.parse_uuid(p_body->>'media_subject_id')
        );
        INSERT INTO ldc_content.consent_asset_scope (consent_grant_id, media_asset_id)
        SELECT v_grant_id, (elem)::uuid FROM jsonb_array_elements_text(COALESCE(p_body->'asset_ids', '[]'::jsonb)) elem;
        INSERT INTO ldc_content.consent_release_scope (consent_grant_id, content_release_id)
        SELECT v_grant_id, (elem)::uuid FROM jsonb_array_elements_text(COALESCE(p_body->'release_ids', '[]'::jsonb)) elem;
        INSERT INTO ldc_content.consent_evidence (consent_grant_id, media_asset_id)
        SELECT v_grant_id, (elem)::uuid FROM jsonb_array_elements_text(COALESCE(p_body->'evidence_asset_ids', '[]'::jsonb)) elem;
        PERFORM ldc_service.write_audit(v_person_id, 'grant', 'consent_grant', v_grant_id, p_correlation, 'granted');
        RETURN jsonb_build_object('consent_grant_id', v_grant_id);

    ELSIF p_operation = 'consent.withdraw' THEN
        v_grant_id := ldc_content_api.parse_uuid(p_body->>'consent_grant_id');
        SELECT * INTO v_grant FROM ldc_content.consent_grant WHERE consent_grant_id = v_grant_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        IF NOT ldc_content_api.has_permission(v_actor, 'consent.manage') THEN
            IF NOT EXISTS (
                SELECT 1 FROM ldc_content.media_subject ms
                WHERE ms.media_subject_id = v_grant.media_subject_id AND ms.person_id = v_person_id
            ) THEN
                RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
            END IF;
        END IF;

        v_withdrawal_id := gen_random_uuid();
        INSERT INTO ldc_content.consent_withdrawal (
            consent_withdrawal_id, withdrawn_at, affected_scope, evidence_description, consent_grant_id
        ) VALUES (
            v_withdrawal_id, v_now, COALESCE(p_body->>'affected_scope', 'all'),
            p_body->>'evidence_description', v_grant_id
        );

        -- Open publication review for every affected depicted asset.
        INSERT INTO ldc_content.publication_review (
            publication_review_id, opened_at, affected_use, disposition, consent_withdrawal_id, reviewed_asset_id
        )
        SELECT gen_random_uuid(), v_now, 'depiction', 'pending', v_withdrawal_id, d.media_asset_id
        FROM ldc_content.depiction d
        WHERE d.media_subject_id = v_grant.media_subject_id;

        PERFORM ldc_service.write_audit(v_person_id, 'withdraw', 'consent_withdrawal', v_withdrawal_id, p_correlation, 'withdrawn');
        RETURN jsonb_build_object('consent_withdrawal_id', v_withdrawal_id, 'consent_grant_id', v_grant_id, 'withdrawn_at', v_now);

    ELSIF p_operation = 'consent.list_reviews' THEN
        RETURN COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'publication_review_id', pr.publication_review_id,
                'opened_at', pr.opened_at,
                'affected_use', pr.affected_use,
                'disposition', pr.disposition,
                'reviewed_asset_id', pr.reviewed_asset_id,
                'consent_withdrawal_id', pr.consent_withdrawal_id,
                'content_release_id', pr.content_release_id,
                'replacement_asset_id', pr.replacement_asset_id,
                'residual_exposure', pr.residual_exposure,
                'action_time', pr.action_time
            ) ORDER BY pr.opened_at DESC, pr.publication_review_id DESC)
            FROM ldc_content.publication_review pr
            WHERE (p_body->>'disposition' IS NULL OR pr.disposition = p_body->>'disposition')
        ), '[]'::jsonb);

    ELSIF p_operation = 'consent.resolve_review' THEN
        v_id := ldc_content_api.parse_uuid(p_body->>'publication_review_id');
        UPDATE ldc_content.publication_review
        SET disposition = p_body->>'disposition',
            action_time = v_now,
            residual_exposure = p_body->>'residual_exposure',
            replacement_asset_id = ldc_content_api.parse_uuid(p_body->>'replacement_asset_id'),
            reviewer_actor_id = v_actor_id
        WHERE publication_review_id = v_id;
        PERFORM ldc_service.write_audit(v_person_id, 'resolve', 'publication_review', v_id, p_correlation, p_body->>'disposition');
        RETURN jsonb_build_object('publication_review_id', v_id, 'disposition', p_body->>'disposition');
    END IF;

    RETURN NULL;
END;
$$;

GRANT EXECUTE ON FUNCTION
    ldc_content_api.asset_is_usable(uuid, timestamptz),
    ldc_content_api.subject_consent_valid(uuid, uuid, timestamptz),
    ldc_content_api.album_read(jsonb, uuid, timestamptz),
    ldc_content_api.media_command(jsonb, text, jsonb, uuid)
TO ldc_app_runtime;
RESET ROLE;
