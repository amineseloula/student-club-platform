-- Task 013E audit corrections, round 5: the fourth independent verification of PR 70 (E-A06, E-A08).
-- One refund lifecycle for every reviewed portion and every instant. Migrations 027 and 028 derived the review's
-- status, its open flag and an authorization's usability with separate rules, and the instant an authorization
-- became unusable could move when later evidence arrived. Two cases followed: a review read 'paid' while an older
-- portion still waited for reauthorization, and a declined legacy case reopened after a later verification,
-- changing its answer at an earlier cutoff. Now:
--   * Whether an authorization ever had a refund basis is decided from facts dated at or before its decision.
--     A decision without one is unusable from its own decision time, whatever evidence comes later.
--   * A decision with a basis stays usable until the first later verification of its receipt, later 'allocated'
--     reconciliation naming its allocation, or reversal of an allocation its basis examined. Facts are
--     insert-only and dated by the server clock, so that instant, once reached, never moves.
--   * Each authorized share is, at an instant: paid, usable (unpaid and still payable), resolved (unusable and
--     addressed by a later decline, or by a later authorization of the same portion), or awaiting a new decision.
--   * The review's status and open flag both come from those share states at the same instant, so they always
--     agree. Coverage, the review view, the refund cap and payout all use the same usability rule.
-- Migrations 001-028 and 030-034 are unchanged. Decisions, shares, executions and audit records are not touched.
-- No new table, policy, grant or lock.
SET LOCAL search_path = pg_catalog;
SET LOCAL ROLE ldc_finance_owner;

-- 1. The refund basis an allocation had at an instant: refund_basis (025) evaluated only on facts dated at or
-- before that instant.
CREATE FUNCTION ldc_finance_api.refund_basis_at(p_allocation uuid, p_at timestamptz) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT c.receipt_reconciliation_id
    FROM (SELECT c.* FROM ldc_finance.receipt_reconciliation c
          JOIN ldc_finance.reconciliation_allocation x ON x.receipt_reconciliation_id = c.receipt_reconciliation_id
          WHERE x.payment_allocation_id = p_allocation AND c.fund_status = 'allocated' AND c.reviewed_at <= p_at
          ORDER BY c.reviewed_at DESC, c.receipt_reconciliation_id DESC LIMIT 1) c
    JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p_allocation
    WHERE coalesce((
              SELECT v.finding = 'verified' AND EXISTS (
                     SELECT 1 FROM ldc_finance.verification_allocation v_a
                     WHERE v_a.payment_verification_id = v.payment_verification_id
                       AND v_a.payment_allocation_id = a.payment_allocation_id)
              FROM ldc_finance.payment_verification v
              WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at >= a.assigned_at
                AND v.checked_at <= p_at
              ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1), false)
      AND c.reviewed_at >= (SELECT max(v.checked_at) FROM ldc_finance.payment_verification v
                            WHERE v.payment_receipt_id = c.payment_receipt_id AND v.checked_at <= p_at)
      AND NOT EXISTS (SELECT 1 FROM ldc_finance.reconciliation_allocation y
                      WHERE y.receipt_reconciliation_id = c.receipt_reconciliation_id
                        AND NOT ldc_finance_api.allocation_live(y.payment_allocation_id, p_at))
$$;

