-- Task 013E audit corrections, round 2, step A (independent verification of PR 70).
-- E-A06 refunds stand on a recorded, still-current treasury reconciliation at authorization and at payout.
-- E-A05/E-A08 a refund payout reduces only the allocation it came from, never another receipt's credit.
-- E-A01 two conflicting closures of one fee edition can no longer both report success.
-- E-A10 a budget edit must name the revision count it was made from.
-- E-A11 a rejected replacement expense frees its correction for one resubmission at a time.
-- E-A02 a new event debt needs a hold that has a payment deadline and existed at the assessment instant.
-- Migrations 001-024 and 030-032 are unchanged. No new table, grant or lock is added.
-- Still disabled until the owners approve them: returning wholly unmatched money (Q50), review deadlines,
-- pauses and escalation (Q49/Q52), and handling money that arrives after a case was decided.
SET LOCAL search_path = pg_catalog;

-- 1. E-A11: the replacement link of a correction is filled once (023). It may move again only away from a
-- replacement whose posting was rejected, so a rejected replacement never blocks the correction for good.
-- The rejected movement and its rejection stay as they are, and the move is audited.
CREATE POLICY finance_api_relink_rejected_replacement ON ldc_finance.financial_correction
    FOR UPDATE TO ldc_finance_owner
    USING (replacement_movement_id IS NOT NULL AND EXISTS (
               SELECT 1 FROM ldc_finance.posting_decision d
               WHERE d.financial_movement_id = replacement_movement_id AND d.decision = 'rejected'))
    WITH CHECK (replacement_movement_id IS NOT NULL);

SET LOCAL ROLE ldc_finance_owner;

-- 2. E-A05/E-A08: money paid back from one allocation by refund payouts, at an instant.
CREATE FUNCTION ldc_finance_api.returned_from(p_allocation uuid, p_at timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(s.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share s
    JOIN ldc_finance.refund_execution e ON e.refund_execution_id = s.refund_execution_id
    JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.reviewed_portion_id
    WHERE p.original_allocation_id = p_allocation AND e.returned_at <= p_at
$$;

-- Verified money still credited to an obligation: each verified live allocation counts minus what was paid
-- back from that same allocation. A return from one receipt never consumes another receipt's verified credit,
-- and a return from money that is no longer verified removes nothing more.
CREATE FUNCTION ldc_finance_api.verified_net_to(p_obligation uuid, p_instant timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(greatest(a.allocated_amount::numeric
                                 - ldc_finance_api.returned_from(a.payment_allocation_id, p_instant), 0)), 0)
    FROM ldc_finance.payment_allocation a
    JOIN ldc_finance.payment_receipt r ON r.payment_receipt_id = a.payment_receipt_id
    WHERE a.obligation_id = p_obligation AND r.payer_person_id = ldc_finance_api.debtor(p_obligation)
      AND ldc_finance_api.allocation_live(a.payment_allocation_id, p_instant)
      AND (SELECT sum(part.allocated_amount::numeric) FROM ldc_finance.payment_allocation part
           WHERE part.payment_receipt_id = r.payment_receipt_id
             AND ldc_finance_api.allocation_live(part.payment_allocation_id, p_instant)) <= r.received_amount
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

-- 3. E-A06: the treasury reconciliation a refund of this allocation stands on (D037). It is the latest
-- 'allocated' reconciliation that names the allocation. It counts only while the allocation is verified, no
-- verification of its receipt is newer than it, and every allocation it examined is still live. Otherwise the
-- money has no basis and cannot be authorized or paid back.
CREATE FUNCTION ldc_finance_api.refund_basis(p_allocation uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT c.receipt_reconciliation_id
    FROM (SELECT c.* FROM ldc_finance.receipt_reconciliation c
          JOIN ldc_finance.reconciliation_allocation x ON x.receipt_reconciliation_id = c.receipt_reconciliation_id
          WHERE x.payment_allocation_id = p_allocation AND c.fund_status = 'allocated'
          ORDER BY c.reviewed_at DESC, c.receipt_reconciliation_id DESC LIMIT 1) c
    WHERE ldc_finance_api.allocation_verified(p_allocation)
      AND c.reviewed_at >= (SELECT max(v.checked_at) FROM ldc_finance.payment_verification v
                            WHERE v.payment_receipt_id = c.payment_receipt_id)
      AND NOT EXISTS (SELECT 1 FROM ldc_finance.reconciliation_allocation y
                      WHERE y.receipt_reconciliation_id = c.receipt_reconciliation_id
                        AND NOT ldc_finance_api.allocation_live(y.payment_allocation_id))
$$;

-- 4. E-A06: refund authorization and payout.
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
        -- Audit E-A06 (round 2): each portion stands on a recorded treasury reconciliation that is still
        -- current (verification alone is not enough), and the authorizer is not the one who recorded it.
        IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
                   JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
                   WHERE ldc_finance_api.refund_basis(p.original_allocation_id) IS NULL) THEN
            RETURN '{"error":"unreconciled_funds"}';
        END IF;
        IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
                   JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
                   JOIN ldc_finance.receipt_reconciliation c
                     ON c.receipt_reconciliation_id = ldc_finance_api.refund_basis(p.original_allocation_id)
                   WHERE ldc_finance_api.person_of(c.reconciler_actor_id) = p_actor) THEN
            RETURN '{"error":"forbidden"}';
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
    -- Audit E-A06 (round 2): the reconciliation each portion stood on when the decision was made must still
    -- be the current basis. New verification or reconciliation evidence after the decision needs a new decision.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
               JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.id
               LEFT JOIN ldc_finance.receipt_reconciliation c
                 ON c.receipt_reconciliation_id = ldc_finance_api.refund_basis(p.original_allocation_id)
               WHERE c.receipt_reconciliation_id IS NULL OR c.reviewed_at > d.decided_at) THEN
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

