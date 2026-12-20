-- Task 013E.4. Budgets with nested limits, expense control and overruns, statements and exports.
-- Facts stay insert-only. Committed, released and spent amounts are derived from later decisions.
-- The optional public summary (FR-FIN-016) stays closed.
SET LOCAL search_path = pg_catalog;

-- 1. Least-privilege table access.
GRANT INSERT, SELECT ON ldc_finance.financial_category, ldc_finance.annual_budget, ldc_finance.category_allocation,
    ldc_finance.event_allocation, ldc_finance.budget_revision, ldc_finance.financial_commitment,
    ldc_finance.expense_distribution, ldc_finance.overrun_request, ldc_finance.overrun_decision,
    ldc_finance.posting_budget_use, ldc_finance.distribution_budget_revision, ldc_finance.financial_statement,
    ldc_finance.statement_posting, ldc_finance.report_export, ldc_finance.supporting_document
TO ldc_finance_owner;
-- Proof is D's asset. Finance reads only what proves it is cleared finance evidence (FR-FIN-005).
GRANT USAGE ON SCHEMA ldc_content TO ldc_finance_owner;
GRANT SELECT (media_asset_id, purpose, clearance, withdrawn_at, soft_deleted_at, purged_at)
    ON ldc_content.media_asset TO ldc_finance_owner;
