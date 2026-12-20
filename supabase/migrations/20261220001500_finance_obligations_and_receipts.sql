-- Task 013E.1. Guarded finance obligations, receipts and same-student allocations.
-- Verification, coverage, waivers, refunds and posting stay with later finance milestones.
SET LOCAL search_path = pg_catalog;

-- 1. A login-less owner. Only its guarded functions may write finance E1 rows.
CREATE ROLE ldc_finance_owner NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
GRANT ldc_finance_owner TO CURRENT_USER WITH INHERIT FALSE, SET TRUE;
CREATE SCHEMA ldc_finance_api AUTHORIZATION ldc_finance_owner;
GRANT USAGE ON SCHEMA ldc_finance, ldc_identity, ldc_event, ldc_shared TO ldc_finance_owner;
GRANT USAGE ON DOMAIN ldc_shared.money_dzd TO ldc_finance_owner;

-- 2. Least-privilege table access. Finance writes only E01, E03 and E04 rows.
GRANT SELECT ON ldc_finance.financial_obligation, ldc_finance.annual_fee_edition, ldc_finance.payment_receipt,
    ldc_finance.payment_allocation, ldc_finance.payment_verification, ldc_finance.waiver_proposal,
    ldc_finance.waiver_decision TO ldc_finance_owner;
GRANT INSERT ON ldc_finance.financial_obligation, ldc_finance.payment_receipt, ldc_finance.payment_allocation
    TO ldc_finance_owner;
GRANT SELECT (historical_actor_id, person_id) ON ldc_shared.historical_actor TO ldc_finance_owner;
-- Source owners keep their rows. Finance reads only what proves a debt's source, person and quote.
GRANT SELECT (student_identity_id, person_id) ON ldc_identity.student_identity TO ldc_finance_owner;
GRANT SELECT (membership_identity_id, student_identity_id) ON ldc_identity.membership_identity TO ldc_finance_owner;
GRANT SELECT (annual_membership_id, membership_decision_id, membership_identity_id)
    ON ldc_identity.annual_membership TO ldc_finance_owner;
GRANT SELECT (membership_decision_id, outcome, membership_request_id)
    ON ldc_identity.membership_decision TO ldc_finance_owner;
GRANT SELECT (membership_request_id, academic_year_id) ON ldc_identity.membership_request TO ldc_finance_owner;
GRANT SELECT (event_registration_id, cancelled_at, admission_policy_id, student_identity_id)
    ON ldc_event.event_registration TO ldc_finance_owner;
GRANT SELECT (admission_policy_id, price) ON ldc_event.admission_policy TO ldc_finance_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.financial_obligation', 'ldc_finance.payment_receipt', 'ldc_finance.payment_allocation'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_insert ON %s FOR INSERT TO ldc_finance_owner WITH CHECK (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.financial_obligation', 'ldc_finance.annual_fee_edition', 'ldc_finance.payment_receipt',
        'ldc_finance.payment_allocation', 'ldc_finance.payment_verification', 'ldc_finance.waiver_proposal',
        'ldc_finance.waiver_decision', 'ldc_shared.historical_actor', 'ldc_identity.student_identity',
        'ldc_identity.membership_identity', 'ldc_identity.annual_membership', 'ldc_identity.membership_decision',
        'ldc_identity.membership_request', 'ldc_event.event_registration', 'ldc_event.admission_policy'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_select ON %s FOR SELECT TO ldc_finance_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

-- 3. Reuse the existing shared audit and idempotency services. Their scope argument keeps finance keys separate.
SET LOCAL ROLE ldc_service_owner;
GRANT USAGE ON SCHEMA ldc_service TO ldc_finance_owner;
GRANT EXECUTE ON FUNCTION
    ldc_service.write_audit(uuid, text, text, uuid, uuid, text, text),
    ldc_service.completed_identity_request(text, uuid, uuid, jsonb),
    ldc_service.complete_identity_request(text, uuid, uuid, jsonb, uuid)
