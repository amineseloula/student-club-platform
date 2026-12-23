-- Task 013E audit corrections, step 3: reconciliation, held funds, allocation corrections, refund cases and
-- the correction link of a replacement expense.
-- E-A05 attributable reconciliation, holds and compensating allocation corrections (D037), E-A08 one expiry case
-- that takes later money and coverage that is unknown only while a case is open, E-A11 a protected
-- correction reference on a replacement expense. Migrations 001-022 are unchanged. No new lock is added.
-- Still disabled until the owners approve them: returning wholly unmatched money (Q50), review deadlines,
-- pauses and escalation (Q49/Q52), and handling money that arrives after a case was decided.
SET LOCAL search_path = pg_catalog;

-- 1. Least privilege. Reconciliations, holds and examined allocations are inserted. Three columns may be
-- filled once, never changed: the independent authorizer of a redistribution, the release of a hold, and
-- the replacement expense of a budgeted correction.
GRANT SELECT, INSERT ON ldc_finance.receipt_reconciliation, ldc_finance.receipt_fund_hold,
    ldc_finance.reconciliation_allocation TO ldc_finance_owner;
GRANT UPDATE (redistribution_authorizer_id, authorization_evidence) ON ldc_finance.receipt_reconciliation
    TO ldc_finance_owner;
GRANT UPDATE (released_at, release_reason) ON ldc_finance.receipt_fund_hold TO ldc_finance_owner;
GRANT UPDATE (replacement_movement_id) ON ldc_finance.financial_correction TO ldc_finance_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.receipt_reconciliation', 'ldc_finance.receipt_fund_hold', 'ldc_finance.reconciliation_allocation'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_insert ON %s FOR INSERT TO ldc_finance_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY finance_api_select ON %s FOR SELECT TO ldc_finance_owner USING (true)', tab);
    END LOOP;
END;
$policies$;
CREATE POLICY finance_api_authorize ON ldc_finance.receipt_reconciliation FOR UPDATE TO ldc_finance_owner
    USING (redistribution_authorizer_id IS NULL) WITH CHECK (redistribution_authorizer_id IS NOT NULL);
CREATE POLICY finance_api_release ON ldc_finance.receipt_fund_hold FOR UPDATE TO ldc_finance_owner
    USING (released_at IS NULL) WITH CHECK (released_at IS NOT NULL);
CREATE POLICY finance_api_link_replacement ON ldc_finance.financial_correction FOR UPDATE TO ldc_finance_owner
    USING (replacement_movement_id IS NULL) WITH CHECK (replacement_movement_id IS NOT NULL);

SET LOCAL ROLE ldc_finance_owner;

