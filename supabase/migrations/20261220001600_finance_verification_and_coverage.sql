-- Task 013E.2. Treasury verification of receipts and the coverage contract for modules A and B.
-- Posting approval, waivers, refunds and reconciliation holds stay with later finance milestones.
SET LOCAL search_path = pg_catalog;

-- 1. Verification evidence is insert-only, like every other finance fact.
GRANT INSERT ON ldc_finance.payment_verification, ldc_finance.verification_allocation TO ldc_finance_owner;
GRANT SELECT ON ldc_finance.verification_allocation TO ldc_finance_owner;
GRANT SELECT (refund_review_id, obligation_id) ON ldc_finance.refund_review TO ldc_finance_owner;
CREATE POLICY finance_api_insert ON ldc_finance.payment_verification FOR INSERT TO ldc_finance_owner WITH CHECK (true);
CREATE POLICY finance_api_insert ON ldc_finance.verification_allocation FOR INSERT TO ldc_finance_owner WITH CHECK (true);
CREATE POLICY finance_api_select ON ldc_finance.verification_allocation FOR SELECT TO ldc_finance_owner USING (true);
CREATE POLICY finance_api_select ON ldc_finance.refund_review FOR SELECT TO ldc_finance_owner USING (true);

-- 2. A reference-only payment.verified intent, committed with the verification (shared outbox).
SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_payment_verification(
    p_verification uuid, p_receipt uuid, p_instant timestamptz, p_correlation uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    VALUES (gen_random_uuid(), 'finance', 'payment.verified', p_verification::text, p_instant, 'pending',
        jsonb_build_object('version', 1, 'kind', 'payment.verified', 'producer', 'finance',
            'effect_id', p_verification, 'resource_id', p_receipt, 'occurred_at', p_instant,
            'correlation_id', p_correlation)::text)
$$;
REVOKE ALL ON FUNCTION ldc_service.record_payment_verification(uuid, uuid, timestamptz, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_payment_verification(uuid, uuid, timestamptz, uuid)
    TO ldc_finance_owner;
RESET ROLE;

SET LOCAL ROLE ldc_finance_owner;

-- 3. Verified coverage, with the same rule the actor projection already uses for dues_satisfied:
-- an effective allocation counts only when the latest verification of its receipt checked after the
-- allocation is 'verified' and names that allocation, the receipt is not over-allocated, and the
-- receipt has no correction. Unverified, rejected and stale allocations count zero (BR-FIN-001).
CREATE FUNCTION ldc_finance_api.verified_to(p_obligation uuid, p_instant timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0)
    FROM ldc_finance.payment_allocation a
    JOIN ldc_finance.payment_receipt r ON r.payment_receipt_id = a.payment_receipt_id
    WHERE a.obligation_id = p_obligation AND r.payer_person_id = ldc_finance_api.debtor(p_obligation)
      AND a.allocation_standing = 'effective' AND a.assigned_at <= p_instant
      AND (SELECT sum(part.allocated_amount::numeric) FROM ldc_finance.payment_allocation part
           WHERE part.payment_receipt_id = r.payment_receipt_id AND part.assigned_at <= p_instant
             AND part.allocation_standing = 'effective') <= r.received_amount
      AND NOT EXISTS (
          SELECT 1 FROM ldc_finance.payment_allocation corrected
          WHERE corrected.adjusted_allocation_id = a.payment_allocation_id
             OR (corrected.payment_receipt_id = r.payment_receipt_id AND corrected.adjusted_allocation_id IS NOT NULL))
      AND coalesce((
          SELECT v.finding = 'verified' AND EXISTS (
                 SELECT 1 FROM ldc_finance.verification_allocation v_a
                 WHERE v_a.payment_verification_id = v.payment_verification_id
                   AND v_a.payment_allocation_id = a.payment_allocation_id)
          FROM ldc_finance.payment_verification v
          WHERE v.payment_receipt_id = r.payment_receipt_id
            AND v.checked_at >= a.assigned_at AND v.checked_at <= p_instant
          ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1), false)
$$;

-- The A/B contract. 'unavailable' while a refund review or an allocation correction is open,
-- because those cases need controlled review (D037), never an automatic answer.
CREATE FUNCTION ldc_finance_api.coverage_view(p_obligation uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE o ldc_finance.financial_obligation%ROWTYPE;
DECLARE instant timestamptz := statement_timestamp();
DECLARE verified numeric;
DECLARE relief numeric;
DECLARE remaining numeric;
BEGIN
    SELECT * INTO o FROM ldc_finance.financial_obligation WHERE financial_obligation_id = p_obligation;
    IF NOT FOUND THEN RETURN '{"status":"unavailable"}'; END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.refund_review r WHERE r.obligation_id = p_obligation)
       OR EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a
                  WHERE a.obligation_id = p_obligation AND a.adjusted_allocation_id IS NOT NULL) THEN
        RETURN '{"status":"unavailable"}';
    END IF;
    verified := ldc_finance_api.verified_to(p_obligation, instant);
    relief := ldc_finance_api.approved_relief(p_obligation);
    remaining := greatest(o.assessed_amount - verified - relief, 0);
    RETURN jsonb_build_object(
        'status', CASE WHEN remaining = 0 THEN 'satisfied' ELSE 'unsatisfied' END,
        'obligation_id', o.financial_obligation_id,
        -- Finance facts are append-only, so this count only grows when coverage evidence changes.
        'source_version', (SELECT count(*) FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id IN (
                  SELECT a.payment_receipt_id FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation))
            + (SELECT count(*) FROM ldc_finance.waiver_decision w JOIN ldc_finance.waiver_proposal p
                  ON p.waiver_proposal_id = w.waiver_proposal_id WHERE p.obligation_id = p_obligation),
        'as_of', instant,
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'verified', ldc_finance_api.money(verified),
        'approved_relief', ldc_finance_api.money(relief),
        'remaining', ldc_finance_api.money(remaining));
END;
$$;

-- Staff and student views now also show verified money and the coverage status.
CREATE OR REPLACE FUNCTION ldc_finance_api.obligation_view(p_obligation uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', o.financial_obligation_id,
        'source_kind', CASE WHEN o.annual_membership_id IS NOT NULL THEN 'annual_dues' ELSE 'event' END,
        'source_id', coalesce(o.annual_membership_id, o.event_registration_id),
        'person_id', ldc_finance_api.debtor(o.financial_obligation_id),
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'assessed_at', o.assessed_at,
        'allocated', ldc_finance_api.money(t.allocated),
        'verified', t.c->>'verified',
        'approved_relief', ldc_finance_api.money(t.relief),
        'outstanding', ldc_finance_api.money(greatest(o.assessed_amount - t.allocated - t.relief, 0)),
        'coverage_status', t.c->>'status')
    FROM ldc_finance.financial_obligation o
    CROSS JOIN LATERAL (SELECT ldc_finance_api.allocated_to(o.financial_obligation_id) AS allocated,
                               ldc_finance_api.approved_relief(o.financial_obligation_id) AS relief,
                               ldc_finance_api.coverage_view(o.financial_obligation_id) AS c) t
    WHERE o.financial_obligation_id = p_obligation
$$;

-- E checks that the source belongs to the stated person before it discloses any amount.
CREATE FUNCTION ldc_finance_api.coverage(p_body jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE kind text := p_body->>'source_kind';
DECLARE source uuid := ldc_finance_api.parse_uuid(p_body->>'source_id');
DECLARE person uuid := ldc_finance_api.parse_uuid(p_body->>'person_id');
DECLARE obligation uuid;
BEGIN
    IF source IS NULL OR person IS NULL OR kind IS NULL OR kind NOT IN ('annual_dues', 'event') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    SELECT financial_obligation_id INTO obligation FROM ldc_finance.financial_obligation
    WHERE (kind = 'annual_dues' AND annual_membership_id = source)
       OR (kind = 'event' AND event_registration_id = source);
    IF NOT FOUND THEN RETURN '{"status":"unavailable"}'; END IF;
    IF ldc_finance_api.debtor(obligation) IS DISTINCT FROM person THEN RETURN '{"status":"denied"}'; END IF;
    RETURN ldc_finance_api.coverage_view(obligation);
END;
$$;

-- FR-FIN-006. The treasurer checks amount, method, evidence and the exact current distribution.
-- Recording a verification never implies posting approval (D014).
CREATE FUNCTION ldc_finance_api.verify_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.receipt.verify.v1';
DECLARE receipt_id uuid := ldc_finance_api.parse_uuid(p_body->>'receipt_id');
DECLARE finding text := p_body->>'finding';
DECLARE assessment text := p_body->>'evidence_assessment';
DECLARE reason text := nullif(btrim(p_body->>'discrepancy_reason'), '');
DECLARE reviewed jsonb := p_body->'allocation_ids';
DECLARE receipt_row ldc_finance.payment_receipt%ROWTYPE;
DECLARE part record;
DECLARE replayed uuid;
DECLARE actor_id uuid;
DECLARE verification uuid;
DECLARE instant timestamptz;
BEGIN
    IF request_key IS NULL OR receipt_id IS NULL OR finding IS NULL OR finding NOT IN ('verified', 'rejected')
       OR assessment IS NULL OR length(btrim(assessment)) NOT BETWEEN 1 AND 2000
       OR (finding = 'rejected' AND reason IS NULL) OR length(reason) > 2000
       OR jsonb_typeof(reviewed) IS DISTINCT FROM 'array' OR jsonb_array_length(reviewed) > 50
       OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(reviewed) e WHERE ldc_finance_api.parse_uuid(e) IS NULL) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;

    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    replayed := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF replayed IS NOT NULL THEN RETURN ldc_finance_api.receipt_view(receipt_id); END IF;

    -- Same lock order as allocation: the receipt, then its obligations by stable ID.
    PERFORM pg_advisory_xact_lock(1503, hashtext(receipt_id::text));
    FOR part IN SELECT DISTINCT obligation_id FROM ldc_finance.payment_allocation
                WHERE payment_receipt_id = receipt_id ORDER BY obligation_id LOOP
        PERFORM pg_advisory_xact_lock(1504, hashtext(part.obligation_id::text));
    END LOOP;
    SELECT * INTO receipt_row FROM ldc_finance.payment_receipt WHERE payment_receipt_id = receipt_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    -- Nobody verifies their own payment.
    IF receipt_row.payer_person_id = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    -- The verifier must have reviewed exactly the current distribution; otherwise reload (409).
    IF (SELECT coalesce(array_agg(DISTINCT e::uuid ORDER BY e::uuid), '{}')
        FROM jsonb_array_elements_text(reviewed) e)
       IS DISTINCT FROM
       (SELECT coalesce(array_agg(a.payment_allocation_id ORDER BY a.payment_allocation_id), '{}')
        FROM ldc_finance.payment_allocation a
        WHERE a.payment_receipt_id = receipt_id AND a.allocation_standing = 'effective') THEN
        RETURN '{"error":"conflict"}';
    END IF;

    verification := gen_random_uuid();
    instant := clock_timestamp();
    actor_id := ldc_service.write_audit(p_actor, 'finance.receipt.' || finding, 'payment_verification',
        verification, p_correlation, reason, 'finance.verify');
    INSERT INTO ldc_finance.payment_verification(payment_verification_id, checked_at, finding,
        evidence_assessment, discrepancy_reason, payment_receipt_id, verifier_actor_id)
    VALUES (verification, instant, finding, btrim(assessment), reason, receipt_id, actor_id);
    INSERT INTO ldc_finance.verification_allocation(payment_verification_id, payment_allocation_id)
    SELECT verification, a.payment_allocation_id FROM ldc_finance.payment_allocation a
    WHERE a.payment_receipt_id = receipt_id AND a.allocation_standing = 'effective';
    IF finding = 'verified' THEN
        PERFORM ldc_service.record_payment_verification(verification, receipt_id, instant, p_correlation);
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, verification);
    RETURN ldc_finance_api.receipt_view(receipt_id);