TO ldc_finance_owner;
RESET ROLE;

-- Reuse the signed actor proof and its operation-bound assurance check.
SET LOCAL ROLE ldc_actor_reader;
GRANT USAGE ON SCHEMA ldc_access TO ldc_finance_owner;
GRANT EXECUTE ON FUNCTION ldc_access.current_actor(text, uuid, text, bigint, text),
    ldc_access.valid_identity_command(text, uuid, text, bigint, text, text, bigint, text, text)
TO ldc_finance_owner;
RESET ROLE;

-- 4. The guarded interface. The application runtime may call only ldc_finance_api.command.
SET LOCAL ROLE ldc_finance_owner;
REVOKE ALL ON SCHEMA ldc_finance_api FROM PUBLIC, anon, authenticated, service_role, ldc_worker_runtime;
GRANT USAGE ON SCHEMA ldc_finance_api TO ldc_app_runtime;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- Exact DZD text: at most two decimals, never floating point. NULL means invalid.
CREATE FUNCTION ldc_finance_api.parse_dzd(p_value text) RETURNS numeric
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_value ~ '^(0|[1-9][0-9]{0,15})([.][0-9]{1,2})?$' THEN p_value::numeric END
$$;

CREATE FUNCTION ldc_finance_api.parse_uuid(p_value text) RETURNS uuid
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_value ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN p_value::uuid END
$$;

CREATE FUNCTION ldc_finance_api.money(p_value numeric) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT (coalesce(p_value, 0)::numeric(20, 2))::text
$$;

-- The debtor comes from the source owner: annual term or event registration, never from the caller.
CREATE FUNCTION ldc_finance_api.debtor(p_obligation uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(
        (SELECT s.person_id FROM ldc_identity.annual_membership m
         JOIN ldc_identity.membership_identity i ON i.membership_identity_id = m.membership_identity_id
         JOIN ldc_identity.student_identity s ON s.student_identity_id = i.student_identity_id
         WHERE m.annual_membership_id = o.annual_membership_id),
        (SELECT s.person_id FROM ldc_event.event_registration r
         JOIN ldc_identity.student_identity s ON s.student_identity_id = r.student_identity_id
         WHERE r.event_registration_id = o.event_registration_id))
    FROM ldc_finance.financial_obligation o WHERE o.financial_obligation_id = p_obligation
$$;

-- Effective allocations, whether or not verified yet. Used for routine credit caps (D037).
CREATE FUNCTION ldc_finance_api.allocated_to(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0) FROM ldc_finance.payment_allocation a
    WHERE a.obligation_id = p_obligation AND a.allocation_standing = 'effective'
$$;

CREATE FUNCTION ldc_finance_api.allocated_from(p_receipt uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0) FROM ldc_finance.payment_allocation a
    WHERE a.payment_receipt_id = p_receipt AND a.allocation_standing = 'effective'
$$;

-- Independently approved relief only (D013). Pending and rejected proposals count zero.
CREATE FUNCTION ldc_finance_api.approved_relief(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(p.proposed_relief::numeric), 0) FROM ldc_finance.waiver_proposal p
    JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
    JOIN ldc_shared.historical_actor maker ON maker.historical_actor_id = p.proposer_actor_id
    JOIN ldc_shared.historical_actor checker ON checker.historical_actor_id = w.decision_actor_id
    WHERE p.obligation_id = p_obligation AND w.decision = 'approved' AND p.proposed_at <= w.decision_time
      AND maker.person_id <> checker.person_id
$$;

CREATE FUNCTION ldc_finance_api.obligation_view(p_obligation uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', o.financial_obligation_id,
        'source_kind', CASE WHEN o.annual_membership_id IS NOT NULL THEN 'annual_dues' ELSE 'event' END,
        'source_id', coalesce(o.annual_membership_id, o.event_registration_id),
        'person_id', ldc_finance_api.debtor(o.financial_obligation_id),
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'assessed_at', o.assessed_at,
        'allocated', ldc_finance_api.money(t.allocated),
        'approved_relief', ldc_finance_api.money(t.relief),
        'outstanding', ldc_finance_api.money(greatest(o.assessed_amount - t.allocated - t.relief, 0)))
    FROM ldc_finance.financial_obligation o
    CROSS JOIN LATERAL (SELECT ldc_finance_api.allocated_to(o.financial_obligation_id) AS allocated,
                               ldc_finance_api.approved_relief(o.financial_obligation_id) AS relief) t
    WHERE o.financial_obligation_id = p_obligation
$$;

CREATE FUNCTION ldc_finance_api.receipt_view(p_receipt uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', r.payment_receipt_id,
        'payer_person_id', r.payer_person_id,
        'amount', ldc_finance_api.money(r.received_amount),
        'received_at', r.received_at,
        'method', r.method,
        'reference', r.receipt_reference,
        'recorded_at', r.recording_time,
        'allocated', ldc_finance_api.money(ldc_finance_api.allocated_from(r.payment_receipt_id)),
        'unallocated', ldc_finance_api.money(r.received_amount - ldc_finance_api.allocated_from(r.payment_receipt_id)),
        -- E2 owns verification. E1 only reports the latest finding, or null before any check.
        'verification', (SELECT v.finding FROM ldc_finance.payment_verification v
                         WHERE v.payment_receipt_id = r.payment_receipt_id
                         ORDER BY v.checked_at DESC, v.payment_verification_id DESC LIMIT 1),
        'allocations', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', a.payment_allocation_id, 'obligation_id', a.obligation_id,
                'amount', ldc_finance_api.money(a.allocated_amount), 'assigned_at', a.assigned_at,
                'standing', a.allocation_standing) ORDER BY a.assigned_at, a.payment_allocation_id)
            FROM ldc_finance.payment_allocation a WHERE a.payment_receipt_id = r.payment_receipt_id), '[]'))
    FROM ldc_finance.payment_receipt r WHERE r.payment_receipt_id = p_receipt