CREATE OR REPLACE FUNCTION ldc_finance_api.refund_review_view(p_review uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH portions AS (
        SELECT p.*, ldc_finance_api.authorized_on(p.refund_reviewed_portion_id) AS authorized,
               ldc_finance_api.returned_on(p.refund_reviewed_portion_id, NULL) AS returned
        FROM ldc_finance.refund_reviewed_portion p WHERE p.refund_review_id = p_review
    ), totals AS (
        SELECT coalesce(sum(authorized), 0) AS authorized, coalesce(sum(returned), 0) AS returned FROM portions
    )
    SELECT jsonb_build_object(
        'id', r.refund_review_id,
        'obligation_id', r.obligation_id,
        'cause', r.review_cause,
        'basis', r.review_basis,
        'expired_reservation_id', r.expired_reservation_id,
        'opened_at', r.opened_at,
        'amount_under_review', ldc_finance_api.money((SELECT coalesce(sum(p.reviewed_amount), 0) FROM portions p)),
        'evidence_version', 1 + (SELECT count(*) FROM ldc_shared.audit_event e
                                 WHERE e.action = 'finance.refund_review.evidence_appended'
                                   AND e.subject_description::jsonb->>'id' = r.refund_review_id::text),
        'open', ldc_finance_api.review_open_at(r.refund_review_id, clock_timestamp()),
        'authorized', ldc_finance_api.money(t.authorized),
        'returned', ldc_finance_api.money(t.returned),
        'status', CASE
            WHEN NOT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d WHERE d.refund_review_id = r.refund_review_id)
                THEN 'under_review'
            WHEN t.authorized = 0 THEN 'declined'
            WHEN t.returned = 0 THEN 'authorized'
            WHEN t.returned < t.authorized THEN 'partially_paid'
            ELSE 'paid' END,
        'portions', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', p.refund_reviewed_portion_id,
                'allocation_id', p.original_allocation_id, 'amount', ldc_finance_api.money(p.reviewed_amount),
                'verified', ldc_finance_api.allocation_verified(p.original_allocation_id),
                'reconciliation_id', ldc_finance_api.refund_basis(p.original_allocation_id),
                'authorized', ldc_finance_api.money(p.authorized), 'returned', ldc_finance_api.money(p.returned))
                ORDER BY p.original_allocation_id)
            FROM portions p), '[]'),
        'decisions', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', d.refund_decision_id, 'decision', d.decision,
                'authorized_amount', CASE WHEN d.authorized_amount IS NOT NULL
                                          THEN ldc_finance_api.money(d.authorized_amount) END,
                'reason', d.reason, 'decided_at', d.decided_at,
                'executions', coalesce((
                    SELECT jsonb_agg(jsonb_build_object('id', e.refund_execution_id,
                        'amount', ldc_finance_api.money(e.returned_amount), 'returned_at', e.returned_at,
                        'method', e.return_method,
                        'movement_id', (SELECT m.financial_movement_id FROM ldc_finance.financial_movement m
                                        WHERE m.refund_execution_source_id = e.refund_execution_id))
                        ORDER BY e.returned_at, e.refund_execution_id)
                    FROM ldc_finance.refund_execution e WHERE e.refund_decision_id = d.refund_decision_id), '[]'))
                ORDER BY d.decided_at, d.refund_decision_id)
            FROM ldc_finance.refund_decision d WHERE d.refund_review_id = r.refund_review_id), '[]'))
    FROM ldc_finance.refund_review r CROSS JOIN totals t
    WHERE r.refund_review_id = p_review
