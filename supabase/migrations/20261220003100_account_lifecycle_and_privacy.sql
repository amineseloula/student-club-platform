-- Task 013A.5. Reversible account controls and the account-deletion intake on the shared privacy case.
SET LOCAL search_path = pg_catalog;

CREATE INDEX ix_account_confirmed_mailbox_history ON ldc_identity.account_identity
    (provider_namespace, lower(institutional_email COLLATE "C")) WHERE person_id IS NOT NULL;

CREATE TABLE ldc_identity.account_lifecycle_event (
    event_id uuid PRIMARY KEY,
    account_identity_id uuid NOT NULL REFERENCES ldc_identity.account_identity,
    previous_standing text NOT NULL,
    new_standing text NOT NULL,
    decided_at timestamptz NOT NULL CHECK (isfinite(decided_at)),
    decision_actor_id uuid NOT NULL REFERENCES ldc_shared.historical_actor,
    reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 2000),
    CHECK ((previous_standing = 'active' AND new_standing IN ('suspended', 'revoked'))
        OR (previous_standing = 'suspended' AND new_standing IN ('active', 'revoked')))
);
CREATE INDEX ix_account_lifecycle_history ON ldc_identity.account_lifecycle_event
    (account_identity_id, decided_at DESC, event_id DESC);
ALTER TABLE ldc_identity.account_lifecycle_event ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity.account_lifecycle_event FROM PUBLIC, anon, authenticated, service_role,
    ldc_app_runtime, ldc_worker_runtime;
GRANT SELECT, INSERT ON ldc_identity.account_lifecycle_event TO ldc_identity_owner;
CREATE POLICY account_lifecycle_read ON ldc_identity.account_lifecycle_event FOR SELECT TO ldc_identity_owner USING (true);
CREATE POLICY account_lifecycle_append ON ldc_identity.account_lifecycle_event FOR INSERT TO ldc_identity_owner WITH CHECK (true);
GRANT UPDATE (access_standing, revoked_at) ON ldc_identity.account_identity TO ldc_identity_owner;

ALTER TABLE ldc_shared.privacy_request
    ADD COLUMN account_owner_actor_id uuid REFERENCES ldc_shared.historical_actor,
    ADD COLUMN account_resolved_by_actor_id uuid REFERENCES ldc_shared.historical_actor,
    ADD COLUMN account_resolved_at timestamptz,
    ADD COLUMN account_resolution_reason text,
    ADD CONSTRAINT ck_privacy_managed_account_case CHECK (account_owner_actor_id IS NULL OR (
        request_kind = 'account_deletion' AND requested_scope = 'account' AND account_identity_id IS NOT NULL
        AND media_subject_id IS NULL AND (
            (case_standing = 'pending' AND closed_at IS NULL AND account_resolved_by_actor_id IS NULL
                AND account_resolved_at IS NULL AND account_resolution_reason IS NULL)
            OR (case_standing IN ('withdrawn', 'rejected', 'policy_blocked') AND account_resolved_by_actor_id IS NOT NULL
                AND account_resolved_at IS NOT NULL AND isfinite(account_resolved_at) AND received_at <= account_resolved_at
                AND account_resolution_reason IS NOT NULL AND length(btrim(account_resolution_reason)) BETWEEN 1 AND 2000
                AND ((case_standing = 'policy_blocked' AND closed_at IS NULL)
                    OR (case_standing IN ('withdrawn', 'rejected') AND closed_at IS NOT DISTINCT FROM account_resolved_at)))
        )
    ));
CREATE UNIQUE INDEX uk_privacy_open_account_deletion ON ldc_shared.privacy_request (account_identity_id)
    WHERE request_kind = 'account_deletion' AND closed_at IS NULL;
CREATE INDEX ix_privacy_account_history ON ldc_shared.privacy_request (account_identity_id, received_at DESC, privacy_request_id DESC)
    WHERE account_owner_actor_id IS NOT NULL;