GRANT SELECT (event_id) ON ldc_event.event TO ldc_finance_owner;

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_finance.financial_category', 'ldc_finance.annual_budget', 'ldc_finance.category_allocation',
        'ldc_finance.event_allocation', 'ldc_finance.budget_revision', 'ldc_finance.financial_commitment',
        'ldc_finance.expense_distribution', 'ldc_finance.overrun_request', 'ldc_finance.overrun_decision',
        'ldc_finance.posting_budget_use', 'ldc_finance.distribution_budget_revision', 'ldc_finance.financial_statement',
        'ldc_finance.statement_posting', 'ldc_finance.report_export', 'ldc_finance.supporting_document'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_insert ON %s FOR INSERT TO ldc_finance_owner WITH CHECK (true)', tab);
        EXECUTE format('CREATE POLICY finance_api_select ON %s FOR SELECT TO ldc_finance_owner USING (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY['ldc_content.media_asset', 'ldc_event.event']::regclass[] LOOP
        EXECUTE format('CREATE POLICY finance_api_select ON %s FOR SELECT TO ldc_finance_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

SET LOCAL ROLE ldc_finance_owner;

-- ===================================================================================================
-- 2. Budget levels (FR-FIN-012, BR-FIN-005). A level is an annual budget, a category allocation or an
-- event allocation. Its limit is its latest revision; earlier revisions stay as history.
-- ===================================================================================================

CREATE FUNCTION ldc_finance_api.level_revision(p_level uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT r.budget_revision_id FROM ldc_finance.budget_revision r
    WHERE p_level IN (r.annual_budget_id, r.category_allocation_id, r.event_allocation_id)
    ORDER BY r.effective_at DESC, r.budget_revision_id DESC LIMIT 1
$$;

CREATE FUNCTION ldc_finance_api.level_limit(p_level uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT allocated_limit::numeric FROM ldc_finance.budget_revision
    WHERE budget_revision_id = ldc_finance_api.level_revision(p_level)
$$;

-- The annual budget a level belongs to.
CREATE FUNCTION ldc_finance_api.level_budget(p_level uuid) RETURNS uuid
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(
        (SELECT annual_budget_id FROM ldc_finance.annual_budget WHERE annual_budget_id = p_level),
        (SELECT annual_budget_id FROM ldc_finance.category_allocation WHERE category_allocation_id = p_level),
        (SELECT c.annual_budget_id FROM ldc_finance.event_allocation e
         JOIN ldc_finance.category_allocation c ON c.category_allocation_id = e.category_allocation_id
         WHERE e.event_allocation_id = p_level))
$$;

-- Expense shares charged to a level (an annual budget is charged through its categories).
CREATE FUNCTION ldc_finance_api.level_shares(p_level uuid) RETURNS SETOF ldc_finance.expense_distribution
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT x.* FROM ldc_finance.expense_distribution x
    WHERE x.event_allocation_id = p_level OR x.category_allocation_id = p_level
       OR x.category_allocation_id IN (SELECT c.category_allocation_id FROM ldc_finance.category_allocation c
                                       WHERE c.annual_budget_id = p_level)
$$;

-- Reserved: shares of submitted expenses with no posting decision yet. A rejection releases them.
CREATE FUNCTION ldc_finance_api.level_committed(p_level uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(x.applied_amount::numeric), 0) FROM ldc_finance_api.level_shares(p_level) x
    WHERE NOT EXISTS (SELECT 1 FROM ldc_finance.posting_decision d WHERE d.financial_movement_id = x.movement_id)
$$;

-- Spent: recognized at posting, once; approved reversals subtract.
CREATE FUNCTION ldc_finance_api.level_posted(p_level uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(u.recognized_amount::numeric), 0) FROM ldc_finance.posting_budget_use u
    WHERE u.expense_distribution_id IN (SELECT x.expense_distribution_id FROM ldc_finance_api.level_shares(p_level) x)
$$;

-- Limits handed down to child levels. A child limit never adds to its parent.
CREATE FUNCTION ldc_finance_api.level_distributed(p_level uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((SELECT sum(ldc_finance_api.level_limit(c.category_allocation_id))
                     FROM ldc_finance.category_allocation c WHERE c.annual_budget_id = p_level), 0)
         + coalesce((SELECT sum(ldc_finance_api.level_limit(e.event_allocation_id))
                     FROM ldc_finance.event_allocation e WHERE e.category_allocation_id = p_level), 0)
$$;

CREATE FUNCTION ldc_finance_api.level_view(p_level uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'limit', ldc_finance_api.money(t.lim),
        'revisions', (SELECT count(*) FROM ldc_finance.budget_revision r
                      WHERE p_level IN (r.annual_budget_id, r.category_allocation_id, r.event_allocation_id)),
        'distributed', ldc_finance_api.money(t.distributed),
        'undistributed', ldc_finance_api.money(t.lim - t.distributed),
        'committed', ldc_finance_api.money(t.committed),
        'posted', ldc_finance_api.money(t.posted),
        'available', ldc_finance_api.money(t.lim - t.committed - t.posted))
    FROM (SELECT ldc_finance_api.level_limit(p_level) AS lim, ldc_finance_api.level_distributed(p_level) AS distributed,
                 ldc_finance_api.level_committed(p_level) AS committed, ldc_finance_api.level_posted(p_level) AS posted) t
$$;

CREATE FUNCTION ldc_finance_api.budget_view(p_budget uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object(
        'id', b.annual_budget_id, 'designation', b.period_designation,
        'period_start', b.period_start, 'period_end', b.period_end, 'standing', b.plan_standing)
        || ldc_finance_api.level_view(b.annual_budget_id)
        || jsonb_build_object('categories', coalesce((
            SELECT jsonb_agg(jsonb_build_object(
                'id', c.category_allocation_id, 'category_id', c.financial_category_id,
                'label', fc.classification_label, 'purpose', c.allocation_purpose)
                || ldc_finance_api.level_view(c.category_allocation_id)
                || jsonb_build_object('events', coalesce((
                    SELECT jsonb_agg(jsonb_build_object('id', e.event_allocation_id, 'event_id', e.event_id,
                        'purpose', e.purpose) || ldc_finance_api.level_view(e.event_allocation_id)
                        ORDER BY e.purpose, e.event_allocation_id)
                    FROM ldc_finance.event_allocation e WHERE e.category_allocation_id = c.category_allocation_id), '[]'))
                ORDER BY fc.classification_label, c.category_allocation_id)
            FROM ldc_finance.category_allocation c
            JOIN ldc_finance.financial_category fc ON fc.financial_category_id = c.financial_category_id
            WHERE c.annual_budget_id = b.annual_budget_id), '[]'))
    FROM ldc_finance.annual_budget b WHERE b.annual_budget_id = p_budget
$$;

CREATE FUNCTION ldc_finance_api.category_view(p_category uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', financial_category_id, 'label', classification_label,
        'income_proof_required', income_proof_required, 'active_from', active_from, 'retired_on', retired_on)
    FROM ldc_finance.financial_category WHERE financial_category_id = p_category
$$;

CREATE FUNCTION ldc_finance_api.add_revision(p_actor_id uuid, p_level uuid, p_kind text, p_limit numeric, p_reason text)
RETURNS void LANGUAGE sql SET search_path = pg_catalog AS $$
    INSERT INTO ldc_finance.budget_revision(budget_revision_id, allocated_limit, effective_at, reason,
        annual_budget_id, category_allocation_id, event_allocation_id, recorder_actor_id)
    VALUES (gen_random_uuid(), p_limit, clock_timestamp(), p_reason,
        CASE WHEN p_kind = 'budget' THEN p_level END, CASE WHEN p_kind = 'category' THEN p_level END,
        CASE WHEN p_kind = 'event' THEN p_level END, p_actor_id)
$$;

CREATE FUNCTION ldc_finance_api.create_category(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.category.create.v1';
DECLARE v_label text := ldc_finance_api.clean_text(p_body->>'label');
DECLARE v_proof text := p_body->>'income_proof_required';
DECLARE v_id uuid;
BEGIN
    IF v_key IS NULL OR v_label IS NULL OR length(v_label) > 120 OR v_proof IS NULL OR v_proof NOT IN ('true', 'false') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.category_view(v_id); END IF;
    PERFORM pg_advisory_xact_lock(1509, 0);
    IF EXISTS (SELECT 1 FROM ldc_finance.financial_category WHERE lower(classification_label) = lower(v_label)) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    v_id := gen_random_uuid();
    PERFORM ldc_service.write_audit(p_actor, 'finance.category.created', 'financial_category', v_id, p_correlation,
        NULL, 'finance.budget');
    INSERT INTO ldc_finance.financial_category(financial_category_id, classification_label, income_proof_required,
        active_from)
    VALUES (v_id, v_label, v_proof::boolean, ldc_finance_api.algiers_date(clock_timestamp()));
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.category_view(v_id);
END;
$$;

-- An annual plan with its first limit. Plans never overlap.
CREATE FUNCTION ldc_finance_api.create_budget(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.budget.create.v1';
DECLARE v_designation text := ldc_finance_api.clean_text(p_body->>'designation');
DECLARE v_limit numeric := ldc_finance_api.parse_dzd(p_body->>'limit');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_start date;
DECLARE v_end date;
DECLARE v_id uuid;
DECLARE v_actor uuid;
BEGIN
    BEGIN
        v_start := (p_body->>'period_start')::date;
        v_end := (p_body->>'period_end')::date;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_designation IS NULL OR length(v_designation) > 120 OR v_limit IS NULL OR v_limit <= 0
       OR v_reason IS NULL OR v_start IS NULL OR v_end IS NULL OR v_end <= v_start OR v_end > v_start + 366 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.budget_view(v_id); END IF;
    PERFORM pg_advisory_xact_lock(1509, 1);
    IF EXISTS (SELECT 1 FROM ldc_finance.annual_budget b WHERE b.period_start <= v_end AND v_start <= b.period_end) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    v_id := gen_random_uuid();
    v_actor := ldc_service.write_audit(p_actor, 'finance.budget.created', 'annual_budget', v_id, p_correlation,
        v_reason, 'finance.budget');
    INSERT INTO ldc_finance.annual_budget(annual_budget_id, period_designation, period_start, period_end, plan_standing)
    VALUES (v_id, v_designation, v_start, v_end, 'active');
    PERFORM ldc_finance_api.add_revision(v_actor, v_id, 'budget', v_limit, v_reason);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.budget_view(v_id);
END;
$$;

-- A category allocation inside a plan, or an event allocation inside a category allocation.
-- The same event may be funded from several categories, each with its own single parent.
CREATE FUNCTION ldc_finance_api.allocate_budget(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.budget.allocate.v1';
DECLARE v_parent uuid := ldc_finance_api.parse_uuid(p_body->>'parent_id');
DECLARE v_category uuid := ldc_finance_api.parse_uuid(p_body->>'category_id');
DECLARE v_event uuid := ldc_finance_api.parse_uuid(p_body->>'event_id');
DECLARE v_purpose text := ldc_finance_api.clean_text(p_body->>'purpose');
DECLARE v_limit numeric := ldc_finance_api.parse_dzd(p_body->>'limit');
DECLARE v_reason text := ldc_finance_api.clean_text(p_body->>'reason');
DECLARE v_budget uuid;
DECLARE v_id uuid;
DECLARE v_actor uuid;
BEGIN
    IF v_key IS NULL OR v_parent IS NULL OR v_purpose IS NULL OR v_reason IS NULL OR v_limit IS NULL OR v_limit <= 0
       OR num_nonnulls(v_category, v_event) <> 1 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    v_id := ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body);
    IF v_id IS NOT NULL THEN RETURN ldc_finance_api.budget_view(ldc_finance_api.level_budget(v_id)); END IF;

    v_budget := ldc_finance_api.level_budget(v_parent);
    IF v_budget IS NULL THEN RETURN '{"error":"not_found"}'; END IF;
    PERFORM pg_advisory_xact_lock(1508, hashtext(v_budget::text));
    -- Categories hang under a plan; events hang under a category allocation. Nothing else.
    IF (v_category IS NOT NULL AND v_parent <> v_budget)
       OR (v_event IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ldc_finance.category_allocation
                                               WHERE category_allocation_id = v_parent)) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    IF (v_category IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ldc_finance.financial_category
                                               WHERE financial_category_id = v_category AND retired_on IS NULL))
       OR (v_event IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ldc_event.event WHERE event_id = v_event)) THEN
        RETURN '{"error":"not_found"}';
    END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.category_allocation
               WHERE annual_budget_id = v_parent AND financial_category_id = v_category)
       OR EXISTS (SELECT 1 FROM ldc_finance.event_allocation
                  WHERE category_allocation_id = v_parent AND event_id = v_event) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    IF ldc_finance_api.level_distributed(v_parent) + v_limit > ldc_finance_api.level_limit(v_parent) THEN
        RETURN '{"error":"budget_exceeded"}';
    END IF;

    v_id := gen_random_uuid();
    v_actor := ldc_service.write_audit(p_actor, 'finance.budget.allocated', 'budget_level', v_id, p_correlation,
        v_reason, 'finance.budget');
    IF v_category IS NOT NULL THEN
        INSERT INTO ldc_finance.category_allocation(category_allocation_id, allocation_purpose, annual_budget_id,
            financial_category_id)
        VALUES (v_id, v_purpose, v_parent, v_category);
        PERFORM ldc_finance_api.add_revision(v_actor, v_id, 'category', v_limit, v_reason);
    ELSE
        INSERT INTO ldc_finance.event_allocation(event_allocation_id, purpose, category_allocation_id, event_id)
        VALUES (v_id, v_purpose, v_parent, v_event);
        PERFORM ldc_finance_api.add_revision(v_actor, v_id, 'event', v_limit, v_reason);
    END IF;
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.budget_view(v_budget);
END;
$$;

-- A new dated limit for any level. It must still cover its children and fit inside its parent.
-- Overrun approvals bound to the previous limit become stale (FR-FIN-013).
CREATE FUNCTION ldc_finance_api.revise_budget(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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

-- ===================================================================================================
-- 3. Expenses (FR-FIN-005/013, D038). Exact shares, cleared proof, every limit checked under one lock.
-- ===================================================================================================

-- Every overrun of this movement is approved against a limit that is still current.
CREATE FUNCTION ldc_finance_api.overruns_cleared(p_movement uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT NOT EXISTS (
        SELECT 1 FROM ldc_finance.overrun_request o
        JOIN ldc_finance.budget_revision r ON r.budget_revision_id = o.budget_revision_id
        WHERE o.financial_movement_id = p_movement
          AND (NOT EXISTS (SELECT 1 FROM ldc_finance.overrun_decision d
                           WHERE d.overrun_request_id = o.overrun_request_id AND d.finding = 'approved')
               OR ldc_finance_api.level_revision(coalesce(r.annual_budget_id, r.category_allocation_id,
                                                          r.event_allocation_id)) <> r.budget_revision_id))
$$;

CREATE FUNCTION ldc_finance_api.expense_view(p_movement uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.movement_view(p_movement) || jsonb_build_object(
        'proof_attached', EXISTS (SELECT 1 FROM ldc_finance.supporting_document s WHERE s.financial_movement_id = p_movement),
        'shares', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', x.expense_distribution_id,
                'category_allocation_id', x.category_allocation_id, 'event_allocation_id', x.event_allocation_id,
                'amount', ldc_finance_api.money(x.applied_amount)) ORDER BY x.share_order)
            FROM ldc_finance.expense_distribution x WHERE x.movement_id = p_movement), '[]'),
        'overruns', coalesce((
            SELECT jsonb_agg(jsonb_build_object('id', o.overrun_request_id,
                'level_id', coalesce(r.annual_budget_id, r.category_allocation_id, r.event_allocation_id),
                'excess', ldc_finance_api.money(o.requested_excess), 'justification', o.justification,
                'status', coalesce(d.finding, 'pending'),
                'stale', ldc_finance_api.level_revision(coalesce(r.annual_budget_id, r.category_allocation_id,
                                                                r.event_allocation_id)) <> r.budget_revision_id)
                ORDER BY o.submitted_at, o.overrun_request_id)
            FROM ldc_finance.overrun_request o
            JOIN ldc_finance.budget_revision r ON r.budget_revision_id = o.budget_revision_id
            LEFT JOIN ldc_finance.overrun_decision d ON d.overrun_request_id = o.overrun_request_id
            WHERE o.financial_movement_id = p_movement), '[]'))
$$;

-- Requested shares as rows, in submitted order. Invalid values become NULL; the caller rejects them.
CREATE FUNCTION ldc_finance_api.expense_shares(p_shares jsonb)
RETURNS TABLE (share_order bigint, category_allocation_id uuid, event_allocation_id uuid, amount numeric, malformed boolean)
LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT t.ord, ldc_finance_api.parse_uuid(t.e->>'category_allocation_id'),
           ldc_finance_api.parse_uuid(t.e->>'event_allocation_id'), ldc_finance_api.parse_dzd(t.e->>'amount'),
           ldc_finance_api.parse_uuid(t.e->>'category_allocation_id') IS NULL
           OR ldc_finance_api.parse_dzd(t.e->>'amount') IS NULL OR ldc_finance_api.parse_dzd(t.e->>'amount') <= 0
           OR (t.e->>'event_allocation_id' IS NOT NULL AND ldc_finance_api.parse_uuid(t.e->>'event_allocation_id') IS NULL)
    FROM jsonb_array_elements(CASE WHEN jsonb_typeof(p_shares) = 'array' THEN p_shares ELSE '[]' END)
         WITH ORDINALITY AS t(e, ord)
$$;

-- Each affected level with the new amount charged to it, its current use and its excess.
CREATE FUNCTION ldc_finance_api.expense_levels(p_budget uuid, p_shares jsonb)
RETURNS TABLE (level_id uuid, amount numeric, excess numeric)
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    WITH s AS (SELECT * FROM ldc_finance_api.expense_shares(p_shares)),
    levels AS (
        SELECT p_budget AS level_id, sum(s.amount) AS amount FROM s
        UNION ALL SELECT s.category_allocation_id, sum(s.amount) FROM s GROUP BY s.category_allocation_id
        UNION ALL SELECT s.event_allocation_id, sum(s.amount) FROM s
                  WHERE s.event_allocation_id IS NOT NULL GROUP BY s.event_allocation_id)
    SELECT l.level_id, l.amount,
           ldc_finance_api.level_committed(l.level_id) + ldc_finance_api.level_posted(l.level_id) + l.amount
           - ldc_finance_api.level_limit(l.level_id)
    FROM levels l
$$;

CREATE FUNCTION ldc_finance_api.submit_expense(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
BEGIN
    BEGIN
        v_effective := (p_body->>'effective_date')::date;
    EXCEPTION WHEN others THEN
        RETURN '{"error":"invalid_input"}';
    END;
    IF v_key IS NULL OR v_description IS NULL OR v_amount IS NULL OR v_amount <= 0 OR v_effective IS NULL
       OR (p_body->>'overrun_justification' IS NOT NULL AND v_justification IS NULL)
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
    VALUES (v_movement, 'expense', 'original', v_amount, v_description, v_effective, 'submitted', v_actor, v_instant, 1);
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
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_movement);
    RETURN ldc_finance_api.expense_view(v_movement);
END;
$$;

-- The independent president approves or rejects one overrun request (with MFA, via the command gate).
CREATE FUNCTION ldc_finance_api.decide_overrun(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE v_key uuid := ldc_finance_api.parse_uuid(p_body->>'idempotency_key');
DECLARE v_scope constant text := 'finance.overrun.decide.v1';
DECLARE v_request uuid := ldc_finance_api.parse_uuid(p_body->>'overrun_id');
DECLARE v_finding text := p_body->>'decision';
DECLARE v_basis text := ldc_finance_api.clean_text(p_body->>'basis');
DECLARE v_row ldc_finance.overrun_request%ROWTYPE;
DECLARE v_actor uuid;
BEGIN
    IF v_key IS NULL OR v_request IS NULL OR v_basis IS NULL OR v_finding IS NULL
       OR v_finding NOT IN ('approved', 'rejected') THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    PERFORM pg_advisory_xact_lock(1502, hashtext(p_actor::text || '/' || v_key::text));
    SELECT * INTO v_row FROM ldc_finance.overrun_request WHERE overrun_request_id = v_request;
    IF NOT FOUND THEN RETURN '{"error":"not_found"}'; END IF;
    IF ldc_service.completed_identity_request(v_scope, p_actor, v_key, p_body) IS NOT NULL THEN
        RETURN ldc_finance_api.expense_view(v_row.financial_movement_id);
    END IF;
    PERFORM pg_advisory_xact_lock(1506, hashtext(v_row.financial_movement_id::text));
    IF ldc_finance_api.person_of(v_row.requester_actor_id) = p_actor THEN RETURN '{"error":"forbidden"}'; END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.overrun_decision WHERE overrun_request_id = v_request)
       OR EXISTS (SELECT 1 FROM ldc_finance.posting_decision WHERE financial_movement_id = v_row.financial_movement_id) THEN
        RETURN '{"error":"conflict"}';
    END IF;
    v_actor := ldc_service.write_audit(p_actor, 'finance.overrun.' || v_finding, 'overrun_request', v_request,
        p_correlation, v_basis, 'finance.validate');
    INSERT INTO ldc_finance.overrun_decision(overrun_decision_id, finding, decided_at, decision_basis,
        overrun_request_id, approver_actor_id)
    VALUES (gen_random_uuid(), v_finding, clock_timestamp(), v_basis, v_request, v_actor);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_request);
    RETURN ldc_finance_api.expense_view(v_row.financial_movement_id);
END;
$$;

-- ===================================================================================================
-- 4. Statements (FR-FIN-014, BR-FIN-006). A statement freezes the set of approved postings recognized in
-- [local start, next local start) in Africa/Algiers, as of its issue instant. Totals derive from that set.
-- ===================================================================================================

CREATE FUNCTION ldc_finance_api.statement_view(p_statement uuid) RETURNS jsonb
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
        'verified_collections', (SELECT ldc_finance_api.money(sum(a.allocated_amount))
                                 FROM ldc_finance.payment_allocation a
                                 WHERE a.payment_allocation_id IN (
                                     SELECT va.payment_allocation_id FROM ldc_finance.verification_allocation va
                                     JOIN ldc_finance.payment_verification v
                                       ON v.payment_verification_id = va.payment_verification_id
                                     WHERE v.finding = 'verified' AND v.checked_at >= st.recognition_period_start
                                       AND v.checked_at < least(st.next_recognition_period_start, st.as_of))),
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

CREATE FUNCTION ldc_finance_api.statements(p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object('id', s.financial_statement_id, 'period_kind', s.period_kind,
               'from_date', s.from_date, 'through_date', s.through_date, 'issued_at', s.issued_at)
               ORDER BY s.issued_at DESC, s.financial_statement_id DESC), '[]')
    FROM (SELECT * FROM ldc_finance.financial_statement
          ORDER BY issued_at DESC, financial_statement_id DESC LIMIT 50) s
$$;

CREATE FUNCTION ldc_finance_api.issue_statement(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.statement_view(v_id);
END;
$$;

-- ===================================================================================================
-- 5. Exports (FR-FIN-015). The request is recorded; the PDF or XLSX file is rendered by the API from the
-- frozen statement at each download, after access is checked again. No partial file is ever stored.
-- ===================================================================================================

CREATE FUNCTION ldc_finance_api.export_view(p_export uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', report_export_id, 'statement_id', financial_statement_id, 'format', format,
        'outcome', outcome, 'requested_at', requested_at, 'produced_at', produced_at)
    FROM ldc_finance.report_export WHERE report_export_id = p_export
$$;

CREATE FUNCTION ldc_finance_api.request_export(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
    VALUES (v_id, v_instant, v_format, 'available', v_instant, v_statement, v_actor);
    PERFORM ldc_service.complete_identity_request(v_scope, p_actor, v_key, p_body, v_id);
    RETURN ldc_finance_api.export_view(v_id);
END;
$$;

-- Only the requester, while still holding finance.export (checked by the command gate), gets the data.
CREATE FUNCTION ldc_finance_api.export_file(p_actor uuid, p_body jsonb) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce((
        SELECT jsonb_build_object('export', ldc_finance_api.export_view(e.report_export_id),
                                  'statement', ldc_finance_api.statement_view(e.financial_statement_id))
        FROM ldc_finance.report_export e
        WHERE e.report_export_id = ldc_finance_api.parse_uuid(p_body->>'export_id')
          AND ldc_finance_api.person_of(e.requester_actor_id) = p_actor), '{"error":"not_found"}')
$$;

-- ===================================================================================================
-- 6. Posting and corrections learn about budgets (replaces the E3 versions; all E3 rules are unchanged).
-- ===================================================================================================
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

CREATE OR REPLACE FUNCTION ldc_finance_api.open_correction(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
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
    -- E4: a budgeted expense is corrected by reversal only; the corrected expense is submitted again
    -- with its own shares, proof and limit checks.
    IF replacement_amount IS NOT NULL AND EXISTS (
           SELECT 1 FROM ldc_finance.expense_distribution x WHERE x.movement_id = original.financial_movement_id) THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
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

-- ===================================================================================================
-- 7. The entry point gains the E4 operations: finance.budget manages plans, finance.record submits
-- expenses, finance.validate decides overruns, finance.read issues statements, finance.export exports.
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
        WHEN 'submit_expense' THEN 'finance.record'
        WHEN 'decide_overrun' THEN 'finance.validate'
        WHEN 'create_category' THEN 'finance.budget'
        WHEN 'create_budget' THEN 'finance.budget'
        WHEN 'allocate_budget' THEN 'finance.budget'
        WHEN 'revise_budget' THEN 'finance.budget'
        WHEN 'issue_statement' THEN 'finance.read'
        WHEN 'statement' THEN 'finance.read'
        WHEN 'statements' THEN 'finance.read'
        WHEN 'request_export' THEN 'finance.export'
        WHEN 'export_file' THEN 'finance.export'
        WHEN 'categories' THEN '*' WHEN 'budgets' THEN '*' WHEN 'budget' THEN '*' WHEN 'expense' THEN '*'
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
                ('finance.refund_execute', 'execute', 'refund_execution'),
                ('finance.budget', 'manage', 'budget'),
                ('finance.read', 'read', 'finance_report'),
                ('finance.export', 'export', 'finance_report'))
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