$$;


-- 5. E-A05/E-A08: coverage and receipts net each return against its own allocation.
CREATE OR REPLACE FUNCTION ldc_finance_api.coverage_view(p_obligation uuid, p_as_of timestamptz) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE o ldc_finance.financial_obligation%ROWTYPE;
DECLARE verified numeric;
DECLARE returned numeric;
DECLARE relief numeric;
DECLARE remaining numeric;
BEGIN
    SELECT * INTO o FROM ldc_finance.financial_obligation WHERE financial_obligation_id = p_obligation;
    IF NOT FOUND THEN RETURN '{"status":"unavailable"}'; END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.refund_review r
               WHERE r.obligation_id = p_obligation AND ldc_finance_api.review_open_at(r.refund_review_id, p_as_of)) THEN
        RETURN '{"status":"unavailable"}';
    END IF;
    returned := ldc_finance_api.returned_to(p_obligation, p_as_of);
    -- Round 2: each return reduces only the allocation it came from (never another receipt's credit).
    verified := ldc_finance_api.verified_net_to(p_obligation, p_as_of);
    relief := ldc_finance_api.approved_relief(p_obligation, p_as_of);
    remaining := greatest(o.assessed_amount - verified - relief, 0);
    RETURN jsonb_build_object(
        'status', CASE WHEN remaining = 0 THEN 'satisfied' ELSE 'unsatisfied' END,
        'obligation_id', o.financial_obligation_id,
        -- Finance facts are append-only (holds and authorizations are filled once), so this count only grows
        -- when coverage evidence changes.
        'source_version', (SELECT count(*) FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id IN (
                  SELECT a.payment_receipt_id FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation))
            + (SELECT count(*) FROM ldc_finance.waiver_decision w JOIN ldc_finance.waiver_proposal p
                  ON p.waiver_proposal_id = w.waiver_proposal_id WHERE p.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.refund_review r WHERE r.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.refund_reviewed_portion p JOIN ldc_finance.refund_review r
                  ON r.refund_review_id = p.refund_review_id WHERE r.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.refund_decision d JOIN ldc_finance.refund_review r
                  ON r.refund_review_id = d.refund_review_id WHERE r.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.refund_execution e
                  JOIN ldc_finance.refund_decision d ON d.refund_decision_id = e.refund_decision_id
                  JOIN ldc_finance.refund_review r ON r.refund_review_id = d.refund_review_id
                  WHERE r.obligation_id = p_obligation),
        'as_of', p_as_of,
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'verified', ldc_finance_api.money(verified),
        'returned', ldc_finance_api.money(returned),
        'approved_relief', ldc_finance_api.money(relief),
        'remaining', ldc_finance_api.money(remaining));
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.receipt_view(p_receipt uuid) RETURNS jsonb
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
        -- Audit E-A05: held, allocated and available money are disjoint parts of the receipt.
        'held', ldc_finance_api.money(ldc_finance_api.held_from(r.payment_receipt_id)),
        -- Round 2: money paid back from this receipt's allocations, kept apart from what is allocated.
        'returned', ldc_finance_api.money((SELECT coalesce(sum(ldc_finance_api.returned_from(
                        a.payment_allocation_id, 'infinity'::timestamptz)), 0)
                    FROM ldc_finance.payment_allocation a WHERE a.payment_receipt_id = r.payment_receipt_id)),
        'available', ldc_finance_api.money(r.received_amount - ldc_finance_api.allocated_from(r.payment_receipt_id)
                                           - ldc_finance_api.held_from(r.payment_receipt_id)),
        'reconciliations', coalesce((
            SELECT jsonb_agg(ldc_finance_api.reconciliation_view(c.receipt_reconciliation_id)
                             ORDER BY c.reviewed_at, c.receipt_reconciliation_id)
            FROM ldc_finance.receipt_reconciliation c WHERE c.payment_receipt_id = r.payment_receipt_id), '[]'),
        -- E2 owns verification. E1 only reports the latest finding, or null before any check.
        'verification', (SELECT v.finding FROM ldc_finance.payment_verification v
                         WHERE v.payment_receipt_id = r.payment_receipt_id
                         ORDER BY v.checked_at DESC, v.payment_verification_id DESC LIMIT 1),
        'allocations', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', a.payment_allocation_id, 'obligation_id', a.obligation_id,
                'amount', ldc_finance_api.money(a.allocated_amount), 'assigned_at', a.assigned_at,
                'standing', a.allocation_standing, 'kind', a.adjustment_kind,
                'adjusts', a.adjusted_allocation_id, 'correction_reason', a.correction_reason,
                'live', ldc_finance_api.allocation_live(a.payment_allocation_id),
                'returned', ldc_finance_api.money(ldc_finance_api.returned_from(a.payment_allocation_id,
                                                                                'infinity'::timestamptz))) ORDER BY a.assigned_at, a.payment_allocation_id)
            FROM ldc_finance.payment_allocation a WHERE a.payment_receipt_id = r.payment_receipt_id), '[]'))
    FROM ldc_finance.payment_receipt r WHERE r.payment_receipt_id = p_receipt
