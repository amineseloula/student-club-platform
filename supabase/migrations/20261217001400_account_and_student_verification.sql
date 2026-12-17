-- Task 013A.1/A.2. Guarded account, profile and local student review operations.
SET LOCAL search_path = pg_catalog;

CREATE ROLE ldc_identity_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_identity_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_identity_api AUTHORIZATION ldc_identity_owner;
GRANT USAGE ON SCHEMA ldc_identity, ldc_shared TO ldc_identity_owner;
GRANT USAGE ON DOMAIN ldc_shared.language_code TO ldc_identity_owner;

ALTER TABLE ldc_identity.person ADD COLUMN profile_revision bigint NOT NULL DEFAULT 1;
ALTER TABLE ldc_identity.verification_request ADD COLUMN identifier_rule_edition_id uuid
    REFERENCES ldc_identity.identifier_rule_edition;
CREATE UNIQUE INDEX uk_identity_pending_review
    ON ldc_identity.verification_request (student_identity_id, verification_purpose)
    WHERE verification_purpose IN ('identity', 'identifier_correction')
      AND review_progress = 'pending' AND withdrawn_at IS NULL;
CREATE UNIQUE INDEX uk_identity_open_identifier
    ON ldc_identity.academic_identifier_assignment (comparison_value COLLATE "C") WHERE valid_until IS NULL;
CREATE UNIQUE INDEX uk_identity_open_student_assignment
    ON ldc_identity.academic_identifier_assignment (student_identity_id) WHERE valid_until IS NULL;
CREATE UNIQUE INDEX uk_identity_bound_mailbox
    ON ldc_identity.account_identity (provider_namespace, lower(institutional_email COLLATE "C"))
    WHERE person_id IS NOT NULL AND revoked_at IS NULL AND access_standing IN ('active', 'suspended');

GRANT SELECT ON ldc_identity.person, ldc_identity.account_identity, ldc_identity.student_identity,
    ldc_identity.verification_request, ldc_identity.verification_decision, ldc_identity.verification_assignment,
    ldc_identity.academic_identifier_assignment, ldc_identity.identifier_rule_edition,
    ldc_identity.review_policy_edition, ldc_identity.academic_program_edition,
    ldc_identity.program_edition_label, ldc_identity.study_level_edition TO ldc_identity_owner;
GRANT INSERT (person_id), UPDATE (preferred_name, biography, profile_contact, preferred_language_code,
    profile_revision) ON ldc_identity.person TO ldc_identity_owner;
