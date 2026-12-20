-- Task 013E.3. Waivers, refund reviews, refund decisions and payouts, posting approval and corrections.
-- Budgets, statements, exports, reconciliation holds and receipt-only returns stay with later milestones.
-- Every fact stays insert-only: states are derived from later decisions, never by editing a row.
SET LOCAL search_path = pg_catalog;

-- 1. Least-privilege table access for the new facts.
GRANT INSERT ON ldc_finance.waiver_proposal, ldc_finance.waiver_decision, ldc_finance.refund_review,
    ldc_finance.refund_reviewed_portion, ldc_finance.refund_decision, ldc_finance.refund_authorized_share,
    ldc_finance.refund_execution, ldc_finance.refund_execution_share, ldc_finance.financial_movement,
    ldc_finance.posting_decision, ldc_finance.ledger_posting, ldc_finance.financial_correction
TO ldc_finance_owner;
GRANT SELECT ON ldc_finance.refund_review, ldc_finance.refund_reviewed_portion, ldc_finance.refund_decision,
    ldc_finance.refund_authorized_share, ldc_finance.refund_execution, ldc_finance.refund_execution_share,
    ldc_finance.financial_movement, ldc_finance.posting_decision, ldc_finance.ledger_posting,
    ldc_finance.financial_correction
TO ldc_finance_owner;
-- An expiry review names the released seat that B owns. Finance reads only what proves the link.
GRANT SELECT (seat_reservation_id, event_registration_id, released_at) ON ldc_event.seat_reservation
    TO ldc_finance_owner;
-- refund_review has no opener column; the shared audit trail says who opened a case (maker exclusion).
GRANT SELECT (action, subject_description, historical_actor_id) ON ldc_shared.audit_event TO ldc_finance_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.waiver_proposal', 'ldc_finance.waiver_decision', 'ldc_finance.refund_review',
        'ldc_finance.refund_reviewed_portion', 'ldc_finance.refund_decision', 'ldc_finance.refund_authorized_share',
        'ldc_finance.refund_execution', 'ldc_finance.refund_execution_share', 'ldc_finance.financial_movement',
        'ldc_finance.posting_decision', 'ldc_finance.ledger_posting', 'ldc_finance.financial_correction'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_insert ON %s FOR INSERT TO ldc_finance_owner WITH CHECK (true)', tab);
    END LOOP;
    -- refund_review, waiver_proposal and waiver_decision already have a select policy (E1/E2).
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.refund_reviewed_portion', 'ldc_finance.refund_decision', 'ldc_finance.refund_authorized_share',
        'ldc_finance.refund_execution', 'ldc_finance.refund_execution_share', 'ldc_finance.financial_movement',
        'ldc_finance.posting_decision', 'ldc_finance.ledger_posting', 'ldc_finance.financial_correction',
        'ldc_event.seat_reservation'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_select ON %s FOR SELECT TO ldc_finance_owner USING (true)', tab);
    END LOOP;
END;
$policies$;
CREATE POLICY finance_api_select ON ldc_shared.audit_event FOR SELECT TO ldc_finance_owner
    USING (action LIKE 'finance.%');