CREATE INDEX ix_privacy_account_queue ON ldc_shared.privacy_request (received_at DESC, privacy_request_id DESC)
    WHERE account_owner_actor_id IS NOT NULL;

GRANT SELECT (privacy_request_id, request_kind, received_at, requested_scope, case_standing, closed_at, account_identity_id,
    account_owner_actor_id, account_resolved_by_actor_id, account_resolved_at, account_resolution_reason)
    ON ldc_shared.privacy_request TO ldc_identity_owner;
GRANT INSERT (privacy_request_id, request_kind, received_at, requested_scope, authority_evidence, case_standing,
    account_identity_id, account_owner_actor_id) ON ldc_shared.privacy_request TO ldc_identity_owner;
GRANT UPDATE (case_standing, closed_at, account_resolved_by_actor_id, account_resolved_at, account_resolution_reason)
    ON ldc_shared.privacy_request TO ldc_identity_owner;
CREATE POLICY account_deletion_read ON ldc_shared.privacy_request FOR SELECT TO ldc_identity_owner
    USING (request_kind = 'account_deletion');
CREATE POLICY account_deletion_submit ON ldc_shared.privacy_request FOR INSERT TO ldc_identity_owner
    WITH CHECK (request_kind = 'account_deletion' AND case_standing = 'pending' AND account_owner_actor_id IS NOT NULL);
CREATE POLICY account_deletion_resolve ON ldc_shared.privacy_request FOR UPDATE TO ldc_identity_owner
    USING (request_kind = 'account_deletion' AND case_standing = 'pending' AND account_owner_actor_id IS NOT NULL)
    WITH CHECK (request_kind = 'account_deletion' AND case_standing IN ('withdrawn', 'rejected', 'policy_blocked'));

SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_account_lifecycle_event(
    p_kind text, p_effect uuid, p_resource uuid, p_when timestamptz, p_correlation uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    SELECT gen_random_uuid(), 'identity', p_kind, p_effect::text, p_when, 'pending',
        jsonb_build_object('version', 1, 'kind', p_kind, 'producer', 'identity', 'effect_id', p_effect,
            'resource_id', p_resource, 'occurred_at', p_when, 'correlation_id', p_correlation)::text
    WHERE p_kind IN ('account.suspended', 'account.reactivated', 'account.revoked',
        'privacy_request.submitted', 'privacy_request.withdrawn', 'privacy_request.decided')
$$;
REVOKE ALL ON FUNCTION ldc_service.record_account_lifecycle_event(text, uuid, uuid, timestamptz, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_account_lifecycle_event(text, uuid, uuid, timestamptz, uuid) TO ldc_identity_owner;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;
CREATE TABLE ldc_identity_api.account_lifecycle_fixture_activation (server_started_at timestamptz PRIMARY KEY);
ALTER TABLE ldc_identity_api.account_lifecycle_fixture_activation ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity_api.account_lifecycle_fixture_activation FROM PUBLIC, anon, authenticated, service_role,
    ldc_app_runtime, ldc_worker_runtime;

CREATE FUNCTION ldc_identity_api.reserve_historical_mailbox() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE mailbox text := lower(NEW.institutional_email COLLATE "C");
BEGIN
    IF NEW.person_id IS NULL OR NEW.provider_namespace IS NULL OR mailbox IS NULL THEN RETURN NEW; END IF;
    -- Use onboarding's mailbox lock so prior bindings survive local revocation and concurrent onboarding.
    PERFORM pg_advisory_xact_lock(1302, hashtext(NEW.provider_namespace || '/' || mailbox));
    IF EXISTS (SELECT 1 FROM ldc_identity.account_identity prior
        WHERE prior.provider_namespace = NEW.provider_namespace AND lower(prior.institutional_email COLLATE "C") = mailbox
        AND prior.account_identity_id <> NEW.account_identity_id AND prior.person_id IS NOT NULL) THEN
        RAISE EXCEPTION USING ERRCODE = '42501', MESSAGE = 'Institutional mailbox binding requires reconciliation';
    END IF;
    RETURN NEW;
END;
$$;
RESET ROLE;
CREATE TRIGGER reserve_historical_mailbox BEFORE INSERT ON ldc_identity.account_identity
FOR EACH ROW EXECUTE FUNCTION ldc_identity_api.reserve_historical_mailbox();

SET LOCAL ROLE ldc_identity_owner;
CREATE FUNCTION ldc_identity_api.account_lifecycle_fixture_enabled(p_issuer text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT ldc_identity_api.governance_fixture_enabled(p_issuer) IS TRUE
        AND EXISTS (SELECT 1 FROM ldc_identity_api.account_lifecycle_fixture_activation
                    WHERE server_started_at = pg_postmaster_start_time())
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.account_lifecycle_fixture_enabled(text) TO ldc_actor_reader;
RESET ROLE;

-- Keep fixture operator capabilities out of the signed projection whenever this slice is inactive.
CREATE POLICY account_lifecycle_fixture_permissions ON ldc_identity.role_permission AS RESTRICTIVE
    FOR SELECT TO ldc_actor_reader USING (role_designation NOT IN ('fixture_lifecycle_operator', 'fixture_privacy_reviewer')
        OR ldc_identity_api.account_lifecycle_fixture_enabled('https://auth.fixture.invalid/auth/v1'));

SET LOCAL ROLE ldc_identity_owner;

-- Lifecycle and privacy operators have a distinct scope from mandate-derived authority.
CREATE FUNCTION ldc_identity_api.account_operation_scope(p_facts jsonb, p_permission text, p_operation text, p_scope text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (SELECT 1 FROM jsonb_array_elements(p_facts->'grants') g
        WHERE g->>'permission' = p_permission AND g->>'operation' = p_operation AND g->>'scope' = p_scope)
$$;

CREATE FUNCTION ldc_identity_api.account_transition_view(p_event uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', event_id, 'account_id', account_identity_id, 'previous_standing', previous_standing,
        'new_standing', new_standing, 'decided_at', decided_at, 'actor_ref', decision_actor_id, 'reason', reason)
    FROM ldc_identity.account_lifecycle_event WHERE event_id = p_event
$$;

CREATE FUNCTION ldc_identity_api.account_transition_history(p_account uuid, p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_identity_api.account_transition_view(e.event_id)
        ORDER BY e.decided_at DESC, e.event_id DESC), '[]'::jsonb)
    FROM (
        SELECT event_id, decided_at FROM ldc_identity.account_lifecycle_event
        WHERE account_identity_id = p_account AND (p_body->>'before' IS NULL OR (decided_at, event_id)
           < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY decided_at DESC, event_id DESC LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) e
$$;

CREATE FUNCTION ldc_identity_api.close_authority_for_account_loss(p_target uuid, p_actor uuid, p_at timestamptz,
    p_correlation uuid) RETURNS void LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE mandate uuid;
DECLARE offer record;
BEGIN
    -- Migration 030 already suspends workflow-installed presidents in its account trigger.
    -- Capture any remaining live baseline mandate so reactivation cannot restore its authority.
    FOR mandate IN UPDATE ldc_identity.presidential_mandate m SET mandate_standing = 'suspended'
        FROM ldc_identity.role_grant g WHERE m.role_grant_id = g.role_grant_id AND g.person_id = p_target
            AND m.mandate_standing = 'effective' AND m.actual_end IS NULL
            AND greatest(m.term_start, m.installed_at) <= p_at AND p_at < m.term_end
        RETURNING m.presidential_mandate_id
    LOOP
        INSERT INTO ldc_identity.mandate_authority_event(mandate_authority_event_id, mandate_id, audit_event_id,
            action, authority_evidence)
        VALUES (gen_random_uuid(), mandate, ldc_service.record_account_suspension(mandate, p_at),
            'suspended', 'The holder lost current account eligibility after an account lifecycle decision');
    END LOOP;

    FOR offer IN SELECT s.succession_request_id, s.outgoing_mandate_id, s.offer_expires
        FROM ldc_identity.succession_request s JOIN ldc_identity.presidential_mandate m
            ON m.presidential_mandate_id = s.outgoing_mandate_id
        JOIN ldc_identity.role_grant g ON g.role_grant_id = m.role_grant_id
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = s.nominee_membership_id
        JOIN ldc_identity.student_identity student ON student.student_identity_id = i.student_identity_id
        WHERE s.proposal_outcome IN ('pending', 'accepted') AND p_target IN (g.person_id, student.person_id)
    LOOP
        IF offer.offer_expires <= p_at THEN
            PERFORM ldc_identity_api.close_succession(offer.succession_request_id, offer.outgoing_mandate_id, p_actor,
                'expired', 'The agreed handover deadline elapsed', p_at, p_correlation);
        ELSE
            PERFORM ldc_identity_api.close_succession(offer.succession_request_id, offer.outgoing_mandate_id, p_actor,
                'invalidated', 'An account lifecycle decision removed a participant’s eligibility', p_at, p_correlation);
        END IF;
    END LOOP;
END;
$$;

CREATE FUNCTION ldc_identity_api.change_account_standing(p_person uuid, p_issuer text, p_body jsonb,
    p_correlation uuid) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE account ldc_identity.account_identity%ROWTYPE;
DECLARE target uuid := (p_body->>'account_id')::uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE expected uuid := (p_body->>'expected_transition_id')::uuid;
DECLARE latest uuid;
DECLARE event_id uuid;
DECLARE actor_ref uuid;
DECLARE requested_standing text := p_body->>'standing';
DECLARE reason text := btrim(p_body->>'reason');
DECLARE scope constant text := 'identity.lifecycle.transition.v1';
DECLARE event_kind text;
DECLARE instant timestamptz;
BEGIN
    IF target IS NULL OR request_key IS NULL OR NOT (p_body ? 'expected_transition_id') OR requested_standing IS NULL
        OR reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000 THEN RETURN '{"error":"invalid_input"}'; END IF;
    SELECT * INTO account FROM ldc_identity.account_identity a WHERE a.account_identity_id = target
        AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL AND a.person_id IS NOT NULL FOR UPDATE;
    IF NOT FOUND THEN RETURN '{"error":"account_lifecycle_not_found"}'; END IF;
    IF account.person_id = p_person THEN RETURN '{"error":"forbidden"}'; END IF;

    event_id := ldc_service.completed_identity_request(scope, p_person, request_key, p_body);
    IF event_id IS NOT NULL THEN RETURN ldc_identity_api.account_transition_view(event_id); END IF;
    SELECT e.event_id INTO latest FROM ldc_identity.account_lifecycle_event e WHERE e.account_identity_id = target
        ORDER BY e.decided_at DESC, e.event_id DESC LIMIT 1;
    IF latest IS DISTINCT FROM expected OR account.revoked_at IS NOT NULL OR NOT (
        (account.access_standing = 'active' AND requested_standing IN ('suspended', 'revoked'))
        OR (account.access_standing = 'suspended' AND requested_standing IN ('active', 'revoked'))
    ) THEN RETURN '{"error":"conflict"}'; END IF;

    instant := clock_timestamp();
    event_id := gen_random_uuid();
    event_kind := CASE requested_standing WHEN 'active' THEN 'account.reactivated' ELSE 'account.' || requested_standing END;
    actor_ref := ldc_service.write_audit(p_person, 'identity.' || event_kind, 'account_lifecycle_event',
        event_id, p_correlation, reason, 'account.lifecycle.manage/manage/account_lifecycle');
    UPDATE ldc_identity.account_identity SET access_standing = requested_standing,
        revoked_at = CASE WHEN requested_standing = 'revoked' THEN instant END WHERE account_identity_id = target;
    INSERT INTO ldc_identity.account_lifecycle_event(event_id, account_identity_id, previous_standing,
        new_standing, decided_at, decision_actor_id, reason)
    VALUES (event_id, target, account.access_standing, requested_standing, instant, actor_ref, reason);
    IF requested_standing IN ('suspended', 'revoked') THEN
        PERFORM ldc_identity_api.close_authority_for_account_loss(account.person_id, p_person, instant, p_correlation);
    END IF;
    PERFORM ldc_service.record_account_lifecycle_event(event_kind, event_id, target, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(scope, p_person, request_key, p_body, event_id);
    RETURN ldc_identity_api.account_transition_view(event_id);
END;
$$;

CREATE FUNCTION ldc_identity_api.account_deletion_view(p_case uuid, p_staff boolean) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', q.privacy_request_id, 'scope', q.requested_scope, 'status', q.case_standing,
        'received_at', q.received_at, 'resolved_at', q.account_resolved_at, 'closed_at', q.closed_at,
        'disposition_blocked', q.case_standing = 'policy_blocked') || CASE WHEN p_staff THEN
            jsonb_build_object('account_id', q.account_identity_id, 'requester_ref', q.account_owner_actor_id,
                'resolver_ref', q.account_resolved_by_actor_id, 'resolution_reason', q.account_resolution_reason)
            ELSE '{}'::jsonb END
    FROM ldc_shared.privacy_request q WHERE q.privacy_request_id = p_case AND q.account_owner_actor_id IS NOT NULL
$$;

CREATE FUNCTION ldc_identity_api.account_deletion_history(p_account uuid, p_issuer text, p_body jsonb,
    p_staff boolean) RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_identity_api.account_deletion_view(q.privacy_request_id, p_staff)
        ORDER BY q.received_at DESC, q.privacy_request_id DESC), '[]'::jsonb)
    FROM (
        SELECT q.privacy_request_id, q.received_at FROM ldc_shared.privacy_request q
        JOIN ldc_identity.account_identity a ON a.account_identity_id = q.account_identity_id
        WHERE q.account_owner_actor_id IS NOT NULL AND a.provider_namespace = p_issuer
           AND (p_staff OR q.account_identity_id = p_account)
           AND (p_body->>'before' IS NULL OR (q.received_at, q.privacy_request_id)
               < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY q.received_at DESC, q.privacy_request_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) q
$$;

CREATE FUNCTION ldc_identity_api.change_account_deletion(p_operation text, p_account uuid, p_person uuid, p_issuer text,
    p_body jsonb, p_correlation uuid) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE case_id uuid := (p_body->>'request_id')::uuid;
DECLARE old_status text;
DECLARE actor_ref uuid;
DECLARE target_person uuid;
DECLARE new_status text;
DECLARE requested_outcome text := p_body->>'outcome';
DECLARE reason text := btrim(p_body->>'reason');
DECLARE scope text := 'identity.' || p_operation || '.v1';
DECLARE staff boolean := p_operation = 'privacy.decide';
DECLARE authority text := CASE WHEN staff THEN 'privacy.account.review/review/account_deletion' ELSE 'signed_account_owner' END;
DECLARE event_id uuid;
DECLARE event_kind text;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF request_key IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    event_id := ldc_service.completed_identity_request(scope, p_person, request_key, p_body);
    IF event_id IS NOT NULL THEN RETURN ldc_identity_api.account_deletion_view(event_id, staff); END IF;

    IF p_operation = 'privacy.submit' THEN
        IF p_body->>'scope' IS DISTINCT FROM 'account' THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF EXISTS (SELECT 1 FROM ldc_shared.privacy_request q WHERE q.request_kind = 'account_deletion'
            AND q.account_identity_id = p_account AND q.closed_at IS NULL) THEN RETURN '{"error":"privacy_pending"}'; END IF;
        case_id := gen_random_uuid();
        event_kind := 'privacy_request.submitted';
        actor_ref := ldc_service.write_audit(p_person, 'identity.' || event_kind, 'privacy_request',
            case_id, p_correlation, NULL, authority);
        INSERT INTO ldc_shared.privacy_request(privacy_request_id, request_kind, requested_scope, received_at,
            authority_evidence, case_standing, account_identity_id, account_owner_actor_id)
        VALUES (case_id, 'account_deletion', 'account', instant, 'signed_active_account_owner', 'pending', p_account, actor_ref);
    ELSE
        SELECT q.case_standing, a.person_id INTO old_status, target_person
        FROM ldc_shared.privacy_request q JOIN ldc_identity.account_identity a ON a.account_identity_id = q.account_identity_id
        WHERE q.privacy_request_id = case_id AND q.account_owner_actor_id IS NOT NULL
            AND a.provider_namespace = p_issuer AND (staff OR q.account_identity_id = p_account);
        IF NOT FOUND THEN RETURN '{"error":"privacy_not_found"}'; END IF;
        IF staff AND target_person = p_person THEN RETURN '{"error":"forbidden"}'; END IF;
        IF old_status <> 'pending' THEN RETURN '{"error":"conflict"}'; END IF;
        IF reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000 THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF staff THEN
            IF requested_outcome IS NULL OR requested_outcome NOT IN ('approve', 'reject') THEN
                RETURN '{"error":"invalid_input"}';
            END IF;
            new_status := CASE requested_outcome WHEN 'approve' THEN 'policy_blocked' ELSE 'rejected' END;
            event_kind := 'privacy_request.decided';
        ELSE
            new_status := 'withdrawn';
            event_kind := 'privacy_request.withdrawn';
        END IF;
        actor_ref := ldc_service.write_audit(p_person, 'identity.' || event_kind, 'privacy_request',
            case_id, p_correlation, reason, authority);
        UPDATE ldc_shared.privacy_request SET case_standing = new_status,
            closed_at = CASE WHEN new_status <> 'policy_blocked' THEN instant END,
            account_resolved_at = instant, account_resolved_by_actor_id = actor_ref, account_resolution_reason = reason
        WHERE privacy_request_id = case_id AND case_standing = 'pending';
        IF NOT FOUND THEN RAISE EXCEPTION USING ERRCODE = '23505', MESSAGE = 'Privacy case changed'; END IF;
    END IF;
    PERFORM ldc_service.record_account_lifecycle_event(event_kind, gen_random_uuid(), case_id, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(scope, p_person, request_key, p_body, case_id);
    RETURN ldc_identity_api.account_deletion_view(case_id, staff);
END;
$$;

CREATE FUNCTION ldc_identity_api.lifecycle_command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE confirmed bigint := (p_identity->>'confirmed')::bigint;
DECLARE aal text := p_identity->>'aal';
DECLARE facts jsonb;
DECLARE person uuid;
DECLARE own_account uuid;
DECLARE target uuid;
DECLARE case_id uuid;
DECLARE standing text;
DECLARE latest uuid;
DECLARE staff_privacy boolean := p_operation IN ('privacy.queue', 'privacy.review', 'privacy.decide');
BEGIN
    IF p_correlation IS NULL OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof,
       p_operation, confirmed, aal, p_identity->>'assurance') THEN RETURN '{"error":"forbidden"}'; END IF;
    IF NOT ldc_identity_api.account_lifecycle_fixture_enabled(issuer) THEN RETURN '{"error":"unavailable"}'; END IF;
    IF p_operation IN ('lifecycle.transition', 'privacy.submit', 'privacy.withdraw', 'privacy.decide') THEN
        -- Match the ordering used by membership, verification, and governance mutations.
        PERFORM pg_advisory_xact_lock(1303, 1);
    END IF;
    SELECT account_identity_id INTO own_account FROM ldc_identity.account_identity
    WHERE provider_namespace = issuer AND external_subject = subject::text FOR SHARE;
    facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
    person := (facts->>'person_id')::uuid;
    IF person IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;

    IF p_operation LIKE 'lifecycle.%' THEN
        IF aal IS DISTINCT FROM 'aal2' THEN RETURN '{"error":"forbidden"}'; END IF;
        IF p_operation = 'lifecycle.transition' THEN
            IF NOT ldc_identity_api.account_operation_scope(facts, 'account.lifecycle.manage', 'manage', 'account_lifecycle')
            THEN RETURN '{"error":"forbidden"}'; END IF;
            RETURN ldc_identity_api.change_account_standing(person, issuer, p_body, p_correlation);
        END IF;
        IF p_operation NOT IN ('lifecycle.status', 'lifecycle.history') OR NOT ldc_identity_api.account_operation_scope(
            facts, 'account.lifecycle.read', 'read', 'account_lifecycle') THEN RETURN '{"error":"forbidden"}'; END IF;
        SELECT a.account_identity_id, CASE WHEN a.revoked_at IS NOT NULL THEN 'revoked' ELSE a.access_standing END
        INTO target, standing FROM ldc_identity.account_identity a
        WHERE a.account_identity_id = (p_body->>'account_id')::uuid AND a.provider_namespace = issuer
            AND a.person_id IS NOT NULL AND a.external_subject IS NOT NULL FOR SHARE;
        IF NOT FOUND THEN RETURN '{"error":"account_lifecycle_not_found"}'; END IF;
        PERFORM ldc_service.write_audit(person, 'identity.account.lifecycle_viewed', 'account', target, p_correlation,
            NULL, 'account.lifecycle.read/read/account_lifecycle');
        IF p_operation = 'lifecycle.history' THEN RETURN ldc_identity_api.account_transition_history(target, p_body); END IF;
        SELECT e.event_id INTO latest FROM ldc_identity.account_lifecycle_event e WHERE e.account_identity_id = target
            ORDER BY e.decided_at DESC, e.event_id DESC LIMIT 1;
        RETURN jsonb_build_object('account_id', target, 'standing', standing, 'last_transition_id', latest);
    END IF;

    IF staff_privacy AND (aal IS DISTINCT FROM 'aal2' OR NOT ldc_identity_api.account_operation_scope(
        facts, 'privacy.account.review', 'review', 'account_deletion')) THEN RETURN '{"error":"forbidden"}'; END IF;

    CASE p_operation
    WHEN 'privacy.submit', 'privacy.withdraw', 'privacy.decide' THEN
        RETURN ldc_identity_api.change_account_deletion(p_operation, own_account, person, issuer, p_body, p_correlation);
    WHEN 'privacy.history', 'privacy.queue' THEN
        IF staff_privacy THEN
            PERFORM ldc_service.write_audit(person, 'identity.privacy.queue_viewed', 'person', person,
                p_correlation, NULL, 'privacy.account.review/review/account_deletion');
        END IF;
        RETURN ldc_identity_api.account_deletion_history(own_account, issuer, p_body, staff_privacy);
    WHEN 'privacy.detail', 'privacy.review' THEN
        SELECT q.privacy_request_id INTO case_id FROM ldc_shared.privacy_request q
        JOIN ldc_identity.account_identity a ON a.account_identity_id = q.account_identity_id
        WHERE q.privacy_request_id = (p_body->>'request_id')::uuid AND q.account_owner_actor_id IS NOT NULL
            AND a.provider_namespace = issuer AND (staff_privacy OR q.account_identity_id = own_account);
        IF NOT FOUND THEN RETURN '{"error":"privacy_not_found"}'; END IF;
        IF staff_privacy THEN
            PERFORM ldc_service.write_audit(person, 'identity.privacy.case_viewed', 'privacy_request', case_id,
                p_correlation, NULL, 'privacy.account.review/review/account_deletion');
        END IF;
        RETURN ldc_identity_api.account_deletion_view(case_id, staff_privacy);
    ELSE RETURN '{"error":"forbidden"}';
    END CASE;
EXCEPTION WHEN invalid_text_representation OR invalid_datetime_format OR datetime_field_overflow THEN
    RETURN '{"error":"invalid_input"}';
END;
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.lifecycle_command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;
RESET ROLE;