GRANT INSERT, UPDATE (mailbox_confirmed_at) ON ldc_identity.account_identity TO ldc_identity_owner;
GRANT INSERT, UPDATE (declared_study_level_id) ON ldc_identity.student_identity TO ldc_identity_owner;
GRANT INSERT, UPDATE (review_progress, withdrawn_at) ON ldc_identity.verification_request TO ldc_identity_owner;
GRANT INSERT ON ldc_identity.verification_decision, ldc_identity.verification_assignment TO ldc_identity_owner;
GRANT INSERT, UPDATE (valid_until) ON ldc_identity.academic_identifier_assignment TO ldc_identity_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.person', 'ldc_identity.account_identity', 'ldc_identity.student_identity',
        'ldc_identity.verification_request', 'ldc_identity.academic_identifier_assignment'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY identity_api_select ON %s FOR SELECT TO ldc_identity_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY identity_api_insert ON %s FOR INSERT TO ldc_identity_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY identity_api_update ON %s FOR UPDATE TO ldc_identity_owner USING (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.verification_decision', 'ldc_identity.verification_assignment'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY identity_api_select ON %s FOR SELECT TO ldc_identity_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY identity_api_insert ON %s FOR INSERT TO ldc_identity_owner WITH CHECK (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.identifier_rule_edition', 'ldc_identity.review_policy_edition', 'ldc_identity.academic_program_edition',
        'ldc_identity.program_edition_label', 'ldc_identity.study_level_edition'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY identity_api_select ON %s FOR SELECT TO ldc_identity_owner USING (true)', tab);
    END LOOP;
END;
$policies$;
-- Extend the shared services with capabilities callable by the guarded identity owner.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_identity_owner;

CREATE FUNCTION ldc_service.write_audit(
    p_person uuid, p_action text, p_type text, p_target uuid, p_correlation uuid,
    p_reason text, p_authority text
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE historical_id uuid;
BEGIN
    INSERT INTO ldc_shared.historical_actor(historical_actor_id, actor_kind, authority_description, person_id)
    VALUES (gen_random_uuid(), 'account', 'signed_current_actor', p_person)
    ON CONFLICT (person_id) WHERE person_id IS NOT NULL DO NOTHING
    RETURNING historical_actor_id INTO historical_id;
    IF NOT FOUND THEN
        SELECT historical_actor_id INTO STRICT historical_id FROM ldc_shared.historical_actor WHERE person_id = p_person;
    END IF;
    INSERT INTO ldc_shared.audit_event(audit_event_id, occurred_at, action, result, reason,
        subject_description, authority_exercised, historical_actor_id)
    VALUES (gen_random_uuid(), clock_timestamp(), p_action, 'committed', p_reason,
        jsonb_build_object('version', 1, 'type', p_type, 'id', p_target, 'correlation', p_correlation)::text,
        p_authority, historical_id);
    RETURN historical_id;
END;
$$;

CREATE OR REPLACE FUNCTION ldc_service.write_audit(
    p_person uuid, p_action text, p_type text, p_target uuid, p_correlation uuid, p_reason text
) RETURNS void LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    PERFORM ldc_service.write_audit(p_person, p_action, p_type, p_target, p_correlation, p_reason, 'signed_self_scope');
END;
$$;

CREATE FUNCTION ldc_service.completed_identity_request(p_scope text, p_person uuid, p_key uuid, p_command jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE receipt ldc_ops.idempotency_record%ROWTYPE;
BEGIN
    SELECT * INTO receipt FROM ldc_ops.idempotency_record
    WHERE operation_scope = p_scope AND requester_scope = p_person::text AND request_key = p_key::text FOR UPDATE;
    IF NOT FOUND THEN RETURN NULL; END IF;
    IF receipt.input_fingerprint <> encode(sha256(convert_to(p_command::text, 'UTF8')), 'hex')
       OR receipt.expires_at <= clock_timestamp() THEN
        RAISE EXCEPTION USING ERRCODE = '23505', MESSAGE = 'Idempotency conflict';
    END IF;
    RETURN receipt.outcome_ref::uuid;
END;
$$;

CREATE FUNCTION ldc_service.complete_identity_request(
    p_scope text, p_person uuid, p_key uuid, p_command jsonb, p_outcome uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.idempotency_record(record_id, operation_scope, requester_scope, request_key,
        input_fingerprint, outcome_ref, expires_at)
    VALUES (gen_random_uuid(), p_scope, p_person::text, p_key::text,
        encode(sha256(convert_to(p_command::text, 'UTF8')), 'hex'), p_outcome::text, clock_timestamp() + interval '1 day')
$$;

CREATE FUNCTION ldc_service.record_verification_decision(
    p_decision uuid, p_case uuid, p_instant timestamptz, p_correlation uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    VALUES (gen_random_uuid(), 'identity', 'student_verification.decided', p_decision::text, p_instant, 'pending',
        jsonb_build_object('version', 1, 'kind', 'student_verification.decided', 'producer', 'identity',
            'effect_id', p_decision, 'resource_id', p_case, 'occurred_at', p_instant, 'correlation_id', p_correlation)::text)
$$;

GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text),
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text, text),
    ldc_service.completed_identity_request(text, uuid, uuid, jsonb),
    ldc_service.complete_identity_request(text, uuid, uuid, jsonb, uuid),
    ldc_service.record_verification_decision(uuid, uuid, timestamptz, uuid)
TO ldc_identity_owner;
RESET ROLE;

SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_identity_owner;
GRANT EXECUTE ON FUNCTION ldc_access.current_actor(text, uuid, text, bigint, text) TO ldc_identity_owner;

-- A valid baseline proof stays mandatory. The supplemental MAC binds provider confirmation
-- and assurance to that proof and operation, including the original backend PID and transaction ID.
CREATE FUNCTION ldc_access.valid_identity_command(
    p_issuer text, p_subject uuid, p_email text, p_epoch bigint, p_proof text,
    p_operation text, p_confirmed bigint, p_aal text, p_assurance text
) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE signing_key bytea;
DECLARE description text;
DECLARE stamp bigint := floor(extract(epoch FROM clock_timestamp()))::bigint;
BEGIN
    IF p_subject IS NULL OR p_subject = '00000000-0000-0000-0000-000000000000' OR p_email IS NULL
       OR p_email COLLATE "C" !~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]{1,64}@estin[.]dz$'
       OR p_epoch IS NULL OR p_epoch NOT BETWEEN stamp - 10 AND stamp + 2
       OR p_proof IS NULL OR p_proof !~ '^[0-9a-f]{64}$'
       OR p_confirmed IS NULL OR p_confirmed NOT BETWEEN -62135596800 AND stamp
       OR p_operation IS NULL OR p_aal IS NULL OR p_aal NOT IN ('aal1', 'aal2')
       OR p_assurance IS NULL OR p_assurance !~ '^[0-9a-f]{64}$' THEN
        RETURN false;
    END IF;
    SELECT proof_key INTO signing_key FROM ldc_access.identity_trust WHERE issuer = p_issuer;
    IF NOT FOUND THEN RETURN false; END IF;
    description := concat_ws(E'\n', 'ldc-identity-v1', p_issuer, p_subject::text, p_email,
                             pg_backend_pid()::text, pg_current_xact_id()::text, p_epoch::text);
    IF sha256(extensions.hmac(convert_to(description, 'UTF8'), signing_key, 'sha256'))
       IS DISTINCT FROM sha256(decode(p_proof, 'hex')) THEN
        RETURN false;
    END IF;
    description := concat_ws(E'\n', 'ldc-identity-command-v1', p_proof, p_operation, p_confirmed, p_aal);
    RETURN sha256(extensions.hmac(convert_to(description, 'UTF8'), signing_key, 'sha256'))
           = sha256(decode(p_assurance, 'hex'));
END;
$$;
REVOKE ALL ON FUNCTION ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text)
    FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime, ldc_app_runtime;
GRANT EXECUTE ON FUNCTION ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text)
    TO ldc_identity_owner;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;
REVOKE ALL ON SCHEMA ldc_identity_api FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime;
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_app_runtime;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- Supabase Auth invokes this hook before creating a user. No table access is needed.
CREATE FUNCTION ldc_identity_api.before_user_created(event jsonb) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN event #>> '{user,email}' COLLATE "C"
        ~* '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]{1,64}@estin[.]dz$'
        AND event #>> '{user,app_metadata,provider}' = 'email'
        THEN '{}'::jsonb ELSE jsonb_build_object('error', jsonb_build_object(
            'http_code', 403, 'message', 'Sign up with an ESTIN email address.')) END