$$;


-- 6. E-A01: fee edition closure.
CREATE OR REPLACE FUNCTION ldc_finance_api.close_fee_edition(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.fee.close.v1';
DECLARE v_id uuid := ldc_finance_api.parse_uuid(p_body->>'fee_edition_id');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_until timestamptz;
DECLARE f ldc_finance.annual_fee_edition%ROWTYPE;
DECLARE v_rows integer;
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
    -- Round 2: read again under the year lock; a closure that committed while we waited is now visible.
    SELECT * INTO f FROM ldc_finance.annual_fee_edition WHERE annual_fee_edition_id = v_id;
    -- Only an open edition is closed, once, and never before now: past charges stay as assessed.
    IF f.effective_until IS NOT NULL THEN RETURN '{"error":"conflict"}'; END IF;
    IF v_until < clock_timestamp() OR v_until <= f.effective_from THEN RETURN '{"error":"invalid_input"}'; END IF;
    UPDATE ldc_finance.annual_fee_edition SET effective_until = v_until
    WHERE annual_fee_edition_id = v_id AND effective_until IS NULL;
    -- Audit and the completed request are written only when this request closed the edition itself.
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    IF v_rows <> 1 THEN RETURN '{"error":"conflict"}'; END IF;
    PERFORM ldc_service.write_audit(p_actor, 'finance.fee_edition.closed', 'annual_fee_edition', v_id,
        p_correlation, v_reason, 'finance.fees');
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.fee_edition_view(v_id);
END;
$$;


-- 7. E-A10: budget revisions.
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
    -- Round 2 (E-A10): the revision count the editor saw is required, so a stale client cannot skip it.
    IF v_key IS NULL OR v_level IS NULL OR v_reason IS NULL OR v_limit IS NULL OR v_limit <= 0
       OR coalesce(p_body->>'expected_revisions', '') !~ '^[0-9]{1,6}$' THEN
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


-- 8. E-A11: replacement expenses.
CREATE OR REPLACE FUNCTION ldc_finance_api.submit_expense(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.expense.submit.v1';
DECLARE v_description text := ldc_finance_api.clean_text(p_body->>'description');
DECLARE v_amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE v_asset uuid := ldc_finance_api.parse_uuid(p_body->>'proof_asset_id');
DECLARE v_justification text := ldc_finance_api.clean_text(p_body->>'overrun_justification');
DECLARE v_shares jsonb := p_body->'shares';
DECLARE v_effective date;
DECLARE v_budget uuid;
DECLARE v_movement uuid;
DECLARE v_actor uuid;
DECLARE v_instant timestamptz := clock_timestamp();
DECLARE v_excess jsonb;
DECLARE v_correction uuid := ldc_finance_api.parse_uuid(p_body->>'correction_id');
DECLARE v_fix ldc_finance.financial_correction%ROWTYPE;
BEGIN
    BEGIN
        v_effective := (p_body->>'effective_date')::date;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_description IS NULL OR v_amount IS NULL OR v_amount <= 0 OR v_effective IS NULL
       OR (p_body->>'overrun_justification' IS NOT NULL AND v_justification IS NULL)
       OR (p_body->>'correction_id' IS NOT NULL AND v_correction IS NULL)
       OR jsonb_typeof(v_shares) IS DISTINCT FROM 'array' OR jsonb_array_length(v_shares) NOT BETWEEN 1 AND 20
       OR EXISTS (SELECT 1 FROM ldc_finance_api.expense_shares(v_shares) s WHERE s.malformed)
       OR (SELECT count(*) <> count(DISTINCT (s.category_allocation_id, s.event_allocation_id))
           FROM ldc_finance_api.expense_shares(v_shares) s)
       -- D038: the shares reconcile to the expense exactly.
       OR (SELECT sum(s.amount) FROM ldc_finance_api.expense_shares(v_shares) s) <> v_amount THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_movement := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_movement IS NOT NULL THEN RETURN ldc_finance_api.expense_view(v_movement); END IF;

    -- All shares belong to one plan covering the economic date; an event share names its own parent.
    SELECT min(c.annual_budget_id::text)::uuid INTO v_budget
    FROM ldc_finance_api.expense_shares(v_shares) s
    JOIN ldc_finance.category_allocation c ON c.category_allocation_id = s.category_allocation_id;
    IF v_budget IS NULL
       OR EXISTS (SELECT 1 FROM ldc_finance_api.expense_shares(v_shares) s
                  WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.category_allocation c
                                    WHERE c.category_allocation_id = s.category_allocation_id
                                      AND c.annual_budget_id = v_budget)) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance_api.expense_shares(v_shares) s
               WHERE s.event_allocation_id IS NOT NULL AND NOT EXISTS (
                   SELECT 1 FROM ldc_finance.event_allocation e
                   WHERE e.event_allocation_id = s.event_allocation_id
                     AND e.category_allocation_id = s.category_allocation_id))
       OR NOT EXISTS (SELECT 1 FROM ldc_finance.annual_budget b WHERE b.annual_budget_id = v_budget
                      AND v_effective BETWEEN b.period_start AND b.period_end) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    -- Missing, quarantined, withdrawn or non-finance proof blocks submission.
    IF v_asset IS NULL OR NOT EXISTS (
           SELECT 1 FROM ldc_content.media_asset a WHERE a.media_asset_id = v_asset AND a.purpose = 'finance_proof'
             AND a.clearance = 'cleared' AND a.withdrawn_at IS NULL AND a.soft_deleted_at IS NULL
             AND a.purged_at IS NULL) THEN
        RETURN '{"error":"proof_required"}';
    END IF;

    -- Audit E-A11: a replacement for a corrected budgeted expense names its correction. The original must be
    -- a posted budgeted expense, the reversal must not be rejected, and a correction takes one replacement.
    -- The replacement still passes every proof and limit check below, and posts only after its reversal.
    IF v_correction IS NOT NULL THEN
        SELECT * INTO v_fix FROM ldc_finance.financial_correction WHERE financial_correction_id = v_correction;
        IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
        PERFORM pg_advisory_xact_lock(1507, hashtext(v_fix.original_posting_id::text));
        SELECT * INTO v_fix FROM ldc_finance.financial_correction WHERE financial_correction_id = v_correction;
        IF NOT EXISTS (SELECT 1 FROM ldc_finance.ledger_posting l
                       JOIN ldc_finance.posting_decision d ON d.posting_decision_id = l.posting_decision_id
                       JOIN ldc_finance.expense_distribution x ON x.movement_id = d.financial_movement_id
                       WHERE l.ledger_posting_id = v_fix.original_posting_id) THEN
            RETURN '{"error":"invalid_input"}';
        END IF;
        -- Round 2: only a replacement whose posting was rejected frees the slot; a pending or posted one
        -- keeps it.
        IF (v_fix.replacement_movement_id IS NOT NULL AND NOT EXISTS (
               SELECT 1 FROM ldc_finance.posting_decision d
               WHERE d.financial_movement_id = v_fix.replacement_movement_id AND d.decision = 'rejected'))
           OR v_fix.reversal_movement_id IS NULL
           OR EXISTS (SELECT 1 FROM ldc_finance.posting_decision d
                      WHERE d.financial_movement_id = v_fix.reversal_movement_id AND d.decision = 'rejected') THEN
            RETURN '{"error":"conflict"}';
        END IF;
    END IF;

    -- One lock per plan serializes every limit check in it, so racing charges cannot both fit.
    PERFORM pg_advisory_xact_lock(1508, hashtext(v_budget::text));
    IF v_justification IS NULL AND EXISTS (
           SELECT 1 FROM ldc_finance_api.expense_levels(v_budget, v_shares) l WHERE l.excess > 0) THEN
        RETURN '{"error":"budget_exceeded"}';
    END IF;

    -- Excesses are measured before any share of this expense exists.
    v_excess := (SELECT jsonb_agg(jsonb_build_object('level_id', l.level_id, 'excess', l.excess::text))
                 FROM ldc_finance_api.expense_levels(v_budget, v_shares) l WHERE l.excess > 0);

    v_movement := gen_random_uuid();
    v_actor := ldc_service.write_audit(p_actor, 'finance.expense.submitted', 'financial_movement', v_movement,
        p_correlation, v_justification, 'finance.record');
    INSERT INTO ldc_finance.financial_movement(financial_movement_id, direction, nature, amount, description,
        effective_date, review_standing, originator_actor_id, submitted_at, submission_version)
    VALUES (v_movement, 'expense', CASE WHEN v_correction IS NULL THEN 'original' ELSE 'replacement' END, v_amount, v_description, v_effective, 'submitted', v_actor, v_instant, 1);
    INSERT INTO ldc_finance.supporting_document(supporting_document_id, evidence_purpose, attached_at,
        evidence_standing, financial_movement_id, media_asset_id)
    VALUES (gen_random_uuid(), 'expense_proof', v_instant, 'attached', v_movement, v_asset);
    INSERT INTO ldc_finance.expense_distribution(expense_distribution_id, applied_amount, attributed_at,
        distribution_basis, movement_id, category_allocation_id, event_allocation_id, share_order)
    SELECT gen_random_uuid(), s.amount, v_instant, 'submitted_share', v_movement, s.category_allocation_id,
           s.event_allocation_id, s.share_order
    FROM ldc_finance_api.expense_shares(v_shares) s;
    -- Reserve each share now; posting converts it once, rejection releases it (derived, never edited).
    INSERT INTO ldc_finance.financial_commitment(financial_commitment_id, committed_amount, reserved_at,
        disposition, expense_distribution_id)
    SELECT gen_random_uuid(), x.applied_amount, v_instant, 'reserved', x.expense_distribution_id
    FROM ldc_finance.expense_distribution x WHERE x.movement_id = v_movement;
    -- Keep which limit editions each share was checked against.
    INSERT INTO ldc_finance.distribution_budget_revision(expense_distribution_id, budget_revision_id)
    SELECT DISTINCT x.expense_distribution_id, ldc_finance_api.level_revision(lvl)
    FROM ldc_finance.expense_distribution x
    CROSS JOIN LATERAL unnest(ARRAY[v_budget, x.category_allocation_id, x.event_allocation_id]) AS lvl
    WHERE x.movement_id = v_movement AND lvl IS NOT NULL;
    -- Every breached level gets its own overrun request, bound to that level's current limit.
    INSERT INTO ldc_finance.overrun_request(overrun_request_id, requested_excess, submitted_at, justification,
        budget_revision_id, financial_movement_id, requester_actor_id)
    SELECT gen_random_uuid(), (e->>'excess')::numeric, v_instant, v_justification,
           ldc_finance_api.level_revision((e->>'level_id')::uuid), v_movement, v_actor
    FROM jsonb_array_elements(coalesce(v_excess, '[]')) e;
    IF v_correction IS NOT NULL THEN
        IF v_fix.replacement_movement_id IS NOT NULL THEN
            PERFORM ldc_service.write_audit(p_actor, 'finance.correction.replacement_resubmitted',
                'financial_correction', v_correction, p_correlation,
                'Replaces rejected replacement ' || v_fix.replacement_movement_id::text, 'finance.record');
        END IF;
        UPDATE ldc_finance.financial_correction SET replacement_movement_id = v_movement
        WHERE financial_correction_id = v_correction
          AND replacement_movement_id IS NOT DISTINCT FROM v_fix.replacement_movement_id;
    END IF;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_movement);
    RETURN ldc_finance_api.expense_view(v_movement);
END;
$$;


-- 9. E-A02: event assessment.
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
          -- Round 2: the hold existed at the assessment instant and has a payment deadline still ahead.
          AND h.allocated_at <= p_instant AND h.payment_due IS NOT NULL AND p_instant < h.payment_due;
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

RESET ROLE;