$$;

-- Keyset page, newest first. One extra row tells the API whether another page exists.
CREATE FUNCTION ldc_finance_api.person_obligations(p_person uuid, p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_finance_api.obligation_view(page.financial_obligation_id)
                              ORDER BY page.assessed_at DESC, page.financial_obligation_id DESC), '[]')
    FROM (
        SELECT o.financial_obligation_id, o.assessed_at FROM ldc_finance.financial_obligation o
        WHERE ldc_finance_api.debtor(o.financial_obligation_id) = p_person
          AND (p_body->>'before' IS NULL OR (o.assessed_at, o.financial_obligation_id)
              < ((p_body->>'before')::timestamptz, ldc_finance_api.parse_uuid(p_body->>'before_id')))
        ORDER BY o.assessed_at DESC, o.financial_obligation_id DESC
        LIMIT least(greatest(coalesce((p_body->>'limit')::integer, 20), 1), 100) + 1
    ) page
$$;

-- FR-FIN-001/002. Called by A or B inside their own transaction. The amount always comes from
-- authoritative rows, so a replay returns the original debt and a later fee change never moves it.
CREATE FUNCTION ldc_finance_api.assess(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE kind text := p_body->>'source_kind';
DECLARE source uuid := ldc_finance_api.parse_uuid(p_body->>'source_id');
DECLARE expected_person uuid := ldc_finance_api.parse_uuid(p_body->>'person_id');
DECLARE quote numeric := ldc_finance_api.parse_dzd(p_body->>'quoted_amount');
DECLARE owner uuid;
DECLARE amount numeric;
DECLARE fee uuid;
DECLARE existing ldc_finance.financial_obligation%ROWTYPE;
DECLARE obligation uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF source IS NULL OR expected_person IS NULL OR kind IS NULL OR kind NOT IN ('annual_dues', 'event')
       OR (kind = 'event' AND quote IS NULL) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    -- Serialize every assessment of one source, so concurrent requests see one outcome.
    PERFORM pg_advisory_xact_lock(1501, hashtext(kind || '/' || source::text));

    IF kind = 'annual_dues' THEN
        SELECT s.person_id INTO owner FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = m.membership_identity_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = i.student_identity_id
        WHERE m.annual_membership_id = source AND d.outcome = 'approved';
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
        IF owner <> expected_person THEN RETURN '{"error":"forbidden"}'; END IF;
        SELECT * INTO existing FROM ldc_finance.financial_obligation WHERE annual_membership_id = source;
        IF FOUND THEN RETURN ldc_finance_api.obligation_view(existing.financial_obligation_id); END IF;
        -- Exactly one fee edition of the term's academic year must apply now.
        SELECT CASE WHEN count(*) = 1 THEN (array_agg(f.annual_fee_edition_id))[1] END,
               CASE WHEN count(*) = 1 THEN (array_agg(f.dues_amount::numeric))[1] END
        INTO fee, amount
        FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
        JOIN ldc_finance.annual_fee_edition f ON f.academic_year_id = q.academic_year_id
        WHERE m.annual_membership_id = source AND f.effective_from <= instant
          AND (f.effective_until IS NULL OR instant < f.effective_until);
        IF fee IS NULL THEN RETURN '{"error":"unavailable"}'; END IF;
        IF amount <= 0 THEN RETURN '{"error":"invalid_input"}'; END IF;
        obligation := gen_random_uuid();
        INSERT INTO ldc_finance.financial_obligation(financial_obligation_id, assessed_amount, assessed_at,
            annual_membership_id, annual_fee_edition_id)
        VALUES (obligation, amount, instant, source, fee);
    ELSE
        SELECT s.person_id, p.price::numeric INTO owner, amount FROM ldc_event.event_registration r
        JOIN ldc_event.admission_policy p ON p.admission_policy_id = r.admission_policy_id
        JOIN ldc_identity.student_identity s ON s.student_identity_id = r.student_identity_id
        WHERE r.event_registration_id = source AND r.cancelled_at IS NULL;
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
        IF owner <> expected_person THEN RETURN '{"error":"forbidden"}'; END IF;
        SELECT * INTO existing FROM ldc_finance.financial_obligation WHERE event_registration_id = source;
        IF FOUND THEN
            -- Same quote replays; a changed quote conflicts (FR-FIN-002).
            IF existing.assessed_amount::numeric <> quote THEN RETURN '{"error":"conflict"}'; END IF;
            RETURN ldc_finance_api.obligation_view(existing.financial_obligation_id);
        END IF;
        IF amount <= 0 THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF amount <> quote THEN RETURN '{"error":"conflict"}'; END IF;
        obligation := gen_random_uuid();
        INSERT INTO ldc_finance.financial_obligation(financial_obligation_id, assessed_amount, assessed_at,
            event_registration_id)
        VALUES (obligation, amount, instant, source);
    END IF;
    PERFORM ldc_service.write_audit(p_actor, 'finance.obligation.assessed', 'financial_obligation', obligation,
        p_correlation, kind, 'source_owner_request');
    RETURN ldc_finance_api.obligation_view(obligation);
END;
$$;

-- FR-FIN-004. One actual receipt, with or without allocations (D037).
CREATE FUNCTION ldc_finance_api.record_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.receipt.record.v1';
DECLARE payer uuid := ldc_finance_api.parse_uuid(p_body->>'payer_person_id');
DECLARE amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE method text := p_body->>'method';
DECLARE reference text := p_body->>'reference';
DECLARE received timestamptz;
DECLARE receipt uuid;
DECLARE actor_id uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    BEGIN
        received := (p_body->>'received_at')::timestamptz;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF request_key IS NULL OR payer IS NULL OR amount IS NULL OR amount <= 0
       OR method IS NULL OR method NOT IN ('cash', 'bank_transfer', 'other_manual')
       OR reference IS NULL OR length(btrim(reference)) NOT BETWEEN 1 AND 200
       OR received IS NULL OR NOT isfinite(received) OR received > instant THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    -- Nobody records money for themselves.
    IF payer = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;

    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    receipt := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF receipt IS NOT NULL THEN RETURN ldc_finance_api.receipt_view(receipt); END IF;
    IF NOT EXISTS (SELECT 1 FROM ldc_identity.student_identity WHERE person_id = payer) THEN
        RETURN '{"error":"not_found"}';
    END IF;

    receipt := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.receipt.recorded', 'payment_receipt', receipt,
        p_correlation, method, 'finance.record');
    INSERT INTO ldc_finance.payment_receipt(payment_receipt_id, received_amount, received_at, method,
        receipt_reference, recording_time, payer_person_id, recorder_actor_id)
    VALUES (receipt, amount, received, method, btrim(reference), instant, payer, actor_id);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, receipt);
    RETURN ldc_finance_api.receipt_view(receipt);