$$;
-- Vanilla PostgreSQL replay may lack the provider's role.
DO $hook_acl$
BEGIN
    IF to_regrole('supabase_auth_admin') IS NOT NULL THEN
        GRANT USAGE ON SCHEMA ldc_identity_api TO supabase_auth_admin;
        GRANT EXECUTE ON FUNCTION ldc_identity_api.before_user_created(jsonb) TO supabase_auth_admin;
    END IF;
END;
$hook_acl$;

CREATE FUNCTION ldc_identity_api.profile(p_person uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('preferred_name', preferred_name, 'biography', biography, 'profile_contact',
        profile_contact, 'preferred_language_code', preferred_language_code, 'revision', profile_revision)
    FROM ldc_identity.person WHERE person_id = p_person
$$;

CREATE FUNCTION ldc_identity_api.review_case(p_case uuid, p_board boolean) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', q.verification_request_id, 'purpose', q.verification_purpose,
        'submitted_at', q.submitted_at, 'submitted_identifier', q.submitted_identifier,
        'evidence_description', q.evidence_description, 'program_id', q.program_edition_id,
        'study_level_id', q.study_level_edition_id, 'program_label', p.program_label, 'study_level_label', l.level_label,
        'status', CASE WHEN q.withdrawn_at IS NOT NULL THEN 'withdrawn'
                       ELSE coalesce(d.finding, q.review_progress) END,
        'revision', CASE WHEN d.verification_decision_id IS NOT NULL OR q.withdrawn_at IS NOT NULL THEN 2 ELSE 1 END,
        'decision_id', d.verification_decision_id, 'decided_at', d.decided_at, 'withdrawn_at', q.withdrawn_at,
        'finding_basis', d.finding_basis)
        || CASE WHEN p_board THEN jsonb_build_object('reviewer_ref', d.reviewer_actor_id) ELSE '{}'::jsonb END
    FROM ldc_identity.verification_request q
    LEFT JOIN ldc_identity.verification_decision d USING (verification_request_id)
    LEFT JOIN ldc_identity.academic_program_edition p ON p.academic_program_edition_id = q.program_edition_id
    LEFT JOIN ldc_identity.study_level_edition l ON l.study_level_edition_id = q.study_level_edition_id
    WHERE q.verification_request_id = p_case
$$;