-- 2. When an authorized share stopped being usable (NULL while it is usable). Replaces the 028 rule.
CREATE OR REPLACE FUNCTION ldc_finance_api.unusable_since(p_decision uuid, p_portion uuid) RETURNS timestamptz
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN b.basis IS NULL THEN d.decided_at
                ELSE least(
                    (SELECT min(v.checked_at) FROM ldc_finance.payment_verification v
                     WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at > d.decided_at),
                    (SELECT min(c.reviewed_at) FROM ldc_finance.receipt_reconciliation c
                     JOIN ldc_finance.reconciliation_allocation x
                       ON x.receipt_reconciliation_id = c.receipt_reconciliation_id
                     WHERE x.payment_allocation_id = a.payment_allocation_id AND c.fund_status = 'allocated'
                       AND c.reviewed_at > d.decided_at),
                    (SELECT min(r.assigned_at) FROM ldc_finance.reconciliation_allocation y
                     JOIN ldc_finance.payment_allocation r
                       ON r.adjusted_allocation_id = y.payment_allocation_id AND r.adjustment_kind = 'reversal'
                     WHERE y.receipt_reconciliation_id = b.basis AND r.assigned_at > d.decided_at)) END
    FROM ldc_finance.refund_decision d
    JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = p_portion
    JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p.original_allocation_id
    CROSS JOIN LATERAL (SELECT ldc_finance_api.refund_basis_at(a.payment_allocation_id, d.decided_at) AS basis) b
    WHERE d.refund_decision_id = p_decision AND d.decision = 'authorized'
$$;

-- An authorization is usable for a portion while it has not stopped being usable. The refund cap (027), the
-- released amounts and payout all read this one rule.
CREATE OR REPLACE FUNCTION ldc_finance_api.decision_current(p_decision uuid, p_portion uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d
                   WHERE d.refund_decision_id = p_decision AND d.decision = 'authorized')
       AND ldc_finance_api.unusable_since(p_decision, p_portion) IS NULL
$$;

