-- Connect Package A annual membership to Package E's authoritative obligations and coverage.
SET LOCAL search_path = pg_catalog;

GRANT SELECT (academic_year_id, finance_assessment_id) ON ldc_identity.annual_membership TO ldc_finance_owner;
GRANT SELECT (reviewer_actor_id, decision_time) ON ldc_identity.membership_decision TO ldc_finance_owner;
GRANT SELECT (student_identity_id, withdrawn_at) ON ldc_identity.membership_request TO ldc_finance_owner;
GRANT SELECT (occurred_at) ON ldc_shared.audit_event TO ldc_finance_owner;
CREATE POLICY finance_membership_approval_read ON ldc_shared.audit_event FOR SELECT TO ldc_finance_owner
    USING (action = 'identity.membership.approved' AND authority_exercised = 'membership.review/review/membership');

GRANT CREATE ON SCHEMA ldc_finance TO ldc_finance_owner;
SET LOCAL ROLE ldc_finance_owner;

-- Both entry points use the same assessment implementation and source lock.
CREATE FUNCTION ldc_finance_api.assess(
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

CREATE OR REPLACE FUNCTION ldc_finance_api.assess(p_actor uuid, p_body jsonb, p_correlation uuid) RETURNS jsonb
LANGUAGE sql SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.assess(p_actor, p_body, p_correlation, clock_timestamp())
$$;

-- Share the independent-approval rule with the existing balance calculations.
CREATE FUNCTION ldc_finance_api.approved_relief(p_obligation uuid, p_as_of timestamptz) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(sum(p.proposed_relief::numeric), 0) FROM ldc_finance.waiver_proposal p
    JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
    JOIN ldc_shared.historical_actor maker ON maker.historical_actor_id = p.proposer_actor_id
    JOIN ldc_shared.historical_actor checker ON checker.historical_actor_id = w.decision_actor_id
    WHERE p.obligation_id = p_obligation AND w.decision = 'approved' AND p.proposed_at <= w.decision_time
      AND w.decision_time <= p_as_of AND maker.person_id <> checker.person_id
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.approved_relief(p_obligation uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.approved_relief(p_obligation, 'infinity'::timestamptz)
$$;

-- Current finance and membership use the same coverage rules at their evaluation instant.
-- Hold and correction evidence continues to block coverage conservatively.
CREATE FUNCTION ldc_finance_api.coverage_view(p_obligation uuid, p_as_of timestamptz) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
DECLARE o ldc_finance.financial_obligation%ROWTYPE;
DECLARE verified numeric;
DECLARE relief numeric;
DECLARE remaining numeric;
BEGIN
    SELECT * INTO o FROM ldc_finance.financial_obligation WHERE financial_obligation_id = p_obligation;
    IF NOT FOUND THEN RETURN '{"status":"unavailable"}'; END IF;
    IF EXISTS (SELECT 1 FROM ldc_finance.refund_review r WHERE r.obligation_id = p_obligation)
       OR EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a
                  WHERE a.obligation_id = p_obligation AND a.adjusted_allocation_id IS NOT NULL) THEN
        RETURN '{"status":"unavailable"}';
    END IF;
    verified := ldc_finance_api.verified_to(p_obligation, p_as_of);
    relief := ldc_finance_api.approved_relief(p_obligation, p_as_of);
    remaining := greatest(o.assessed_amount - verified - relief, 0);
    RETURN jsonb_build_object(
        'status', CASE WHEN remaining = 0 THEN 'satisfied' ELSE 'unsatisfied' END,
        'obligation_id', o.financial_obligation_id,
        -- Finance facts are append-only, so this count only grows when coverage evidence changes.
        'source_version', (SELECT count(*) FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation)
            + (SELECT count(*) FROM ldc_finance.payment_verification v WHERE v.payment_receipt_id IN (
                  SELECT a.payment_receipt_id FROM ldc_finance.payment_allocation a WHERE a.obligation_id = p_obligation))
            + (SELECT count(*) FROM ldc_finance.waiver_decision w JOIN ldc_finance.waiver_proposal p
                  ON p.waiver_proposal_id = w.waiver_proposal_id WHERE p.obligation_id = p_obligation),
        'as_of', p_as_of,
        'assessed', ldc_finance_api.money(o.assessed_amount),
        'verified', ldc_finance_api.money(verified),
        'approved_relief', ldc_finance_api.money(relief),
        'remaining', ldc_finance_api.money(remaining));
END;
$$;

CREATE OR REPLACE FUNCTION ldc_finance_api.coverage_view(p_obligation uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT ldc_finance_api.coverage_view(p_obligation, statement_timestamp())
$$;

CREATE FUNCTION ldc_finance_api.membership_source(p_term uuid, p_person uuid, p_year uuid)
RETURNS TABLE (request_id uuid, reviewer_id uuid, approved_at timestamptz, assessment_id uuid)
LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT q.membership_request_id, d.reviewer_actor_id, d.decision_time, t.finance_assessment_id
    FROM ldc_identity.annual_membership t
    JOIN ldc_identity.membership_decision d USING (membership_decision_id)
    JOIN ldc_identity.membership_request q USING (membership_request_id)
    JOIN ldc_identity.membership_identity m USING (membership_identity_id)
    JOIN ldc_identity.student_identity s ON s.student_identity_id = m.student_identity_id
    WHERE t.annual_membership_id = p_term AND s.person_id = p_person
      AND t.academic_year_id = p_year AND q.academic_year_id = p_year
      AND d.outcome = 'approved' AND q.withdrawn_at IS NULL
      AND q.student_identity_id = m.student_identity_id
$$;

REVOKE ALL ON FUNCTION ldc_finance_api.assess(uuid, jsonb, uuid, timestamptz),
    ldc_finance_api.approved_relief(uuid, timestamptz),
    ldc_finance_api.coverage_view(uuid, timestamptz),
    ldc_finance_api.membership_source(uuid, uuid, uuid)
FROM PUBLIC, anon, authenticated, service_role, ldc_app_runtime, ldc_worker_runtime;

CREATE FUNCTION ldc_finance.assess_membership_v1(
    p_term uuid, p_person uuid, p_year uuid, p_approved_at timestamptz
) RETURNS uuid LANGUAGE plpgsql STRICT SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE actor uuid;
DECLARE correlation uuid;
DECLARE result jsonb;
BEGIN
    -- The guarded membership command has already recorded the approval audit and decision.
    -- Recover attribution from that evidence within the approval transaction.
    SELECT h.person_id, ldc_finance_api.parse_uuid(
        (CASE WHEN e.action = 'identity.membership.approved' THEN e.subject_description::jsonb END)->>'correlation')
    INTO STRICT actor, correlation
    FROM ldc_finance_api.membership_source(p_term, p_person, p_year) s
    JOIN ldc_shared.historical_actor h ON h.historical_actor_id = s.reviewer_id
    JOIN ldc_shared.audit_event e ON e.historical_actor_id = s.reviewer_id
    WHERE s.approved_at = p_approved_at AND isfinite(p_approved_at)
      AND e.action = 'identity.membership.approved' AND e.occurred_at >= s.approved_at
      AND (CASE WHEN e.action = 'identity.membership.approved' THEN e.subject_description::jsonb END)
          @> jsonb_build_object('version', 1, 'type', 'membership_request', 'id', s.request_id);

    IF actor IS NULL OR correlation IS NULL THEN RETURN NULL; END IF;
    result := ldc_finance_api.assess(actor,
        jsonb_build_object('source_kind', 'annual_dues', 'source_id', p_term, 'person_id', p_person),
        correlation, p_approved_at);
    RETURN ldc_finance_api.parse_uuid(result->>'id');
EXCEPTION
    WHEN no_data_found OR too_many_rows THEN RETURN NULL;
END;
$$;

CREATE FUNCTION ldc_finance.membership_coverage_v1(
    p_term uuid, p_person uuid, p_year uuid, p_assessment uuid, p_as_of timestamptz
) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT CASE ldc_finance_api.coverage_view(o.financial_obligation_id, p_as_of)->>'status'
               WHEN 'satisfied' THEN true
               WHEN 'unsatisfied' THEN false
           END
    FROM ldc_finance_api.membership_source(p_term, p_person, p_year) s
    JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = p_term
    JOIN ldc_finance.annual_fee_edition f USING (annual_fee_edition_id)
    WHERE isfinite(p_as_of) AND s.approved_at <= p_as_of AND o.assessed_at <= p_as_of
      AND f.academic_year_id = p_year
      AND s.assessment_id IS NOT DISTINCT FROM p_assessment
      AND (p_assessment IS NULL OR o.financial_obligation_id = p_assessment)
$$;

REVOKE ALL ON FUNCTION ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz),
    ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz)
FROM PUBLIC, anon, authenticated, service_role, ldc_app_runtime, ldc_worker_runtime;
GRANT EXECUTE ON FUNCTION ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz) TO ldc_identity_owner;
GRANT EXECUTE ON FUNCTION ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz) TO ldc_actor_reader;

RESET ROLE;
REVOKE CREATE ON SCHEMA ldc_finance FROM ldc_finance_owner;