CREATE FUNCTION ldc_identity_api.page_cases(p_person uuid, p_body jsonb, p_board boolean) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_identity_api.review_case(verification_request_id, p_board)
        ORDER BY submitted_at DESC, verification_request_id DESC), '[]'::jsonb)
    FROM (
        SELECT q.verification_request_id, q.submitted_at
        FROM ldc_identity.verification_request q JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE q.verification_purpose IN ('identity', 'identifier_correction')
          AND ((p_board AND q.identifier_rule_edition_id IS NOT NULL AND q.review_progress = 'pending'
              AND q.withdrawn_at IS NULL AND NOT EXISTS (
                  SELECT 1 FROM ldc_identity.verification_decision d
                  WHERE d.verification_request_id = q.verification_request_id))
              OR (NOT p_board AND s.person_id = p_person))
          AND (p_body->>'before' IS NULL OR (q.submitted_at, q.verification_request_id)
              < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY q.submitted_at DESC, q.verification_request_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) page
$$;

CREATE FUNCTION ldc_identity_api.verification_options(p_language text) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH today AS (SELECT (statement_timestamp() AT TIME ZONE 'Africa/Algiers')::date AS day)
    SELECT jsonb_build_object(
        'programs', coalesce((SELECT jsonb_agg(jsonb_build_object('id', e.academic_program_edition_id,
            'label', coalesce(label.translated_program_label, e.program_label)) ORDER BY e.program_code, e.academic_program_edition_id)
            FROM ldc_identity.academic_program_edition e CROSS JOIN today
            LEFT JOIN LATERAL (
                SELECT l.translated_program_label FROM ldc_identity.program_edition_label l
                WHERE l.academic_program_edition_id = e.academic_program_edition_id
                ORDER BY array_position(ARRAY[p_language, 'en', 'fr', 'ar'], l.language_code::text) NULLS LAST
                LIMIT 1
            ) label ON true
            WHERE (e.effective_from IS NULL OR e.effective_from <= today.day)
              AND (e.retired_on IS NULL OR today.day < e.retired_on)), '[]'::jsonb),
        'study_levels', coalesce((SELECT jsonb_agg(jsonb_build_object('id', l.study_level_edition_id,
            'label', l.level_label) ORDER BY l.level_code, l.study_level_edition_id)
            FROM ldc_identity.study_level_edition l CROSS JOIN today WHERE l.effective_from <= today.day
             AND (l.retired_on IS NULL OR today.day < l.retired_on)), '[]'::jsonb)
    )
$$;

CREATE FUNCTION ldc_identity_api.submit_review(p_person uuid, p_verified boolean, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE student_id uuid;
DECLARE case_id uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope constant text := 'identity.verification.submit.v1';
DECLARE purpose text := CASE WHEN p_verified THEN 'identifier_correction' ELSE 'identity' END;
DECLARE identifier_text text := p_body->>'submitted_identifier';
DECLARE evidence text := p_body->>'evidence_description';
DECLARE program_id uuid := (p_body->>'program_id')::uuid;
DECLARE level_id uuid := (p_body->>'study_level_id')::uuid;
DECLARE instant timestamptz := clock_timestamp();
DECLARE today date := (instant AT TIME ZONE 'Africa/Algiers')::date;
DECLARE rule_id uuid;
DECLARE policy_id uuid;
BEGIN
    IF request_key IS NULL OR identifier_text IS NULL OR length(identifier_text) > 120
       OR identifier_text COLLATE "C" !~ '^[A-Za-z0-9][A-Za-z0-9/-]*$' OR evidence IS NULL
       OR length(btrim(evidence)) NOT BETWEEN 1 AND 2000 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;

    case_id := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF case_id IS NOT NULL THEN RETURN ldc_identity_api.review_case(case_id, false); END IF;
    SELECT student_identity_id INTO student_id FROM ldc_identity.student_identity WHERE person_id = p_person FOR UPDATE;

    IF EXISTS (SELECT 1 FROM ldc_identity.verification_request q
        WHERE q.student_identity_id = student_id AND q.verification_purpose = purpose
          AND q.review_progress = 'pending' AND q.withdrawn_at IS NULL) THEN
        RETURN '{"error":"pending_review"}';
    END IF;
    IF (program_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ldc_identity.academic_program_edition p
        WHERE p.academic_program_edition_id = program_id AND (p.effective_from IS NULL OR p.effective_from <= today)
          AND (p.retired_on IS NULL OR today < p.retired_on)))
       OR (level_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ldc_identity.study_level_edition l
        WHERE l.study_level_edition_id = level_id AND l.effective_from <= today
          AND (l.retired_on IS NULL OR today < l.retired_on))) THEN
        RETURN '{"error":"invalid_vocabulary"}';
    END IF;

    SELECT CASE WHEN count(*) = 1 THEN (array_agg(identifier_rule_edition_id))[1] END INTO rule_id
    FROM ldc_identity.identifier_rule_edition
    WHERE rule_code = 'synthetic_exact' AND approved_specification = 'exact_text_v1'
      AND confirmed_at <= instant AND active_from <= instant AND (active_until IS NULL OR instant < active_until);
    SELECT CASE WHEN count(*) = 1 THEN (array_agg(review_policy_edition_id))[1] END INTO policy_id
    FROM ldc_identity.review_policy_edition p WHERE p.purpose = 'synthetic_student_identity' AND confirmed_at <= instant;
    IF rule_id IS NULL OR policy_id IS NULL THEN RETURN '{"error":"unavailable"}'; END IF;

    IF student_id IS NULL THEN
        student_id := gen_random_uuid();
        INSERT INTO ldc_identity.student_identity(student_identity_id, person_id, declared_study_level_id)
        VALUES (student_id, p_person, level_id);
    ELSE
        UPDATE ldc_identity.student_identity SET declared_study_level_id = level_id
        WHERE student_identity_id = student_id;
    END IF;
    case_id := gen_random_uuid();
    INSERT INTO ldc_identity.verification_request(verification_request_id, submitted_at,
        evidence_description, review_progress, verification_purpose, submitted_identifier,
        identifier_rule_edition_id, review_policy_edition_id, student_identity_id, program_edition_id, study_level_edition_id)
    VALUES (case_id, instant, evidence, 'pending', purpose,
        identifier_text, rule_id, policy_id, student_id, program_id, level_id);
    PERFORM ldc_service.write_audit(p_person, 'identity.verification.submitted', 'verification_request', case_id,
        p_correlation, 'self_service');
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, case_id);
    RETURN ldc_identity_api.review_case(case_id, false);
END;
$$;

