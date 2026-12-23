-- Task 013E audit corrections, step 2: callers, read scope, fee editions and event holds.
-- E-A09 assessment and coverage bound to the acting principal, E-A17 explicit read scope for club totals,
-- E-A01 governed fee editions, E-A02 event debts from a live seat hold and strict expiry origin.
-- Migrations 001-020 are unchanged. Lock 1511 (fee editions of one academic year) is new.
SET LOCAL search_path = pg_catalog;

-- 1. Least privilege. Fee editions: insert, and close an open edition once. Read only what proves a hold.
GRANT INSERT, UPDATE (effective_until) ON ldc_finance.annual_fee_edition TO ldc_finance_owner;
CREATE POLICY finance_api_insert ON ldc_finance.annual_fee_edition FOR INSERT TO ldc_finance_owner WITH CHECK (true);
CREATE POLICY finance_api_close ON ldc_finance.annual_fee_edition FOR UPDATE TO ldc_finance_owner
    USING (effective_until IS NULL) WITH CHECK (effective_until IS NOT NULL);
GRANT SELECT (academic_year_id, year_designation, starts_on, ends_on) ON ldc_identity.academic_year
    TO ldc_finance_owner;
CREATE POLICY finance_api_select ON ldc_identity.academic_year FOR SELECT TO ldc_finance_owner USING (true);
GRANT SELECT (allocated_at, quoted_amount, payment_due, release_basis) ON ldc_event.seat_reservation
    TO ldc_finance_owner;

SET LOCAL ROLE ldc_finance_owner;

-- 2. E-A01: dated fee editions. Editions never overlap within a year and never start in the past, so an
-- existing assessment keeps its edition and amount. An open edition can be closed once, from now on.
CREATE FUNCTION ldc_finance_api.fee_edition_view(p_edition uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', f.annual_fee_edition_id, 'academic_year_id', f.academic_year_id,
        'amount', ldc_finance_api.money(f.dues_amount), 'effective_from', f.effective_from,
        'effective_until', f.effective_until,
        'assessments', (SELECT count(*) FROM ldc_finance.financial_obligation o
                        WHERE o.annual_fee_edition_id = f.annual_fee_edition_id))
    FROM ldc_finance.annual_fee_edition f WHERE f.annual_fee_edition_id = p_edition
$$;

CREATE FUNCTION ldc_finance_api.fee_editions(p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_finance_api.fee_edition_view(f.annual_fee_edition_id)
                              ORDER BY f.effective_from DESC, f.annual_fee_edition_id), '[]')
    FROM ldc_finance.annual_fee_edition f
    WHERE p_body->>'academic_year_id' IS NULL
       OR f.academic_year_id = ldc_finance_api.parse_uuid(p_body->>'academic_year_id')
$$;

