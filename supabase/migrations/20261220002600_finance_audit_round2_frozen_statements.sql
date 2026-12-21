-- Task 013E audit corrections, round 2, step B: an issued statement never changes (E-S02, E-A12, E-A13).
-- The independent verification issued a statement while another transaction was still recording an
-- earlier-dated verification; after that commit the same statement read 175.00 instead of 75.00. Every figure
-- of a statement is now frozen in one insert-only snapshot in the issuing transaction, and every later read and
-- download uses that snapshot. Statements issued before this migration are frozen once, here, from the facts
-- dated at or before their cutoff, and are marked 'upgrade' so readers know when they were frozen.
-- Migrations 001-025 and 030-032 are unchanged. One new insert-only table; no new lock.
SET LOCAL search_path = pg_catalog;

-- 1. The frozen figures of an issued statement: written once, never updated or deleted.
CREATE TABLE ldc_finance.statement_snapshot (
    financial_statement_id uuid NOT NULL,
    figures jsonb NOT NULL,
    frozen_at timestamptz NOT NULL,
    snapshot_basis text NOT NULL,
    CONSTRAINT pk_e26_snapshot PRIMARY KEY (financial_statement_id),
    CONSTRAINT fk_e26_snapshot_statement FOREIGN KEY (financial_statement_id)
        REFERENCES ldc_finance.financial_statement (financial_statement_id),
    CONSTRAINT ck_e26_snapshot CHECK (snapshot_basis IN ('issued', 'upgrade')
        AND jsonb_typeof(figures) = 'object' AND pg_catalog.isfinite(frozen_at))
);

ALTER TABLE ldc_finance.statement_snapshot ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_finance.statement_snapshot FROM PUBLIC;
-- Only the guarded finance functions read and add snapshots. Nobody may update or delete one.
GRANT SELECT, INSERT ON ldc_finance.statement_snapshot TO ldc_finance_owner;
CREATE POLICY finance_api_insert ON ldc_finance.statement_snapshot FOR INSERT TO ldc_finance_owner WITH CHECK (true);
CREATE POLICY finance_api_select ON ldc_finance.statement_snapshot FOR SELECT TO ldc_finance_owner USING (true);

SET LOCAL ROLE ldc_finance_owner;

-- 2. The figures computed from facts (the step 4 statement view, unchanged), now used only when freezing.
CREATE FUNCTION ldc_finance_api.statement_figures(p_statement uuid) RETURNS jsonb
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
        -- How each operational figure is scoped. All are taken from facts dated at or before as_of and
        -- frozen when the statement is issued.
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

-- 3. A statement is read from its snapshot. Only a statement still being issued (no snapshot yet, inside the
-- issuing transaction) is computed from facts.
CREATE OR REPLACE FUNCTION ldc_finance_api.statement_view(p_statement uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(
        (SELECT s.figures || jsonb_build_object('frozen_at', s.frozen_at, 'snapshot_basis', s.snapshot_basis)
         FROM ldc_finance.statement_snapshot s WHERE s.financial_statement_id = p_statement),
        ldc_finance_api.statement_figures(p_statement))
$$;

-- 4. Issuing a statement freezes it.
CREATE OR REPLACE FUNCTION ldc_finance_api.issue_statement(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.statement.issue.v1';
DECLARE v_kind text := p_body->>'period_kind';
DECLARE v_from date;
DECLARE v_through date;
DECLARE v_start timestamptz;
DECLARE v_next timestamptz;
DECLARE v_id uuid;
DECLARE v_instant timestamptz := clock_timestamp();
BEGIN
    BEGIN
        v_from := (p_body->>'from_date')::date;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_from IS NULL OR v_kind IS NULL OR v_kind NOT IN ('monthly', 'annual')
       OR (v_kind = 'monthly' AND extract(day FROM v_from) <> 1) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    v_through := (v_from + CASE v_kind WHEN 'monthly' THEN interval '1 month' ELSE interval '1 year' END)::date - 1;
    -- Inclusive local start, exclusive next local start (a posting exactly at midnight belongs to the new period).
    v_start := v_from::timestamp AT TIME ZONE 'Africa/Algiers';
    v_next := (v_through + 1)::timestamp AT TIME ZONE 'Africa/Algiers';
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.statement_view(v_id); END IF;

    v_id := gen_random_uuid();
    PERFORM ldc_service.write_audit(p_actor, 'finance.statement.issued', 'financial_statement', v_id, p_correlation,
        v_kind, 'finance.read');
    INSERT INTO ldc_finance.financial_statement(financial_statement_id, period_kind, from_date, through_date, as_of,
        report_scope, issued_at, recognition_period_start, next_recognition_period_start)
    VALUES (v_id, v_kind, v_from, v_through, v_instant, 'club', v_instant, v_start, v_next);
    INSERT INTO ldc_finance.statement_posting(financial_statement_id, ledger_posting_id)
    SELECT v_id, l.ledger_posting_id FROM ldc_finance.ledger_posting l
    WHERE l.posted_at >= v_start AND l.posted_at < v_next AND l.posted_at <= v_instant;
    -- Round 2 (E-S02): freeze every figure now, in the issuing transaction. Facts committed later, even with an
    -- earlier date, never change this statement.
    INSERT INTO ldc_finance.statement_snapshot(financial_statement_id, figures, frozen_at, snapshot_basis)
    VALUES (v_id, ldc_finance_api.statement_figures(v_id), v_instant, 'issued');
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.statement_view(v_id);
END;
$$;

-- 5. Statements issued before this migration: frozen once, now, from the facts dated at or before their cutoff.
INSERT INTO ldc_finance.statement_snapshot(financial_statement_id, figures, frozen_at, snapshot_basis)
SELECT s.financial_statement_id, ldc_finance_api.statement_figures(s.financial_statement_id), clock_timestamp(),
       'upgrade'
FROM ldc_finance.financial_statement s
WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.statement_snapshot x
                  WHERE x.financial_statement_id = s.financial_statement_id);

RESET ROLE;