CREATE FUNCTION ldc_identity_api.decide_review(p_person uuid, p_issuer text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE case_id uuid := (p_body->>'case_id')::uuid;
DECLARE decision_id uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope constant text := 'identity.verification.decide.v1';
DECLARE outcome text := p_body->>'finding';
DECLARE basis text := p_body->>'finding_basis';
DECLARE request_row ldc_identity.verification_request%ROWTYPE;
DECLARE target_person uuid;
DECLARE actor_id uuid;
DECLARE assignment_id uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF request_key IS NULL OR outcome IS NULL OR outcome NOT IN ('verified', 'rejected')
       OR basis IS NULL OR length(btrim(basis)) NOT BETWEEN 1 AND 2000 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    SELECT * INTO request_row FROM ldc_identity.verification_request
    WHERE verification_request_id = case_id AND identifier_rule_edition_id IS NOT NULL
      AND verification_purpose IN ('identity', 'identifier_correction') FOR UPDATE;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    SELECT person_id INTO STRICT target_person FROM ldc_identity.student_identity
    WHERE student_identity_id = request_row.student_identity_id;
    IF target_person = p_person THEN RETURN '{"error":"forbidden"}'; END IF;
    -- Preserve the availability boundary even if target suspension races with a decision.
    PERFORM 1 FROM ldc_identity.account_identity
    WHERE person_id = target_person AND provider_namespace = p_issuer AND external_subject IS NOT NULL
      AND access_standing = 'active' AND revoked_at IS NULL AND mailbox_confirmed_at <= instant
    FOR SHARE;
    IF NOT FOUND THEN RETURN '{"error":"forbidden"}'; END IF;

    decision_id := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF decision_id IS NOT NULL THEN RETURN ldc_identity_api.review_case(case_id, true); END IF;
    IF request_row.review_progress <> 'pending' OR request_row.withdrawn_at IS NOT NULL
       OR EXISTS (SELECT 1 FROM ldc_identity.verification_decision WHERE verification_request_id = case_id) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    IF outcome = 'verified' THEN
        PERFORM 1 FROM ldc_identity.academic_identifier_assignment i
        WHERE i.student_identity_id = request_row.student_identity_id
           OR i.comparison_value COLLATE "C" = request_row.submitted_identifier COLLATE "C"
        ORDER BY i.academic_identifier_assignment_id FOR UPDATE;
        instant := clock_timestamp();
    END IF;
    IF outcome = 'verified' AND EXISTS (
        SELECT 1 FROM ldc_identity.academic_identifier_assignment i
        WHERE (i.valid_until IS NULL OR i.valid_until > instant)
          AND ((i.comparison_value COLLATE "C" = request_row.submitted_identifier COLLATE "C"
              AND i.student_identity_id <> request_row.student_identity_id)
           OR (i.student_identity_id = request_row.student_identity_id AND i.valid_from >= instant))
    ) THEN
        RETURN '{"error":"identifier_conflict"}';
    END IF;

    actor_id := ldc_service.write_audit(p_person, 'identity.verification.' || outcome, 'verification_request',
        case_id, p_correlation, NULL, 'identity.verification.review');
    IF outcome = 'verified' THEN
        UPDATE ldc_identity.academic_identifier_assignment SET valid_until = instant
        WHERE student_identity_id = request_row.student_identity_id AND valid_from < instant
          AND (valid_until IS NULL OR valid_until > instant);
        assignment_id := gen_random_uuid();
        INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id, academic_number,
            valid_from, verification_evidence, authorized_at, comparison_value, identifier_rule_edition_id,
            student_identity_id, authorized_actor_id)
        VALUES (assignment_id, request_row.submitted_identifier, instant, basis, instant, request_row.submitted_identifier,
            request_row.identifier_rule_edition_id, request_row.student_identity_id, actor_id);
        INSERT INTO ldc_identity.verification_assignment(verification_request_id, academic_identifier_assignment_id)
        VALUES (case_id, assignment_id);
    END IF;
    decision_id := gen_random_uuid();
    INSERT INTO ldc_identity.verification_decision(verification_decision_id, finding, decided_at, finding_basis,
        verification_request_id, reviewer_actor_id)
    VALUES (decision_id, outcome, instant, basis, case_id, actor_id);
    UPDATE ldc_identity.verification_request SET review_progress = 'closed' WHERE verification_request_id = case_id;
    PERFORM ldc_service.record_verification_decision(decision_id, case_id, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, decision_id);
    RETURN ldc_identity_api.review_case(case_id, true);
END;
$$;

