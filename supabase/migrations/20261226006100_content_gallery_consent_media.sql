-- Task 013D.3. Guarded galleries, album access grants, consent, withdrawals, and media lifecycle.
SET LOCAL search_path = pg_catalog;

ALTER TABLE ldc_content.publication_review ADD use_visibility text;
SET LOCAL ROLE ldc_content_owner;

CREATE FUNCTION ldc_content_api.asset_is_usable(p_asset_id uuid, p_at timestamptz DEFAULT statement_timestamp()) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1
        FROM ldc_content.media_asset ma
        WHERE ma.media_asset_id = p_asset_id
          AND ma.clearance IN ('cleared','public_cleared','internal_only')
          AND ma.scan_status = 'clean' AND ma.approval_standing='approved'
          AND ma.soft_deleted_at IS NULL
          AND ma.purged_at IS NULL
          AND ma.withdrawn_at IS NULL

    )
$$;

CREATE FUNCTION ldc_content_api.consent_for_use(p_asset_id uuid,p_release_id uuid,p_at timestamptz,p_visibility text,p_subject uuid DEFAULT NULL) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH RECURSIVE family(id) AS (
        VALUES(p_asset_id) UNION SELECT m.source_asset_id FROM ldc_content.media_asset m JOIN family f ON f.id=m.media_asset_id
        WHERE m.source_asset_id IS NOT NULL
    )
    SELECT NOT EXISTS (
        SELECT FROM ldc_content.publication_review review WHERE p_subject IS NULL AND review.reviewed_asset_id=p_asset_id
        AND review.content_release_id IS NOT DISTINCT FROM p_release_id
        AND (review.affected_use<>'announcement' OR review.use_visibility IS NOT DISTINCT FROM p_visibility)
        AND review.disposition IN ('pending','removed','replaced')
    ) AND NOT EXISTS (
        SELECT 1
        FROM ldc_content.depiction d
        WHERE (p_subject IS NULL OR d.media_subject_id=p_subject) AND d.media_asset_id IN (SELECT id FROM family)
          AND NOT EXISTS (
              SELECT 1
              FROM ldc_content.consent_grant cg
              WHERE cg.media_subject_id = d.media_subject_id
                AND cg.authorized_purpose=(SELECT purpose FROM ldc_content.media_asset WHERE media_asset_id=p_asset_id)
                AND (cg.publication_scope IS NULL OR cg.publication_scope='all'
                    OR cg.publication_scope=p_visibility
                    OR cg.publication_scope=p_release_id::text)
                AND cg.granted_at <= p_at
                AND (cg.valid_until IS NULL OR p_at < cg.valid_until)
                AND (
                    EXISTS (SELECT 1 FROM ldc_content.consent_asset_scope cas
                            WHERE cas.consent_grant_id = cg.consent_grant_id AND cas.media_asset_id IN (SELECT id FROM family))
                    OR (p_release_id IS NOT NULL AND EXISTS (
                        SELECT 1 FROM ldc_content.consent_release_scope crs
                        WHERE crs.consent_grant_id = cg.consent_grant_id AND crs.content_release_id = p_release_id
                    ))
                )
                AND NOT EXISTS (
                    SELECT 1 FROM ldc_content.consent_withdrawal cw
                    WHERE cw.consent_grant_id = cg.consent_grant_id AND cw.withdrawn_at <= p_at
                      AND (cw.affected_scope IN ('all',cg.authorized_purpose,p_asset_id::text,p_release_id::text)
                        OR EXISTS (SELECT FROM family WHERE id::text=cw.affected_scope)
                        OR cw.affected_scope=p_visibility)
                )
          )
    )
$$;

