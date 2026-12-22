-- Task 013E audit corrections, round 3: the second independent verification of PR 70 (E-A05, E-A06).
-- 1. A refund authorization that newer treasury evidence made unusable no longer holds its unpaid amount
--    forever. Its executed amounts still count; its unpaid remainder is released, recorded once in the audit
--    trail, and a fresh independent authorization can use it. Nothing already decided or paid is changed.
-- 2. Money paid back from an allocation no longer counts as paid toward the obligation's balance. The balance,
--    the payment allocation limit and the waiver limits now use the same "allocated minus returned" amount as
--    coverage. A receipt's own limit stays gross, so returned money is never allocated again.
-- Migrations 001-026 and 030-034 are unchanged. No new table, policy, grant or lock.
SET LOCAL search_path = pg_catalog;
SET LOCAL ROLE ldc_finance_owner;

-- 1. E-A05 (BR-FIN-001/004/007): what an obligation still holds from its live allocations, net of returns.
-- Every obligation-side limit (allocation, allocation correction, waiver proposal and decision) reads this.
CREATE OR REPLACE FUNCTION ldc_finance_api.allocated_to(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(greatest(a.allocated_amount::numeric
                                 - ldc_finance_api.returned_from(a.payment_allocation_id, 'infinity'), 0)), 0)
    FROM ldc_finance.payment_allocation a
    WHERE a.obligation_id = p_obligation AND ldc_finance_api.allocation_live(a.payment_allocation_id)
$$;

-- The balance shows gross allocations for history, what was returned, and the net outstanding amount.
CREATE OR REPLACE FUNCTION ldc_finance_api.obligation_view(p_obligation uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', o.financial_obligation_id,
        'source_kind', CASE WHEN o.annual_membership_id IS NOT NULL THEN 'annual_dues' ELSE 'event' END,
        'source_id', coalesce(o.annual_membership_id, o.event_registration_id),
        'person_id', ldc_finance_api.debtor(o.financial_obligation_id),
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'assessed_at', o.assessed_at,
        'allocated', ldc_finance_api.money(t.gross),
        'returned', ldc_finance_api.money(t.gross - t.allocated),
        'verified', t.c->>'verified',
        'approved_relief', ldc_finance_api.money(t.relief),
        'outstanding', ldc_finance_api.money(greatest(o.assessed_amount - t.allocated - t.relief, 0)),
        'coverage_status', t.c->>'status')
    FROM ldc_finance.financial_obligation o
    CROSS JOIN LATERAL (SELECT ldc_finance_api.allocated_to(o.financial_obligation_id) AS allocated,
                               (SELECT coalesce(sum(a.allocated_amount::numeric), 0)
                                FROM ldc_finance.payment_allocation a
                                WHERE a.obligation_id = o.financial_obligation_id
                                  AND ldc_finance_api.allocation_live(a.payment_allocation_id)) AS gross,
                               ldc_finance_api.approved_relief(o.financial_obligation_id) AS relief,
                               ldc_finance_api.coverage_view(o.financial_obligation_id) AS c) t
    WHERE o.financial_obligation_id = p_obligation
$$;

-- 2. E-A06 (D039): an authorization stays usable for a portion only while the treasury reconciliation the
-- portion stands on is the one in force when it was decided. Evidence times are server clock times and the
-- basis only moves forward, so once unusable an authorization never becomes usable again.
CREATE FUNCTION ldc_finance_api.decision_current(p_decision uuid, p_portion uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_finance.refund_decision d
        JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = p_portion
        JOIN ldc_finance.receipt_reconciliation c
          ON c.receipt_reconciliation_id = ldc_finance_api.refund_basis(p.original_allocation_id)
        WHERE d.refund_decision_id = p_decision AND d.decision = 'authorized' AND c.reviewed_at <= d.decided_at)
$$;

-- The authority a portion still carries: everything already paid back, plus the unpaid part of decisions that
-- are still usable. The unpaid part of an unusable decision is released for a new authorization.
CREATE FUNCTION ldc_finance_api.committed_on(p_portion uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(CASE WHEN ldc_finance_api.decision_current(s.refund_decision_id, p_portion)
                             THEN greatest(s.authorized_share::numeric,
                                           ldc_finance_api.returned_on(p_portion, s.refund_decision_id))
                             ELSE ldc_finance_api.returned_on(p_portion, s.refund_decision_id) END), 0)
    FROM ldc_finance.refund_authorized_share s
    JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
    WHERE s.reviewed_portion_id = p_portion AND d.decision = 'authorized'
$$;

-- The unpaid authority of one decision that newer evidence released (0 while the decision is usable).
CREATE FUNCTION ldc_finance_api.released_by(p_decision uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(greatest(s.authorized_share::numeric
                                 - ldc_finance_api.returned_on(s.reviewed_portion_id, s.refund_decision_id), 0)), 0)
    FROM ldc_finance.refund_authorized_share s
    JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
    WHERE s.refund_decision_id = p_decision AND d.decision = 'authorized'
      AND NOT ldc_finance_api.decision_current(s.refund_decision_id, s.reviewed_portion_id)
$$;

-- 3. E-A06: a new authorization may use released authority; the release itself is audited once.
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
DECLARE v_stale uuid;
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
                   -- Round 3: authority released by newer evidence is available again; paid money never is.
                   WHERE s.amount > p.reviewed_amount - ldc_finance_api.committed_on(p.refund_reviewed_portion_id)) THEN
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
    -- Round 3: each earlier decision whose unpaid authority is released is recorded once, before the new
    -- authorization that may use it. The earlier decision and its executions stay exactly as they were.
    IF decision = 'authorized' THEN
        FOR v_stale IN SELECT d2.refund_decision_id FROM ldc_finance.refund_decision d2
                       WHERE d2.refund_review_id = review_id AND d2.decision = 'authorized'
                         AND ldc_finance_api.released_by(d2.refund_decision_id) > 0
                         AND NOT EXISTS (SELECT 1 FROM ldc_shared.audit_event e
                                         WHERE e.action = 'finance.refund.authority_released'
                                           AND e.subject_description::jsonb->>'id' = d2.refund_decision_id::text)
                       ORDER BY d2.decided_at, d2.refund_decision_id LOOP
            PERFORM ldc_service.write_audit(p_actor, 'finance.refund.authority_released', 'refund_decision',
                v_stale, p_correlation, 'Unpaid authority released by newer treasury evidence', 'finance.validate');
        END LOOP;
    END IF;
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

-- 4. Reviews show, per portion, the authority still committed and what is available, and per decision
-- whether it is still usable and how much of its unpaid authority was released.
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
                THEN 'reauthorization_needed'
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
