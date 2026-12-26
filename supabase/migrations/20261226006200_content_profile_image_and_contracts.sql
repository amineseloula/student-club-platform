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
            'visibility', v_prev.visibility,
            'effective_from', v_prev.effective_from
        );

    ELSIF p_operation = 'profile_image.set' THEN
        v_asset_id := ldc_content_api.parse_uuid(p_body->>'media_asset_id');
        IF v_asset_id IS NULL THEN
            RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'invalid_input';
        END IF;

        -- Validate asset is cleared, clean, purpose='profile', and owned/supplied by this actor.
        IF NOT EXISTS (
            SELECT 1 FROM ldc_content.media_asset ma
            JOIN ldc_shared.historical_actor ha ON ha.historical_actor_id = ma.supplier_actor_id
            WHERE ma.media_asset_id = v_asset_id
              AND ma.purpose = 'profile'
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

        IF FOUND THEN
            IF p_body ? 'expected_assignment_id'
               AND ldc_content_api.parse_uuid(p_body->>'expected_assignment_id') <> v_prev.profile_image_assignment_id THEN
                RAISE EXCEPTION USING ERRCODE = '40001', MESSAGE = 'conflict';
            END IF;
            UPDATE ldc_content.profile_image_assignment
            SET ended_at = v_now
            WHERE profile_image_assignment_id = v_prev.profile_image_assignment_id;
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

        PERFORM ldc_service.write_audit(v_person_id, 'replace', 'profile_image_assignment', v_new_id, p_correlation, 'replaced');
        RETURN jsonb_build_object(
            'profile_image_assignment_id', v_new_id,
            'media_asset_id', v_asset_id,
            'replacement_of_id', v_prev.profile_image_assignment_id,
            'effective_from', v_now
        );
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
          AND ma.purpose = p_expected_purpose
          AND ldc_content_api.asset_is_usable(ma.media_asset_id, p_at)
          AND ldc_content_api.subject_consent_valid(ma.media_asset_id, NULL, p_at)
    )
$$;

GRANT EXECUTE ON FUNCTION
    ldc_content_api.profile_command(jsonb, text, jsonb, uuid),
    ldc_content_api.authorize_asset_reference(uuid, text, timestamptz)
TO ldc_app_runtime;
RESET ROLE;
