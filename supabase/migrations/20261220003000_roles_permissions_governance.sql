-- Task 013A.4. Dated authority and controlled succession on the integrated baseline.
SET LOCAL search_path = pg_catalog;

ALTER TABLE ldc_identity.role_grant
    ADD COLUMN issuing_mandate_id uuid REFERENCES ldc_identity.presidential_mandate,
    ADD COLUMN revoked_by_actor_id uuid REFERENCES ldc_shared.historical_actor;
ALTER TABLE ldc_identity.presidential_mandate
    ADD COLUMN installed_at timestamptz,
    ADD CONSTRAINT ck_governance_mandate_period CHECK (
        term_start < term_end AND (installed_at IS NULL OR (term_start <= installed_at AND installed_at < term_end))
        AND (actual_end IS NULL OR (greatest(term_start, installed_at) <= actual_end AND actual_end <= term_end))
    ),
    ADD CONSTRAINT ex_governance_mandate_period EXCLUDE USING gist (
        tstzrange(greatest(term_start, installed_at), least(term_end, actual_end), '[)') WITH &&
    ) WHERE (mandate_standing IN ('effective', 'ended', 'suspended'));
CREATE UNIQUE INDEX uk_governance_installed_proposal ON ldc_identity.presidential_mandate (installed_by_request_id)
    WHERE installed_by_request_id IS NOT NULL;
CREATE INDEX ix_governance_grant_history ON ldc_identity.role_grant (granted_at DESC, role_grant_id DESC);
CREATE INDEX ix_governance_pending_succession ON ldc_identity.succession_request (outgoing_mandate_id, offer_expires)
    WHERE proposal_outcome IN ('pending', 'accepted');

-- Explicit publication and delegation choices are fixture data in this slice.
CREATE TABLE ldc_identity.governance_delegable_role (
    role_id text PRIMARY KEY REFERENCES ldc_identity.role,
    CHECK (role_id <> 'president')
);
CREATE TABLE ldc_identity.leadership_publication (
    role_grant_id uuid PRIMARY KEY REFERENCES ldc_identity.role_grant,
    public_display_name text NOT NULL CHECK (length(btrim(public_display_name)) BETWEEN 1 AND 120),
    approved_at timestamptz NOT NULL CHECK (isfinite(approved_at)),
    approval_ref text NOT NULL CHECK (length(btrim(approval_ref)) > 0)
);
ALTER TABLE ldc_identity.succession_request
    ADD COLUMN nomination_term_id uuid REFERENCES ldc_identity.annual_membership;
ALTER TABLE ldc_identity.succession_response
    ADD COLUMN response_term_id uuid REFERENCES ldc_identity.annual_membership;
CREATE TABLE ldc_identity.succession_handover_confirmation (
    succession_request_id uuid PRIMARY KEY REFERENCES ldc_identity.succession_request,
    confirmer_actor_id uuid NOT NULL REFERENCES ldc_shared.historical_actor,
    confirmation_term_id uuid NOT NULL REFERENCES ldc_identity.annual_membership,
    confirmed_at timestamptz NOT NULL CHECK (isfinite(confirmed_at))
);

ALTER TABLE ldc_identity.governance_delegable_role ENABLE ROW LEVEL SECURITY;
ALTER TABLE ldc_identity.leadership_publication ENABLE ROW LEVEL SECURITY;
ALTER TABLE ldc_identity.succession_handover_confirmation ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity.governance_delegable_role, ldc_identity.leadership_publication,
    ldc_identity.succession_handover_confirmation FROM PUBLIC, anon, authenticated, service_role,
    ldc_app_runtime, ldc_worker_runtime;

GRANT SELECT ON ldc_identity.role, ldc_identity.permission, ldc_identity.role_permission,
    ldc_identity.role_grant, ldc_identity.presidential_mandate, ldc_identity.succession_request,
    ldc_identity.succession_response, ldc_identity.succession_handover_confirmation,
    ldc_identity.governance_delegable_role, ldc_identity.leadership_publication TO ldc_identity_owner;
GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_identity_owner;
CREATE POLICY governance_actor_reference ON ldc_shared.historical_actor FOR SELECT TO ldc_identity_owner USING (true);
GRANT INSERT ON ldc_identity.role_grant, ldc_identity.presidential_mandate, ldc_identity.succession_request,
    ldc_identity.succession_response, ldc_identity.succession_handover_confirmation TO ldc_identity_owner;
