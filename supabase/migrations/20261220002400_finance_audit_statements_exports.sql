-- Task 013E audit corrections, step 4: statement figures and export outcomes.
-- E-A12 verified collections use the finding in effect at the statement's cutoff, and every operational figure
-- is rebuilt only from facts dated at or before it. E-A13 an export is 'requested' until a rendition succeeds.
-- Migrations 001-023 are unchanged. No new lock is added.
SET LOCAL search_path = pg_catalog;

-- 1. The export outcome is filled in after rendering. An available export never changes again.
GRANT UPDATE (outcome, produced_at) ON ldc_finance.report_export TO ldc_finance_owner;
CREATE POLICY finance_api_outcome ON ldc_finance.report_export FOR UPDATE TO ldc_finance_owner
    USING (outcome <> 'available') WITH CHECK (outcome IN ('available', 'failed'));

SET LOCAL ROLE ldc_finance_owner;

-- 2. E-A12: whether treasury's latest finding at an instant verifies this allocation, and when it was first
-- verified. A later rejection, a newer review that leaves it out, or a reversal removes it from that instant on.
CREATE FUNCTION ldc_finance_api.allocation_verified(p_allocation uuid, p_at timestamptz) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.allocation_live(a.payment_allocation_id, p_at) AND coalesce((
        SELECT v.finding = 'verified' AND EXISTS (
               SELECT 1 FROM ldc_finance.verification_allocation v_a
               WHERE v_a.payment_verification_id = v.payment_verification_id
                 AND v_a.payment_allocation_id = a.payment_allocation_id)
        FROM ldc_finance.payment_verification v
        WHERE v.payment_receipt_id = a.payment_receipt_id AND v.checked_at >= a.assigned_at AND v.checked_at <= p_at
        ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1), false)
    FROM ldc_finance.payment_allocation a WHERE a.payment_allocation_id = p_allocation
$$;

CREATE FUNCTION ldc_finance_api.first_verified_at(p_allocation uuid) RETURNS timestamptz
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT min(v.checked_at) FROM ldc_finance.payment_verification v
    JOIN ldc_finance.verification_allocation v_a ON v_a.payment_verification_id = v.payment_verification_id
    WHERE v_a.payment_allocation_id = p_allocation AND v.finding = 'verified'
$$;