END;
$$;

-- Requested allocation parts as rows. Invalid values become NULL and are rejected by the caller.
CREATE FUNCTION ldc_finance_api.parts(p_parts jsonb) RETURNS TABLE (obligation_id uuid, amount numeric)
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.parse_uuid(e->>'obligation_id'), ldc_finance_api.parse_dzd(e->>'amount')
    FROM jsonb_array_elements(p_parts) e
$$;

-- FR-FIN-017. Split one receipt across obligations of the same student. Never more than the receipt
-- or the remaining debt. Original allocations are only added, never edited.
CREATE FUNCTION ldc_finance_api.allocate_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.receipt.allocate.v1';
DECLARE receipt_id uuid := ldc_finance_api.parse_uuid(p_body->>'receipt_id');
DECLARE parts jsonb := p_body->'allocations';
DECLARE receipt_row ldc_finance.payment_receipt%ROWTYPE;
DECLARE part record;
DECLARE replayed uuid;
DECLARE actor_id uuid;
DECLARE allocation uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF request_key IS NULL OR receipt_id IS NULL OR jsonb_typeof(parts) <> 'array'
       OR jsonb_array_length(parts) NOT BETWEEN 1 AND 20 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance_api.parts(parts) WHERE obligation_id IS NULL OR amount IS NULL OR amount <= 0)
       OR (SELECT count(DISTINCT obligation_id) FROM ldc_finance_api.parts(parts)) <> jsonb_array_length(parts) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;

    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    replayed := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF replayed IS NOT NULL THEN RETURN ldc_finance_api.receipt_view(replayed); END IF;

    -- Finance rows are never updated, so the runtime holds no UPDATE right for row locks. Transaction
    -- advisory locks serialize writers instead. Lock order: the receipt, then obligations by stable ID.
    PERFORM pg_advisory_xact_lock(1503, hashtext(receipt_id::text));
    FOR part IN SELECT DISTINCT obligation_id FROM ldc_finance_api.parts(parts) ORDER BY obligation_id LOOP
        PERFORM pg_advisory_xact_lock(1504, hashtext(part.obligation_id::text));
    END LOOP;
    SELECT * INTO receipt_row FROM ldc_finance.payment_receipt WHERE payment_receipt_id = receipt_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF receipt_row.payer_person_id = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    IF (SELECT count(*) FROM ldc_finance.financial_obligation o
        WHERE o.financial_obligation_id IN (SELECT obligation_id FROM ldc_finance_api.parts(parts)))
       <> jsonb_array_length(parts) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    -- D019: one receipt may only pay debts of the same student.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.parts(parts) p
               WHERE ldc_finance_api.debtor(p.obligation_id) IS DISTINCT FROM receipt_row.payer_person_id) THEN
        RETURN '{"error":"different_student"}';
    END IF;
    IF ldc_finance_api.allocated_from(receipt_id) + (SELECT sum(amount) FROM ldc_finance_api.parts(parts))
       > receipt_row.received_amount THEN
        RETURN '{"error":"receipt_exceeded"}';
    END IF;
    -- D037: routine credit is capped at the remaining amount due.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.parts(parts) p
               JOIN ldc_finance.financial_obligation o ON o.financial_obligation_id = p.obligation_id
               WHERE p.amount > o.assessed_amount - ldc_finance_api.allocated_to(o.financial_obligation_id)
                                - ldc_finance_api.approved_relief(o.financial_obligation_id)) THEN
        RETURN '{"error":"obligation_exceeded"}';
    END IF;

    FOR part IN SELECT * FROM ldc_finance_api.parts(parts) ORDER BY obligation_id LOOP
        allocation := gen_random_uuid();
        actor_id := ldc_service.write_audit(p_actor, 'finance.receipt.allocated', 'payment_allocation', allocation,
            p_correlation, NULL, 'finance.allocate');
        INSERT INTO ldc_finance.payment_allocation(payment_allocation_id, allocated_amount, assigned_at,
            allocation_standing, payment_receipt_id, obligation_id, attributed_actor_id, adjustment_kind)
        VALUES (allocation, part.amount, instant, 'effective', receipt_id, part.obligation_id, actor_id, 'original');
    END LOOP;
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, receipt_id);
    RETURN ldc_finance_api.receipt_view(receipt_id);
