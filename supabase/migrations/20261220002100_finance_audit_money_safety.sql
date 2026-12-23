-- Task 013E audit corrections, step 1: money safety.
-- E-A03 duplicate economic receipts, E-A04 current verification at posting, E-A06 reconciled refunds,
-- E-A07 proof recheck at posting, E-A10 budget limits rechecked on revision and at posting.
-- Migrations 001-020 are unchanged; affected functions are replaced here. Facts stay insert-only.
-- Lock 1510 (receipt reference) is new and only taken by record_receipt, after the 1502 request lock.
SET LOCAL search_path = pg_catalog;
SET LOCAL ROLE ldc_finance_owner;

-- Audit E-A03: one actual payment is one receipt. The key ignores case and spaces in the reference.
CREATE FUNCTION ldc_finance_api.reference_key(p_reference text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT upper(regexp_replace(btrim(p_reference), '\s+', '', 'g'))
$$;

-- A bank reference identifies one transfer. Cash and manual references are not unique, so the same
-- payer, amount, reference and local day count as the same payment unless staff state why they differ.
CREATE FUNCTION ldc_finance_api.duplicate_receipt(p_method text, p_payer uuid, p_amount numeric, p_reference text,
    p_received timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_finance.payment_receipt r
        WHERE ldc_finance_api.reference_key(r.receipt_reference) = ldc_finance_api.reference_key(p_reference)
          AND ((p_method = 'bank_transfer' AND r.method = 'bank_transfer')
               OR (p_method <> 'bank_transfer' AND r.method = p_method AND r.payer_person_id = p_payer
                   AND r.received_amount = p_amount
                   AND ldc_finance_api.algiers_date(r.received_at) = ldc_finance_api.algiers_date(p_received))))
$$;

-- Audit E-A04/E-A07/E-A10: what an approval relies on is checked again at the moment of approval.
-- Returns an error code, or NULL when the movement may be recognized.
CREATE FUNCTION ldc_finance_api.posting_guard(p_movement uuid) RETURNS text
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE m ldc_finance.financial_movement%ROWTYPE;
DECLARE v_latest ldc_finance.payment_verification%ROWTYPE;
BEGIN
    SELECT * INTO m FROM ldc_finance.financial_movement WHERE financial_movement_id = p_movement;
    -- Receipt income: the verification that justified the submission must still be the latest finding,
    -- still positive, and must cover exactly the receipt's current allocations.
    IF m.receipt_source_id IS NOT NULL THEN
        SELECT * INTO v_latest FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id = m.receipt_source_id
        ORDER BY v.checked_at DESC, v.payment_verification_id DESC LIMIT 1;
        IF v_latest.finding IS DISTINCT FROM 'verified' OR v_latest.checked_at > m.submitted_at
           OR EXISTS (SELECT a.payment_allocation_id FROM ldc_finance.payment_allocation a
                      WHERE a.payment_receipt_id = m.receipt_source_id
                      EXCEPT SELECT va.payment_allocation_id FROM ldc_finance.verification_allocation va
                      WHERE va.payment_verification_id = v_latest.payment_verification_id)
           OR EXISTS (SELECT va.payment_allocation_id FROM ldc_finance.verification_allocation va
                      WHERE va.payment_verification_id = v_latest.payment_verification_id
                      EXCEPT SELECT a.payment_allocation_id FROM ldc_finance.payment_allocation a
                      WHERE a.payment_receipt_id = m.receipt_source_id) THEN
            RETURN 'verification_changed';
        END IF;
    END IF;
    -- Attached proof must still be cleared and available in D.
    IF EXISTS (SELECT 1 FROM ldc_finance.supporting_document s
               LEFT JOIN ldc_content.media_asset a ON a.media_asset_id = s.media_asset_id
               WHERE (s.financial_movement_id = p_movement
                      OR (m.receipt_source_id IS NOT NULL AND s.payment_receipt_id = m.receipt_source_id))
                 AND (a.media_asset_id IS NULL OR a.purpose IS DISTINCT FROM 'finance_proof'
                      OR a.clearance IS DISTINCT FROM 'cleared' OR a.withdrawn_at IS NOT NULL
                      OR a.soft_deleted_at IS NOT NULL OR a.purged_at IS NOT NULL)) THEN
        RETURN 'proof_required';
    END IF;
    -- Every limit this expense touches is evaluated with its current edition: what is already spent plus
    -- this expense may only exceed a limit when this expense holds an approved, still-current overrun there.
    IF EXISTS (
        WITH own AS (
            SELECT ca.annual_budget_id AS level_id, x.applied_amount::numeric AS amount
            FROM ldc_finance.expense_distribution x
            JOIN ldc_finance.category_allocation ca ON ca.category_allocation_id = x.category_allocation_id
            WHERE x.movement_id = p_movement
            UNION ALL SELECT x.category_allocation_id, x.applied_amount::numeric
            FROM ldc_finance.expense_distribution x WHERE x.movement_id = p_movement
            UNION ALL SELECT x.event_allocation_id, x.applied_amount::numeric
            FROM ldc_finance.expense_distribution x
            WHERE x.movement_id = p_movement AND x.event_allocation_id IS NOT NULL),
        levels AS (SELECT level_id, sum(amount) AS amount FROM own GROUP BY level_id)
        SELECT 1 FROM levels l
        WHERE ldc_finance_api.level_posted(l.level_id) + l.amount > ldc_finance_api.level_limit(l.level_id)
          AND NOT EXISTS (
              SELECT 1 FROM ldc_finance.overrun_request o
              JOIN ldc_finance.overrun_decision d ON d.overrun_request_id = o.overrun_request_id
              WHERE o.financial_movement_id = p_movement AND d.finding = 'approved'
                AND o.budget_revision_id = ldc_finance_api.level_revision(l.level_id))) THEN
        RETURN 'budget_exceeded';
    END IF;
    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.record_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.receipt.record.v1';
DECLARE payer uuid := ldc_finance_api.parse_uuid(p_body->>'payer_person_id');
DECLARE amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE method text := p_body->>'method';
DECLARE reference text := p_body->>'reference';
DECLARE v_distinct text := ldc_finance_api.clean_text(p_body->>'distinct_payment_reason');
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
       OR received IS NULL OR NOT isfinite(received) OR received > instant
       -- A stated difference is only meaningful for cash and manual references, never for a bank reference.
       OR (p_body->>'distinct_payment_reason' IS NOT NULL AND (v_distinct IS NULL OR method = 'bank_transfer')) THEN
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
    -- Audit E-A03: two retry keys never record the same actual payment twice. One lock per reference key
    -- serializes every recorder of that reference, so racing duplicates cannot both pass the check.
    PERFORM pg_advisory_xact_lock(1510, hashtext(ldc_finance_api.reference_key(reference)));
    IF ldc_finance_api.duplicate_receipt(method, payer, amount, reference, received)
       AND (method = 'bank_transfer' OR v_distinct IS NULL) THEN
        RETURN '{"error":"duplicate_receipt"}';
    END IF;

    receipt := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.receipt.recorded', 'payment_receipt', receipt,
        p_correlation, method || coalesce('; distinct payment: ' || v_distinct, ''), 'finance.record');
    INSERT INTO ldc_finance.payment_receipt(payment_receipt_id, received_amount, received_at, method,
        receipt_reference, recording_time, payer_person_id, recorder_actor_id)
    VALUES (receipt, amount, received, method, btrim(reference), instant, payer, actor_id);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, receipt);
    RETURN ldc_finance_api.receipt_view(receipt);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.decide_posting(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.posting.decide.v1';
DECLARE movement_id uuid := ldc_finance_api.parse_uuid(p_body->>'movement_id');
DECLARE decision text := p_body->>'decision';
DECLARE basis text := ldc_finance_api.clean_text(p_body->>'basis');
DECLARE expected bigint;
DECLARE m ldc_finance.financial_movement%ROWTYPE;
DECLARE c ldc_finance.financial_correction%ROWTYPE;
DECLARE decision_id uuid;
DECLARE posting uuid;
DECLARE actor_id uuid;
DECLARE instant timestamptz;
DECLARE v_original uuid;
DECLARE v_budget uuid;
DECLARE v_guard text;
BEGIN
    BEGIN
        expected := (p_body->>'expected_version')::bigint;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF request_key IS NULL OR movement_id IS NULL OR basis IS NULL OR expected IS NULL
       OR decision IS NULL OR decision NOT IN ('approved', 'rejected') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    IF ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.movement_view(movement_id);
    END IF;

    SELECT * INTO m FROM ldc_finance.financial_movement WHERE financial_movement_id = movement_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF m.receipt_source_id IS NOT NULL THEN
        PERFORM pg_advisory_xact_lock(1503, hashtext(m.receipt_source_id::text));
    END IF;
    PERFORM pg_advisory_xact_lock(1506, hashtext(movement_id::text));
    SELECT * INTO c FROM ldc_finance.financial_correction
    WHERE movement_id IN (reversal_movement_id, replacement_movement_id);
    IF c.financial_correction_id IS NOT NULL THEN
        PERFORM pg_advisory_xact_lock(1507, hashtext(c.original_posting_id::text));
        SELECT d.financial_movement_id INTO v_original FROM ldc_finance.ledger_posting l
        JOIN ldc_finance.posting_decision d ON d.posting_decision_id = l.posting_decision_id
        WHERE l.ledger_posting_id = c.original_posting_id;
    END IF;
    -- E4: an expense (or the original of a reversal) is charged to one plan. Its lock comes last.
    SELECT ca.annual_budget_id INTO v_budget FROM ldc_finance.expense_distribution x
    JOIN ldc_finance.category_allocation ca ON ca.category_allocation_id = x.category_allocation_id
    WHERE x.movement_id IN (m.financial_movement_id, v_original) LIMIT 1;
    IF v_budget IS NOT NULL THEN
        PERFORM pg_advisory_xact_lock(1508, hashtext(v_budget::text));
    END IF;

    -- Self-approval is denied across roles: originator, recorder, verifier, executor or beneficiary.
    IF ldc_finance_api.person_of(m.originator_actor_id) = p_actor
       OR EXISTS (SELECT 1 FROM ldc_finance.payment_receipt r WHERE r.payment_receipt_id = m.receipt_source_id
                  AND (r.payer_person_id = p_actor OR ldc_finance_api.person_of(r.recorder_actor_id) = p_actor))
       OR EXISTS (SELECT 1 FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id = m.receipt_source_id
                  AND ldc_finance_api.person_of(v.verifier_actor_id) = p_actor)
       OR EXISTS (SELECT 1 FROM ldc_finance.refund_execution e
                  JOIN ldc_finance.refund_decision d ON d.refund_decision_id = e.refund_decision_id
                  JOIN ldc_finance.refund_review rv ON rv.refund_review_id = d.refund_review_id
                  WHERE e.refund_execution_id = m.refund_execution_source_id
                    AND ldc_finance_api.debtor(rv.obligation_id) = p_actor) THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    -- Stale or already decided versions conflict; each effect is posted at most once.
    IF m.submitted_at IS NULL OR m.submission_version <> expected
       OR EXISTS (SELECT 1 FROM ldc_finance.posting_decision d WHERE d.financial_movement_id = movement_id)
       OR (m.receipt_source_id IS NOT NULL AND EXISTS (
           SELECT 1 FROM ldc_finance.financial_movement newer WHERE newer.receipt_source_id = m.receipt_source_id
             AND newer.submission_version > m.submission_version)) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    -- A replacement posts only after its reversal, so an incomplete correction never double counts.
    IF decision = 'approved' AND c.replacement_movement_id = movement_id AND NOT EXISTS (
           SELECT 1 FROM ldc_finance.posting_decision d
           WHERE d.financial_movement_id = c.reversal_movement_id AND d.decision = 'approved') THEN
        RETURN '{"error":"conflict"}';
    END IF;

    -- E4: ordinary approval never substitutes for an overrun approval on a still-current limit.
    IF decision = 'approved' AND NOT ldc_finance_api.overruns_cleared(m.financial_movement_id) THEN
        RETURN '{"error":"overrun_unapproved"}';
    END IF;

    -- Audit E-A04/E-A07/E-A10: the verification, proof and limits an approval relies on are rechecked
    -- here, under the receipt, movement and plan locks taken above.
    IF decision = 'approved' THEN
        v_guard := ldc_finance_api.posting_guard(m.financial_movement_id);
        IF v_guard IS NOT NULL THEN RETURN jsonb_build_object('error', v_guard); END IF;
    END IF;

    decision_id := gen_random_uuid();
    instant := clock_timestamp();
    actor_id := ldc_service.write_audit(p_actor, 'finance.posting.' || decision, 'posting_decision', decision_id,
        p_correlation, basis, 'finance.validate');
    INSERT INTO ldc_finance.posting_decision(posting_decision_id, decision, decided_at, basis,
        discrepancy_disposition, financial_movement_id, approver_actor_id)
    VALUES (decision_id, decision, instant, basis, CASE WHEN decision = 'rejected' THEN 'open' END,
        movement_id, actor_id);
    IF decision = 'approved' THEN
        posting := gen_random_uuid();
        -- Recognized in its own local posting period, independent of the economic date.
        INSERT INTO ldc_finance.ledger_posting(ledger_posting_id, posted_at, accounting_date, posting_decision_id)
        VALUES (posting, instant, ldc_finance_api.algiers_date(instant), decision_id);
        -- E4: reserved shares become spend once; an approved reversal gives the original's spend back.
        INSERT INTO ldc_finance.posting_budget_use(ledger_posting_id, expense_distribution_id, recognized_amount)
        SELECT posting, x.expense_distribution_id, x.applied_amount FROM ldc_finance.expense_distribution x
        WHERE x.movement_id = m.financial_movement_id;
        IF c.reversal_movement_id = m.financial_movement_id THEN
            INSERT INTO ldc_finance.posting_budget_use(ledger_posting_id, expense_distribution_id, recognized_amount)
            SELECT posting, x.expense_distribution_id, -x.applied_amount FROM ldc_finance.expense_distribution x
            WHERE x.movement_id = v_original;
        END IF;
        PERFORM ldc_service.record_finance_event('ledger.posted', posting, movement_id, instant, p_correlation);
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, decision_id);
    RETURN ldc_finance_api.movement_view(movement_id);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.decide_refund(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.refund.decide.v1';
DECLARE review_id uuid := ldc_finance_api.parse_uuid(p_body->>'review_id');
DECLARE decision text := p_body->>'decision';
DECLARE reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE requested jsonb := p_body->'shares';
DECLARE r ldc_finance.refund_review%ROWTYPE;
DECLARE decision_id uuid;
DECLARE total numeric;
DECLARE actor_id uuid;
DECLARE instant timestamptz;
DECLARE v_receipt uuid;
BEGIN
    IF request_key IS NULL OR review_id IS NULL OR reason IS NULL OR decision IS NULL
       OR decision NOT IN ('authorized', 'declined')
       OR (decision = 'authorized' AND NOT ldc_finance_api.valid_id_amounts(requested, 'portion_id'))
       OR (decision = 'declined' AND requested IS NOT NULL AND requested <> '[]'::jsonb) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    IF ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.refund_review_view(review_id);
    END IF;
    -- Audit E-A06: lock the reviewed money's receipts first (same order as verification: 1503 then 1505).
    FOR v_receipt IN SELECT DISTINCT a.payment_receipt_id FROM ldc_finance.refund_reviewed_portion p
                     JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p.original_allocation_id
                     WHERE p.refund_review_id = review_id ORDER BY 1 LOOP
        PERFORM pg_advisory_xact_lock(1503, hashtext(v_receipt::text));
    END LOOP;
    PERFORM pg_advisory_xact_lock(1505, hashtext(review_id::text));
    SELECT * INTO r FROM ldc_finance.refund_review WHERE refund_review_id = review_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    -- The reviewer and the beneficiary never decide their own case.
    IF ldc_finance_api.review_opener(review_id) = p_actor OR ldc_finance_api.debtor(r.obligation_id) = p_actor THEN
        RETURN '{"error":"forbidden"}';
    END IF;

    IF decision = 'authorized' THEN
        -- Shares must name this review's portions; another review's shares are never usable.
        IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
                   WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.refund_reviewed_portion p
                                     WHERE p.refund_reviewed_portion_id = s.id AND p.refund_review_id = review_id)) THEN
            RETURN '{"error":"not_found"}';
        END IF;
        IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
                   JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
                   WHERE s.amount > p.reviewed_amount - ldc_finance_api.authorized_on(p.refund_reviewed_portion_id)) THEN
            RETURN '{"error":"refund_exceeded"}';
        END IF;
        -- Audit E-A06: only money the treasury has verified, and still verifies now, can be refunded.
        IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
                   JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
                   WHERE NOT ldc_finance_api.allocation_verified(p.original_allocation_id)) THEN
            RETURN '{"error":"unreconciled_funds"}';
        END IF;
        SELECT sum(s.amount) INTO total FROM ldc_finance_api.id_amounts(requested, 'portion_id') s;
    ELSE
        requested := '[]';
    END IF;

    decision_id := gen_random_uuid();
    instant := clock_timestamp();
    actor_id := ldc_service.write_audit(p_actor, 'finance.refund.' || decision, 'refund_decision', decision_id,
        p_correlation, reason, 'finance.validate');
    INSERT INTO ldc_finance.refund_decision(refund_decision_id, decided_at, decision, authorized_amount, reason,
        refund_review_id, authorizer_actor_id)
    VALUES (decision_id, instant, decision, total, reason, review_id, actor_id);
    INSERT INTO ldc_finance.refund_authorized_share(refund_decision_id, reviewed_portion_id, authorized_share)
    SELECT decision_id, s.id, s.amount FROM ldc_finance_api.id_amounts(requested, 'portion_id') s;
    PERFORM ldc_service.record_finance_event('refund.decided', decision_id, review_id, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, decision_id);
    RETURN ldc_finance_api.refund_review_view(review_id);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.execute_refund(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.refund.execute.v1';
DECLARE decision_id uuid := ldc_finance_api.parse_uuid(p_body->>'decision_id');
DECLARE method text := p_body->>'method';
DECLARE evidence text := ldc_finance_api.clean_text(p_body->>'payout_evidence');
DECLARE requested jsonb := p_body->'shares';
DECLARE d ldc_finance.refund_decision%ROWTYPE;
DECLARE returned timestamptz;
DECLARE execution uuid;
DECLARE total numeric;
DECLARE actor_id uuid;
DECLARE instant timestamptz := clock_timestamp();
DECLARE v_receipt uuid;
BEGIN
    BEGIN
        returned := (p_body->>'returned_at')::timestamptz;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF request_key IS NULL OR decision_id IS NULL OR evidence IS NULL OR method IS NULL
       OR method NOT IN ('cash', 'bank_transfer', 'other_manual')
       OR returned IS NULL OR NOT isfinite(returned) OR returned > instant
       OR NOT ldc_finance_api.valid_id_amounts(requested, 'portion_id') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    execution := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF execution IS NOT NULL THEN
        RETURN ldc_finance_api.refund_review_view((
            SELECT d2.refund_review_id FROM ldc_finance.refund_decision d2
            JOIN ldc_finance.refund_execution e ON e.refund_decision_id = d2.refund_decision_id
            WHERE e.refund_execution_id = execution));
    END IF;

    SELECT * INTO d FROM ldc_finance.refund_decision WHERE refund_decision_id = decision_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    -- Audit E-A06: lock the reviewed money's receipts first (same order as verification: 1503 then 1505).
    FOR v_receipt IN SELECT DISTINCT a.payment_receipt_id FROM ldc_finance.refund_reviewed_portion p
                     JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p.original_allocation_id
                     WHERE p.refund_review_id = d.refund_review_id ORDER BY 1 LOOP
        PERFORM pg_advisory_xact_lock(1503, hashtext(v_receipt::text));
    END LOOP;
    PERFORM pg_advisory_xact_lock(1505, hashtext(d.refund_review_id::text));
    -- The authorizer never pays, and nobody pays themselves.
    IF ldc_finance_api.person_of(d.authorizer_actor_id) = p_actor
       OR ldc_finance_api.debtor((SELECT obligation_id FROM ldc_finance.refund_review
                                  WHERE refund_review_id = d.refund_review_id)) = p_actor THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    IF d.decision <> 'authorized' OR returned < d.decided_at THEN RETURN '{"error":"conflict"}'; END IF;

    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
               WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.refund_authorized_share a
                                 WHERE a.refund_decision_id = decision_id AND a.reviewed_portion_id = s.id)) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    -- Cumulative payouts never exceed what this decision authorized for each original portion.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
               JOIN ldc_finance.refund_authorized_share a
                 ON a.refund_decision_id = decision_id AND a.reviewed_portion_id = s.id
               WHERE s.amount > a.authorized_share - ldc_finance_api.returned_on(s.id, decision_id)) THEN
        RETURN '{"error":"refund_exceeded"}';
    END IF;
    -- Audit E-A06: only money the treasury has verified, and still verifies now, can be refunded.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
               JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
               WHERE NOT ldc_finance_api.allocation_verified(p.original_allocation_id)) THEN
        RETURN '{"error":"unreconciled_funds"}';
    END IF;
    SELECT sum(s.amount) INTO total FROM ldc_finance_api.id_amounts(requested, 'portion_id') s;

    execution := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.refund.executed', 'refund_execution', execution,
        p_correlation, method, 'finance.refund_execute');
    INSERT INTO ldc_finance.refund_execution(refund_execution_id, returned_amount, returned_at, payout_evidence,
        return_method, refund_decision_id, executor_actor_id)
    VALUES (execution, total, returned, evidence, method, decision_id, actor_id);
    INSERT INTO ldc_finance.refund_execution_share(refund_execution_id, reviewed_portion_id, returned_share)
    SELECT execution, s.id, s.amount FROM ldc_finance_api.id_amounts(requested, 'portion_id') s;
    INSERT INTO ldc_finance.financial_movement(financial_movement_id, direction, nature, amount, description,
        effective_date, review_standing, refund_execution_source_id, originator_actor_id, submitted_at,
        submission_version)
    VALUES (gen_random_uuid(), 'expense', 'refund', total, 'Refund payout', ldc_finance_api.algiers_date(returned),
        'submitted', execution, actor_id, instant, 1);
    PERFORM ldc_service.record_finance_event('refund.executed', execution, d.refund_review_id, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, execution);
    RETURN ldc_finance_api.refund_review_view(d.refund_review_id);
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.revise_budget(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.budget.revise.v1';
DECLARE v_level uuid := ldc_finance_api.parse_uuid(p_body->>'level_id');
DECLARE v_limit numeric := ldc_finance_api.parse_dzd(p_body->>'limit');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_budget uuid;
DECLARE v_parent uuid;
DECLARE v_kind text;
DECLARE v_actor uuid;
BEGIN
    IF v_key IS NULL OR v_level IS NULL OR v_reason IS NULL OR v_limit IS NULL OR v_limit <= 0 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    IF ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.budget_view(ldc_finance_api.level_budget(v_level));
    END IF;
    v_budget := ldc_finance_api.level_budget(v_level);
    IF v_budget IS NULL THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1508, hashtext(v_budget::text));
    SELECT CASE WHEN v_level = v_budget THEN 'budget'
                WHEN EXISTS (SELECT 1 FROM ldc_finance.category_allocation WHERE category_allocation_id = v_level)
                THEN 'category' ELSE 'event' END INTO v_kind;
    v_parent := CASE v_kind WHEN 'category' THEN v_budget
                            WHEN 'event' THEN (SELECT category_allocation_id FROM ldc_finance.event_allocation
                                               WHERE event_allocation_id = v_level) END;
    -- Audit E-A10: an edit made from an outdated view of the level is refused.
    IF p_body->>'expected_revisions' IS NOT NULL AND (p_body->>'expected_revisions' !~ '^[0-9]{1,6}$'
       OR (p_body->>'expected_revisions')::integer <> (
           SELECT count(*) FROM ldc_finance.budget_revision r
           WHERE v_level IN (r.annual_budget_id, r.category_allocation_id, r.event_allocation_id))) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    -- Audit E-A10: a reduction never goes below what is already reserved or spent at this level.
    IF v_limit < ldc_finance_api.level_limit(v_level)
       AND v_limit < ldc_finance_api.level_committed(v_level) + ldc_finance_api.level_posted(v_level) THEN
        RETURN '{"error":"budget_exceeded"}';
    END IF;
    IF v_limit < ldc_finance_api.level_distributed(v_level)
       OR (v_parent IS NOT NULL AND ldc_finance_api.level_distributed(v_parent) - ldc_finance_api.level_limit(v_level)
                                    + v_limit > ldc_finance_api.level_limit(v_parent)) THEN
        RETURN '{"error":"budget_exceeded"}';
    END IF;
    v_actor := ldc_service.write_audit(p_actor, 'finance.budget.revised', 'budget_level', v_level, p_correlation,
        v_reason, 'finance.budget');
    PERFORM ldc_finance_api.add_revision(v_actor, v_level, v_kind, v_limit, v_reason);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_level);
    RETURN ldc_finance_api.budget_view(v_budget);
END;
$$;

RESET ROLE;