-- 2. Reference-only notices for C and other owners, committed with the decision (shared outbox).
SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_finance_event(
    p_kind text, p_effect uuid, p_resource uuid, p_instant timestamptz, p_correlation uuid
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    IF p_kind IS NULL OR p_kind NOT IN ('waiver.decided', 'refund_review.opened', 'refund.decided',
                                        'refund.executed', 'ledger.posted') THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Unknown finance event';
    END IF;
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    VALUES (gen_random_uuid(), 'finance', p_kind, p_effect::text, p_instant, 'pending',
        jsonb_build_object('version', 1, 'kind', p_kind, 'producer', 'finance', 'effect_id', p_effect,
            'resource_id', p_resource, 'occurred_at', p_instant, 'correlation_id', p_correlation)::text);
END;
$$;
REVOKE ALL ON FUNCTION ldc_service.record_finance_event(text, uuid, uuid, timestamptz, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_finance_event(text, uuid, uuid, timestamptz, uuid) TO ldc_finance_owner;
RESET ROLE;

SET LOCAL ROLE ldc_finance_owner;

-- 3. Small shared helpers.
CREATE FUNCTION ldc_finance_api.person_of(p_actor uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT person_id FROM ldc_shared.historical_actor WHERE historical_actor_id = p_actor
$$;

CREATE FUNCTION ldc_finance_api.clean_text(p_value text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN length(btrim(p_value)) BETWEEN 1 AND 2000 AND strpos(p_value, chr(1)) = 0
                THEN btrim(p_value) END
$$;

-- A requested list of {"<key>": uuid, "amount": DZD} as rows. Invalid values become NULL.
CREATE FUNCTION ldc_finance_api.id_amounts(p_parts jsonb, p_key text) RETURNS TABLE (id uuid, amount numeric)
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.parse_uuid(e->>p_key), ldc_finance_api.parse_dzd(e->>'amount')
    FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_parts) = 'array' THEN p_parts ELSE '[]' END) e
$$;

-- 1 to 50 distinct references, each with a positive exact amount.
CREATE FUNCTION ldc_finance_api.valid_id_amounts(p_parts jsonb, p_key text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN jsonb_typeof(p_parts) IS DISTINCT FROM 'array'
                  OR jsonb_array_length(p_parts) NOT BETWEEN 1 AND 50 THEN false
                ELSE NOT EXISTS (SELECT 1 FROM ldc_finance_api.id_amounts(p_parts, p_key) t
                                 WHERE t.id IS NULL OR t.amount IS NULL OR t.amount <= 0)
                     AND (SELECT count(*) = count(DISTINCT t.id) FROM ldc_finance_api.id_amounts(p_parts, p_key) t)
           END
$$;

CREATE FUNCTION ldc_finance_api.algiers_date(p_instant timestamptz) RETURNS date
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT (p_instant AT TIME ZONE 'Africa/Algiers')::date
$$;

-- ===================================================================================================
-- 4. Waivers (FR-FIN-010, BR-FIN-004). The treasurer proposes, an independent president decides.
-- ===================================================================================================

-- Proposals without a decision. They count zero for coverage but reserve room against excess relief.
CREATE FUNCTION ldc_finance_api.pending_relief(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(p.proposed_relief::numeric), 0) FROM ldc_finance.waiver_proposal p
    WHERE p.obligation_id = p_obligation
      AND NOT EXISTS (SELECT 1 FROM ldc_finance.waiver_decision w WHERE w.waiver_proposal_id = p.waiver_proposal_id)
$$;

CREATE FUNCTION ldc_finance_api.waiver_view(p_proposal uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', p.waiver_proposal_id,
        'obligation_id', p.obligation_id,
        'amount', ldc_finance_api.money(p.proposed_relief),
        'justification', p.justification,
        'proposed_at', p.proposed_at,
        'status', coalesce(w.decision, 'pending'),
        'decided_at', w.decision_time,
        'reason', w.reason)
    FROM ldc_finance.waiver_proposal p
    LEFT JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
    WHERE p.waiver_proposal_id = p_proposal
$$;

CREATE FUNCTION ldc_finance_api.propose_waiver(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.waiver.propose.v1';
DECLARE obligation uuid := ldc_finance_api.parse_uuid(p_body->>'obligation_id');
DECLARE amount numeric := ldc_finance_api.parse_dzd(p_body->>'amount');
DECLARE justification text := ldc_finance_api.clean_text(p_body->>'justification');
DECLARE o ldc_finance.financial_obligation%ROWTYPE;
DECLARE proposal uuid;
DECLARE actor_id uuid;
BEGIN
    IF request_key IS NULL OR obligation IS NULL OR amount IS NULL OR amount <= 0 OR justification IS NULL THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    proposal := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF proposal IS NOT NULL THEN RETURN ldc_finance_api.waiver_view(proposal); END IF;

    PERFORM pg_advisory_xact_lock(1504, hashtext(obligation::text));
    SELECT * INTO o FROM ldc_finance.financial_obligation WHERE financial_obligation_id = obligation;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    -- Nobody proposes relief of their own debt.
    IF ldc_finance_api.debtor(obligation) = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    -- Relief, money already applied and other pending proposals never exceed the assessed debt (D037).
    IF amount > o.assessed_amount - ldc_finance_api.allocated_to(obligation)
                - ldc_finance_api.approved_relief(obligation) - ldc_finance_api.pending_relief(obligation) THEN
        RETURN '{"error":"relief_exceeded"}';
    END IF;

    proposal := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.waiver.proposed', 'waiver_proposal', proposal,
        p_correlation, NULL, 'finance.waive');
    INSERT INTO ldc_finance.waiver_proposal(waiver_proposal_id, proposed_relief, justification, proposed_at,
        obligation_id, proposer_actor_id)
    VALUES (proposal, amount, justification, clock_timestamp(), obligation, actor_id);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, proposal);
    RETURN ldc_finance_api.waiver_view(proposal);
END;
$$;

CREATE FUNCTION ldc_finance_api.decide_waiver(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.waiver.decide.v1';
DECLARE proposal_id uuid := ldc_finance_api.parse_uuid(p_body->>'proposal_id');
DECLARE decision text := p_body->>'decision';
DECLARE reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE p ldc_finance.waiver_proposal%ROWTYPE;
DECLARE assessed numeric;
DECLARE decision_id uuid;
DECLARE actor_id uuid;
DECLARE instant timestamptz;
BEGIN
    IF request_key IS NULL OR proposal_id IS NULL OR decision IS NULL OR decision NOT IN ('approved', 'rejected')
       OR (decision = 'rejected' AND reason IS NULL)
       OR (p_body->>'reason' IS NOT NULL AND reason IS NULL) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    IF ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.waiver_view(proposal_id);
    END IF;

    SELECT * INTO p FROM ldc_finance.waiver_proposal WHERE waiver_proposal_id = proposal_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1504, hashtext(p.obligation_id::text));
    -- Maker, checker and beneficiary are three different people (D013).
    IF ldc_finance_api.person_of(p.proposer_actor_id) = p_actor
       OR ldc_finance_api.debtor(p.obligation_id) = p_actor THEN
        RETURN '{"error":"forbidden"}';
    END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.waiver_decision WHERE waiver_proposal_id = proposal_id) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    IF decision = 'approved' THEN
        SELECT assessed_amount INTO assessed FROM ldc_finance.financial_obligation
        WHERE financial_obligation_id = p.obligation_id;
        IF p.proposed_relief > assessed - ldc_finance_api.allocated_to(p.obligation_id)
                               - ldc_finance_api.approved_relief(p.obligation_id) THEN
            RETURN '{"error":"relief_exceeded"}';
        END IF;
    END IF;

    decision_id := gen_random_uuid();
    instant := clock_timestamp();
    actor_id := ldc_service.write_audit(p_actor, 'finance.waiver.' || decision, 'waiver_decision', decision_id,
        p_correlation, reason, 'finance.validate');
    INSERT INTO ldc_finance.waiver_decision(waiver_decision_id, decision, decision_time, reason,
        waiver_proposal_id, decision_actor_id)
    VALUES (decision_id, decision, instant, reason, proposal_id, actor_id);
    PERFORM ldc_service.record_finance_event('waiver.decided', decision_id, p.obligation_id, instant, p_correlation);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, decision_id);
    RETURN ldc_finance_api.waiver_view(proposal_id);