-- 3. Statements and export requests.
CREATE OR REPLACE FUNCTION ldc_finance_api.statement_view(p_statement uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH st AS (SELECT * FROM ldc_finance.financial_statement WHERE financial_statement_id = p_statement),
    lines AS (
        SELECT l.ledger_posting_id, l.posted_at, l.accounting_date, m.effective_date, m.direction, m.nature,
               m.amount, m.description, CASE WHEN m.nature = 'reversal' THEN -m.amount ELSE m.amount END AS signed
        FROM ldc_finance.statement_posting sp
        JOIN ldc_finance.ledger_posting l ON l.ledger_posting_id = sp.ledger_posting_id
        JOIN ldc_finance.posting_decision d ON d.posting_decision_id = l.posting_decision_id
        JOIN ldc_finance.financial_movement m ON m.financial_movement_id = d.financial_movement_id
        WHERE sp.financial_statement_id = p_statement
    )
    SELECT jsonb_build_object(
        'id', st.financial_statement_id, 'period_kind', st.period_kind, 'from_date', st.from_date,
        'through_date', st.through_date, 'scope', st.report_scope, 'as_of', st.as_of, 'issued_at', st.issued_at,
        'recognition_start', st.recognition_period_start, 'next_recognition_start', st.next_recognition_period_start,
        -- Official figures: approved posted effects only, each once.
        'income', (SELECT ldc_finance_api.money(sum(signed)) FROM lines WHERE direction = 'income'),
        'expense', (SELECT ldc_finance_api.money(sum(signed)) FROM lines WHERE direction = 'expense'),
        'net', (SELECT ldc_finance_api.money(coalesce(sum(signed) FILTER (WHERE direction = 'income'), 0)
                                             - coalesce(sum(signed) FILTER (WHERE direction = 'expense'), 0)) FROM lines),
        'postings', (SELECT count(*) FROM lines),
        'lines', coalesce((SELECT jsonb_agg(jsonb_build_object('posting_id', ledger_posting_id, 'posted_at', posted_at,
                    'accounting_date', accounting_date, 'effective_date', effective_date, 'direction', direction,
                    'nature', nature, 'amount', ldc_finance_api.money(amount), 'description', description)
                    ORDER BY posted_at, ledger_posting_id) FROM lines), '[]'),
        -- Operational measures, shown apart from official cash and frozen at the statement's as_of.
        'pending', (SELECT jsonb_build_object('count', count(*), 'amount', ldc_finance_api.money(sum(m.amount)))
                    FROM ldc_finance.financial_movement m
                    WHERE m.submitted_at < st.as_of AND NOT EXISTS (
                        SELECT 1 FROM ldc_finance.posting_decision d
                        WHERE d.financial_movement_id = m.financial_movement_id AND d.decided_at <= st.as_of)),
        'rejected', (SELECT jsonb_build_object('count', count(*), 'amount', ldc_finance_api.money(sum(m.amount)))
                     FROM ldc_finance.posting_decision d
                     JOIN ldc_finance.financial_movement m ON m.financial_movement_id = d.financial_movement_id
                     WHERE d.decision = 'rejected' AND d.decided_at >= st.recognition_period_start
                       AND d.decided_at < least(st.next_recognition_period_start, st.as_of)),
        'approved_relief', (SELECT ldc_finance_api.money(sum(p.proposed_relief))
                            FROM ldc_finance.waiver_proposal p
                            JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
                            WHERE w.decision = 'approved' AND w.decision_time >= st.recognition_period_start
                              AND w.decision_time < least(st.next_recognition_period_start, st.as_of)),
        -- Audit E-A12: an allocation counts once, in the period of its first positive check, and only if the
        -- finding in effect at the cutoff still verifies it (a later rejection or reversal removes it).
        'verified_collections', (SELECT ldc_finance_api.money(coalesce(sum(a.allocated_amount), 0))
                                 FROM ldc_finance.payment_allocation a
                                 CROSS JOIN LATERAL (SELECT ldc_finance_api.first_verified_at(a.payment_allocation_id)
                                                     AS first_at) f
                                 WHERE f.first_at >= st.recognition_period_start
                                   AND f.first_at < least(st.next_recognition_period_start, st.as_of)
                                   AND ldc_finance_api.allocation_verified(a.payment_allocation_id, st.as_of)),
        -- How each operational figure is scoped. All are rebuilt from facts dated at or before as_of.
        'measure_scope', jsonb_build_object('pending', 'open at as_of', 'rejected', 'decided in period',
            'approved_relief', 'decided in period', 'verified_collections', 'first verified in period, still verified at as_of'),
        -- Budget spend recognized by this statement's postings, per category and event allocation.
        'budget_use', coalesce((
            SELECT jsonb_agg(jsonb_build_object('category_allocation_id', g.category_allocation_id,
                       'event_allocation_id', g.event_allocation_id, 'label', g.label,
                       'posted', ldc_finance_api.money(g.posted)) ORDER BY g.label, g.category_allocation_id)
            FROM (SELECT x.category_allocation_id, x.event_allocation_id, fc.classification_label AS label,
                         sum(u.recognized_amount) AS posted
                  FROM ldc_finance.posting_budget_use u
                  JOIN ldc_finance.statement_posting sp ON sp.ledger_posting_id = u.ledger_posting_id
                  JOIN ldc_finance.expense_distribution x ON x.expense_distribution_id = u.expense_distribution_id
                  JOIN ldc_finance.category_allocation c ON c.category_allocation_id = x.category_allocation_id
                  JOIN ldc_finance.financial_category fc ON fc.financial_category_id = c.financial_category_id
                  WHERE sp.financial_statement_id = p_statement
                  GROUP BY 1, 2, 3) g), '[]'))
    FROM st
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.request_export(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.export.request.v1';
DECLARE v_statement uuid := ldc_finance_api.parse_uuid(p_body->>'statement_id');
DECLARE v_format text := p_body->>'format';
DECLARE v_id uuid;
DECLARE v_actor uuid;
DECLARE v_instant timestamptz := clock_timestamp();
BEGIN
    IF v_key IS NULL OR v_statement IS NULL OR v_format IS NULL OR v_format NOT IN ('pdf', 'xlsx') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.export_view(v_id); END IF;
    IF NOT EXISTS (SELECT 1 FROM ldc_finance.financial_statement WHERE financial_statement_id = v_statement) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    v_id := gen_random_uuid();
    v_actor := ldc_service.write_audit(p_actor, 'finance.export.requested', 'report_export', v_id, p_correlation,
        v_format, 'finance.export');
    INSERT INTO ldc_finance.report_export(report_export_id, requested_at, format, outcome, produced_at,
        financial_statement_id, requester_actor_id)
    -- Audit E-A13: nothing is available before a rendition succeeds.
    VALUES (v_id, v_instant, v_format, 'requested', NULL, v_statement, v_actor);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.export_view(v_id);
END;
$$;

-- 4. E-A13: the API reports the result of a rendition. Only the requester, still holding finance.export.
CREATE FUNCTION ldc_finance_api.complete_export(p_actor uuid, p_body jsonb) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_id uuid := ldc_finance_api.parse_uuid(p_body->>'export_id');
DECLARE v_outcome text := p_body->>'outcome';
BEGIN
    IF v_id IS NULL OR v_outcome IS NULL OR v_outcome NOT IN ('available', 'failed') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM ldc_finance.report_export e WHERE e.report_export_id = v_id
                   AND ldc_finance_api.person_of(e.requester_actor_id) = p_actor) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    -- A success is recorded once; a failure may be followed by a later success, never the reverse.
    UPDATE ldc_finance.report_export
    SET outcome = v_outcome, produced_at = CASE WHEN v_outcome = 'available' THEN clock_timestamp() END
    WHERE report_export_id = v_id AND outcome <> 'available';
    RETURN ldc_finance_api.export_view(v_id);
END;
$$;

-- 5. The entry point gains 'complete_export'.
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
        WHEN 'complete_export' THEN 'finance.export'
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
    WHEN 'complete_export' THEN RETURN ldc_finance_api.complete_export(person, p_body);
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
