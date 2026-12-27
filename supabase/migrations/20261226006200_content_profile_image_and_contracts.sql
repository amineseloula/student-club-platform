-- Task 013D.4. Profile image assignment (D17) and cross-module asset reference authorization.
SET LOCAL search_path = pg_catalog;

SET LOCAL ROLE ldc_content_owner;

CREATE FUNCTION ldc_content_api.profile_command(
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
    v_asset_id uuid;
    v_prev ldc_content.profile_image_assignment%ROWTYPE;
    v_new_id uuid;
BEGIN
    v_actor := ldc_content_api.resolve_verified_actor(p_identity, p_operation);
    v_person_id := ldc_content_api.parse_uuid(v_actor->>'person_id');
    v_actor_id := ldc_content_api.ensure_historical_actor(v_person_id);

    IF p_operation='profile_image.assets' THEN
        RETURN coalesce((SELECT jsonb_agg(jsonb_build_object('id',a.media_asset_id,'submitted_at',a.submitted_at,
            'scan',a.scan_status,'clearance',a.clearance) ORDER BY a.submitted_at DESC)
            FROM ldc_content.media_asset a JOIN ldc_shared.historical_actor h ON h.historical_actor_id=a.supplier_actor_id
            WHERE h.person_id=v_person_id AND a.purpose='profile' AND a.withdrawn_at IS NULL AND a.soft_deleted_at IS NULL AND a.purged_at IS NULL),'[]');
    END IF;
    IF p_operation = 'profile_image.get' THEN
        SELECT * INTO v_prev
        FROM ldc_content.profile_image_assignment
        WHERE person_id = v_person_id AND ended_at IS NULL;
        IF NOT FOUND THEN
            RETURN NULL;
        END IF;
        RETURN jsonb_build_object(
            'profile_image_assignment_id', v_prev.profile_image_assignment_id,
            'media_asset_id', v_prev.media_asset_id,
            'available',ldc_content_api.asset_allowed(v_person_id,v_prev.media_asset_id,'profile',NULL),
            'visibility', v_prev.visibility,
            'effective_from', v_prev.effective_from
        );

    ELSIF p_operation IN ('profile_image.set','profile_image.remove') THEN
    v_cached:=ldc_content_api.receipt_lookup(p_operation,v_person_id,v_key,p_body);
        IF v_cached IS NOT NULL THEN RETURN v_cached; END IF;
        PERFORM pg_advisory_xact_lock(hashtextextended('profile:'||v_person_id::text,0));
        v_now := clock_timestamp();
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        IF p_operation='profile_image.set' AND v_asset_id IS NULL THEN
            RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
        END IF;

        -- Validate asset is cleared, clean, purpose='profile', and owned/supplied by this actor.
        IF p_operation='profile_image.set' AND NOT EXISTS (
            SELECT 1 FROM ldc_content.media_asset ma
            JOIN ldc_shared.historical_actor ha ON ha.historical_actor_id = ma.supplier_actor_id
            WHERE ma.media_asset_id = v_asset_id
              AND ma.purpose='profile' AND ma.media_kind='image' AND ldc_content_api.asset_is_usable(ma.media_asset_id) AND ldc_content_api.consent_for_use(ma.media_asset_id,NULL,v_now,coalesce(p_body->>'visibility','members'))
              AND ma.clearance = 'cleared'
              AND ma.scan_status = 'clean'
              AND ma.soft_deleted_at IS NULL
              AND ma.purged_at IS NULL
              AND ma.withdrawn_at IS NULL
              AND ha.person_id = v_person_id
        ) THEN
            RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'forbidden';
        END IF;

        SELECT * INTO v_prev
        FROM ldc_content.profile_image_assignment
        WHERE person_id = v_person_id AND ended_at IS NULL
        FOR UPDATE;

        IF ldc_content_api.parse_uuid(p_body->>'expected_assignment_id') IS DISTINCT FROM v_prev.profile_image_assignment_id THEN
            RAISE EXCEPTION USING ERRCODE='40001', MESSAGE='conflict';
        END IF;
        IF v_prev.profile_image_assignment_id IS NOT NULL THEN
            UPDATE ldc_content.profile_image_assignment
            SET ended_at = v_now
            WHERE profile_image_assignment_id = v_prev.profile_image_assignment_id;
        END IF;

        IF p_operation='profile_image.remove' THEN
            PERFORM ldc_service.write_audit(v_person_id,'remove','profile_image_assignment',v_prev.profile_image_assignment_id,
                p_correlation,'removed','signed_content_command');
            RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object('removed',true));
        END IF;
        v_new_id := gen_random_uuid();
        INSERT INTO ldc_content.profile_image_assignment (
            profile_image_assignment_id, person_id, media_asset_id, uploader_actor_id,
            purpose, visibility, effective_from, authorized_at, replacement_of_id, change_reason
        ) VALUES (
            v_new_id, v_person_id, v_asset_id, v_actor_id,
            'profile', COALESCE(p_body->>'visibility', 'members'), v_now, v_now,
            v_prev.profile_image_assignment_id, p_body->>'change_reason'
        );

        PERFORM ldc_service.write_audit(v_person_id, 'replace', 'profile_image_assignment', v_new_id, p_correlation, 'replaced', 'signed_content_command');
        RETURN ldc_content_api.receipt_save(p_operation,v_person_id,v_key,p_body,jsonb_build_object(
            'profile_image_assignment_id', v_new_id,
            'media_asset_id', v_asset_id,
            'replacement_of_id', v_prev.profile_image_assignment_id,
            'effective_from', v_now
        ));
    END IF;

    RETURN NULL;
END;
$$;

CREATE FUNCTION ldc_content_api.authorize_asset_reference(
    p_asset_id uuid,
    p_expected_purpose text,
    p_at timestamptz DEFAULT statement_timestamp()
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_content.media_asset ma
        WHERE ma.media_asset_id = p_asset_id
          AND ma.purpose = p_expected_purpose AND ma.classification='public' AND EXISTS (
            SELECT FROM ldc_content.release_embed e JOIN ldc_content.content_release r USING(content_release_id)
              JOIN ldc_content.content_item i USING(content_item_id)
              CROSS JOIN LATERAL ldc_content_api.public_content(i.slug,'en') fragment
              WHERE e.media_asset_id=ma.media_asset_id AND (fragment->>'release_id')::uuid=r.content_release_id
                AND fragment->'embeds' @> jsonb_build_array(jsonb_build_object('media_asset_id',ma.media_asset_id)))
    )
$$;

GRANT EXECUTE ON FUNCTION
    ldc_content_api.profile_command(jsonb, text, jsonb, uuid),
    ldc_content_api.authorize_asset_reference(uuid, text, timestamptz)
TO ldc_app_runtime;
RESET ROLE;