-- 2. E-A05: an allocation is live while it is effective and no compensating reversal names it. Originals
-- are never edited; a correction adds a reversal row and, if asked, a replacement row (D037).
CREATE FUNCTION ldc_finance_api.allocation_live(p_allocation uuid, p_at timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT EXISTS (
        SELECT 1 FROM ldc_finance.payment_allocation a
        WHERE a.payment_allocation_id = p_allocation AND a.allocation_standing = 'effective'
          AND a.assigned_at <= p_at
          AND NOT EXISTS (SELECT 1 FROM ldc_finance.payment_allocation r
                          WHERE r.adjusted_allocation_id = a.payment_allocation_id
                            AND r.adjustment_kind = 'reversal' AND r.assigned_at <= p_at))
$$;

CREATE FUNCTION ldc_finance_api.allocation_live(p_allocation uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.allocation_live(p_allocation, 'infinity'::timestamptz)
$$;

-- Unallocated money of a receipt that a reconciliation holds for review. Held money cannot be allocated.
CREATE FUNCTION ldc_finance_api.held_from(p_receipt uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(h.amount::numeric), 0) FROM ldc_finance.receipt_fund_hold h
    JOIN ldc_finance.receipt_reconciliation c ON c.receipt_reconciliation_id = h.reconciliation_id
    WHERE c.payment_receipt_id = p_receipt AND h.released_at IS NULL AND h.payment_allocation_id IS NULL
$$;

-- Money returned to the debtor of an obligation by refund payouts at an instant.
CREATE FUNCTION ldc_finance_api.returned_to(p_obligation uuid, p_at timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(s.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share s
    JOIN ldc_finance.refund_execution e ON e.refund_execution_id = s.refund_execution_id
    JOIN ldc_finance.refund_reviewed_portion p ON p.refund_reviewed_portion_id = s.reviewed_portion_id
    JOIN ldc_finance.payment_allocation a ON a.payment_allocation_id = p.original_allocation_id
    WHERE a.obligation_id = p_obligation AND e.returned_at <= p_at
$$;

-- E-A08: a refund case is open from its opening until it is decided and every authorized amount is paid.
-- A declined case is resolved at its decision. Later facts never change the answer for an earlier instant.
CREATE FUNCTION ldc_finance_api.review_open_at(p_review uuid, p_at timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT r.opened_at <= p_at AND (
        NOT EXISTS (SELECT 1 FROM ldc_finance.refund_decision d
                    WHERE d.refund_review_id = r.refund_review_id AND d.decided_at <= p_at)
        OR (SELECT coalesce(sum(s.authorized_share::numeric), 0) FROM ldc_finance.refund_authorized_share s
            JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
            WHERE d.refund_review_id = r.refund_review_id AND d.decision = 'authorized' AND d.decided_at <= p_at)
         > (SELECT coalesce(sum(s.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share s
            JOIN ldc_finance.refund_execution e ON e.refund_execution_id = s.refund_execution_id
            JOIN ldc_finance.refund_decision d ON d.refund_decision_id = e.refund_decision_id
            WHERE d.refund_review_id = r.refund_review_id AND e.returned_at <= p_at))
    FROM ldc_finance.refund_review r WHERE r.refund_review_id = p_review
$$;

CREATE FUNCTION ldc_finance_api.reconciliation_view(p_reconciliation uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', c.receipt_reconciliation_id,
        'receipt_id', c.payment_receipt_id,
        'fund_status', c.fund_status,
        'amount', ldc_finance_api.money(c.reviewed_amount),
        'reviewed_at', c.reviewed_at,
        'instructions', c.instructions,
        'authorized', c.redistribution_authorizer_id IS NOT NULL,
        'authorization_evidence', c.authorization_evidence,
        'allocation_ids', coalesce((SELECT jsonb_agg(x.payment_allocation_id ORDER BY x.payment_allocation_id)
                                    FROM ldc_finance.reconciliation_allocation x
                                    WHERE x.receipt_reconciliation_id = c.receipt_reconciliation_id), '[]'),
        'holds', coalesce((SELECT jsonb_agg(jsonb_build_object('id', h.receipt_fund_hold_id,
                               'amount', ldc_finance_api.money(h.amount), 'held_at', h.held_at,
                               'released_at', h.released_at, 'release_reason', h.release_reason)
                               ORDER BY h.held_at, h.receipt_fund_hold_id)
                           FROM ldc_finance.receipt_fund_hold h
                           WHERE h.reconciliation_id = c.receipt_reconciliation_id), '[]'))
    FROM ldc_finance.receipt_reconciliation c WHERE c.receipt_reconciliation_id = p_reconciliation
$$;

-- 3. Every rule that reads allocations now reads live ones: caps, verification, refunds and posting.
CREATE OR REPLACE FUNCTION ldc_finance_api.allocated_to(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0) FROM ldc_finance.payment_allocation a
    WHERE a.obligation_id = p_obligation AND ldc_finance_api.allocation_live(a.payment_allocation_id)
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.allocated_from(p_receipt uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0) FROM ldc_finance.payment_allocation a
    WHERE a.payment_receipt_id = p_receipt AND ldc_finance_api.allocation_live(a.payment_allocation_id)
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.verified_to(p_obligation uuid, p_instant timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(a.allocated_amount::numeric), 0)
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

CREATE OR REPLACE FUNCTION ldc_finance_api.allocation_verified(p_allocation uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.allocation_live(a.payment_allocation_id) AND coalesce((
        SELECT v.finding = 'verified' AND EXISTS (
               SELECT 1 FROM ldc_finance.verification_allocation v_a
               WHERE v_a.payment_verification_id = v.payment_verification_id
                 AND v_a.payment_allocation_id = a.payment_allocation_id)
        FROM ldc_finance.payment_verification v
        WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at >= a.assigned_at
        ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1), false)
    FROM ldc_finance.payment_allocation a WHERE a.payment_allocation_id = p_allocation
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
                'live', ldc_finance_api.allocation_live(a.payment_allocation_id)) ORDER BY a.assigned_at, a.payment_allocation_id)
            FROM ldc_finance.payment_allocation a WHERE a.payment_receipt_id = r.payment_receipt_id), '[]'))
    FROM ldc_finance.payment_receipt r WHERE r.payment_receipt_id = p_receipt
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.posting_guard(p_movement uuid) RETURNS text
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
                        AND ldc_finance_api.allocation_live(a.payment_allocation_id)
                      EXCEPT SELECT va.payment_allocation_id FROM ldc_finance.verification_allocation va
                      WHERE va.payment_verification_id = v_latest.payment_verification_id)
           OR EXISTS (SELECT va.payment_allocation_id FROM ldc_finance.verification_allocation va
                      WHERE va.payment_verification_id = v_latest.payment_verification_id
                      EXCEPT SELECT a.payment_allocation_id FROM ldc_finance.payment_allocation a
                      WHERE a.payment_receipt_id = m.receipt_source_id
                        AND ldc_finance_api.allocation_live(a.payment_allocation_id)) THEN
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

CREATE OR REPLACE FUNCTION ldc_finance_api.allocate_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
    -- Audit E-A05: money held for review is not available for allocation.
    IF ldc_finance_api.allocated_from(receipt_id) + ldc_finance_api.held_from(receipt_id)
       + (SELECT sum(amount) FROM ldc_finance_api.parts(parts))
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

CREATE OR REPLACE FUNCTION ldc_finance_api.verify_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
        WHERE a.payment_receipt_id = receipt_id AND ldc_finance_api.allocation_live(a.payment_allocation_id)) THEN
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
    WHERE a.payment_receipt_id = receipt_id AND ldc_finance_api.allocation_live(a.payment_allocation_id);
    IF finding = 'verified' THEN
        PERFORM ldc_service.record_payment_verification(verification, receipt_id, instant, p_correlation);
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, verification);
    RETURN ldc_finance_api.receipt_view(receipt_id);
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
DECLARE v_late jsonb;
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
            -- Audit E-A08: money credited to this debt after the case opened joins the same case while it is
            -- undecided. After a decision, the approved Q49/Q52 handling is still pending, so nothing is added.
            SELECT coalesce(jsonb_agg(jsonb_build_object('id', a.payment_allocation_id,
                       'amount', a.allocated_amount - ldc_finance_api.reviewed_from(a.payment_allocation_id))
                       ORDER BY a.payment_allocation_id), '[]')
            INTO v_late FROM ldc_finance.payment_allocation a
            WHERE a.obligation_id = obligation AND ldc_finance_api.allocation_live(a.payment_allocation_id)
              AND a.allocated_amount > ldc_finance_api.reviewed_from(a.payment_allocation_id);
            IF v_late <> '[]'::jsonb THEN
                PERFORM pg_advisory_xact_lock(1505, hashtext(review::text));
                IF EXISTS (SELECT 1 FROM ldc_finance.refund_decision d WHERE d.refund_review_id = review) THEN
                    RETURN '{"error":"policy_pending"}';
                END IF;
                PERFORM ldc_service.write_audit(p_actor, 'finance.refund_review.evidence_appended', 'refund_review',
                    review, p_correlation, basis, 'finance.refund_review');
                INSERT INTO ldc_finance.refund_reviewed_portion(refund_reviewed_portion_id, reviewed_amount,
                    refund_review_id, original_allocation_id)
                SELECT gen_random_uuid(), (e->>'amount')::numeric, review, (e->>'id')::uuid
                FROM jsonb_array_elements(v_late) e;
            END IF;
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
        WHERE a.obligation_id = obligation AND ldc_finance_api.allocation_live(a.payment_allocation_id)
          AND a.allocated_amount > ldc_finance_api.reviewed_from(a.payment_allocation_id);
        IF requested = '[]'::jsonb THEN RETURN '{"error":"nothing_to_review"}'; END IF;
    END IF;
    -- Only this obligation's own effective allocations; never another obligation's portion.
    IF EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(requested, 'allocation_id') t
               WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a
                                 WHERE a.payment_allocation_id = t.id AND a.obligation_id = obligation
                                   AND ldc_finance_api.allocation_live(a.payment_allocation_id))) THEN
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
        IF v_fix.replacement_movement_id IS NOT NULL OR v_fix.reversal_movement_id IS NULL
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
        UPDATE ldc_finance.financial_correction SET replacement_movement_id = v_movement
        WHERE financial_correction_id = v_correction AND replacement_movement_id IS NULL;
    END IF;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_movement);
    RETURN ldc_finance_api.expense_view(v_movement);