CREATE FUNCTION ldc_finance_api.create_fee_edition(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.fee.create.v1';
DECLARE v_year uuid := ldc_finance_api.parse_uuid(p_body->>'academic_year_id');
DECLARE v_amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_from timestamptz;
DECLARE v_until timestamptz;
DECLARE v_id uuid;
BEGIN
    BEGIN
        v_from := (p_body->>'effective_from')::timestamptz;
        v_until := (p_body->>'effective_until')::timestamptz;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_year IS NULL OR v_amount IS NULL OR v_amount <= 0 OR v_reason IS NULL
       OR v_from IS NULL OR NOT isfinite(v_from) OR (v_until IS NOT NULL AND (NOT isfinite(v_until) OR v_until <= v_from)) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.fee_edition_view(v_id); END IF;
    IF NOT EXISTS (SELECT 1 FROM ldc_identity.academic_year y WHERE y.academic_year_id = v_year) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    -- A past start would change what earlier approvals should have been charged.
    IF v_from < clock_timestamp() THEN RETURN '{"error":"invalid_input"}'; END IF;
    PERFORM pg_advisory_xact_lock(1511, hashtext(v_year::text));
    IF EXISTS (SELECT 1 FROM ldc_finance.annual_fee_edition f WHERE f.academic_year_id = v_year
               AND tstzrange(f.effective_from, f.effective_until) && tstzrange(v_from, v_until)) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    v_id := gen_random_uuid();
    PERFORM ldc_service.write_audit(p_actor, 'finance.fee_edition.created', 'annual_fee_edition', v_id,
        p_correlation, v_reason, 'finance.fees');
    INSERT INTO ldc_finance.annual_fee_edition(annual_fee_edition_id, dues_amount, effective_from, effective_until,
        academic_year_id)
    VALUES (v_id, v_amount, v_from, v_until, v_year);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.fee_edition_view(v_id);
END;
$$;

CREATE FUNCTION ldc_finance_api.close_fee_edition(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.fee.close.v1';
DECLARE v_id uuid := ldc_finance_api.parse_uuid(p_body->>'fee_edition_id');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_until timestamptz;
DECLARE f ldc_finance.annual_fee_edition%ROWTYPE;
BEGIN
    BEGIN
        v_until := (p_body->>'effective_until')::timestamptz;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_id IS NULL OR v_reason IS NULL OR v_until IS NULL OR NOT isfinite(v_until) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    IF ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.fee_edition_view(v_id);
    END IF;
    SELECT * INTO f FROM ldc_finance.annual_fee_edition WHERE annual_fee_edition_id = v_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1511, hashtext(f.academic_year_id::text));
    -- Only an open edition is closed, once, and never before now: past charges stay as assessed.
    IF f.effective_until IS NOT NULL THEN RETURN '{"error":"conflict"}'; END IF;
    IF v_until < clock_timestamp() OR v_until <= f.effective_from THEN RETURN '{"error":"invalid_input"}'; END IF;
    PERFORM ldc_service.write_audit(p_actor, 'finance.fee_edition.closed', 'annual_fee_edition', v_id,
        p_correlation, v_reason, 'finance.fees');
    UPDATE ldc_finance.annual_fee_edition SET effective_until = v_until
    WHERE annual_fee_edition_id = v_id AND effective_until IS NULL;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.fee_edition_view(v_id);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.assess(
    p_actor uuid, p_body jsonb, p_correlation uuid, p_instant timestamptz
) RETURNS jsonb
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
DECLARE v_held numeric;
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
        -- Exactly one fee edition of the term's academic year must apply at the assessment instant.
        SELECT CASE WHEN count(*) = 1 THEN (array_agg(f.annual_fee_edition_id))[1] END,
               CASE WHEN count(*) = 1 THEN (array_agg(f.dues_amount::numeric))[1] END
        INTO fee, amount
        FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
        JOIN ldc_finance.annual_fee_edition f ON f.academic_year_id = q.academic_year_id
        WHERE m.annual_membership_id = source AND f.effective_from <= p_instant
          AND (f.effective_until IS NULL OR p_instant < f.effective_until);
        IF fee IS NULL THEN RETURN '{"error":"unavailable"}'; END IF;
        IF amount <= 0 THEN RETURN '{"error":"invalid_input"}'; END IF;
        obligation := gen_random_uuid();
        INSERT INTO ldc_finance.financial_obligation(financial_obligation_id, assessed_amount, assessed_at,
            annual_membership_id, annual_fee_edition_id)
        VALUES (obligation, amount, p_instant, source, fee);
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
        -- Audit E-A02: a new event debt needs B's live seat hold for this registration. The hold's frozen
        -- quote is the debt; the caller's quote must match it. A released or overdue hold assesses nothing.
        SELECT h.quoted_amount::numeric INTO v_held FROM ldc_event.seat_reservation h
        WHERE h.event_registration_id = source AND h.released_at IS NULL
          AND (h.payment_due IS NULL OR p_instant < h.payment_due);
        IF NOT FOUND THEN RETURN '{"error":"hold_required"}'; END IF;
        amount := v_held;
        IF amount <= 0 THEN RETURN '{"error":"invalid_input"}'; END IF;
        IF amount <> quote THEN RETURN '{"error":"conflict"}'; END IF;
        obligation := gen_random_uuid();
        INSERT INTO ldc_finance.financial_obligation(financial_obligation_id, assessed_amount, assessed_at,
            event_registration_id)
        VALUES (obligation, amount, p_instant, source);
    END IF;
    PERFORM ldc_service.write_audit(p_actor, 'finance.obligation.assessed', 'financial_obligation', obligation,
        p_correlation, kind, 'source_owner_request');
    RETURN ldc_finance_api.obligation_view(obligation);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.open_refund_review(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.refund.open.v1';
DECLARE obligation uuid := ldc_finance_api.parse_uuid(p_body->>'obligation_id');
DECLARE cause text := p_body->>'cause';
DECLARE basis text := ldc_finance_api.clean_text(p_body->>'basis');
DECLARE reservation uuid := ldc_finance_api.parse_uuid(p_body->>'expired_reservation_id');
DECLARE requested jsonb := p_body->'portions';
DECLARE o ldc_finance.financial_obligation%ROWTYPE;
DECLARE review uuid;
DECLARE total numeric;
DECLARE part record;
DECLARE instant timestamptz;
BEGIN
    IF request_key IS NULL OR obligation IS NULL OR basis IS NULL OR cause IS NULL
       OR cause NOT IN ('expiry', 'cancellation', 'late_payment', 'other')
       OR (p_body->>'expired_reservation_id' IS NOT NULL AND reservation IS NULL)
       OR (reservation IS NOT NULL AND cause <> 'expiry')
       -- Audit E-A02: an expiry case always comes from B's released seat.
       OR (cause = 'expiry' AND reservation IS NULL)
       OR (requested IS NOT NULL AND NOT ldc_finance_api.valid_id_amounts(requested, 'allocation_id')) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    review := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF review IS NOT NULL THEN RETURN ldc_finance_api.refund_review_view(review); END IF;

    -- Lock order: receipts that paid this obligation, then the obligation (as in allocation).
    FOR part IN SELECT DISTINCT payment_receipt_id FROM ldc_finance.payment_allocation
                WHERE obligation_id = obligation ORDER BY payment_receipt_id LOOP
        PERFORM pg_advisory_xact_lock(1503, hashtext(part.payment_receipt_id::text));
    END LOOP;
    PERFORM pg_advisory_xact_lock(1504, hashtext(obligation::text));
    SELECT * INTO o FROM ldc_finance.financial_obligation WHERE financial_obligation_id = obligation;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF ldc_finance_api.debtor(obligation) = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;

    IF reservation IS NOT NULL THEN
        -- Audit E-A02: the seat must be this obligation's own registration, released by expiry. This is
        -- checked before the replay, so another obligation can never obtain an existing case.
        IF NOT EXISTS (SELECT 1 FROM ldc_event.seat_reservation s
                       WHERE s.seat_reservation_id = reservation AND s.released_at IS NOT NULL
                         AND s.release_basis = 'expired' AND s.event_registration_id = o.event_registration_id) THEN
            RETURN '{"error":"invalid_input"}';
        END IF;
        -- A repeated expiry gives the same single review (uk_e08_1), never a second case.
        SELECT refund_review_id INTO review FROM ldc_finance.refund_review
        WHERE expired_reservation_id = reservation AND obligation_id = obligation;
        IF FOUND THEN
            PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, review);
            RETURN ldc_finance_api.refund_review_view(review);
        END IF;
    END IF;

    -- Requested portions, or by default everything still unreviewed on this obligation's allocations.
    IF requested IS NULL THEN
        SELECT coalesce(jsonb_agg(jsonb_build_object('allocation_id', a.payment_allocation_id,
                   'amount', (a.allocated_amount - ldc_finance_api.reviewed_from(a.payment_allocation_id))::text)), '[]')
        INTO requested
        FROM ldc_finance.payment_allocation a
        WHERE a.obligation_id = obligation AND a.allocation_standing = 'effective'
          AND a.allocated_amount > ldc_finance_api.reviewed_from(a.payment_allocation_id);
        IF requested = '[]'::jsonb THEN RETURN '{"error":"nothing_to_review"}'; END IF;
    END IF;
    -- Only this obligation's own effective allocations; never another obligation's portion.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'allocation_id') t
               WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a
                                 WHERE a.payment_allocation_id = t.id AND a.obligation_id = obligation
                                   AND a.allocation_standing = 'effective')) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    -- Money already under another review cannot be reviewed twice.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'allocation_id') t
               JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = t.id
               WHERE t.amount > a.allocated_amount - ldc_finance_api.reviewed_from(a.payment_allocation_id)) THEN
        RETURN '{"error":"refund_exceeded"}';
    END IF;
    SELECT sum(t.amount) INTO total FROM ldc_finance_api.id_amounts(requested, 'allocation_id') t;

    review := gen_random_uuid();
    instant := clock_timestamp();
    PERFORM ldc_service.write_audit(p_actor, 'finance.refund_review.opened', 'refund_review', review,
        p_correlation, cause, 'finance.refund_review');
    INSERT INTO ldc_finance.refund_review(refund_review_id, opened_at, review_basis, review_standing,
        amount_under_review, obligation_id, expired_reservation_id, review_cause)
    VALUES (review, instant, basis, 'open', total, obligation, reservation, cause);
    INSERT INTO ldc_finance.refund_reviewed_portion(refund_reviewed_portion_id, reviewed_amount,
        refund_review_id, original_allocation_id)
    SELECT gen_random_uuid(), t.amount, review, t.id FROM ldc_finance_api.id_amounts(requested, 'allocation_id') t;
    PERFORM ldc_service.record_finance_event('refund_review.opened', review, obligation, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, review);
    RETURN ldc_finance_api.refund_review_view(review);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := ldc_finance_api.parse_uuid(p_identity->>'subject');
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE aal text := p_identity->>'aal';
DECLARE facts jsonb;
DECLARE person uuid;
DECLARE required text;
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

    required := CASE p_operation
        WHEN 'record_receipt' THEN 'finance.record'
        WHEN 'allocate_receipt' THEN 'finance.allocate'
        WHEN 'verify_receipt' THEN 'finance.verify'
        WHEN 'propose_waiver' THEN 'finance.waive'
        WHEN 'decide_waiver' THEN 'finance.validate'
        WHEN 'open_refund_review' THEN 'finance.refund_review'
        WHEN 'decide_refund' THEN 'finance.validate'
        WHEN 'execute_refund' THEN 'finance.refund_execute'
        WHEN 'submit_movement' THEN 'finance.record'
        WHEN 'decide_posting' THEN 'finance.validate'
        WHEN 'open_correction' THEN 'finance.record'
        WHEN 'submit_expense' THEN 'finance.record'
        WHEN 'decide_overrun' THEN 'finance.validate'
        WHEN 'create_category' THEN 'finance.budget'
        WHEN 'create_budget' THEN 'finance.budget'
        WHEN 'allocate_budget' THEN 'finance.budget'
        WHEN 'revise_budget' THEN 'finance.budget'
        WHEN 'create_fee_edition' THEN 'finance.fees'
        WHEN 'close_fee_edition' THEN 'finance.fees'
        WHEN 'fee_editions' THEN 'finance.fees|finance.read'
        WHEN 'issue_statement' THEN 'finance.read'
        WHEN 'statement' THEN 'finance.read'
        WHEN 'statements' THEN 'finance.read'
        WHEN 'request_export' THEN 'finance.export'
        WHEN 'export_file' THEN 'finance.export'
        WHEN 'categories' THEN '*' WHEN 'expense' THEN '*'
        -- Audit E-A17: club-wide plans and official totals need an explicit read scope.
        WHEN 'budgets' THEN 'finance.read|finance.budget' WHEN 'budget' THEN 'finance.read|finance.budget'
        WHEN 'receipt' THEN '*' WHEN 'obligation' THEN '*' WHEN 'person_obligations' THEN '*'
        WHEN 'waiver' THEN '*' WHEN 'refund_review' THEN '*' WHEN 'refund_reviews' THEN '*'
        WHEN 'movement' THEN '*' WHEN 'correction' THEN '*' WHEN 'ledger_totals' THEN 'finance.read'
    END;
    IF required IS NOT NULL AND NOT (aal = 'aal2' AND EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') g
            WHERE (g->>'permission', g->>'operation', g->>'scope') IN (
                ('finance.record', 'record', 'payment_receipt'),
                ('finance.allocate', 'allocate', 'payment_receipt'),
                ('finance.verify', 'verify', 'payment_receipt'),
                ('finance.waive', 'propose', 'waiver_proposal'),
                ('finance.validate', 'validate', 'finance_decision'),
                ('finance.refund_review', 'review', 'refund_review'),
                ('finance.refund_execute', 'execute', 'refund_execution'),
                ('finance.budget', 'manage', 'budget'),
                ('finance.read', 'read', 'finance_report'),
                ('finance.export', 'export', 'finance_report'),
                ('finance.fees', 'manage', 'fee_edition'))
              AND (required = '*' OR g->>'permission' = ANY (string_to_array(required, '|'))))) THEN
        RETURN '{"error":"forbidden"}';
    END IF;

    -- Audit E-A09: assessment and coverage are module contracts, not staff or client actions. The acting
    -- principal must be the person the source belongs to (the student's own registration or membership
    -- transaction), or a caller holding the dedicated finance.assess capability. Assess still checks that the
    -- source's owner is that person, and coverage still returns 'denied' for a foreign source.
    IF p_operation IN ('assess_obligation', 'coverage')
       AND person IS DISTINCT FROM ldc_finance_api.parse_uuid(p_body->>'person_id')
       AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(facts->'grants') g
                       WHERE (g->>'permission', g->>'operation', g->>'scope')
                             = ('finance.assess', 'assess', 'financial_obligation')) THEN
        RETURN '{"error":"forbidden"}';
    END IF;

    CASE p_operation
    WHEN 'create_fee_edition' THEN RETURN ldc_finance_api.create_fee_edition(person, p_body, p_correlation);
    WHEN 'close_fee_edition' THEN RETURN ldc_finance_api.close_fee_edition(person, p_body, p_correlation);
    WHEN 'fee_editions' THEN RETURN ldc_finance_api.fee_editions(p_body);
    WHEN 'assess_obligation' THEN RETURN ldc_finance_api.assess(person, p_body, p_correlation);
    WHEN 'coverage' THEN RETURN ldc_finance_api.coverage(p_body);
    WHEN 'record_receipt' THEN RETURN ldc_finance_api.record_receipt(person, p_body, p_correlation);
    WHEN 'allocate_receipt' THEN RETURN ldc_finance_api.allocate_receipt(person, p_body, p_correlation);
    WHEN 'verify_receipt' THEN RETURN ldc_finance_api.verify_receipt(person, p_body, p_correlation);
    WHEN 'propose_waiver' THEN RETURN ldc_finance_api.propose_waiver(person, p_body, p_correlation);
    WHEN 'decide_waiver' THEN RETURN ldc_finance_api.decide_waiver(person, p_body, p_correlation);
    WHEN 'open_refund_review' THEN RETURN ldc_finance_api.open_refund_review(person, p_body, p_correlation);
    WHEN 'decide_refund' THEN RETURN ldc_finance_api.decide_refund(person, p_body, p_correlation);
    WHEN 'execute_refund' THEN RETURN ldc_finance_api.execute_refund(person, p_body, p_correlation);
    WHEN 'submit_movement' THEN RETURN ldc_finance_api.submit_movement(person, p_body, p_correlation);
    WHEN 'decide_posting' THEN RETURN ldc_finance_api.decide_posting(person, p_body, p_correlation);
    WHEN 'open_correction' THEN RETURN ldc_finance_api.open_correction(person, p_body, p_correlation);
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
    WHEN 'waiver' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'proposal_id');
        RETURN coalesce(ldc_finance_api.waiver_view(target), '{"error":"not_found"}');
    WHEN 'refund_review' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'review_id');
        RETURN coalesce(ldc_finance_api.refund_review_view(target), '{"error":"not_found"}');
    WHEN 'refund_reviews' THEN RETURN ldc_finance_api.refund_reviews(p_body);
    WHEN 'movement' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'movement_id');
        RETURN coalesce(ldc_finance_api.movement_view(target), '{"error":"not_found"}');
    WHEN 'correction' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'correction_id');
        RETURN coalesce(ldc_finance_api.correction_view(target), '{"error":"not_found"}');
    WHEN 'ledger_totals' THEN RETURN ldc_finance_api.ledger_totals(p_body);
    WHEN 'submit_expense' THEN RETURN ldc_finance_api.submit_expense(person, p_body, p_correlation);
    WHEN 'decide_overrun' THEN RETURN ldc_finance_api.decide_overrun(person, p_body, p_correlation);
    WHEN 'create_category' THEN RETURN ldc_finance_api.create_category(person, p_body, p_correlation);
    WHEN 'create_budget' THEN RETURN ldc_finance_api.create_budget(person, p_body, p_correlation);
    WHEN 'allocate_budget' THEN RETURN ldc_finance_api.allocate_budget(person, p_body, p_correlation);
    WHEN 'revise_budget' THEN RETURN ldc_finance_api.revise_budget(person, p_body, p_correlation);
    WHEN 'issue_statement' THEN RETURN ldc_finance_api.issue_statement(person, p_body, p_correlation);
    WHEN 'request_export' THEN RETURN ldc_finance_api.request_export(person, p_body, p_correlation);
    WHEN 'export_file' THEN RETURN ldc_finance_api.export_file(person, p_body);
    WHEN 'categories' THEN
        RETURN coalesce((SELECT jsonb_agg(ldc_finance_api.category_view(financial_category_id)
                                          ORDER BY classification_label)
                         FROM ldc_finance.financial_category), '[]');
    WHEN 'budgets' THEN
        RETURN coalesce((SELECT jsonb_agg(ldc_finance_api.budget_view(annual_budget_id) ORDER BY period_start DESC)
                         FROM ldc_finance.annual_budget), '[]');
    WHEN 'budget' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'budget_id');
        RETURN coalesce(ldc_finance_api.budget_view(target), '{"error":"not_found"}');
    WHEN 'expense' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'movement_id');
        RETURN coalesce(ldc_finance_api.expense_view(target), '{"error":"not_found"}');
    WHEN 'statement' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'statement_id');
        RETURN coalesce(ldc_finance_api.statement_view(target), '{"error":"not_found"}');
    WHEN 'statements' THEN RETURN ldc_finance_api.statements(p_body);
    ELSE RETURN '{"error":"forbidden"}';
    END CASE;
END;
$$;

RESET ROLE;