CREATE FUNCTION ldc_content_api.subject_consent_valid(p_asset_id uuid,p_release_id uuid DEFAULT NULL,p_at timestamptz DEFAULT statement_timestamp())
RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog AS $$
    SELECT ldc_content_api.consent_for_use(p_asset_id,p_release_id,p_at,
        (SELECT visibility FROM ldc_content.content_release WHERE content_release_id=p_release_id))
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
    p_at:=statement_timestamp();
    SELECT * INTO v_rel
    FROM ldc_content.content_release
    WHERE content_release_id = p_release_id
      AND EXISTS (SELECT FROM ldc_content.content_item ci WHERE ci.content_item_id=ldc_content.content_release.content_item_id AND ci.content_kind='album')
      AND stage = 'published'
      AND archived_at IS NULL
      AND (published_at IS NULL OR published_at <= p_at);

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    IF v_rel.visibility <> 'public' THEN
        v_actor := ldc_content_api.resolve_verified_actor(p_identity, 'album.read');
        v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
        IF NOT EXISTS (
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
        'caption', ap.caption, 'captions',ap.captions,
        'media_asset_id', ma.media_asset_id,
        'media_kind', ma.media_kind,
        'mime_type', ma.mime_type
    ) ORDER BY ap.display_order), '[]'::jsonb)
    INTO v_items
    FROM ldc_content.album_placement ap
    JOIN ldc_content.media_asset ma ON ma.media_asset_id = ap.media_asset_id
    WHERE ap.content_release_id = v_rel.content_release_id
      AND ma.purpose='gallery_private' AND ma.media_kind='image'
      AND (v_rel.visibility<>'public' OR ma.classification='public')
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
    v_key uuid:=(p_identity->>'request_key')::uuid;
    v_cached jsonb;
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
    v_rel ldc_content.content_release%ROWTYPE;
    v_grant ldc_content.consent_grant%ROWTYPE;