END;
$$;

-- 4. E-A05: treasury reconciliation of one receipt (D037). 'allocated' examines live allocations and is the
-- basis for a redistribution. 'reserved_for_review' holds unallocated money so it cannot be allocated.
-- 'available' records that unallocated money was checked. 'returned' stays closed until Q50 is approved.
CREATE FUNCTION ldc_finance_api.reconcile_receipt(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.receipt.reconcile.v1';
DECLARE v_receipt uuid := ldc_finance_api.parse_uuid(p_body->>'receipt_id');
DECLARE v_status text := p_body->>'fund_status';
DECLARE v_amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE v_instructions text := ldc_finance_api.clean_text(p_body->>'instructions');
DECLARE v_ids jsonb := coalesce(p_body->'allocation_ids', '[]');
DECLARE v_row ldc_finance.payment_receipt%ROWTYPE;
DECLARE v_id uuid;
DECLARE v_actor uuid;
DECLARE v_instant timestamptz := clock_timestamp();
BEGIN
    IF v_key IS NULL OR v_receipt IS NULL OR v_amount IS NULL OR v_amount <= 0 OR v_status IS NULL
       OR v_status NOT IN ('available', 'reserved_for_review', 'allocated', 'returned')
       OR (p_body->>'instructions' IS NOT NULL AND v_instructions IS NULL)
       OR jsonb_typeof(v_ids) IS DISTINCT FROM 'array' THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    IF jsonb_array_length(v_ids) > 50
       OR EXISTS (SELECT 1 FROM jsonb_array_elements(v_ids) e
                  WHERE jsonb_typeof(e) <> 'string' OR ldc_finance_api.parse_uuid(e #>> '{}') IS NULL)
       OR (v_status = 'allocated') <> (jsonb_array_length(v_ids) > 0) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    -- D037/Q50: the procedure for returning wholly unmatched money is still pending.
    IF v_status = 'returned' THEN RETURN '{"error":"policy_pending"}'; END IF;

    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.reconciliation_view(v_id); END IF;

    PERFORM pg_advisory_xact_lock(1503, hashtext(v_receipt::text));
    SELECT * INTO v_row FROM ldc_finance.payment_receipt WHERE payment_receipt_id = v_receipt;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF v_row.payer_person_id = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    IF v_status = 'allocated' THEN
        -- Only live allocations of this receipt, each once, and the amount is exactly what they carry.
        IF (SELECT count(DISTINCT e) FROM jsonb_array_elements_text(v_ids) e) <> jsonb_array_length(v_ids)
           OR EXISTS (SELECT 1 FROM jsonb_array_elements_text(v_ids) e
                      WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a
                                        WHERE a.payment_allocation_id = e::uuid AND a.payment_receipt_id = v_receipt
                                          AND ldc_finance_api.allocation_live(a.payment_allocation_id))) THEN
            RETURN '{"error":"not_found"}';
        END IF;
        IF (SELECT sum(a.allocated_amount::numeric) FROM ldc_finance.payment_allocation a
            WHERE a.payment_allocation_id IN (SELECT e::uuid FROM jsonb_array_elements_text(v_ids) e)) <> v_amount THEN
            RETURN '{"error":"conflict"}';
        END IF;
    ELSIF v_amount > v_row.received_amount - ldc_finance_api.allocated_from(v_receipt)
                     - ldc_finance_api.held_from(v_receipt) THEN
        -- Held, allocated and available money never overlap.
        RETURN '{"error":"receipt_exceeded"}';
    END IF;

    v_id := gen_random_uuid();
    v_actor := ldc_service.write_audit(p_actor, 'finance.receipt.reconciled', 'receipt_reconciliation', v_id,
        p_correlation, v_status, 'finance.verify');
    INSERT INTO ldc_finance.receipt_reconciliation(receipt_reconciliation_id, reviewed_amount, fund_status,
        reviewed_at, instructions, payment_receipt_id, reconciler_actor_id)
    VALUES (v_id, v_amount, v_status, v_instant, v_instructions, v_receipt, v_actor);
    INSERT INTO ldc_finance.reconciliation_allocation(receipt_reconciliation_id, payment_allocation_id)
    SELECT v_id, e::uuid FROM jsonb_array_elements_text(v_ids) e;
    IF v_status = 'reserved_for_review' THEN
        INSERT INTO ldc_finance.receipt_fund_hold(receipt_fund_hold_id, reconciliation_id, amount, held_at)
        VALUES (gen_random_uuid(), v_id, v_amount, v_instant);
    END IF;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.reconciliation_view(v_id);
END;
$$;

-- A hold is released once, with a reason. The money becomes available again; nothing is deleted.
CREATE FUNCTION ldc_finance_api.release_fund_hold(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.fund_hold.release.v1';
DECLARE v_hold uuid := ldc_finance_api.parse_uuid(p_body->>'hold_id');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_reconciliation uuid;
DECLARE v_receipt uuid;
BEGIN
    IF v_key IS NULL OR v_hold IS NULL OR v_reason IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_reconciliation := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_reconciliation IS NOT NULL THEN RETURN ldc_finance_api.reconciliation_view(v_reconciliation); END IF;

    SELECT c.receipt_reconciliation_id, c.payment_receipt_id INTO v_reconciliation, v_receipt
    FROM ldc_finance.receipt_fund_hold h
    JOIN ldc_finance.receipt_reconciliation c ON c.receipt_reconciliation_id = h.reconciliation_id
    WHERE h.receipt_fund_hold_id = v_hold;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1503, hashtext(v_receipt::text));
    IF EXISTS (SELECT 1 FROM ldc_finance.payment_receipt r
               WHERE r.payment_receipt_id = v_receipt AND r.payer_person_id = p_actor) THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.receipt_fund_hold h
               WHERE h.receipt_fund_hold_id = v_hold AND h.released_at IS NOT NULL) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    PERFORM ldc_service.write_audit(p_actor, 'finance.fund_hold.released', 'receipt_fund_hold', v_hold,
        p_correlation, v_reason, 'finance.verify');
    UPDATE ldc_finance.receipt_fund_hold SET released_at = clock_timestamp(), release_reason = v_reason
    WHERE receipt_fund_hold_id = v_hold AND released_at IS NULL;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_reconciliation);
    RETURN ldc_finance_api.reconciliation_view(v_reconciliation);