END;
$$;

-- 4. The entry point gains 'verify_receipt' (finance.verify, AAL2) and 'coverage' (for A and B).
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

    IF p_operation IN ('record_receipt', 'allocate_receipt', 'verify_receipt', 'receipt', 'obligation',
                       'person_obligations') THEN
        staff := aal = 'aal2' AND EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') g
            WHERE (g->>'permission', g->>'operation', g->>'scope') IN (
                ('finance.record', 'record', 'payment_receipt'),
                ('finance.allocate', 'allocate', 'payment_receipt'),
                ('finance.verify', 'verify', 'payment_receipt'))
              AND (p_operation <> 'record_receipt' OR g->>'permission' = 'finance.record')
              AND (p_operation <> 'allocate_receipt' OR g->>'permission' = 'finance.allocate')
              AND (p_operation <> 'verify_receipt' OR g->>'permission' = 'finance.verify'));
        IF NOT staff THEN RETURN '{"error":"forbidden"}'; END IF;
    END IF;

    CASE p_operation
    WHEN 'assess_obligation' THEN RETURN ldc_finance_api.assess(person, p_body, p_correlation);
    WHEN 'coverage' THEN RETURN ldc_finance_api.coverage(p_body);
    WHEN 'record_receipt' THEN RETURN ldc_finance_api.record_receipt(person, p_body, p_correlation);
    WHEN 'allocate_receipt' THEN RETURN ldc_finance_api.allocate_receipt(person, p_body, p_correlation);
    WHEN 'verify_receipt' THEN RETURN ldc_finance_api.verify_receipt(person, p_body, p_correlation);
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
RESET ROLE;