CREATE FUNCTION ldc_identity_api.withdraw_review(p_person uuid, p_case uuid, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_row ldc_identity.verification_request%ROWTYPE;
BEGIN
    SELECT q.* INTO request_row FROM ldc_identity.verification_request q
    JOIN ldc_identity.student_identity s USING (student_identity_id)
    WHERE s.person_id = p_person AND q.verification_request_id = p_case
      AND q.verification_purpose IN ('identity', 'identifier_correction') FOR UPDATE OF q;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF request_row.withdrawn_at IS NOT NULL THEN RETURN ldc_identity_api.review_case(p_case, false); END IF;
    IF request_row.review_progress <> 'pending' OR EXISTS (
        SELECT 1 FROM ldc_identity.verification_decision WHERE verification_request_id = p_case
    ) THEN RETURN '{"error":"conflict"}'; END IF;
    UPDATE ldc_identity.verification_request SET review_progress = 'closed', withdrawn_at = clock_timestamp()
    WHERE verification_request_id = p_case;
    PERFORM ldc_service.write_audit(p_person, 'identity.verification.withdrawn', 'verification_request', p_case,
        p_correlation, 'self_service');
    RETURN ldc_identity_api.review_case(p_case, false);
END;
$$;

CREATE FUNCTION ldc_identity_api.assignment_history(p_person uuid, p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object('id', academic_identifier_assignment_id, 'identifier', academic_number,
        'valid_from', valid_from, 'valid_until', valid_until) ORDER BY valid_from DESC, academic_identifier_assignment_id DESC), '[]')
    FROM (
        SELECT i.academic_identifier_assignment_id, i.academic_number, i.valid_from, i.valid_until
        FROM ldc_identity.academic_identifier_assignment i JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE s.person_id = p_person
          AND (p_body->>'before' IS NULL OR (i.valid_from, i.academic_identifier_assignment_id)
              < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY i.valid_from DESC, i.academic_identifier_assignment_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) page
$$;

CREATE FUNCTION ldc_identity_api.command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE confirmed bigint := (p_identity->>'confirmed')::bigint;
DECLARE aal text := p_identity->>'aal';
DECLARE account ldc_identity.account_identity%ROWTYPE;
DECLARE facts jsonb;
DECLARE person uuid;
DECLARE availability text;
BEGIN
    IF p_correlation IS NULL OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof,
       p_operation, confirmed, aal, p_identity->>'assurance') THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    -- Verification rule editions and reviewer permissions are synthetic until institutional confirmation.
    IF p_operation IN ('options', 'submit', 'review_queue', 'decide', 'withdraw') AND (
          current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[a-f0-9]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> ''
       OR issuer <> 'https://auth.fixture.invalid/auth/v1') THEN
        RETURN '{"error":"unavailable"}';
    END IF;

    IF p_operation = 'onboard' THEN
        PERFORM pg_advisory_xact_lock(1301, hashtext(issuer || '/' || subject::text));
        PERFORM pg_advisory_xact_lock(1302, hashtext(issuer || '/' || email));
    ELSIF p_operation IN ('submit', 'decide', 'withdraw') THEN
        -- One lock orders student identity changes, overlapping identifier checks and review decisions.
        PERFORM pg_advisory_xact_lock(1303, 1);
    END IF;
    SELECT * INTO account FROM ldc_identity.account_identity
    WHERE provider_namespace = issuer AND external_subject = subject::text FOR SHARE;
    IF NOT FOUND AND p_operation = 'onboard' THEN
        IF EXISTS (SELECT 1 FROM ldc_identity.account_identity a WHERE a.provider_namespace = issuer
            AND lower(a.institutional_email COLLATE "C") = email AND a.person_id IS NOT NULL AND a.revoked_at IS NULL
            AND a.access_standing IN ('active', 'suspended')) THEN
            RETURN '{"error":"forbidden"}';
        END IF;
        person := gen_random_uuid();
        INSERT INTO ldc_identity.person(person_id) VALUES (person);
        INSERT INTO ldc_identity.account_identity(account_identity_id, person_id, institutional_email,
            mailbox_confirmed_at, access_standing, provider_namespace, external_subject)
        VALUES (gen_random_uuid(), person, email, to_timestamp(confirmed), 'active', issuer, subject::text)
        RETURNING * INTO account;
        PERFORM ldc_service.write_audit(person, 'identity.account.bound', 'account', account.account_identity_id,
            p_correlation, NULL, 'verified_provider_subject');
    END IF;

    IF account.account_identity_id IS NOT NULL THEN
        IF account.revoked_at IS NOT NULL OR account.access_standing = 'revoked' THEN
            availability := 'revoked';
        ELSIF account.access_standing = 'suspended' THEN
            availability := 'suspended';
        ELSIF account.access_standing = 'active' AND account.person_id IS NOT NULL
              AND lower(account.institutional_email COLLATE "C") = email AND account.mailbox_confirmed_at <= statement_timestamp() THEN
            availability := 'active';
            facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
            IF facts IS NULL THEN availability := 'unavailable'; END IF;
        ELSE
            availability := 'unavailable';
        END IF;
    ELSE
        availability := 'unbound';
    END IF;
    IF p_operation IN ('status', 'onboard') THEN
        RETURN jsonb_build_object('availability', availability, 'facts', facts);
    END IF;
    IF availability <> 'active' THEN RETURN '{"error":"forbidden"}'; END IF;
    person := account.person_id;

    IF p_operation IN ('review_queue', 'decide') AND (
        aal <> 'aal2' OR NOT EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') AS g
            WHERE g->>'permission' = 'identity.verification.review' AND g->>'operation' = 'review'
              AND g->>'scope' = 'student_verification'
        )
    ) THEN RETURN '{"error":"forbidden"}'; END IF;

    CASE p_operation
    WHEN 'profile' THEN RETURN ldc_identity_api.profile(person);
    WHEN 'update_profile' THEN
        IF jsonb_typeof(p_body) <> 'object'
           OR length(p_body->>'preferred_name') > 120 OR length(p_body->>'biography') > 2000
           OR length(p_body->>'profile_contact') > 254 THEN RETURN '{"error":"invalid_input"}'; END IF;
        UPDATE ldc_identity.person p SET
            preferred_name = CASE WHEN p_body ? 'preferred_name' THEN p_body->>'preferred_name' ELSE p.preferred_name END,
            biography = CASE WHEN p_body ? 'biography' THEN p_body->>'biography' ELSE p.biography END,
            profile_contact = CASE WHEN p_body ? 'profile_contact' THEN p_body->>'profile_contact' ELSE p.profile_contact END,
            preferred_language_code = CASE WHEN p_body ? 'preferred_language_code'
                THEN (p_body->>'preferred_language_code')::ldc_shared.language_code ELSE p.preferred_language_code END,
            profile_revision = p.profile_revision + 1
        WHERE p.person_id = person AND p.profile_revision = (p_body->>'expected_revision')::bigint;
        IF NOT FOUND THEN RETURN '{"error":"conflict"}'; END IF;
        PERFORM ldc_service.write_audit(person, 'identity.profile.updated', 'person', person, p_correlation, 'self_service');
        RETURN ldc_identity_api.profile(person);
    WHEN 'options' THEN RETURN ldc_identity_api.verification_options(p_body->>'language');
    WHEN 'history' THEN RETURN ldc_identity_api.page_cases(person, p_body, false);
    WHEN 'identifiers' THEN RETURN ldc_identity_api.assignment_history(person, p_body);
    WHEN 'submit' THEN RETURN ldc_identity_api.submit_review(person, (facts->>'student_verified')::boolean, p_body, p_correlation);
    WHEN 'review_queue' THEN
        PERFORM ldc_service.write_audit(person, 'identity.verification.queue_viewed', 'person', person, p_correlation,
            NULL, 'identity.verification.review');
        RETURN ldc_identity_api.page_cases(person, p_body, true);
    WHEN 'decide' THEN RETURN ldc_identity_api.decide_review(person, issuer, p_body, p_correlation);
    WHEN 'withdraw' THEN RETURN ldc_identity_api.withdraw_review(person, (p_body->>'case_id')::uuid, p_correlation);
    ELSE RETURN '{"error":"forbidden"}';
    END CASE;
END;
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;
RESET ROLE;