-- 3. The state of one authorized share at an instant: paid, usable, resolved or awaiting (NULL before it).
CREATE FUNCTION ldc_finance_api.share_state_at(p_decision uuid, p_portion uuid, p_at timestamptz) RETURNS text
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT CASE
        WHEN d.decided_at > p_at THEN NULL
        WHEN s.authorized_share::numeric <= (
                 SELECT coalesce(sum(x.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share x
                 JOIN ldc_finance.refund_execution e ON e.refund_execution_id = x.refund_execution_id
                 WHERE e.refund_decision_id = d.refund_decision_id AND x.reviewed_portion_id = p_portion
                   AND e.returned_at <= p_at) THEN 'paid'
        WHEN u.since IS NULL OR u.since > p_at THEN 'usable'
        WHEN EXISTS (SELECT 1 FROM ldc_finance.refund_decision later
                     WHERE later.refund_review_id = d.refund_review_id
                       AND later.decided_at > u.since AND later.decided_at <= p_at
                       AND (later.decision = 'declined'
                            OR EXISTS (SELECT 1 FROM ldc_finance.refund_authorized_share ls
                                       WHERE ls.refund_decision_id = later.refund_decision_id
                                         AND ls.reviewed_portion_id = p_portion))) THEN 'resolved'
        ELSE 'awaiting' END
    FROM ldc_finance.refund_decision d
    JOIN ldc_finance.refund_authorized_share s
      ON s.refund_decision_id = d.refund_decision_id AND s.reviewed_portion_id = p_portion
    CROSS JOIN LATERAL (SELECT ldc_finance_api.unusable_since(d.refund_decision_id, p_portion) AS since) u
    WHERE d.refund_decision_id = p_decision AND d.decision = 'authorized'
$$;

-- 4. The review's status at an instant, from all its shares at that same instant (NULL before it opened).
CREATE FUNCTION ldc_finance_api.review_state_at(p_review uuid, p_at timestamptz) RETURNS text
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH shares AS (
        SELECT ldc_finance_api.share_state_at(s.refund_decision_id, s.reviewed_portion_id, p_at) AS state
        FROM ldc_finance.refund_authorized_share s
        JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
        WHERE d.refund_review_id = p_review AND d.decision = 'authorized' AND d.decided_at <= p_at
    ), paid AS (
        SELECT coalesce(sum(x.returned_share::numeric), 0) AS returned FROM ldc_finance.refund_execution_share x
        JOIN ldc_finance.refund_execution e ON e.refund_execution_id = x.refund_execution_id
        JOIN ldc_finance.refund_decision d ON d.refund_decision_id = e.refund_decision_id
        WHERE d.refund_review_id = p_review AND e.returned_at <= p_at
    )
    SELECT CASE
        WHEN r.opened_at > p_at THEN NULL
        WHEN NOT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d
                         WHERE d.refund_review_id = r.refund_review_id AND d.decided_at <= p_at) THEN 'under_review'
        WHEN EXISTS (SELECT 1 FROM shares WHERE state = 'awaiting') THEN 'reauthorization_needed'
        WHEN EXISTS (SELECT 1 FROM shares WHERE state = 'usable') THEN
            CASE WHEN paid.returned = 0 THEN 'authorized' ELSE 'partially_paid' END
        WHEN paid.returned = 0 THEN 'declined'
        ELSE 'paid' END
    FROM ldc_finance.refund_review r CROSS JOIN paid
    WHERE r.refund_review_id = p_review
$$;

-- 5. A review is open while undecided, partly payable or waiting for a new decision. Coverage (025) holds while
-- it is open, and the review view reads the same state.
CREATE OR REPLACE FUNCTION ldc_finance_api.review_open_at(p_review uuid, p_at timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(ldc_finance_api.review_state_at(p_review, p_at)
                    IN ('under_review', 'reauthorization_needed', 'authorized', 'partially_paid'), false)
$$;

-- 6. The review view reads status and open from the same state at one instant.
CREATE OR REPLACE FUNCTION ldc_finance_api.refund_review_view(p_review uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH portions AS (
        SELECT p.*, ldc_finance_api.authorized_on(p.refund_reviewed_portion_id) AS authorized,
               ldc_finance_api.returned_on(p.refund_reviewed_portion_id, NULL) AS returned,
               ldc_finance_api.committed_on(p.refund_reviewed_portion_id) AS committed
        FROM ldc_finance.refund_reviewed_portion p WHERE p.refund_review_id = p_review
    ), totals AS (
        SELECT coalesce(sum(authorized), 0) AS authorized, coalesce(sum(returned), 0) AS returned,
               coalesce(sum(committed), 0) AS committed FROM portions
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
        'open', ldc_finance_api.review_open_at(r.refund_review_id, v_now.at),
        'authorized', ldc_finance_api.money(t.authorized),
        'returned', ldc_finance_api.money(t.returned),
        'status', ldc_finance_api.review_state_at(r.refund_review_id, v_now.at),
        'portions', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', p.refund_reviewed_portion_id,
                'allocation_id', p.original_allocation_id, 'amount', ldc_finance_api.money(p.reviewed_amount),
                'verified', ldc_finance_api.allocation_verified(p.original_allocation_id),
                'reconciliation_id', ldc_finance_api.refund_basis(p.original_allocation_id),
                'authorized', ldc_finance_api.money(p.authorized), 'returned', ldc_finance_api.money(p.returned),
                'committed', ldc_finance_api.money(p.committed),
                'available', ldc_finance_api.money(greatest(p.reviewed_amount - p.committed, 0)))
                ORDER BY p.original_allocation_id)
            FROM portions p), '[]'),
        'decisions', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', d.refund_decision_id, 'decision', d.decision,
                'authorized_amount', CASE WHEN d.authorized_amount IS NOT NULL
                                          THEN ldc_finance_api.money(d.authorized_amount) END,
                'reason', d.reason, 'decided_at', d.decided_at,
                'current', d.decision = 'authorized' AND NOT EXISTS (
                    SELECT 1 FROM ldc_finance.refund_authorized_share s
                    WHERE s.refund_decision_id = d.refund_decision_id
                      AND NOT ldc_finance_api.decision_current(d.refund_decision_id, s.reviewed_portion_id)),
                'released', ldc_finance_api.money(ldc_finance_api.released_by(d.refund_decision_id)),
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
    FROM ldc_finance.refund_review r CROSS JOIN totals t CROSS JOIN (SELECT clock_timestamp() AS at) v_now
    WHERE r.refund_review_id = p_review
$$;

-- 7. Payout.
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
    -- Round 5: the same usability rule as the refund cap and the case state.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'portion_id') s
               WHERE NOT ldc_finance_api.decision_current(decision_id, s.id)) THEN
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

RESET ROLE;