END;
$$;

-- D037: material redistribution needs independent authorization. No materiality threshold is approved, so
-- every redistribution is authorized by someone other than the reconciler and the payer, once.
CREATE FUNCTION ldc_finance_api.authorize_redistribution(p_actor uuid, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.redistribution.authorize.v1';
DECLARE v_id uuid := ldc_finance_api.parse_uuid(p_body->>'reconciliation_id');
DECLARE v_evidence text := ldc_finance_api.clean_text(p_body->>'evidence');
DECLARE c ldc_finance.receipt_reconciliation%ROWTYPE;
DECLARE v_actor uuid;
BEGIN
    IF v_key IS NULL OR v_id IS NULL OR v_evidence IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    IF ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.reconciliation_view(v_id);
    END IF;
    SELECT * INTO c FROM ldc_finance.receipt_reconciliation WHERE receipt_reconciliation_id = v_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1503, hashtext(c.payment_receipt_id::text));
    SELECT * INTO c FROM ldc_finance.receipt_reconciliation WHERE receipt_reconciliation_id = v_id;
    IF ldc_finance_api.person_of(c.reconciler_actor_id) = p_actor
       OR EXISTS (SELECT 1 FROM ldc_finance.payment_receipt r
                  WHERE r.payment_receipt_id = c.payment_receipt_id AND r.payer_person_id = p_actor) THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    -- Only a reconciliation of allocated money, with documented instructions, can be authorized, once.
    IF c.fund_status <> 'allocated' OR c.instructions IS NULL OR c.redistribution_authorizer_id IS NOT NULL THEN
        RETURN '{"error":"conflict"}';
    END IF;
    v_actor := ldc_service.write_audit(p_actor, 'finance.redistribution.authorized', 'receipt_reconciliation', v_id,
        p_correlation, v_evidence, 'finance.validate');
    UPDATE ldc_finance.receipt_reconciliation
    SET redistribution_authorizer_id = v_actor, authorization_evidence = v_evidence
    WHERE receipt_reconciliation_id = v_id AND redistribution_authorizer_id IS NULL;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.reconciliation_view(v_id);