-- Retain the baseline eligibility contract while distinguishing correction refusal from initial review.
GRANT SELECT (verification_purpose) ON ldc_identity.verification_request TO ldc_actor_reader;
SET LOCAL ROLE ldc_actor_reader;
CREATE OR REPLACE FUNCTION ldc_access.current_actor(
    p_issuer text, p_subject uuid, p_email text, p_epoch bigint, p_proof text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $actor$
DECLARE
    signing_key bytea;
    descriptor text;
    instant timestamptz := statement_timestamp();
    today date := (instant AT TIME ZONE 'Africa/Algiers')::date;
    stamp bigint := floor(extract(epoch FROM instant))::bigint;
BEGIN
    IF p_subject IS NULL OR p_email IS NULL OR length(p_email) > 73
       OR p_email COLLATE "C" !~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]+@estin[.]dz$'
       OR p_epoch IS NULL OR p_epoch < stamp - 10 OR p_epoch > stamp + 2
       OR p_proof IS NULL OR p_proof !~ '^[0-9a-f]{64}$' THEN
        RETURN NULL;
    END IF;

    SELECT proof_key INTO signing_key FROM ldc_access.identity_trust WHERE issuer = p_issuer;
    IF NOT FOUND THEN RETURN NULL; END IF;
    descriptor := concat_ws(E'\n', 'ldc-identity-v1', p_issuer, p_subject::text, p_email,
                           pg_backend_pid()::text, pg_current_xact_id()::text, p_epoch::text);
    -- Hash both fixed-length MACs before comparison to avoid a useful MAC prefix oracle.
    IF sha256(extensions.hmac(convert_to(descriptor, 'UTF8'), signing_key, 'sha256'))
       IS DISTINCT FROM sha256(decode(p_proof, 'hex')) THEN
        RETURN NULL;
    END IF;

    RETURN (
      WITH effective_grants AS (
        SELECT g.role_grant_id, g.person_id, g.role_id, g.granted_at, g.grantor_actor_id
        FROM ldc_identity.role_grant g
        WHERE g.granted_at <= instant AND g.starts_at <= instant AND g.revoked_at IS NULL
          AND (g.ends_at IS NULL OR instant < g.ends_at)
      ), attached AS (
        SELECT a.person_id, s.student_identity_id, m.membership_identity_id
        FROM ldc_identity.account_identity a
        LEFT JOIN ldc_identity.student_identity s ON s.person_id = a.person_id
        LEFT JOIN ldc_identity.membership_identity m ON m.student_identity_id = s.student_identity_id
        WHERE a.provider_namespace = p_issuer AND a.external_subject = p_subject::text
          AND a.person_id IS NOT NULL AND lower(a.institutional_email COLLATE "C") = p_email
          AND a.mailbox_confirmed_at <= instant AND a.access_standing = 'active' AND a.revoked_at IS NULL
      ), review_evidence AS (
        SELECT a.student_identity_id, COALESCE((
            SELECT d.finding = 'verified' AND q.withdrawn_at IS NULL
              AND (SELECT count(*) FROM ldc_identity.academic_identifier_assignment i
                   WHERE i.student_identity_id = a.student_identity_id AND i.valid_from <= instant
                     AND (i.valid_until IS NULL OR i.valid_until > instant)) = 1
              AND EXISTS (
                  SELECT 1 FROM ldc_identity.verification_assignment link
                  JOIN ldc_identity.academic_identifier_assignment i ON i.academic_identifier_assignment_id =
                    link.academic_identifier_assignment_id
                  WHERE link.verification_request_id = q.verification_request_id
                    AND i.student_identity_id = a.student_identity_id AND i.valid_from <= instant
                    AND (i.valid_until IS NULL OR i.valid_until > instant)
              )
            FROM ldc_identity.verification_request q
            JOIN ldc_identity.verification_decision d ON d.verification_request_id = q.verification_request_id
            WHERE q.student_identity_id = a.student_identity_id AND d.decided_at <= instant
              -- A rejected correction leaves the preceding verified assignment in effect.
              AND (q.verification_purpose <> 'identifier_correction' OR d.finding = 'verified')
            -- A simultaneous contradictory decision cannot grant access.
            ORDER BY d.decided_at DESC, (d.finding = 'verified' AND q.withdrawn_at IS NULL), q.verification_request_id
            LIMIT 1
        ), false) AS verified
        FROM ldc_identity.student_identity a
        WHERE a.person_id IN (SELECT person_id FROM attached)
           OR a.person_id IN (SELECT person_id FROM effective_grants WHERE role_id = 'president')
      ), student AS (
        SELECT a.*, COALESCE(e.verified, false) AS verified
        FROM attached a LEFT JOIN review_evidence e ON e.student_identity_id = a.student_identity_id
      ), effective_terms AS (
        SELECT m.annual_membership_id, i.student_identity_id
        FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = m.membership_identity_id
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
             AND q.student_identity_id = i.student_identity_id
        JOIN ldc_identity.academic_year y ON y.academic_year_id = q.academic_year_id
        WHERE m.effective_from <= today AND today < m.effective_until
          AND y.starts_on <= today AND today < y.ends_on AND d.decision_time <= instant
          AND d.outcome = 'approved' AND q.withdrawn_at IS NULL
      ), status AS (
        SELECT s.*, (
          SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
          FROM effective_terms t WHERE t.student_identity_id = s.student_identity_id
        ) AS annual_id
        FROM student s
      ), mandates AS (
        SELECT g.person_id, g.role_grant_id, m.term_start
        FROM ldc_identity.presidential_mandate m
        JOIN effective_grants g ON g.role_grant_id = m.role_grant_id AND g.role_id = 'president'
        JOIN ldc_identity.student_identity ms ON ms.person_id = g.person_id
        JOIN review_evidence e ON e.student_identity_id = ms.student_identity_id AND e.verified
        WHERE m.mandate_standing = 'effective' AND m.actual_end IS NULL
          AND m.term_start <= instant AND instant < m.term_end
          AND 1 = (SELECT count(*) FROM effective_terms t WHERE t.student_identity_id = ms.student_identity_id)
          AND EXISTS (
              SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id = g.person_id
              AND a.access_standing = 'active' AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= instant
              AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL
              AND lower(a.institutional_email) ~ '@estin[.]dz$'
          )
      ), live_mandate AS (
        SELECT * FROM mandates WHERE (SELECT count(*) FROM mandates) = 1
      ), grants AS (
        SELECT DISTINCT r.role_designation AS role, r.privileged, p.permission_designation AS permission,
               p.permitted_operation AS operation, p.resource_scope AS scope
        FROM status s
        JOIN effective_grants g ON g.person_id = s.person_id
        JOIN ldc_identity.role r ON r.role_designation = g.role_id
        LEFT JOIN ldc_identity.role_permission rp ON rp.role_designation = r.role_designation
             AND rp.effective_from <= instant AND (rp.effective_until IS NULL OR instant < rp.effective_until)
        LEFT JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
        LEFT JOIN ldc_shared.historical_actor h ON h.historical_actor_id = g.grantor_actor_id
        WHERE s.verified AND (
          (NOT r.privileged AND r.role_designation <> 'president')
          OR (s.annual_id IS NOT NULL AND EXISTS (
             SELECT 1 FROM live_mandate m WHERE
               (r.role_designation = 'president' AND m.role_grant_id = g.role_grant_id AND r.privileged)
               OR (r.role_designation <> 'president' AND m.person_id = h.person_id AND g.granted_at >= m.term_start)
          ))
        )
      ), debt AS (
        SELECT o.financial_obligation_id, o.assessed_amount, s.person_id
        FROM status s JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = s.annual_id
        WHERE o.assessed_at <= instant
      ), dues AS (
        SELECT CASE
          WHEN (SELECT count(*) FROM debt) <> 1 THEN NULL
          WHEN EXISTS (SELECT 1 FROM ldc_finance.refund_review r JOIN debt d ON d.financial_obligation_id = r.obligation_id)
            OR EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a JOIN debt d ON d.financial_obligation_id = a.obligation_id
                       WHERE a.adjusted_allocation_id IS NOT NULL) THEN NULL
          ELSE d.assessed_amount <=
             COALESCE((
               SELECT sum(a.allocated_amount::numeric)
               FROM ldc_finance.payment_allocation a
               JOIN ldc_finance.payment_receipt r ON r.payment_receipt_id = a.payment_receipt_id
               WHERE a.obligation_id = d.financial_obligation_id AND r.payer_person_id = d.person_id
                 AND a.allocation_standing = 'effective' AND a.assigned_at <= instant
                 AND (SELECT sum(part.allocated_amount::numeric) FROM ldc_finance.payment_allocation part
                      WHERE part.payment_receipt_id = r.payment_receipt_id AND part.assigned_at <= instant
                        AND part.allocation_standing = 'effective') <= r.received_amount
                 AND NOT EXISTS (
                     SELECT 1 FROM ldc_finance.payment_allocation corrected
                     WHERE corrected.adjusted_allocation_id = a.payment_allocation_id
                        OR (corrected.payment_receipt_id = r.payment_receipt_id AND corrected.adjusted_allocation_id IS NOT NULL)
                 )
                 AND (SELECT v.finding = 'verified' AND EXISTS (
                        SELECT 1 FROM ldc_finance.verification_allocation v_a
                        WHERE v_a.payment_verification_id = v.payment_verification_id AND
                          v_a.payment_allocation_id = a.payment_allocation_id
                      ) FROM ldc_finance.payment_verification v
                      WHERE v.payment_receipt_id = r.payment_receipt_id
                        AND v.checked_at >= a.assigned_at AND v.checked_at <= instant
                      ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1)
             ), 0)
             + COALESCE((
               SELECT sum(p.proposed_relief::numeric) FROM ldc_finance.waiver_proposal p
               JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
               JOIN ldc_shared.historical_actor maker ON maker.historical_actor_id = p.proposer_actor_id
               JOIN ldc_shared.historical_actor checker ON checker.historical_actor_id = w.decision_actor_id
               WHERE p.obligation_id = d.financial_obligation_id AND w.decision = 'approved'
                 AND p.proposed_at <= w.decision_time AND w.decision_time <= instant
                 AND maker.person_id <> checker.person_id
             ), 0)
          END AS satisfied
        FROM debt d LIMIT 1
      )
      SELECT jsonb_build_object(
         'person_id', s.person_id, 'student_verified', s.verified, 'evaluated_at', instant,
         'annual_membership_id', s.annual_id,
         'club_identity', s.membership_identity_id IS NOT NULL,
         'active_membership', s.annual_id IS NOT NULL, 'dues_satisfied', (SELECT satisfied FROM dues),
         'grants', COALESCE((SELECT jsonb_agg(to_jsonb(g) ORDER BY g.role, g.permission) FROM grants g), '[]'::jsonb)
      )
      FROM status s
    );
END;
$actor$;
RESET ROLE;
