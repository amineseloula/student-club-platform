-- Task 013E audit corrections, round 4: the third independent verification of PR 70 (E-A06, E-A08).
-- Migration 027 let a fresh decision replace authority that newer evidence had made unusable, but a refund case
-- still counted every share ever authorized when deciding whether it is open. A case fully paid through a
-- replacement stayed open forever, so coverage stayed 'unavailable' and Package A saw dues_satisfied = null even
-- after the student paid again. A case is now open while it is undecided or while some authorization still has
-- an unpaid share that no newer decision has replaced. The answer for an instant uses only facts dated at or
-- before it, so past answers do not change. Decisions, executions and audit records are not touched.
-- Migrations 001-027 and 030-034 are unchanged. No new table, policy, grant or lock.
SET LOCAL search_path = pg_catalog;
SET LOCAL ROLE ldc_finance_owner;

-- 1. When an authorization stopped being usable for a portion: the first newer verification of the receipt or
-- newer 'allocated' reconciliation naming the allocation. A decision that never had a basis (made before 025)
-- was never usable after 025, so it counts from its own decision time. NULL while the decision is usable.
CREATE FUNCTION ldc_finance_api.unusable_since(p_decision uuid, p_portion uuid) RETURNS timestamptz
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN ldc_finance_api.decision_current(d.refund_decision_id, p.refund_reviewed_portion_id) THEN NULL
                ELSE coalesce(least(
                    (SELECT min(v.checked_at) FROM ldc_finance.payment_verification v
                     WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at > d.decided_at),
                    (SELECT min(c.reviewed_at) FROM ldc_finance.receipt_reconciliation c
                     JOIN ldc_finance.reconciliation_allocation x
                       ON x.receipt_reconciliation_id = c.receipt_reconciliation_id
                     WHERE x.payment_allocation_id = a.payment_allocation_id AND c.fund_status = 'allocated'
                       AND c.reviewed_at > d.decided_at)), d.decided_at) END
    FROM ldc_finance.refund_decision d
    JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = p_portion
    JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p.original_allocation_id
    WHERE d.refund_decision_id = p_decision AND d.decision = 'authorized'
$$;

-- 2. E-A08 (round 4): a refund case is open from its opening until it is decided and every authorized share is
-- either paid or replaced. A share that became unusable is replaced by any newer decision on the case (a fresh
-- authorization or a decline) made after it became unusable. Until then the case waits for a new decision and
-- stays open. Only decisions, payouts and evidence dated at or before the instant count.
CREATE OR REPLACE FUNCTION ldc_finance_api.review_open_at(p_review uuid, p_at timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT r.opened_at <= p_at AND (
        NOT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d
                    WHERE d.refund_review_id = r.refund_review_id AND d.decided_at <= p_at)
        OR EXISTS (
            SELECT 1 FROM ldc_finance.refund_authorized_share s
            JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
            CROSS JOIN LATERAL (SELECT ldc_finance_api.unusable_since(d.refund_decision_id, s.reviewed_portion_id)
                                       AS since) u
            WHERE d.refund_review_id = r.refund_review_id AND d.decision = 'authorized' AND d.decided_at <= p_at
              AND s.authorized_share::numeric > (
                  SELECT coalesce(sum(x.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share x
                  JOIN ldc_finance.refund_execution e ON e.refund_execution_id = x.refund_execution_id
                  WHERE e.refund_decision_id = d.refund_decision_id
                    AND x.reviewed_portion_id = s.reviewed_portion_id AND e.returned_at <= p_at)
              AND NOT (u.since IS NOT NULL AND u.since <= p_at AND EXISTS (
                  SELECT 1 FROM ldc_finance.refund_decision later
                  WHERE later.refund_review_id = r.refund_review_id
                    AND later.decided_at > u.since AND later.decided_at <= p_at))))
    FROM ldc_finance.refund_review r WHERE r.refund_review_id = p_review
$$;

-- 3. The review status agrees with the open flag when a decline, not a payout, closed the case.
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
        'open', ldc_finance_api.review_open_at(r.refund_review_id, clock_timestamp()),
        'authorized', ldc_finance_api.money(t.authorized),
        'returned', ldc_finance_api.money(t.returned),
        'status', CASE
            WHEN NOT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d WHERE d.refund_review_id = r.refund_review_id)
                THEN 'under_review'
            WHEN t.authorized = 0 THEN 'declined'
            -- Round 3: the latest authorization was released by newer evidence and nothing usable is unpaid.
            WHEN t.returned >= t.committed AND ldc_finance_api.released_by((
                     SELECT d.refund_decision_id FROM ldc_finance.refund_decision d
                     WHERE d.refund_review_id = r.refund_review_id AND d.decision = 'authorized'
                     ORDER BY d.decided_at DESC, d.refund_decision_id DESC LIMIT 1)) > 0
                THEN CASE WHEN ldc_finance_api.review_open_at(r.refund_review_id, clock_timestamp())
                          THEN 'reauthorization_needed'
                          -- Round 4: a newer decline closed the case instead of a new authorization.
                          WHEN t.returned = 0 THEN 'declined' ELSE 'paid' END
            WHEN t.returned = 0 THEN 'authorized'
            WHEN t.returned < t.committed THEN 'partially_paid'
            ELSE 'paid' END,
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
    FROM ldc_finance.refund_review r CROSS JOIN totals t
    WHERE r.refund_review_id = p_review
$$;

RESET ROLE;