END;
$$;

-- 5. The single entry point: check the signed proof, the synthetic gate and authority, then dispatch.
CREATE FUNCTION ldc_finance_api.command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := ldc_finance_api.parse_uuid(p_identity->>'subject');
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE aal text := p_identity->>'aal';
DECLARE facts jsonb;
DECLARE person uuid;
DECLARE staff boolean;
DECLARE target uuid;
BEGIN
    IF p_correlation IS NULL OR jsonb_typeof(p_body) IS DISTINCT FROM 'object'
       OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof, p_operation,
           (p_identity->>'confirmed')::bigint, aal, p_identity->>'assurance') THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    -- Finance amounts, permissions and fee editions are synthetic until institutional approval.
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[a-f0-9]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> ''
       OR issuer <> 'https://auth.fixture.invalid/auth/v1' THEN
        RETURN '{"error":"unavailable"}';
    END IF;
    facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
    IF facts IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;
    person := (facts->>'person_id')::uuid;

    IF p_operation IN ('record_receipt', 'allocate_receipt', 'receipt', 'obligation', 'person_obligations') THEN
        staff := aal = 'aal2' AND EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') g
            WHERE (g->>'permission', g->>'operation', g->>'scope') IN (
                ('finance.record', 'record', 'payment_receipt'),
                ('finance.allocate', 'allocate', 'payment_receipt'))
              AND (p_operation <> 'record_receipt' OR g->>'permission' = 'finance.record')
              AND (p_operation <> 'allocate_receipt' OR g->>'permission' = 'finance.allocate'));
        IF NOT staff THEN RETURN '{"error":"forbidden"}'; END IF;
    END IF;

    CASE p_operation
    WHEN 'assess_obligation' THEN RETURN ldc_finance_api.assess(person, p_body, p_correlation);
    WHEN 'record_receipt' THEN RETURN ldc_finance_api.record_receipt(person, p_body, p_correlation);
    WHEN 'allocate_receipt' THEN RETURN ldc_finance_api.allocate_receipt(person, p_body, p_correlation);
    WHEN 'receipt' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'receipt_id');
        RETURN coalesce(ldc_finance_api.receipt_view(target), '{"error":"not_found"}');
    WHEN 'obligation' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'obligation_id');
        RETURN coalesce(ldc_finance_api.obligation_view(target), '{"error":"not_found"}');
    WHEN 'person_obligations' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'person_id');
        IF target IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
        RETURN ldc_finance_api.person_obligations(target, p_body);
    WHEN 'my_obligations' THEN RETURN ldc_finance_api.person_obligations(person, p_body);
    ELSE RETURN '{"error":"forbidden"}';
    END CASE;
END;
$$;
GRANT EXECUTE ON FUNCTION ldc_finance_api.command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;
RESET ROLE;