END;
$$;

-- ===================================================================================================
-- 5. Refunds (FR-FIN-011/018, BR-FIN-004/008, D028/D039/D044). Review, decision, execution and posting
-- are separate facts by separate people. A review alone never pays anything.
-- ===================================================================================================

CREATE FUNCTION ldc_finance_api.reviewed_from(p_allocation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(reviewed_amount::numeric), 0) FROM ldc_finance.refund_reviewed_portion
    WHERE original_allocation_id = p_allocation
$$;

CREATE FUNCTION ldc_finance_api.authorized_on(p_portion uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(s.authorized_share::numeric), 0) FROM ldc_finance.refund_authorized_share s
    JOIN ldc_finance.refund_decision d ON d.refund_decision_id = s.refund_decision_id
    WHERE s.reviewed_portion_id = p_portion AND d.decision = 'authorized'
$$;

CREATE FUNCTION ldc_finance_api.returned_on(p_portion uuid, p_decision uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(s.returned_share::numeric), 0) FROM ldc_finance.refund_execution_share s
    JOIN ldc_finance.refund_execution e ON e.refund_execution_id = s.refund_execution_id
    WHERE s.reviewed_portion_id = p_portion AND (p_decision IS NULL OR e.refund_decision_id = p_decision)
$$;

-- Whether treasury has verified this allocation (same latest-finding rule as coverage).
CREATE FUNCTION ldc_finance_api.allocation_verified(p_allocation uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((
        SELECT v.finding = 'verified' AND EXISTS (
               SELECT 1 FROM ldc_finance.verification_allocation v_a
               WHERE v_a.payment_verification_id = v.payment_verification_id
                 AND v_a.payment_allocation_id = a.payment_allocation_id)
        FROM ldc_finance.payment_verification v
        WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at >= a.assigned_at
        ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1), false)
    FROM ldc_finance.payment_allocation a WHERE a.payment_allocation_id = p_allocation
$$;

CREATE FUNCTION ldc_finance_api.review_opener(p_review uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT h.person_id FROM ldc_shared.audit_event e
    JOIN ldc_shared.historical_actor h ON h.historical_actor_id = e.historical_actor_id
    WHERE e.action = 'finance.refund_review.opened' AND e.subject_description::jsonb->>'id' = p_review::text
    LIMIT 1
$$;

CREATE FUNCTION ldc_finance_api.refund_review_view(p_review uuid) RETURNS jsonb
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
        'amount_under_review', ldc_finance_api.money(r.amount_under_review),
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

-- Keyset page, newest first, optionally for one obligation.
CREATE FUNCTION ldc_finance_api.refund_reviews(p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(ldc_finance_api.refund_review_view(page.refund_review_id)
                              ORDER BY page.opened_at DESC, page.refund_review_id DESC), '[]')
    FROM (
        SELECT r.refund_review_id, r.opened_at FROM ldc_finance.refund_review r
        WHERE (p_body->>'obligation_id' IS NULL
               OR r.obligation_id = ldc_finance_api.parse_uuid(p_body->>'obligation_id'))
          AND (p_body->>'before' IS NULL OR (r.opened_at, r.refund_review_id)
              < ((p_body->>'before')::timestamptz, ldc_finance_api.parse_uuid(p_body->>'before_id')))
        ORDER BY r.opened_at DESC, r.refund_review_id DESC
        LIMIT least(greatest(coalesce((p_body->>'limit')::integer, 20), 1), 100) + 1
    ) page
$$;

-- Opens one review of money received against an obligation. B calls it in its expiry/cancellation
-- transaction with the released reservation; treasury may open one for other approved grounds.
-- Coverage of the obligation becomes 'unavailable' until the case is settled by people, not by code.
CREATE FUNCTION ldc_finance_api.open_refund_review(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
        -- A repeated expiry gives the same single review (uk_e08_1), never a second case.
        SELECT refund_review_id INTO review FROM ldc_finance.refund_review WHERE expired_reservation_id = reservation;
        IF FOUND THEN
            PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, review);
            RETURN ldc_finance_api.refund_review_view(review);
        END IF;
        IF NOT EXISTS (SELECT 1 FROM ldc_event.seat_reservation s
                       WHERE s.seat_reservation_id = reservation AND s.released_at IS NOT NULL
                         AND s.event_registration_id = o.event_registration_id) THEN
            RETURN '{"error":"invalid_input"}';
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

-- The independent president authorizes part or all of the reviewed portions, or declines.
-- Later decisions are allowed only within what earlier authorized decisions left (AT-FIN-011).
CREATE FUNCTION ldc_finance_api.decide_refund(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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

-- A distinct treasury executor pays an authorized decision, possibly in several parts. Each payout
-- becomes a submitted refund movement that still needs independent posting approval.
CREATE FUNCTION ldc_finance_api.execute_refund(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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

-- ===================================================================================================
-- 6. Posting (FR-FIN-007/008/009, BR-FIN-003, D014). Only approved movements reach the ledger, once.
-- ===================================================================================================

CREATE FUNCTION ldc_finance_api.movement_view(p_movement uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', m.financial_movement_id,
        'direction', m.direction,
        'nature', m.nature,
        'amount', ldc_finance_api.money(m.amount),
        'description', m.description,
        'effective_date', m.effective_date,
        'version', m.submission_version,
        'submitted_at', m.submitted_at,
        'receipt_id', m.receipt_source_id,
        'refund_execution_id', m.refund_execution_source_id,
        'correction_id', (SELECT c.financial_correction_id FROM ldc_finance.financial_correction c
                          WHERE m.financial_movement_id IN (c.reversal_movement_id, c.replacement_movement_id)),
        'status', coalesce(d.decision, 'submitted'),
        'basis', d.basis,
        'decided_at', d.decided_at,
        'discrepancy', d.discrepancy_disposition,
        'posting_id', l.ledger_posting_id,
        'posted_at', l.posted_at,
        'accounting_date', l.accounting_date)
    FROM ldc_finance.financial_movement m
    LEFT JOIN ldc_finance.posting_decision d ON d.financial_movement_id = m.financial_movement_id
    LEFT JOIN ldc_finance.ledger_posting l ON l.posting_decision_id = d.posting_decision_id
    WHERE m.financial_movement_id = p_movement
$$;

-- FR-FIN-005 (receipt income only in E3). A verified receipt is submitted once as income.
-- Allocations classify it; they never add income (AT-FIN-008).
CREATE FUNCTION ldc_finance_api.submit_movement(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.movement.submit.v1';
DECLARE receipt_id uuid := ldc_finance_api.parse_uuid(p_body->>'receipt_id');
DECLARE description text := ldc_finance_api.clean_text(p_body->>'description');
DECLARE r ldc_finance.payment_receipt%ROWTYPE;
DECLARE movement uuid;
DECLARE version bigint;
DECLARE actor_id uuid;
BEGIN
    IF request_key IS NULL OR receipt_id IS NULL OR description IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    movement := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF movement IS NOT NULL THEN RETURN ldc_finance_api.movement_view(movement); END IF;

    PERFORM pg_advisory_xact_lock(1503, hashtext(receipt_id::text));
    SELECT * INTO r FROM ldc_finance.payment_receipt WHERE payment_receipt_id = receipt_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF r.payer_person_id = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    -- Verification comes first (D014); the latest finding must be 'verified'.
    IF (SELECT v.finding FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id = receipt_id
        ORDER BY v.checked_at DESC, v.payment_verification_id DESC LIMIT 1) IS DISTINCT FROM 'verified' THEN
        RETURN '{"error":"conflict"}';
    END IF;
    -- One live submission per receipt. A new version is allowed only after a rejection.
    IF EXISTS (SELECT 1 FROM ldc_finance.financial_movement m
               LEFT JOIN ldc_finance.posting_decision d ON d.financial_movement_id = m.financial_movement_id
               WHERE m.receipt_source_id = receipt_id AND d.decision IS DISTINCT FROM 'rejected') THEN
        RETURN '{"error":"conflict"}';
    END IF;
    SELECT coalesce(max(submission_version), 0) + 1 INTO version FROM ldc_finance.financial_movement
    WHERE receipt_source_id = receipt_id;

    movement := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.movement.submitted', 'financial_movement', movement,
        p_correlation, NULL, 'finance.record');
    INSERT INTO ldc_finance.financial_movement(financial_movement_id, direction, nature, amount, description,
        effective_date, review_standing, receipt_source_id, originator_actor_id, submitted_at, submission_version)
    VALUES (movement, 'income', 'original', r.received_amount, description, ldc_finance_api.algiers_date(r.received_at),
        'submitted', receipt_id, actor_id, clock_timestamp(), version);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, movement);
    RETURN ldc_finance_api.movement_view(movement);
END;
$$;

-- The independent president approves or rejects one submitted version. Approval writes the single
-- ledger posting in the same transaction. Rejection keeps verification and coverage untouched and
-- opens a discrepancy for controlled review (AT-FIN-007): no cancellation, refund or ledger credit.
CREATE FUNCTION ldc_finance_api.decide_posting(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
        PERFORM ldc_service.record_finance_event('ledger.posted', posting, movement_id, instant, p_correlation);
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, decision_id);
    RETURN ldc_finance_api.movement_view(movement_id);
END;
$$;

CREATE FUNCTION ldc_finance_api.correction_view(p_correction uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', c.financial_correction_id,
        'original_posting_id', c.original_posting_id,
        'reason', c.reason,
        'opened_at', c.opened_at,
        'reversal', ldc_finance_api.movement_view(c.reversal_movement_id),
        'replacement', ldc_finance_api.movement_view(c.replacement_movement_id))
    FROM ldc_finance.financial_correction c WHERE c.financial_correction_id = p_correction
$$;

-- FR-FIN-009. Nothing is edited or deleted. A correction links a full reversal of the original posting
-- and an optional replacement amount; both go through the same independent posting decision.
CREATE FUNCTION ldc_finance_api.open_correction(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE request_scope constant text := 'finance.correction.open.v1';
DECLARE posting_id uuid := ldc_finance_api.parse_uuid(p_body->>'posting_id');
DECLARE reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE replacement_amount numeric := ldc_finance_api.parse_dzd(p_body->>'replacement_amount');
DECLARE original ldc_finance.financial_movement%ROWTYPE;
DECLARE correction uuid;
DECLARE reversal uuid := gen_random_uuid();
DECLARE replacement uuid;
DECLARE actor_id uuid;
DECLARE instant timestamptz := clock_timestamp();
BEGIN
    IF request_key IS NULL OR posting_id IS NULL OR reason IS NULL
       OR (p_body->>'replacement_amount' IS NOT NULL AND (replacement_amount IS NULL OR replacement_amount <= 0)) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || request_key::text));
    correction := ldc_service.completed_identity_request(request_scope, p_actor, request_key, p_body);
    IF correction IS NOT NULL THEN RETURN ldc_finance_api.correction_view(correction); END IF;

    PERFORM pg_advisory_xact_lock(1507, hashtext(posting_id::text));
    SELECT m.* INTO original FROM ldc_finance.ledger_posting l
    JOIN ldc_finance.posting_decision d ON d.posting_decision_id = l.posting_decision_id
    JOIN ldc_finance.financial_movement m ON m.financial_movement_id = d.financial_movement_id
    WHERE l.ledger_posting_id = posting_id;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF original.nature = 'reversal' THEN RETURN '{"error":"invalid_input"}'; END IF;
    -- One live correction per posting. Another is allowed only if the earlier reversal was rejected.
    IF EXISTS (SELECT 1 FROM ldc_finance.financial_correction c
               LEFT JOIN ldc_finance.posting_decision d ON d.financial_movement_id = c.reversal_movement_id
               WHERE c.original_posting_id = posting_id AND d.decision IS DISTINCT FROM 'rejected') THEN
        RETURN '{"error":"conflict"}';
    END IF;

    correction := gen_random_uuid();
    actor_id := ldc_service.write_audit(p_actor, 'finance.correction.opened', 'financial_correction', correction,
        p_correlation, reason, 'finance.record');
    -- The economic date stays the original's; recognition happens in the period of each approval.
    INSERT INTO ldc_finance.financial_movement(financial_movement_id, direction, nature, amount, description,
        effective_date, review_standing, originator_actor_id, financial_category_id, submitted_at, submission_version)
    VALUES (reversal, original.direction, 'reversal', original.amount, reason, original.effective_date,
        'submitted', actor_id, original.financial_category_id, instant, 1);
    IF replacement_amount IS NOT NULL THEN
        replacement := gen_random_uuid();
        INSERT INTO ldc_finance.financial_movement(financial_movement_id, direction, nature, amount, description,
            effective_date, review_standing, originator_actor_id, financial_category_id, submitted_at,
            submission_version)
        VALUES (replacement, original.direction, 'replacement', replacement_amount, reason, original.effective_date,
            'submitted', actor_id, original.financial_category_id, instant, 1);
    END IF;
    INSERT INTO ldc_finance.financial_correction(financial_correction_id, opened_at, reason, correction_stage,
        original_posting_id, reversal_movement_id, replacement_movement_id, opened_by_actor_id)
    VALUES (correction, instant, reason, 'submitted', posting_id, reversal, replacement, actor_id);
    PERFORM ldc_service.complete_identity_request(request_scope, p_actor, request_key, p_body, correction);
    RETURN ldc_finance_api.correction_view(correction);
END;
$$;

-- Official totals come from approved ledger postings only. A reversal subtracts; allocations,
-- waivers, reviews and unapproved movements never count. Period: [from, to) by accounting date.
CREATE FUNCTION ldc_finance_api.ledger_totals(p_body jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE period_from date;
DECLARE period_to date;
BEGIN
    BEGIN
        period_from := (p_body->>'from')::date;
        period_to := (p_body->>'to')::date;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF period_from IS NOT NULL AND period_to IS NOT NULL AND period_to <= period_from THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    RETURN (
        WITH posted AS (
            SELECT m.direction, CASE WHEN m.nature = 'reversal' THEN -m.amount ELSE m.amount END AS signed
            FROM ldc_finance.ledger_posting l
            JOIN ldc_finance.posting_decision d ON d.posting_decision_id = l.posting_decision_id
            JOIN ldc_finance.financial_movement m ON m.financial_movement_id = d.financial_movement_id
            WHERE d.decision = 'approved'
              AND (period_from IS NULL OR l.accounting_date >= period_from)
              AND (period_to IS NULL OR l.accounting_date < period_to)
        )
        SELECT jsonb_build_object(
            'from', period_from, 'to', period_to,
            'income', ldc_finance_api.money(sum(signed) FILTER (WHERE direction = 'income')),
            'expense', ldc_finance_api.money(sum(signed) FILTER (WHERE direction = 'expense')),
            'net', ldc_finance_api.money(coalesce(sum(signed) FILTER (WHERE direction = 'income'), 0)
                                         - coalesce(sum(signed) FILTER (WHERE direction = 'expense'), 0)),
            'postings', count(*))
        FROM posted);
END;
$$;

-- ===================================================================================================
-- 7. The entry point. Each write needs its own permission and AAL2; reads need any finance permission.
-- ===================================================================================================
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
        WHEN 'receipt' THEN '*' WHEN 'obligation' THEN '*' WHEN 'person_obligations' THEN '*'
        WHEN 'waiver' THEN '*' WHEN 'refund_review' THEN '*' WHEN 'refund_reviews' THEN '*'
        WHEN 'movement' THEN '*' WHEN 'correction' THEN '*' WHEN 'ledger_totals' THEN '*'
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
                ('finance.refund_execute', 'execute', 'refund_execution'))
              AND (required = '*' OR g->>'permission' = required))) THEN
        RETURN '{"error":"forbidden"}';
    END IF;

    CASE p_operation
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
    ELSE RETURN '{"error":"forbidden"}';
    END CASE;
END;
$$;
RESET ROLE;