BEGIN
    v_actor := ldc_content_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
    v_actor_id := ldc_content_api.ensure_historical_actor(v_person_id);

    IF p_operation='consent.mine' THEN
        RETURN coalesce((SELECT jsonb_agg(jsonb_build_object('id',g.consent_grant_id,'purpose',g.authorized_purpose,
            'scope',g.publication_scope,'granted_at',g.granted_at) ORDER BY g.granted_at DESC)
            FROM ldc_content.consent_grant g JOIN ldc_content.media_subject s USING(media_subject_id) WHERE s.person_id=v_person_id
            AND NOT EXISTS(SELECT FROM ldc_content.consent_withdrawal w WHERE w.consent_grant_id=g.consent_grant_id AND w.affected_scope='all')),'[]');
    END IF;
    IF p_operation IN ('asset.issue','asset.redeem','asset.check') THEN
        RETURN ldc_content_api.ticket_command(v_actor,p_identity->>'aal',p_operation,p_body);
    END IF;
    IF p_operation = 'media.register_quarantine' THEN
        -- Any active verified account may register quarantine metadata for their own upload.
        IF (CASE p_body->>'purpose'
            WHEN 'profile' THEN true
            WHEN 'finance_proof' THEN ldc_finance_api.cms_proof_upload(v_actor,p_identity->>'aal',p_body->>'classification')
            WHEN 'announcement' THEN EXISTS(SELECT FROM jsonb_array_elements(v_actor->'grants') g
                WHERE g->>'permission'='communications.edit' AND g->>'operation'='edit' AND g->>'scope'='announcement')
            WHEN 'site_media' THEN ldc_content_api.has_permission(v_actor,'content.edit')
            WHEN 'gallery_private' THEN ldc_content_api.has_permission(v_actor,'content.edit')
            ELSE false END) IS NOT TRUE THEN RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden'; END IF;
    ELSIF p_operation IN ('media.record_scan', 'media.release_asset', 'media.soft_delete', 'media.cleanup') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'media.manage') THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;
    ELSIF p_operation IN ('album.set_placements', 'album.grant_access', 'album.revoke_access') THEN
        IF NOT ldc_content_api.has_permission(v_actor, 'content.edit') THEN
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

    IF p_operation NOT IN ('consent.withdraw','consent.list_reviews') THEN
        v_cached:=ldc_content_api.receipt_lookup(p_operation,v_person_id,v_key,p_body);
        IF v_cached IS NOT NULL THEN RETURN v_cached; END IF;
    END IF;
    IF p_operation = 'media.register_quarantine' THEN
        IF p_body->>'purpose'='profile' AND p_body->>'media_kind'<>'image' THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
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
            'synthetic:'||v_asset_id,
            'ldc-quarantine',
            COALESCE(p_body->>'mime_type', 'application/octet-stream'),
            p_body->>'sha256_digest',
            'unavailable',
            p_body->>'retention_policy_ref'
        );
        IF p_identity->>'issuer'<>'https://auth.fixture.invalid/auth/v1' THEN
            RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden';
        END IF;
        INSERT INTO ldc_content_api.synthetic_object(asset_id,payload,media_type)
            VALUES(v_asset_id,decode(p_body->>'payload','base64'),p_body->>'mime_type');
        PERFORM ldc_service.write_audit(v_person_id, 'upload', 'media_asset', v_asset_id, p_correlation, p_body->>'purpose', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id', v_asset_id, 'clearance', 'quarantined', 'storage_bucket', 'ldc-quarantine'));

    ELSIF p_operation = 'media.record_scan' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        SELECT * INTO v_asset FROM ldc_content.media_asset WHERE media_asset_id = v_asset_id FOR UPDATE;
        IF NOT FOUND OR v_asset.soft_deleted_at IS NOT NULL THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        UPDATE ldc_content.media_asset
        SET scan_status = ldc_content_api.fixture_scan(v_asset_id),
            quarantine_reason = CASE WHEN ldc_content_api.fixture_scan(v_asset_id) = 'rejected' THEN COALESCE(p_body->>'reason', 'scan_rejected') ELSE NULL END
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'scan', 'media_asset', v_asset_id, p_correlation, ldc_content_api.fixture_scan(v_asset_id), 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id',v_asset_id,'scan_status',ldc_content_api.fixture_scan(v_asset_id)));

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
        SET clearance = CASE WHEN purpose='announcement' THEN CASE WHEN classification='public' THEN 'public_cleared' ELSE 'internal_only' END ELSE 'cleared' END,
            approval_standing = 'approved',
            approval_ref = p_body->>'approval_ref',
            storage_bucket = COALESCE(p_body->>'target_bucket', 'ldc-' || replace(v_asset.purpose, '_', '-'))
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'release', 'media_asset', v_asset_id, p_correlation, 'cleared', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id',v_asset_id,'clearance',(SELECT clearance FROM ldc_content.media_asset WHERE media_asset_id=v_asset_id)));

    ELSIF p_operation = 'media.soft_delete' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        IF NOT EXISTS(SELECT FROM ldc_content.media_asset WHERE media_asset_id=v_asset_id FOR UPDATE) THEN
            RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='not_found'; END IF;
        UPDATE ldc_content.media_asset
        SET soft_deleted_at = COALESCE(soft_deleted_at, v_now)
        WHERE media_asset_id = v_asset_id;
        PERFORM ldc_service.write_audit(v_person_id, 'soft_delete', 'media_asset', v_asset_id, p_correlation, 'soft_deleted', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id', v_asset_id, 'soft_deleted_at', v_now));

    ELSIF p_operation = 'media.cleanup' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        SELECT * INTO v_asset FROM ldc_content.media_asset WHERE media_asset_id = v_asset_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;
        IF v_asset.purged_at IS NOT NULL THEN RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id',v_asset_id,'purged',true)); END IF;
        PERFORM ldc_content_api.disposition_for(v_asset_id);
        INSERT INTO ldc_content_api.cleanup_request(asset_id,requester,correlation,state)
            VALUES(v_asset_id,v_person_id,p_correlation,'pending')
            ON CONFLICT(asset_id) DO UPDATE SET state='pending',requester=excluded.requester,correlation=excluded.correlation
            WHERE ldc_content_api.cleanup_request.state='blocked';
        PERFORM ldc_service.write_audit(v_person_id, 'cleanup', 'media_asset', v_asset_id, p_correlation, 'queued', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_asset_id', v_asset_id, 'queued', true));

    ELSIF p_operation = 'album.set_placements' THEN
        v_release_id := ldc_content_api.parse_uuid(p_body->>'content_release_id');
        SELECT * INTO v_rel FROM ldc_content.content_release WHERE content_release_id=v_release_id FOR UPDATE;
        IF EXISTS (SELECT FROM jsonb_array_elements(p_body->'placements') e
            GROUP BY e->>'display_order' HAVING count(*)>1) THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
        IF v_rel.content_release_id IS NULL OR v_rel.stage IN ('archived','failed','scheduled') OR NOT EXISTS(SELECT FROM ldc_content.content_item
                WHERE content_item_id=v_rel.content_item_id AND content_kind='album')
            OR (SELECT count(*) FROM jsonb_array_elements(p_body->'placements') x WHERE (x->>'is_cover')::boolean)>1
            OR EXISTS(SELECT FROM jsonb_array_elements(p_body->'placements') x
                LEFT JOIN ldc_content.media_asset a ON a.media_asset_id=(x->>'media_asset_id')::uuid
                WHERE a.purpose IS DISTINCT FROM 'gallery_private' OR a.media_kind<>'image'
                  OR (v_rel.visibility='public' AND a.classification<>'public')
                  OR NOT ldc_content_api.asset_is_usable(a.media_asset_id,v_now)
                  OR NOT ldc_content_api.subject_consent_valid(a.media_asset_id,v_release_id,v_now)) THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
        INSERT INTO ldc_content_api.placement_history
            SELECT ap.*,v_now,v_actor_id FROM ldc_content.album_placement ap WHERE content_release_id=v_release_id;
        DELETE FROM ldc_content.album_placement WHERE content_release_id = v_release_id;
        INSERT INTO ldc_content.album_placement (
            album_placement_id, display_order, is_cover, caption, captions, content_release_id, media_asset_id
        )
        SELECT gen_random_uuid(), (elem->>'display_order')::bigint,
               COALESCE((elem->>'is_cover')::boolean, false),
               elem->>'caption',coalesce(elem->'captions','{}'::jsonb), v_release_id, (elem->>'media_asset_id')::uuid
        FROM jsonb_array_elements(COALESCE(p_body->'placements', '[]'::jsonb)) elem;
        PERFORM ldc_service.write_audit(v_person_id, 'set_placements', 'content_release', v_release_id, p_correlation, 'updated', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('content_release_id', v_release_id, 'updated', true));

    ELSIF p_operation = 'album.grant_access' THEN
        IF NOT EXISTS(SELECT FROM ldc_content.content_release r JOIN ldc_content.content_item i USING(content_item_id)
            WHERE content_release_id=(p_body->>'content_release_id')::uuid AND i.content_kind='album' AND r.visibility<>'public')
        THEN RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input'; END IF;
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
        PERFORM ldc_service.write_audit(v_person_id, 'grant', 'album_access_grant', v_id, p_correlation, 'granted', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('album_access_grant_id', v_id));

    ELSIF p_operation = 'album.revoke_access' THEN
        v_id := ldc_content_api.parse_uuid(p_body->>'album_access_grant_id');
        UPDATE ldc_content.album_access_grant SET revoked_at = v_now WHERE album_access_grant_id = v_id;
        PERFORM ldc_service.write_audit(v_person_id, 'revoke', 'album_access_grant', v_id, p_correlation, 'revoked', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('album_access_grant_id', v_id, 'revoked_at', v_now));

    ELSIF p_operation = 'subject.upsert' THEN
        IF p_body->>'person_id' IS NOT NULL THEN
            PERFORM pg_advisory_xact_lock(hashtextextended('media-subject:'||(p_body->>'person_id'),0));
        END IF;
        v_subject_id := coalesce((p_body->>'media_subject_id')::uuid,(SELECT media_subject_id FROM ldc_content.media_subject
            WHERE person_id=(p_body->>'person_id')::uuid),gen_random_uuid());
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
        PERFORM ldc_service.write_audit(v_person_id,'upsert','media_subject',v_subject_id,p_correlation,'saved','signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('media_subject_id', v_subject_id));

    ELSIF p_operation = 'subject.depict' THEN
        v_id := gen_random_uuid();
        INSERT INTO ldc_content.depiction AS dep (depiction_id, identified_at, identification_basis, media_subject_id, media_asset_id)
        VALUES (
            v_id, v_now, COALESCE(p_body->>'identification_basis', 'editorial_tagging'),
            ldc_content_api.parse_uuid(p_body->>'media_subject_id'),
            ldc_content_api.parse_uuid(p_body->>'media_asset_id')
        )
        ON CONFLICT (media_asset_id, media_subject_id) DO NOTHING;
        SELECT depiction_id INTO STRICT v_id FROM ldc_content.depiction WHERE media_asset_id=(p_body->>'media_asset_id')::uuid
            AND media_subject_id=(p_body->>'media_subject_id')::uuid;
        PERFORM ldc_service.write_audit(v_person_id,'depict','depiction',v_id,p_correlation,'recorded','signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('depiction_id', v_id));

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
        IF EXISTS(SELECT FROM ldc_content.consent_evidence e JOIN ldc_content.media_asset m USING(media_asset_id)
            WHERE e.consent_grant_id=v_grant_id AND (m.purpose<>'consent_evidence' OR m.classification='public'
            OR NOT ldc_content_api.asset_is_usable(m.media_asset_id))) THEN
            RAISE EXCEPTION USING ERRCODE='42501',MESSAGE='forbidden';
        END IF;
        PERFORM ldc_service.write_audit(v_person_id, 'grant', 'consent_grant', v_grant_id, p_correlation, 'granted', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('consent_grant_id', v_grant_id));

    ELSIF p_operation = 'consent.withdraw' THEN
        v_grant_id := ldc_content_api.parse_uuid(p_body->>'consent_grant_id');
        SELECT * INTO v_grant FROM ldc_content.consent_grant WHERE consent_grant_id = v_grant_id FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'not_found';
        END IF;

        IF NOT ldc_content_api.has_permission(v_actor, 'consent.manage') OR p_identity->>'aal' IS DISTINCT FROM 'aal2' THEN
            IF NOT EXISTS (
                SELECT 1 FROM ldc_content.media_subject ms
                WHERE ms.media_subject_id = v_grant.media_subject_id AND ms.person_id = v_person_id
            ) THEN
                RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
            END IF;
        END IF;

        v_cached:=ldc_content_api.receipt_lookup(p_operation,v_person_id,v_key,p_body);
        IF v_cached IS NOT NULL THEN RETURN v_cached; END IF;
        IF coalesce(p_body->>'affected_scope','all') NOT IN ('all','public','restricted','members',v_grant.authorized_purpose)
            AND NOT EXISTS(SELECT FROM ldc_content.consent_asset_scope WHERE consent_grant_id=v_grant_id AND media_asset_id::text=p_body->>'affected_scope')
            AND NOT EXISTS(SELECT FROM ldc_content.consent_release_scope WHERE consent_grant_id=v_grant_id AND content_release_id::text=p_body->>'affected_scope') THEN
            RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='invalid_input';
        END IF;
        SELECT consent_withdrawal_id INTO v_withdrawal_id FROM ldc_content.consent_withdrawal
        WHERE consent_grant_id=v_grant_id AND affected_scope=coalesce(p_body->>'affected_scope','all')
        ORDER BY withdrawn_at,consent_withdrawal_id LIMIT 1;
        IF v_withdrawal_id IS NOT NULL THEN
            RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,
                (SELECT jsonb_build_object('consent_withdrawal_id',consent_withdrawal_id,'consent_grant_id',consent_grant_id,
                    'withdrawn_at',withdrawn_at) FROM ldc_content.consent_withdrawal WHERE consent_withdrawal_id=v_withdrawal_id));
        END IF;
        v_withdrawal_id := gen_random_uuid();
        INSERT INTO ldc_content.consent_withdrawal (
            consent_withdrawal_id, withdrawn_at, affected_scope, evidence_description, consent_grant_id
        ) VALUES (
            v_withdrawal_id, v_now, COALESCE(p_body->>'affected_scope', 'all'),
            p_body->>'evidence_description', v_grant_id
        );

        PERFORM ldc_content_api.open_withdrawal_reviews(v_grant_id,v_withdrawal_id,v_now);
        PERFORM ldc_service.write_audit(v_person_id, 'withdraw', 'consent_withdrawal', v_withdrawal_id, p_correlation, 'withdrawn', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('consent_withdrawal_id', v_withdrawal_id, 'consent_grant_id', v_grant_id, 'withdrawn_at', v_now));

    ELSIF p_operation = 'consent.list_reviews' THEN
        RETURN COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'publication_review_id', pr.publication_review_id,
                'opened_at', pr.opened_at,
                'affected_use', pr.affected_use,'parent_use_id',pr.parent_use_id,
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
        PERFORM ldc_content_api.apply_review(v_id,p_body,v_actor_id);
        UPDATE ldc_content.publication_review
        SET disposition = p_body->>'disposition',
            action_time = v_now,
            residual_exposure = p_body->>'residual_exposure',
            replacement_asset_id = ldc_content_api.parse_uuid(p_body->>'replacement_asset_id'),
            reviewer_actor_id = v_actor_id
        WHERE publication_review_id = v_id;
        PERFORM ldc_service.write_audit(v_person_id, 'resolve', 'publication_review', v_id, p_correlation, p_body->>'disposition', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('publication_review_id', v_id, 'disposition', p_body->>'disposition'));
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