GRANT UPDATE (revoked_at, revocation_reason, revoked_by_actor_id) ON ldc_identity.role_grant TO ldc_identity_owner;
GRANT UPDATE (mandate_standing, actual_end) ON ldc_identity.presidential_mandate TO ldc_identity_owner;
GRANT UPDATE (proposal_outcome, outcome_at, closure_evidence) ON ldc_identity.succession_request TO ldc_identity_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.role', 'ldc_identity.permission', 'ldc_identity.role_permission', 'ldc_identity.role_grant',
        'ldc_identity.presidential_mandate', 'ldc_identity.succession_request', 'ldc_identity.succession_response',
        'ldc_identity.succession_handover_confirmation', 'ldc_identity.governance_delegable_role',
        'ldc_identity.leadership_publication'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY governance_select ON %s FOR SELECT TO ldc_identity_owner USING (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.role_grant', 'ldc_identity.presidential_mandate', 'ldc_identity.succession_request',
        'ldc_identity.succession_response', 'ldc_identity.succession_handover_confirmation'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY governance_insert ON %s FOR INSERT TO ldc_identity_owner WITH CHECK (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.role_grant', 'ldc_identity.presidential_mandate', 'ldc_identity.succession_request'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY governance_update ON %s FOR UPDATE TO ldc_identity_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_governance_event(
    p_kind text, p_effect uuid, p_resource uuid, p_when timestamptz, p_correlation uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    SELECT gen_random_uuid(), 'identity', p_kind, p_effect::text, p_when, 'pending',
        jsonb_build_object('version', 1, 'kind', p_kind, 'producer', 'identity', 'effect_id', p_effect,
            'resource_id', p_resource, 'occurred_at', p_when, 'correlation_id', p_correlation)::text
    WHERE p_kind IN ('role.assigned', 'role.revoked', 'succession.installed', 'succession.closed')
$$;
REVOKE ALL ON FUNCTION ldc_service.record_governance_event(text, uuid, uuid, timestamptz, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_governance_event(text, uuid, uuid, timestamptz, uuid) TO ldc_identity_owner;

CREATE FUNCTION ldc_service.record_account_suspension(p_mandate uuid, p_at timestamptz) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE system_actor uuid := gen_random_uuid();
DECLARE event_id uuid := gen_random_uuid();
BEGIN
    INSERT INTO ldc_shared.historical_actor(historical_actor_id, actor_kind, authority_description)
    VALUES (system_actor, 'system', 'synthetic governance account eligibility guard');
    INSERT INTO ldc_shared.audit_event(audit_event_id, occurred_at, action, result, subject_description,
        authority_exercised, historical_actor_id)
    VALUES (event_id, p_at, 'identity.governance.mandate_suspended', 'committed',
        jsonb_build_object('version', 1, 'type', 'presidential_mandate', 'id', p_mandate)::text,
        'account eligibility loss', system_actor);
    RETURN event_id;
END;
$$;
REVOKE ALL ON FUNCTION ldc_service.record_account_suspension(uuid, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_account_suspension(uuid, timestamptz) TO ldc_identity_owner;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;

CREATE TABLE ldc_identity_api.governance_fixture_activation (server_started_at timestamptz PRIMARY KEY);
ALTER TABLE ldc_identity_api.governance_fixture_activation ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity_api.governance_fixture_activation
    FROM PUBLIC, anon, authenticated, service_role, ldc_app_runtime, ldc_worker_runtime;

CREATE FUNCTION ldc_identity_api.governance_fixture_enabled(p_issuer text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT p_issuer = 'https://auth.fixture.invalid/auth/v1'
        AND current_database() = 'ldc_008_009_validation'
        AND current_setting('cluster_name') ~ '^ldc-008-009-pg-[a-f0-9]{10}$'
        AND inet_server_addr() IS NULL AND current_setting('listen_addresses') = ''
        AND EXISTS (SELECT 1 FROM ldc_identity_api.membership_fixture_activation
                    WHERE server_started_at = pg_postmaster_start_time())
        AND EXISTS (SELECT 1 FROM ldc_identity_api.governance_fixture_activation
                    WHERE server_started_at = pg_postmaster_start_time())
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.governance_fixture_enabled(text) TO ldc_actor_reader;

-- Share one ownership and date rule between the actor and all governance checkpoints.
CREATE FUNCTION ldc_identity_api.approved_annual_term_periods()
RETURNS TABLE (annual_membership_id uuid, student_identity_id uuid, finance_assessment_id uuid, academic_year_id uuid,
    valid_during tstzrange)
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT m.annual_membership_id, i.student_identity_id, m.finance_assessment_id, m.academic_year_id,
        tstzrange(period.effective_start, period.effective_end, '[)')
    FROM ldc_identity.annual_membership m
    JOIN ldc_identity.membership_identity i USING (membership_identity_id)
    JOIN ldc_identity.membership_decision d USING (membership_decision_id)
    JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
         AND q.student_identity_id = i.student_identity_id
    JOIN ldc_identity.academic_year y ON y.academic_year_id = q.academic_year_id AND y.academic_year_id = m.academic_year_id
    CROSS JOIN LATERAL (
        SELECT greatest(d.decision_time, greatest(m.effective_from, y.starts_on)::timestamp AT TIME ZONE 'Africa/Algiers')
            AS effective_start, least(m.effective_until, y.ends_on)::timestamp AT TIME ZONE 'Africa/Algiers' AS effective_end
    ) period
    WHERE d.outcome = 'approved' AND q.withdrawn_at IS NULL AND period.effective_start < period.effective_end
$$;

CREATE FUNCTION ldc_identity_api.effective_annual_terms(p_at timestamptz)
RETURNS TABLE (annual_membership_id uuid, student_identity_id uuid, finance_assessment_id uuid, academic_year_id uuid)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT t.annual_membership_id, t.student_identity_id, t.finance_assessment_id, t.academic_year_id
    FROM ldc_identity_api.approved_annual_term_periods() t WHERE t.valid_during @> p_at
$$;

CREATE FUNCTION ldc_identity_api.governance_eligible_term(p_person uuid, p_issuer text, p_at timestamptz)
RETURNS uuid LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
    FROM ldc_identity.student_identity s
    JOIN ldc_identity_api.effective_annual_terms(p_at) t USING (student_identity_id)
    WHERE s.person_id = p_person
      AND ldc_identity_api.verified_request_at(s.student_identity_id, p_at) IS NOT NULL
      AND EXISTS (
          SELECT 1 FROM ldc_identity.account_identity a
          WHERE a.person_id = s.person_id AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL
            AND a.access_standing = 'active' AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= p_at
            AND lower(a.institutional_email) ~ '@estin[.]dz$'
      )
$$;

-- A later renewal or reverification cannot silently restore a mandate after an eligibility gap.
CREATE FUNCTION ldc_identity_api.continuous_presidential_eligibility(p_person uuid, p_start timestamptz, p_at timestamptz)
RETURNS boolean LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((SELECT range_agg(t.valid_during) @> tstzrange(p_start, p_at, '[]')
                    FROM ldc_identity_api.approved_annual_term_periods() t WHERE t.student_identity_id = s.student_identity_id), false)
      AND NOT EXISTS (
          SELECT 1 FROM (
              SELECT d.decided_at AS happened FROM ldc_identity.verification_request q
              JOIN ldc_identity.verification_decision d USING (verification_request_id)
              WHERE q.student_identity_id = s.student_identity_id
              UNION
              SELECT i.valid_until FROM ldc_identity.academic_identifier_assignment i
              WHERE i.student_identity_id = s.student_identity_id
              UNION
              SELECT i.valid_from FROM ldc_identity.academic_identifier_assignment i
              WHERE i.student_identity_id = s.student_identity_id
          ) checkpoints
          WHERE checkpoints.happened >= p_start AND checkpoints.happened <= p_at
          AND ldc_identity_api.verified_request_at(s.student_identity_id, checkpoints.happened) IS NULL
      )
    FROM ldc_identity.student_identity s WHERE s.person_id = p_person
$$;

CREATE FUNCTION ldc_identity_api.current_presidency(p_issuer text, p_at timestamptz)
RETURNS TABLE (mandate_id uuid, person_id uuid, role_grant_id uuid, term_start timestamptz, term_end timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    WITH holders AS (
        SELECT m.presidential_mandate_id, g.person_id, g.role_grant_id, m.term_start, m.term_end
        FROM ldc_identity.presidential_mandate m
        JOIN ldc_identity.role_grant g USING (role_grant_id)
        JOIN ldc_identity.role r ON r.role_designation = g.role_id AND r.privileged
        WHERE g.role_id = 'president' AND g.granted_at <= p_at AND g.starts_at <= p_at
          AND g.revoked_at IS NULL AND (g.ends_at IS NULL OR p_at < g.ends_at)
          AND m.mandate_standing = 'effective' AND m.actual_end IS NULL
          AND greatest(m.term_start, m.installed_at) <= p_at AND p_at < least(m.term_end, m.actual_end)
          AND ldc_identity_api.governance_eligible_term(g.person_id, p_issuer, p_at) IS NOT NULL
          -- Only this synthetic workflow populates installed_at. Baseline mandates keep their existing checks.
          AND (m.installed_at IS NULL OR (ldc_identity_api.governance_fixture_enabled(p_issuer) IS TRUE
               AND ldc_identity_api.continuous_presidential_eligibility(g.person_id, m.installed_at, p_at)))
    )
    SELECT * FROM holders WHERE (SELECT count(*) FROM holders) = 1
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.effective_annual_terms(timestamptz),
    ldc_identity_api.current_presidency(text, timestamptz) TO ldc_actor_reader;

CREATE FUNCTION ldc_identity_api.role_catalog(p_at timestamptz) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object('id', r.role_designation, 'title', r.role_name,
        'privileged', r.privileged, 'delegable', d.role_id IS NOT NULL, 'permissions',
        coalesce((SELECT jsonb_agg(jsonb_build_object('permission', p.permission_designation,
            'operation', p.permitted_operation, 'scope', p.resource_scope) ORDER BY p.permission_designation)
        FROM ldc_identity.role_permission rp JOIN ldc_identity.permission p USING (permission_designation)
        WHERE rp.role_designation = r.role_designation AND rp.effective_from <= p_at
          AND (rp.effective_until IS NULL OR p_at < rp.effective_until)), '[]'::jsonb))
        ORDER BY r.role_designation), '[]'::jsonb)
    FROM ldc_identity.role r LEFT JOIN ldc_identity.governance_delegable_role d ON d.role_id = r.role_designation
$$;

CREATE FUNCTION ldc_identity_api.role_grant_view(p_grant uuid, p_at timestamptz) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', g.role_grant_id, 'person_id', g.person_id, 'role_id', g.role_id,
        'starts_at', g.starts_at, 'ends_at', g.ends_at, 'granted_at', g.granted_at,
        'grantor_ref', g.grantor_actor_id, 'issuing_mandate_id', g.issuing_mandate_id,
        'revoked_at', g.revoked_at, 'revoked_by_ref', g.revoked_by_actor_id, 'revocation_reason', g.revocation_reason,
        'status', CASE WHEN g.revoked_at IS NOT NULL THEN 'revoked'
                       WHEN g.ends_at <= p_at THEN 'expired'
                       WHEN g.starts_at > p_at THEN 'scheduled' ELSE 'within_dates' END)
    FROM ldc_identity.role_grant g WHERE g.role_grant_id = p_grant
$$;

CREATE FUNCTION ldc_identity_api.role_history(p_body jsonb, p_at timestamptz) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_identity_api.role_grant_view(g.role_grant_id, p_at)
        ORDER BY g.granted_at DESC, g.role_grant_id DESC), '[]'::jsonb)
    FROM (
        SELECT role_grant_id, granted_at FROM ldc_identity.role_grant g
        WHERE (p_body->>'person_id' IS NULL OR g.person_id = (p_body->>'person_id')::uuid)
          AND (p_body->>'grantor_ref' IS NULL OR g.grantor_actor_id = (p_body->>'grantor_ref')::uuid)
          AND (p_body->>'role_id' IS NULL OR g.role_id = p_body->>'role_id')
          AND (p_body->>'granted_from' IS NULL OR g.granted_at >= (p_body->>'granted_from')::timestamptz)
          AND (p_body->>'granted_until' IS NULL OR g.granted_at < (p_body->>'granted_until')::timestamptz)
          AND (p_body->>'before' IS NULL OR (g.granted_at, g.role_grant_id)
              < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY g.granted_at DESC, g.role_grant_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) g
$$;

CREATE FUNCTION ldc_identity_api.change_governance_role(
    p_operation text, p_person uuid, p_issuer text, p_mandate uuid, p_mandate_end timestamptz,
    p_body jsonb, p_correlation uuid, p_at timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope text := 'identity.' || p_operation || '.v1';
DECLARE role_id_value text := p_body->>'role_id';
DECLARE grant_id uuid;
DECLARE target uuid := (p_body->>'person_id')::uuid;
DECLARE starts timestamptz := coalesce((p_body->>'starts_at')::timestamptz, p_at);
DECLARE ends timestamptz := coalesce((p_body->>'ends_at')::timestamptz, p_mandate_end);
DECLARE reason text := btrim(p_body->>'reason');
DECLARE attributed uuid;
DECLARE revoked_on timestamptz;
DECLARE event_kind text;
BEGIN
    IF request_key IS NULL OR reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    grant_id := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF grant_id IS NOT NULL THEN RETURN ldc_identity_api.role_grant_view(grant_id, p_at); END IF;

    IF p_operation = 'governance.grant' THEN
        IF p_person = target OR NOT EXISTS (
            SELECT 1 FROM ldc_identity.governance_delegable_role WHERE role_id = role_id_value
        ) THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM 1 FROM ldc_identity.account_identity WHERE person_id = target AND provider_namespace = p_issuer FOR SHARE;
        p_at := clock_timestamp();
        starts := coalesce((p_body->>'starts_at')::timestamptz, p_at);
        IF target IS NULL OR role_id_value IS NULL OR NOT isfinite(starts) OR NOT isfinite(ends)
           OR starts < p_at OR starts >= ends OR ends > p_mandate_end THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF ldc_identity_api.governance_eligible_term(target, p_issuer, p_at) IS NULL OR NOT EXISTS (
            SELECT 1 FROM ldc_identity_api.current_presidency(p_issuer, p_at) WHERE mandate_id = p_mandate)
        THEN RETURN '{"error":"forbidden"}'; END IF;
        IF EXISTS (SELECT 1 FROM ldc_identity.role_grant g
                   WHERE g.person_id = target AND g.role_id = role_id_value AND g.revoked_at IS NULL
                     AND tstzrange(g.starts_at, g.ends_at, '[)') && tstzrange(starts, ends, '[)'))
        THEN RETURN '{"error":"governance_grant_overlap"}'; END IF;

        grant_id := gen_random_uuid();
        event_kind := 'role.assigned';
        attributed := ldc_service.write_audit(p_person, 'identity.governance.role_assigned', 'role_grant',
            grant_id, p_correlation, reason, 'roles.manage/manage/governance_roles');
        INSERT INTO ldc_identity.role_grant(role_grant_id, starts_at, ends_at, granted_at, person_id,
            role_id, grantor_actor_id, issuing_mandate_id)
        VALUES (grant_id, starts, ends, p_at, target, role_id_value, attributed, p_mandate);
    ELSE
        grant_id := (p_body->>'grant_id')::uuid;
        SELECT g.person_id, g.role_id, g.revoked_at, g.ends_at INTO target, role_id_value, revoked_on, ends
        FROM ldc_identity.role_grant g WHERE g.role_grant_id = grant_id FOR UPDATE;
        IF NOT FOUND THEN RETURN '{"error":"governance_not_found"}'; END IF;
        p_at := clock_timestamp();
        IF p_person = target OR NOT EXISTS (
            SELECT 1 FROM ldc_identity.governance_delegable_role WHERE role_id = role_id_value
        ) OR NOT EXISTS (SELECT 1 FROM ldc_identity_api.current_presidency(p_issuer, p_at) WHERE mandate_id = p_mandate)
        THEN RETURN '{"error":"forbidden"}'; END IF;
        IF revoked_on IS NOT NULL OR ends <= p_at THEN RETURN '{"error":"conflict"}'; END IF;

        event_kind := 'role.revoked';
        attributed := ldc_service.write_audit(p_person, 'identity.governance.role_revoked', 'role_grant',
            grant_id, p_correlation, reason, 'roles.manage/manage/governance_roles');
        UPDATE ldc_identity.role_grant SET revoked_at = p_at, revoked_by_actor_id = attributed, revocation_reason = reason
        WHERE role_grant_id = grant_id;
    END IF;
    PERFORM ldc_service.record_governance_event(event_kind, grant_id, grant_id, p_at, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, grant_id);
    RETURN ldc_identity_api.role_grant_view(grant_id, p_at);
END;
$$;

RESET ROLE;
ALTER TABLE ldc_identity.presidential_mandate ADD COLUMN installation_term_id uuid REFERENCES ldc_identity.annual_membership;
GRANT INSERT, SELECT ON ldc_identity.mandate_authority_event TO ldc_identity_owner;
CREATE POLICY governance_insert ON ldc_identity.mandate_authority_event FOR INSERT TO ldc_identity_owner WITH CHECK (true);
CREATE POLICY governance_select ON ldc_identity.mandate_authority_event FOR SELECT TO ldc_identity_owner USING (true);
GRANT SELECT (audit_event_id, action, subject_description, historical_actor_id)
    ON ldc_shared.audit_event TO ldc_identity_owner;
CREATE POLICY governance_audit_reference ON ldc_shared.audit_event FOR SELECT TO ldc_identity_owner
    USING (action LIKE 'identity.governance.succession_%');

SET LOCAL ROLE ldc_identity_owner;
CREATE FUNCTION ldc_identity_api.suspend_presidency_on_account_loss() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE affected uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF OLD.person_id IS NULL OR OLD.provider_namespace IS DISTINCT FROM 'https://auth.fixture.invalid/auth/v1'
       OR NOT ldc_identity_api.governance_fixture_enabled(OLD.provider_namespace)
       OR ldc_identity_api.governance_eligible_term(OLD.person_id, OLD.provider_namespace, instant) IS NOT NULL
    THEN RETURN NULL; END IF;

    UPDATE ldc_identity.presidential_mandate m SET mandate_standing = 'suspended'
    FROM ldc_identity.role_grant g WHERE m.role_grant_id = g.role_grant_id AND g.person_id = OLD.person_id
      AND m.installed_at <= instant AND instant < m.term_end AND m.mandate_standing = 'effective'
    RETURNING m.presidential_mandate_id INTO affected;
    IF FOUND THEN
        INSERT INTO ldc_identity.mandate_authority_event(mandate_authority_event_id, mandate_id,
            audit_event_id, action, authority_evidence)
        VALUES (gen_random_uuid(), affected, ldc_service.record_account_suspension(affected, instant),
            'suspended', 'The installed holder lost current account eligibility');
    END IF;
    RETURN NULL;
END;
$$;

RESET ROLE;
CREATE TRIGGER governance_presidency_account_standing
AFTER UPDATE OF access_standing, revoked_at, mailbox_confirmed_at, person_id, provider_namespace, external_subject,
    institutional_email ON ldc_identity.account_identity
FOR EACH ROW EXECUTE FUNCTION ldc_identity_api.suspend_presidency_on_account_loss();

SET LOCAL ROLE ldc_identity_owner;
CREATE FUNCTION ldc_identity_api.succession_audit(
    p_person uuid, p_action text, p_request uuid, p_mandate uuid, p_correlation uuid, p_evidence text
) RETURNS uuid LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE actor_ref uuid;
DECLARE audit_ref uuid;
DECLARE action_name text := 'identity.governance.succession_' || p_action;
BEGIN
    actor_ref := ldc_service.write_audit(p_person, action_name, 'succession_request', p_request,
        p_correlation, p_evidence, 'synthetic_succession/signed_aal2');
    SELECT a.audit_event_id INTO STRICT audit_ref FROM ldc_shared.audit_event a
    WHERE a.action = action_name AND a.historical_actor_id = actor_ref
      AND a.subject_description::jsonb = jsonb_build_object('version', 1, 'type', 'succession_request',
            'id', p_request, 'correlation', p_correlation);
    INSERT INTO ldc_identity.mandate_authority_event(mandate_authority_event_id, mandate_id,
        succession_request_id, audit_event_id, action, approver_actor_id, authority_evidence)
    VALUES (gen_random_uuid(), p_mandate, p_request, audit_ref, p_action, actor_ref, p_evidence);
    RETURN actor_ref;
END;
$$;

CREATE FUNCTION ldc_identity_api.succession_view(p_request uuid, p_at timestamptz) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', q.succession_request_id, 'outgoing_mandate_id', q.outgoing_mandate_id,
       'nominee_person_id', s.person_id, 'proposed_at', q.proposed_at, 'starts_at', q.proposed_start,
       'ends_at', q.proposed_end, 'offer_expires', q.offer_expires, 'outcome_at', q.outcome_at,
       'closure_evidence', q.closure_evidence, 'responded_at', r.responded_at, 'confirmed_at', c.confirmed_at,
       'incoming_mandate_id', m.presidential_mandate_id,
       'status', CASE WHEN q.proposal_outcome IN ('pending', 'accepted') AND q.offer_expires <= p_at
            THEN 'expired' ELSE q.proposal_outcome END)
    FROM ldc_identity.succession_request q
    JOIN ldc_identity.membership_identity i ON i.membership_identity_id = q.nominee_membership_id
    JOIN ldc_identity.student_identity s USING (student_identity_id)
    LEFT JOIN ldc_identity.succession_response r USING (succession_request_id)
    LEFT JOIN ldc_identity.succession_handover_confirmation c USING (succession_request_id)
    LEFT JOIN ldc_identity.presidential_mandate m ON m.installed_by_request_id = q.succession_request_id
    WHERE q.succession_request_id = p_request
$$;

CREATE FUNCTION ldc_identity_api.close_succession(
    p_request uuid, p_mandate uuid, p_person uuid, p_status text, p_reason text, p_at timestamptz, p_correlation uuid
) RETURNS void LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    UPDATE ldc_identity.succession_request SET proposal_outcome = p_status, outcome_at = p_at, closure_evidence = p_reason
    WHERE succession_request_id = p_request AND proposal_outcome IN ('pending', 'accepted');
    IF FOUND THEN
        PERFORM ldc_identity_api.succession_audit(p_person, p_status, p_request, p_mandate, p_correlation, p_reason);
        PERFORM ldc_service.record_governance_event('succession.closed', p_request, p_request, p_at, p_correlation);
    END IF;
END;
$$;

CREATE FUNCTION ldc_identity_api.change_succession(
    p_operation text, p_person uuid, p_issuer text, p_mandate uuid, p_mandate_end timestamptz,
    p_body jsonb, p_correlation uuid, p_at timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope text := 'identity.' || p_operation || '.v1';
DECLARE request_id uuid := (p_body->>'request_id')::uuid;
DECLARE nominee uuid := (p_body->>'nominee_person_id')::uuid;
DECLARE starts timestamptz := (p_body->>'starts_at')::timestamptz;
DECLARE ends timestamptz := (p_body->>'ends_at')::timestamptz;
DECLARE expires timestamptz := (p_body->>'offer_expires')::timestamptz;
DECLARE response_value text := p_body->>'response';
DECLARE reason text := btrim(p_body->>'reason');
DECLARE proposal ldc_identity.succession_request%ROWTYPE;
DECLARE membership_id uuid;
DECLARE eligible_term uuid;
DECLARE incumbent uuid;
DECLARE outgoing_grant uuid;
DECLARE incoming_mandate uuid;
DECLARE incoming_grant uuid;
DECLARE actor_ref uuid;
DECLARE other_offer uuid;
DECLARE receipt uuid;
BEGIN
    IF request_key IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    IF p_operation = 'governance.nominate' AND p_mandate IS NULL
    THEN RETURN '{"error":"forbidden"}'; END IF;
    IF p_operation <> 'governance.nominate' THEN
        SELECT * INTO proposal FROM ldc_identity.succession_request WHERE succession_request_id = request_id FOR UPDATE;
        IF NOT FOUND THEN RETURN '{"error":"governance_not_found"}'; END IF;
        SELECT s.person_id INTO STRICT nominee FROM ldc_identity.membership_identity i
        JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE i.membership_identity_id = proposal.nominee_membership_id;
        SELECT g.person_id, g.role_grant_id INTO STRICT incumbent, outgoing_grant
        FROM ldc_identity.presidential_mandate m JOIN ldc_identity.role_grant g USING (role_grant_id)
        WHERE m.presidential_mandate_id = proposal.outgoing_mandate_id;
        IF (p_operation IN ('governance.respond', 'governance.confirm') AND p_person <> nominee)
           OR (p_operation = 'governance.install' AND p_person <> incumbent)
           OR (p_operation = 'governance.check' AND p_person NOT IN (incumbent, nominee))
        THEN RETURN '{"error":"forbidden"}'; END IF;
    END IF;
    receipt := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF receipt IS NOT NULL THEN RETURN ldc_identity_api.succession_view(receipt, p_at); END IF;
    IF p_operation = 'governance.install' AND p_mandate IS DISTINCT FROM proposal.outgoing_mandate_id
    THEN RETURN '{"error":"forbidden"}'; END IF;

    PERFORM 1 FROM ldc_identity.account_identity WHERE person_id = nominee AND provider_namespace = p_issuer FOR SHARE;
    p_at := clock_timestamp();
    eligible_term := ldc_identity_api.governance_eligible_term(nominee, p_issuer, p_at);
    IF p_operation = 'governance.nominate' THEN
        IF starts IS NULL OR ends IS NULL OR expires IS NULL OR NOT isfinite(starts) OR NOT isfinite(ends)
           OR NOT isfinite(expires) OR starts <= p_at OR starts >= expires OR expires >= ends OR expires > p_mandate_end
           OR reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000
        THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF nominee IS NULL OR nominee = p_person OR eligible_term IS NULL OR NOT EXISTS (
            SELECT 1 FROM ldc_identity_api.current_presidency(p_issuer, p_at) WHERE mandate_id = p_mandate)
        THEN RETURN '{"error":"forbidden"}'; END IF;
        SELECT a.membership_identity_id INTO STRICT membership_id FROM ldc_identity.annual_membership a
        WHERE a.annual_membership_id = eligible_term;
        request_id := gen_random_uuid();
        INSERT INTO ldc_identity.succession_request(succession_request_id, proposed_at, proposed_start, proposed_end,
            proposal_outcome, offer_expires, outgoing_mandate_id, nominee_membership_id, nomination_term_id)
        VALUES (request_id, p_at, starts, ends, 'pending', expires, p_mandate, membership_id, eligible_term);
        PERFORM ldc_identity_api.succession_audit(p_person, 'nominated', request_id, p_mandate, p_correlation, reason);
    ELSIF proposal.proposal_outcome NOT IN ('pending', 'accepted') THEN
        IF p_operation = 'governance.check' THEN RETURN ldc_identity_api.succession_view(request_id, p_at); END IF;
        RETURN '{"error":"conflict"}';
    ELSIF proposal.offer_expires <= p_at THEN
        PERFORM ldc_identity_api.close_succession(request_id, proposal.outgoing_mandate_id, p_person,
            'expired', 'Handover deadline elapsed', p_at, p_correlation);
    ELSIF p_operation = 'governance.respond' AND response_value = 'decline' AND proposal.proposal_outcome = 'pending' THEN
        IF reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000 THEN RETURN '{"error":"invalid_input"}'; END IF;
        actor_ref := ldc_identity_api.succession_audit(p_person, 'refused', request_id, proposal.outgoing_mandate_id,
            p_correlation, reason);
        INSERT INTO ldc_identity.succession_response(succession_response_id, response, responded_at,
            assurance_finding, succession_request_id, responder_actor_id, response_term_id)
        VALUES (gen_random_uuid(), 'declined', p_at, 'signed_aal2', request_id, actor_ref, eligible_term);
        UPDATE ldc_identity.succession_request SET proposal_outcome = 'declined', outcome_at = p_at, closure_evidence = reason
        WHERE succession_request_id = request_id;
        PERFORM ldc_service.record_governance_event('succession.closed', request_id, request_id, p_at, p_correlation);
    ELSIF eligible_term IS NULL OR NOT EXISTS (SELECT 1 FROM ldc_identity_api.current_presidency(p_issuer, p_at) m
        WHERE m.mandate_id = proposal.outgoing_mandate_id) THEN
        PERFORM ldc_identity_api.close_succession(request_id, proposal.outgoing_mandate_id, p_person,
            'invalidated', 'Nominee or outgoing presidency no longer eligible', p_at, p_correlation);
    ELSIF p_operation = 'governance.respond' THEN
        IF response_value IS DISTINCT FROM 'accept' OR proposal.proposal_outcome <> 'pending'
           OR starts IS DISTINCT FROM proposal.proposed_start OR ends IS DISTINCT FROM proposal.proposed_end
           OR expires IS DISTINCT FROM proposal.offer_expires THEN RETURN '{"error":"conflict"}'; END IF;
        actor_ref := ldc_identity_api.succession_audit(p_person, 'accepted', request_id, proposal.outgoing_mandate_id,
            p_correlation, 'Accepted the proposed term and handover deadline');
        INSERT INTO ldc_identity.succession_response(succession_response_id, response, responded_at,
            assurance_finding, succession_request_id, responder_actor_id, response_term_id)
        VALUES (gen_random_uuid(), 'accepted', p_at, 'signed_aal2', request_id, actor_ref, eligible_term);
        UPDATE ldc_identity.succession_request SET proposal_outcome = 'accepted' WHERE succession_request_id = request_id;
    ELSIF p_operation IN ('governance.confirm', 'governance.install') THEN
        IF proposal.proposal_outcome <> 'accepted' OR p_at < proposal.proposed_start
           OR starts IS DISTINCT FROM proposal.proposed_start OR ends IS DISTINCT FROM proposal.proposed_end
           OR expires IS DISTINCT FROM proposal.offer_expires THEN RETURN '{"error":"conflict"}'; END IF;
        IF p_operation = 'governance.confirm' THEN
            IF EXISTS (SELECT 1 FROM ldc_identity.succession_handover_confirmation WHERE succession_request_id = request_id)
            THEN RETURN '{"error":"conflict"}'; END IF;
            actor_ref := ldc_identity_api.succession_audit(p_person, 'confirmed', request_id,
                proposal.outgoing_mandate_id, p_correlation, 'Nominee confirmed the accepted term at the boundary');
            INSERT INTO ldc_identity.succession_handover_confirmation VALUES (request_id, actor_ref, eligible_term, p_at);
        ELSE
            IF NOT EXISTS (SELECT 1 FROM ldc_identity.succession_handover_confirmation
                           WHERE succession_request_id = request_id AND confirmation_term_id = eligible_term)
            THEN RETURN '{"error":"conflict"}'; END IF;
            incoming_grant := gen_random_uuid();
            incoming_mandate := gen_random_uuid();
            actor_ref := ldc_identity_api.succession_audit(p_person, 'installed', request_id,
                proposal.outgoing_mandate_id, p_correlation, 'Current incumbent ended mandate and installed nominee');
            UPDATE ldc_identity.presidential_mandate SET mandate_standing = 'ended', actual_end = p_at
            WHERE presidential_mandate_id = proposal.outgoing_mandate_id;
            UPDATE ldc_identity.role_grant SET revoked_at = p_at, revoked_by_actor_id = actor_ref,
                revocation_reason = 'Authorized presidential handover' WHERE role_grant_id = outgoing_grant;
            INSERT INTO ldc_identity.role_grant(role_grant_id, starts_at, ends_at, granted_at, person_id, role_id, grantor_actor_id)
            VALUES (incoming_grant, p_at, ends, p_at, nominee, 'president', actor_ref);
            INSERT INTO ldc_identity.presidential_mandate(presidential_mandate_id, term_start, term_end, mandate_standing,
                role_grant_id, installed_by_request_id, installed_at, installation_term_id)
            VALUES (incoming_mandate, starts, ends, 'effective', incoming_grant, request_id, p_at, eligible_term);
            UPDATE ldc_identity.succession_request SET proposal_outcome = 'installed', outcome_at = p_at
            WHERE succession_request_id = request_id;
            PERFORM ldc_service.record_governance_event('succession.installed', incoming_mandate, request_id, p_at, p_correlation);
            FOR other_offer IN SELECT succession_request_id FROM ldc_identity.succession_request
                WHERE outgoing_mandate_id = proposal.outgoing_mandate_id AND proposal_outcome IN ('pending', 'accepted')
            LOOP
                PERFORM ldc_identity_api.close_succession(other_offer, proposal.outgoing_mandate_id, p_person,
                    'invalidated', 'Another handover ended the outgoing mandate', p_at, p_correlation);
            END LOOP;
        END IF;
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, request_id);
    RETURN ldc_identity_api.succession_view(request_id, p_at);
END;
$$;

CREATE FUNCTION ldc_identity_api.governance_permission(p_facts jsonb, p_permission text, p_operation text, p_scope text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (SELECT 1 FROM jsonb_array_elements(p_facts->'grants') g
        WHERE g->>'permission' = p_permission AND g->>'operation' = p_operation AND g->>'scope' = p_scope
          AND g->'privileged' = 'true'::jsonb)
$$;

CREATE FUNCTION ldc_identity_api.mandate_history(p_body jsonb, p_issuer text, p_at timestamptz) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object('id', m.presidential_mandate_id, 'person_id', g.person_id,
        'role_grant_id', m.role_grant_id, 'starts_at', m.term_start, 'ends_at', m.term_end,
        'installed_at', m.installed_at, 'actual_end', m.actual_end, 'installed_by_request_id', m.installed_by_request_id,
        'status', CASE WHEN live.mandate_id IS NOT NULL THEN 'effective'
             WHEN m.actual_end IS NOT NULL OR m.term_end <= p_at THEN 'ended'
             WHEN greatest(m.term_start, m.installed_at) > p_at THEN 'scheduled' ELSE 'unavailable' END)
        ORDER BY m.term_start DESC, m.presidential_mandate_id DESC), '[]'::jsonb)
    FROM (
        SELECT * FROM ldc_identity.presidential_mandate
        WHERE (p_body->>'before' IS NULL OR (term_start, presidential_mandate_id)
               < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY term_start DESC, presidential_mandate_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) m JOIN ldc_identity.role_grant g USING (role_grant_id)
    LEFT JOIN ldc_identity_api.current_presidency(p_issuer, p_at) live ON live.mandate_id = m.presidential_mandate_id
$$;

CREATE FUNCTION ldc_identity_api.governance_command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE confirmed bigint := (p_identity->>'confirmed')::bigint;
DECLARE aal text := p_identity->>'aal';
DECLARE person uuid;
DECLARE facts jsonb;
DECLARE instant timestamptz;
DECLARE mandate uuid;
DECLARE mandate_end timestamptz;
DECLARE request_id uuid;
BEGIN
    IF p_correlation IS NULL OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof,
       p_operation, confirmed, aal, p_identity->>'assurance') THEN RETURN '{"error":"forbidden"}'; END IF;
    IF NOT coalesce(ldc_identity_api.governance_fixture_enabled(issuer), false) THEN RETURN '{"error":"unavailable"}'; END IF;
    IF p_operation IN ('governance.grant', 'governance.revoke', 'governance.nominate', 'governance.respond',
                       'governance.confirm', 'governance.install', 'governance.check') THEN
        IF aal IS DISTINCT FROM 'aal2' THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM pg_advisory_xact_lock(1303, 1);
    END IF;
    PERFORM 1 FROM ldc_identity.account_identity
    WHERE provider_namespace = issuer AND external_subject = subject::text FOR SHARE;
    facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
    person := (facts->>'person_id')::uuid;
    instant := clock_timestamp();
    IF person IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;

    IF p_operation = 'governance.catalog' THEN RETURN ldc_identity_api.role_catalog(instant); END IF;
    IF p_operation = 'governance.permissions' THEN
        RETURN (SELECT coalesce(jsonb_agg(jsonb_build_object('permission', p.permission_designation,
            'name', p.capability_name, 'operation', p.permitted_operation, 'scope', p.resource_scope)
            ORDER BY p.permission_designation), '[]'::jsonb) FROM ldc_identity.permission p);
    END IF;
    IF aal IS DISTINCT FROM 'aal2' THEN RETURN '{"error":"forbidden"}'; END IF;
    SELECT m.mandate_id, m.term_end INTO mandate, mandate_end
    FROM ldc_identity_api.current_presidency(issuer, instant) m WHERE m.person_id = person;

    CASE p_operation
    WHEN 'governance.grant', 'governance.revoke' THEN
        IF mandate IS NULL OR NOT ldc_identity_api.governance_permission(facts, 'roles.manage', 'manage', 'governance_roles')
        THEN RETURN '{"error":"forbidden"}'; END IF;
        RETURN ldc_identity_api.change_governance_role(p_operation, person, issuer, mandate, mandate_end,
            p_body, p_correlation, instant);
    WHEN 'governance.nominate', 'governance.install', 'governance.respond', 'governance.confirm', 'governance.check' THEN
        IF (p_operation = 'governance.nominate' OR (p_operation = 'governance.install' AND mandate IS NOT NULL))
            AND NOT ldc_identity_api.governance_permission(
            facts, 'succession.manage', 'manage', 'presidential_succession') THEN RETURN '{"error":"forbidden"}'; END IF;
        RETURN ldc_identity_api.change_succession(p_operation, person, issuer, mandate, mandate_end,
            p_body, p_correlation, instant);
    WHEN 'governance.succession' THEN
        SELECT q.succession_request_id INTO request_id FROM ldc_identity.succession_request q
        JOIN ldc_identity.presidential_mandate m ON m.presidential_mandate_id = q.outgoing_mandate_id
        JOIN ldc_identity.role_grant g ON g.role_grant_id = m.role_grant_id
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = q.nominee_membership_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = i.student_identity_id
        WHERE q.succession_request_id = (p_body->>'request_id')::uuid AND person IN (g.person_id, s.person_id);
        RETURN coalesce(ldc_identity_api.succession_view(request_id, instant), '{"error":"governance_not_found"}');
    WHEN 'governance.my_roles' THEN
        RETURN ldc_identity_api.role_history(p_body || jsonb_build_object('person_id', person), instant);
    WHEN 'governance.role_history', 'governance.mandates' THEN
        IF NOT ldc_identity_api.governance_permission(facts, 'audit.read', 'read', 'governance_history')
        THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM ldc_service.write_audit(person, 'identity.governance.history_viewed', 'person', person,
            p_correlation, NULL, 'audit.read/read/governance_history');
        IF p_operation = 'governance.role_history' THEN RETURN ldc_identity_api.role_history(p_body, instant); END IF;
        RETURN ldc_identity_api.mandate_history(p_body, issuer, instant);
    ELSE RETURN '{"error":"invalid_input"}';
    END CASE;
EXCEPTION WHEN invalid_text_representation OR invalid_datetime_format OR datetime_field_overflow THEN
    RETURN '{"error":"invalid_input"}';
END;
$$;

CREATE FUNCTION ldc_identity_api.public_leadership() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    WITH fixture AS (SELECT 'https://auth.fixture.invalid/auth/v1'::text AS issuer, statement_timestamp() AS instant
        WHERE ldc_identity_api.governance_fixture_enabled('https://auth.fixture.invalid/auth/v1'))
    SELECT coalesce(jsonb_agg(jsonb_build_object('title', r.role_name, 'display_name', p.public_display_name,
        'starts_at', g.starts_at, 'ends_at', least(g.ends_at, m.term_end)) ORDER BY r.role_name, p.public_display_name), '[]')
    FROM fixture f CROSS JOIN LATERAL ldc_identity_api.current_presidency(f.issuer, f.instant) m
    JOIN ldc_identity.leadership_publication p ON p.approved_at <= f.instant
    JOIN ldc_identity.role_grant g ON g.role_grant_id = p.role_grant_id
    JOIN ldc_identity.role r ON r.role_designation = g.role_id
    WHERE g.granted_at <= f.instant AND g.starts_at <= f.instant AND g.revoked_at IS NULL
      AND (g.ends_at IS NULL OR f.instant < g.ends_at)
      AND (g.role_grant_id = m.role_grant_id OR (r.privileged AND g.issuing_mandate_id = m.mandate_id
           AND ldc_identity_api.governance_eligible_term(g.person_id, f.issuer, f.instant) IS NOT NULL))
$$;

GRANT EXECUTE ON FUNCTION ldc_identity_api.governance_command(jsonb, text, jsonb, uuid),
    ldc_identity_api.public_leadership() TO ldc_app_runtime;
RESET ROLE;

-- Reuse the existing signed actor projection and retain the authoritative Package E coverage call.
GRANT SELECT (issuing_mandate_id) ON ldc_identity.role_grant TO ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_actor_reader;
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
    instant timestamptz := clock_timestamp();
    stamp bigint := floor(extract(epoch FROM statement_timestamp()))::bigint;
    coverage_contract regprocedure := to_regprocedure('ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz)');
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
        SELECT g.role_grant_id, g.person_id, g.role_id, g.granted_at, g.grantor_actor_id, g.issuing_mandate_id
        FROM ldc_identity.role_grant g
        WHERE g.granted_at <= instant AND g.starts_at <= instant AND g.revoked_at IS NULL
          AND (g.ends_at IS NULL OR instant < g.ends_at)
          -- A dated grant issued by the synthetic workflow needs current activation on every request.
          AND (g.issuing_mandate_id IS NULL OR ldc_identity_api.governance_fixture_enabled(p_issuer) IS TRUE)
      ), attached AS (
        SELECT a.person_id, s.student_identity_id, m.membership_identity_id
        FROM ldc_identity.account_identity a
        LEFT JOIN ldc_identity.student_identity s ON s.person_id = a.person_id
        LEFT JOIN ldc_identity.membership_identity m ON m.student_identity_id = s.student_identity_id
        WHERE a.provider_namespace = p_issuer AND a.external_subject = p_subject::text
          AND a.person_id IS NOT NULL AND lower(a.institutional_email COLLATE "C") = p_email
          AND a.mailbox_confirmed_at <= instant AND a.access_standing = 'active' AND a.revoked_at IS NULL
      ), review_evidence AS (
        SELECT a.student_identity_id, ldc_identity_api.verified_request_at(a.student_identity_id, instant) IS NOT NULL AS verified
        FROM ldc_identity.student_identity a
        WHERE a.person_id IN (SELECT person_id FROM attached)
      ), student AS (
        SELECT a.*, COALESCE(e.verified, false) AS verified
        FROM attached a LEFT JOIN review_evidence e ON e.student_identity_id = a.student_identity_id
      ), effective_terms AS (
        SELECT * FROM ldc_identity_api.effective_annual_terms(instant)
      ), status AS (
        SELECT s.*, (
          SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
          FROM effective_terms t WHERE t.student_identity_id = s.student_identity_id
        ) AS annual_id
        FROM student s
      ), live_mandate AS (
        SELECT * FROM ldc_identity_api.current_presidency(p_issuer, instant)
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
          (g.issuing_mandate_id IS NULL AND NOT r.privileged AND r.role_designation <> 'president')
          OR (s.annual_id IS NOT NULL AND EXISTS (
             SELECT 1 FROM live_mandate m WHERE
               (r.role_designation = 'president' AND m.role_grant_id = g.role_grant_id AND r.privileged)
               OR (r.role_designation <> 'president' AND m.person_id = h.person_id AND g.granted_at >= m.term_start
                   AND (g.issuing_mandate_id = m.mandate_id OR (g.issuing_mandate_id IS NULL AND r.privileged)))
          ))
        )
      ), debt AS (
        SELECT o.financial_obligation_id, o.assessed_amount, s.person_id
        FROM status s JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = s.annual_id
        JOIN effective_terms t ON t.annual_membership_id = s.annual_id AND t.finance_assessment_id IS NULL
        WHERE coverage_contract IS NULL AND to_regnamespace('ldc_finance_api') IS NULL
          AND o.assessed_at <= instant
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
         'active_membership', s.annual_id IS NOT NULL, 'dues_satisfied', CASE
           WHEN coverage_contract IS NOT NULL AND t.annual_membership_id IS NOT NULL THEN ldc_access.read_membership_coverage(
               coverage_contract, t.annual_membership_id, s.person_id, t.academic_year_id, t.finance_assessment_id, instant)
           ELSE (SELECT satisfied FROM dues) END,
         'grants', COALESCE((SELECT jsonb_agg(to_jsonb(g) ORDER BY g.role, g.permission) FROM grants g), '[]'::jsonb)
      )
      FROM status s LEFT JOIN effective_terms t ON t.annual_membership_id = s.annual_id
    );
END;
$actor$;
RESET ROLE;