END;
$$;

-- E-A05: a compensating correction. The original row stays; a reversal row cancels it from now on and an
-- optional replacement credits a debt of the same student. The replacement counts for coverage only once a
-- new verification names it. Money in a refund case, or not reconciled and authorized, is not moved.
CREATE FUNCTION ldc_finance_api.correct_allocation(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.allocation.correct.v1';
DECLARE v_original uuid := ldc_finance_api.parse_uuid(p_body->>'allocation_id');
DECLARE v_reconciliation uuid := ldc_finance_api.parse_uuid(p_body->>'reconciliation_id');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_target uuid := ldc_finance_api.parse_uuid(p_body #>> '{replacement,obligation_id}');
DECLARE v_amount numeric := ldc_finance_api.parse_dzd(p_body #>> '{replacement,amount}');
DECLARE a ldc_finance.payment_allocation%ROWTYPE;
DECLARE c ldc_finance.receipt_reconciliation%ROWTYPE;
DECLARE v_payer uuid;
DECLARE v_obligation uuid;
DECLARE v_actor uuid;
DECLARE v_done uuid;
DECLARE v_room numeric;
DECLARE v_instant timestamptz := clock_timestamp();
BEGIN
    IF v_key IS NULL OR v_original IS NULL OR v_reconciliation IS NULL OR v_reason IS NULL
       OR (p_body ? 'replacement' AND (jsonb_typeof(p_body->'replacement') <> 'object'
                                       OR v_target IS NULL OR v_amount IS NULL OR v_amount <= 0)) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_done := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_done IS NOT NULL THEN RETURN ldc_finance_api.receipt_view(v_done); END IF;

    SELECT * INTO a FROM ldc_finance.payment_allocation WHERE payment_allocation_id = v_original;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    -- Same lock order as allocation: the receipt, then the obligations by stable ID.
    PERFORM pg_advisory_xact_lock(1503, hashtext(a.payment_receipt_id::text));
    FOR v_obligation IN SELECT DISTINCT x FROM unnest(ARRAY[a.obligation_id, v_target]) x
                        WHERE x IS NOT NULL ORDER BY x LOOP
        PERFORM pg_advisory_xact_lock(1504, hashtext(v_obligation::text));
    END LOOP;
    SELECT r.payer_person_id INTO v_payer FROM ldc_finance.payment_receipt r
    WHERE r.payment_receipt_id = a.payment_receipt_id;
    IF v_payer = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    -- Each allocation is corrected at most once, never while a refund case holds its money (no reuse).
    IF NOT ldc_finance_api.allocation_live(v_original)
       OR EXISTS (SELECT 1 FROM ldc_finance.refund_reviewed_portion p WHERE p.original_allocation_id = v_original)
       OR EXISTS (SELECT 1 FROM ldc_finance.receipt_fund_hold h
                  WHERE h.payment_allocation_id = v_original AND h.released_at IS NULL) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    -- Treasury reconciliation of this allocation, documented instructions and independent authorization.
    SELECT * INTO c FROM ldc_finance.receipt_reconciliation
    WHERE receipt_reconciliation_id = v_reconciliation AND payment_receipt_id = a.payment_receipt_id
      AND fund_status = 'allocated' AND instructions IS NOT NULL AND redistribution_authorizer_id IS NOT NULL
      AND EXISTS (SELECT 1 FROM ldc_finance.reconciliation_allocation x
                  WHERE x.receipt_reconciliation_id = v_reconciliation AND x.payment_allocation_id = v_original);
    IF NOT FOUND THEN RETURN '{"error":"unreconciled_funds"}'; END IF;
    IF ldc_finance_api.person_of(c.redistribution_authorizer_id) = p_actor THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    IF v_target IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM ldc_finance.financial_obligation o WHERE o.financial_obligation_id = v_target) THEN
            RETURN '{"error":"not_found"}';
        END IF;
        IF ldc_finance_api.debtor(v_target) IS DISTINCT FROM v_payer THEN RETURN '{"error":"different_student"}'; END IF;
        -- The replacement never exceeds the money it replaces, nor the target's remaining debt.
        IF v_amount > a.allocated_amount THEN RETURN '{"error":"receipt_exceeded"}'; END IF;
        SELECT o.assessed_amount - ldc_finance_api.allocated_to(v_target) - ldc_finance_api.approved_relief(v_target)
               + (CASE WHEN v_target = a.obligation_id THEN a.allocated_amount ELSE 0 END)
        INTO v_room FROM ldc_finance.financial_obligation o WHERE o.financial_obligation_id = v_target;
        IF v_amount > v_room THEN RETURN '{"error":"obligation_exceeded"}'; END IF;
    END IF;

    v_actor := ldc_service.write_audit(p_actor, 'finance.allocation.corrected', 'payment_allocation', v_original,
        p_correlation, v_reason, 'finance.allocate');
    INSERT INTO ldc_finance.payment_allocation(payment_allocation_id, allocated_amount, assigned_at,
        allocation_standing, correction_reason, payment_receipt_id, obligation_id, adjusted_allocation_id,
        attributed_actor_id, adjustment_kind)
    VALUES (gen_random_uuid(), a.allocated_amount, v_instant, 'reversed', v_reason, a.payment_receipt_id,
        a.obligation_id, v_original, v_actor, 'reversal');
    IF v_target IS NOT NULL THEN
        INSERT INTO ldc_finance.payment_allocation(payment_allocation_id, allocated_amount, assigned_at,
            allocation_standing, correction_reason, payment_receipt_id, obligation_id, adjusted_allocation_id,
            attributed_actor_id, adjustment_kind)
        VALUES (gen_random_uuid(), v_amount, v_instant, 'effective', v_reason, a.payment_receipt_id, v_target,
            v_original, v_actor, 'replacement');
    END IF;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, a.payment_receipt_id);
    RETURN ldc_finance_api.receipt_view(a.payment_receipt_id);
END;
$$;

-- 5. E-A05/E-A08: coverage. Corrected money counts through live, re-verified allocations; refunded money no
-- longer counts. Coverage is unknown only while a refund case is open at the evaluation instant.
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
    verified := greatest(ldc_finance_api.verified_to(p_obligation, p_as_of) - returned, 0);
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

-- 6. The entry point gains the reconciliation and correction operations.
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
        WHEN 'reconcile_receipt' THEN 'finance.verify'
        WHEN 'release_fund_hold' THEN 'finance.verify'
        WHEN 'authorize_redistribution' THEN 'finance.validate'
        WHEN 'correct_allocation' THEN 'finance.allocate'
        WHEN 'reconciliation' THEN 'finance.verify|finance.allocate|finance.validate|finance.read'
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
    WHEN 'reconcile_receipt' THEN RETURN ldc_finance_api.reconcile_receipt(person, p_body, p_correlation);
    WHEN 'release_fund_hold' THEN RETURN ldc_finance_api.release_fund_hold(person, p_body, p_correlation);
    WHEN 'authorize_redistribution' THEN
        RETURN ldc_finance_api.authorize_redistribution(person, p_body, p_correlation);
    WHEN 'correct_allocation' THEN RETURN ldc_finance_api.correct_allocation(person, p_body, p_correlation);
    WHEN 'reconciliation' THEN
        target := ldc_finance_api.parse_uuid(p_body->>'reconciliation_id');
        RETURN coalesce(ldc_finance_api.reconciliation_view(target), '{"error":"not_found"}');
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
