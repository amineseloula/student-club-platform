-- Task 013A.3. Membership lifecycle and fail-closed annual finance contracts.
SET LOCAL search_path = pg_catalog;

ALTER TABLE ldc_identity.review_policy_edition
    ADD COLUMN requires_additional_evidence boolean NOT NULL DEFAULT false;
ALTER TABLE ldc_identity.academic_year
    ADD COLUMN membership_revision bigint NOT NULL DEFAULT 1,
    ADD COLUMN membership_policy_edition_id uuid REFERENCES ldc_identity.review_policy_edition,
    ADD CONSTRAINT ck_membership_year_dates CHECK (starts_on < ends_on),
    ADD CONSTRAINT ex_membership_year_dates EXCLUDE USING gist (daterange(starts_on, ends_on, '[)') WITH &&),
    ADD CONSTRAINT ck_membership_intake_dates CHECK (
        ((applications_open IS NULL AND applications_close IS NULL) OR
         (applications_open IS NOT NULL AND applications_close IS NOT NULL
          AND applications_open < applications_close
          AND applications_close <= (ends_on::timestamp AT TIME ZONE 'Africa/Algiers')))
        AND
        ((late_opening IS NULL AND late_closing IS NULL AND late_criteria IS NULL) OR
         (late_opening IS NOT NULL AND late_closing IS NOT NULL AND nullif(btrim(late_criteria), '') IS NOT NULL
          AND late_opening < late_closing AND late_closing <= (ends_on::timestamp AT TIME ZONE 'Africa/Algiers')
          AND (applications_close IS NULL OR applications_close <= late_opening)))
    );
ALTER TABLE ldc_identity.membership_request
    ADD COLUMN verification_request_id uuid REFERENCES ldc_identity.verification_request,
    ADD COLUMN additional_evidence text;
CREATE UNIQUE INDEX uk_membership_pending_year
    ON ldc_identity.membership_request (student_identity_id, academic_year_id)
    WHERE review_stage = 'pending' AND withdrawn_at IS NULL;
CREATE INDEX ix_membership_own_history ON ldc_identity.membership_request
    (student_identity_id, submitted_at DESC, membership_request_id DESC);
CREATE INDEX ix_membership_pending_queue ON ldc_identity.membership_request
    (submitted_at DESC, membership_request_id DESC)
    WHERE review_stage = 'pending' AND withdrawn_at IS NULL;
CREATE INDEX ix_membership_year_requests ON ldc_identity.membership_request (academic_year_id);

-- Backfill the guarded year key from the original source chain, preserving legacy term dates.
ALTER TABLE ldc_identity.annual_membership
    ADD COLUMN academic_year_id uuid REFERENCES ldc_identity.academic_year,
    ADD COLUMN finance_assessment_id uuid,
    ADD CONSTRAINT ck_membership_term_dates CHECK (effective_from < effective_until);
UPDATE ldc_identity.annual_membership t
SET academic_year_id = q.academic_year_id
FROM ldc_identity.membership_decision d
JOIN ldc_identity.membership_request q USING (membership_request_id)
JOIN ldc_identity.membership_identity m USING (student_identity_id)
WHERE d.membership_decision_id = t.membership_decision_id AND d.outcome = 'approved'
  AND q.withdrawn_at IS NULL AND m.membership_identity_id = t.membership_identity_id;
ALTER TABLE ldc_identity.annual_membership
    ALTER COLUMN academic_year_id SET NOT NULL,
    ADD CONSTRAINT uk_membership_term_year UNIQUE (membership_identity_id, academic_year_id),
    ADD CONSTRAINT uk_membership_assessment UNIQUE (finance_assessment_id);

-- Legacy setup/import code may still insert using the original columns.
-- Every insert must follow the matching approved request and permanent identity.
CREATE FUNCTION ldc_identity.membership_term_origin() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE origin_year uuid;
BEGIN
    SELECT q.academic_year_id INTO origin_year
    FROM ldc_identity.membership_decision d JOIN ldc_identity.membership_request q USING (membership_request_id)
    JOIN ldc_identity.membership_identity m ON m.student_identity_id = q.student_identity_id
    WHERE d.membership_decision_id = NEW.membership_decision_id AND d.outcome = 'approved'
      AND q.withdrawn_at IS NULL AND m.membership_identity_id = NEW.membership_identity_id;
    IF origin_year IS NULL OR (NEW.academic_year_id IS NOT NULL AND NEW.academic_year_id <> origin_year) THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Invalid annual membership origin';
    END IF;
    NEW.academic_year_id := origin_year;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION ldc_identity.membership_term_origin() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER membership_term_origin
    BEFORE INSERT OR UPDATE OF membership_decision_id, membership_identity_id, academic_year_id
    ON ldc_identity.annual_membership FOR EACH ROW EXECUTE FUNCTION ldc_identity.membership_term_origin();

CREATE TABLE ldc_identity.membership_review_recusal (
    membership_request_id uuid NOT NULL REFERENCES ldc_identity.membership_request,
    reviewer_person_id uuid NOT NULL REFERENCES ldc_identity.person,
    reviewer_actor_id uuid NOT NULL REFERENCES ldc_shared.historical_actor,
    recused_at timestamptz NOT NULL CHECK (isfinite(recused_at)),
    reason text NOT NULL CHECK (length(btrim(reason)) BETWEEN 1 AND 2000),
    PRIMARY KEY (membership_request_id, reviewer_person_id)
);
ALTER TABLE ldc_identity.membership_review_recusal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity.membership_review_recusal FROM PUBLIC, anon, authenticated, service_role;

GRANT SELECT ON ldc_identity.academic_year, ldc_identity.membership_identity, ldc_identity.membership_request,
    ldc_identity.membership_decision, ldc_identity.annual_membership, ldc_identity.membership_review_recusal
TO ldc_identity_owner;
GRANT INSERT ON ldc_identity.academic_year, ldc_identity.membership_identity, ldc_identity.membership_request,
    ldc_identity.membership_decision, ldc_identity.annual_membership, ldc_identity.membership_review_recusal
TO ldc_identity_owner;
GRANT UPDATE (year_designation, starts_on, ends_on, applications_open, applications_close, late_opening,
    late_closing, late_criteria, membership_revision, membership_policy_edition_id)
ON ldc_identity.academic_year TO ldc_identity_owner;
GRANT UPDATE (review_stage, withdrawn_at) ON ldc_identity.membership_request TO ldc_identity_owner;
GRANT UPDATE (finance_assessment_id) ON ldc_identity.annual_membership TO ldc_identity_owner;
GRANT SELECT (academic_year_id, start_date, end_date) ON ldc_identity.calendar_interval TO ldc_identity_owner;
CREATE POLICY membership_calendar_intervals ON ldc_identity.calendar_interval
    FOR SELECT TO ldc_identity_owner USING (true);

-- Only the guarded disposable fixture installs an activation row. A logical copy or
-- server restart cannot carry activation to a different postmaster.
CREATE TABLE ldc_identity_api.membership_fixture_activation (
    server_started_at timestamptz PRIMARY KEY
);
ALTER TABLE ldc_identity_api.membership_fixture_activation ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ldc_identity_api.membership_fixture_activation
FROM PUBLIC, anon, authenticated, service_role, ldc_app_runtime, ldc_worker_runtime;
GRANT SELECT ON ldc_identity_api.membership_fixture_activation TO ldc_identity_owner;
CREATE POLICY membership_fixture_activation_select ON ldc_identity_api.membership_fixture_activation
    FOR SELECT TO ldc_identity_owner USING (true);

DO $policies$
DECLARE tab regclass;
BEGIN
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.academic_year', 'ldc_identity.membership_identity', 'ldc_identity.membership_request',
        'ldc_identity.membership_decision', 'ldc_identity.annual_membership', 'ldc_identity.membership_review_recusal'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY membership_api_select ON %s FOR SELECT TO ldc_identity_owner USING (true)', tab);
        EXECUTE format('CREATE POLICY membership_api_insert ON %s FOR INSERT TO ldc_identity_owner WITH CHECK (true)', tab);
    END LOOP;
    FOREACH tab IN ARRAY ARRAY[
        'ldc_identity.academic_year', 'ldc_identity.membership_request', 'ldc_identity.annual_membership'
    ]::regclass[] LOOP
        EXECUTE format('CREATE POLICY membership_api_update ON %s FOR UPDATE TO ldc_identity_owner USING (true)', tab);
    END LOOP;
END;
$policies$;

-- Package E creates and grants its own functions. No finance-schema placeholders
-- reserve those names or need to be replaced when the authoritative contract ships.
GRANT USAGE ON SCHEMA ldc_finance TO ldc_identity_owner;

SET LOCAL ROLE ldc_service_owner;
CREATE FUNCTION ldc_service.record_membership_decision(
    p_kind text, p_decision uuid, p_request uuid, p_instant timestamptz, p_correlation uuid
) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    INSERT INTO ldc_ops.transactional_outbox(intent_id, producer_module, event_kind, effect_ref,
        occurred_at, state, protected_payload)
    SELECT gen_random_uuid(), 'identity', p_kind, p_decision::text, p_instant, 'pending',
        jsonb_build_object('version', 1, 'kind', p_kind, 'producer', 'identity', 'effect_id', p_decision,
            'resource_id', p_request, 'occurred_at', p_instant, 'correlation_id', p_correlation)::text
    WHERE p_kind IN ('membership.approved', 'membership.renewed', 'membership.rejected')
$$;
REVOKE ALL ON FUNCTION ldc_service.record_membership_decision(text, uuid, uuid, timestamptz, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION ldc_service.record_membership_decision(text, uuid, uuid, timestamptz, uuid)
TO ldc_identity_owner;
RESET ROLE;

SET LOCAL ROLE ldc_identity_owner;

-- The same authoritative verification rule backs applicant snapshots, decision rechecks,
-- and the existing signed eligibility projection.
CREATE FUNCTION ldc_identity_api.verified_request_at(p_student uuid, p_instant timestamptz) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT CASE WHEN d.finding = 'verified' AND q.withdrawn_at IS NULL
        AND (SELECT count(*) FROM ldc_identity.academic_identifier_assignment i
             WHERE i.student_identity_id = p_student AND i.valid_from <= p_instant
               AND (i.valid_until IS NULL OR p_instant < i.valid_until)) = 1
        AND EXISTS (
            SELECT 1 FROM ldc_identity.verification_assignment link
            JOIN ldc_identity.academic_identifier_assignment i USING (academic_identifier_assignment_id)
            WHERE link.verification_request_id = q.verification_request_id
              AND i.student_identity_id = p_student AND i.valid_from <= p_instant
              AND (i.valid_until IS NULL OR p_instant < i.valid_until)
        ) THEN q.verification_request_id END
    FROM ldc_identity.verification_request q
    JOIN ldc_identity.verification_decision d USING (verification_request_id)
    WHERE q.student_identity_id = p_student AND d.decided_at <= p_instant
      AND (q.verification_purpose <> 'identifier_correction' OR d.finding = 'verified')
    ORDER BY d.decided_at DESC, (d.finding = 'verified' AND q.withdrawn_at IS NULL), q.verification_request_id
    LIMIT 1
$$;
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_actor_reader;
GRANT EXECUTE ON FUNCTION ldc_identity_api.verified_request_at(uuid, timestamptz) TO ldc_actor_reader;

CREATE FUNCTION ldc_identity_api.membership_intake(
    p_instant timestamptz, p_open timestamptz, p_close timestamptz, p_late_open timestamptz, p_late_close timestamptz
) RETURNS text LANGUAGE sql IMMUTABLE SET search_path = pg_catalog AS $$
    SELECT CASE WHEN p_open <= p_instant AND p_instant < p_close THEN 'regular'
                WHEN p_late_open <= p_instant AND p_instant < p_late_close THEN 'late' END
$$;

CREATE FUNCTION ldc_identity_api.membership_policy(p_policy uuid, p_instant timestamptz)
RETURNS ldc_identity.review_policy_edition LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT p FROM ldc_identity.review_policy_edition p
    WHERE p.review_policy_edition_id = p_policy AND p.purpose = 'membership'
      AND p.confirmed_at <= p_instant AND nullif(btrim(p.terms_version), '') IS NOT NULL
      AND nullif(btrim(p.terms_text), '') IS NOT NULL
$$;

CREATE FUNCTION ldc_identity_api.membership_year(p_year uuid, p_instant timestamptz)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', y.academic_year_id, 'designation', y.year_designation,
        'starts_on', y.starts_on, 'ends_on', y.ends_on, 'revision', y.membership_revision,
        'applications_open', y.applications_open, 'applications_close', y.applications_close,
        'late_opening', y.late_opening, 'late_closing', y.late_closing, 'late_criteria', y.late_criteria,
        'policy_edition_id', p.review_policy_edition_id, 'terms_version', p.terms_version,
        'terms_text', p.terms_text, 'evidence_rules', p.evidence_rules,
        'requires_additional_evidence', p.requires_additional_evidence,
        'current_intake', CASE WHEN p.review_policy_edition_id IS NOT NULL THEN
            ldc_identity_api.membership_intake(p_instant, y.applications_open, y.applications_close,
                y.late_opening, y.late_closing) END)
    FROM ldc_identity.academic_year y
    LEFT JOIN LATERAL ldc_identity_api.membership_policy(y.membership_policy_edition_id, p_instant) p ON true
    WHERE y.academic_year_id = p_year
$$;

CREATE FUNCTION ldc_identity_api.membership_case(p_request uuid, p_reviewer uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('id', q.membership_request_id, 'year_id', q.academic_year_id,
        'kind', q.request_kind, 'submitted_at', q.submitted_at, 'withdrawn_at', q.withdrawn_at,
        'academic_statement', q.academic_statement, 'additional_evidence', q.additional_evidence,
        'program_id', q.program_edition_id, 'study_level_id', q.study_level_edition_id,
        'policy_edition_id', q.review_policy_edition_id, 'terms_version', q.terms_reviewed,
        'terms_accepted_at', q.terms_accepted_at, 'late_justification', q.late_basis,
        'status', CASE WHEN q.withdrawn_at IS NOT NULL THEN 'withdrawn'
                       ELSE coalesce(d.outcome, q.review_stage) END,
        'decision_id', d.membership_decision_id, 'decided_at', d.decision_time, 'decision_reason', d.review_reason,
        'annual_membership_id', t.annual_membership_id)
        || CASE WHEN p_reviewer IS NULL THEN '{}'::jsonb ELSE jsonb_build_object(
            'person_id', s.person_id, 'verification_request_id', q.verification_request_id,
            'reviewer_ref', d.reviewer_actor_id, 'recused', EXISTS (
                SELECT 1 FROM ldc_identity.membership_review_recusal r
                WHERE r.membership_request_id = q.membership_request_id AND r.reviewer_person_id = p_reviewer
            )) END
    FROM ldc_identity.membership_request q JOIN ldc_identity.student_identity s USING (student_identity_id)
    LEFT JOIN ldc_identity.membership_decision d USING (membership_request_id)
    LEFT JOIN ldc_identity.annual_membership t USING (membership_decision_id)
    WHERE q.membership_request_id = p_request
$$;

CREATE FUNCTION ldc_identity_api.membership_cases(p_person uuid, p_body jsonb, p_queue boolean, p_issuer text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(
        ldc_identity_api.membership_case(page.membership_request_id, CASE WHEN p_queue THEN p_person END)
        ORDER BY page.submitted_at DESC, page.membership_request_id DESC), '[]')
    FROM (
        SELECT q.membership_request_id, q.submitted_at
        FROM ldc_identity.membership_request q JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE (CASE WHEN p_queue THEN q.review_stage = 'pending' AND q.withdrawn_at IS NULL
                    AND s.person_id <> p_person
                    AND NOT EXISTS (SELECT 1 FROM ldc_identity.membership_decision d
                                    WHERE d.membership_request_id = q.membership_request_id)
                    AND EXISTS (SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id = s.person_id
                                AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL
                                AND a.access_standing = 'active' AND a.revoked_at IS NULL
                                AND a.mailbox_confirmed_at <= statement_timestamp())
                    ELSE s.person_id = p_person END)
          AND (p_body->>'before' IS NULL OR (q.submitted_at, q.membership_request_id)
               < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY q.submitted_at DESC, q.membership_request_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) page
$$;

CREATE FUNCTION ldc_identity_api.membership_terms(p_person uuid, p_body jsonb, p_instant timestamptz)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = pg_catalog AS $$
    SELECT coalesce(jsonb_agg(jsonb_build_object('id', id, 'year_id', academic_year_id,
        'year_designation', year_designation, 'decision_id', membership_decision_id,
        'effective_from', starts_at, 'effective_until', ends_at, 'decided_at', decision_time,
        'status', CASE WHEN p_instant >= ends_at THEN 'expired'
                       WHEN p_instant < starts_at THEN 'scheduled' ELSE 'active' END)
        ORDER BY decision_time DESC, id DESC), '[]')
    FROM (
        SELECT t.annual_membership_id AS id, y.academic_year_id, y.year_designation, d.membership_decision_id,
            d.decision_time,
            greatest(d.decision_time, greatest(t.effective_from, y.starts_on)::timestamp AT TIME ZONE 'Africa/Algiers')
                AS starts_at,
            least(t.effective_until, y.ends_on)::timestamp AT TIME ZONE 'Africa/Algiers' AS ends_at
        FROM ldc_identity.annual_membership t
        JOIN ldc_identity.membership_identity m USING (membership_identity_id)
        JOIN ldc_identity.membership_decision d USING (membership_decision_id)
        JOIN ldc_identity.academic_year y ON y.academic_year_id = t.academic_year_id
        JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE s.person_id = p_person
          AND (p_body->>'before' IS NULL OR (d.decision_time, t.annual_membership_id)
               < ((p_body->>'before')::timestamptz, (p_body->>'before_id')::uuid))
        ORDER BY d.decision_time DESC, t.annual_membership_id DESC
        LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1
    ) page
$$;

CREATE FUNCTION ldc_identity_api.save_membership_year(
    p_person uuid, p_body jsonb, p_correlation uuid, p_instant timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE year_id uuid := (p_body->>'year_id')::uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope constant text := 'identity.membership.year.save.v1';
DECLARE previous ldc_identity.academic_year%ROWTYPE;
DECLARE proposed ldc_identity.academic_year%ROWTYPE;
BEGIN
    IF request_key IS NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    proposed := jsonb_populate_record(NULL::ldc_identity.academic_year, p_body);
    IF nullif(btrim(proposed.year_designation), '') IS NULL OR length(proposed.year_designation) > 120
       OR proposed.starts_on IS NULL OR proposed.ends_on IS NULL
       OR length(proposed.late_criteria) > 2000
       OR ldc_identity_api.membership_policy(proposed.membership_policy_edition_id, p_instant) IS NULL THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    proposed.academic_year_id := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF proposed.academic_year_id IS NOT NULL THEN
        RETURN ldc_identity_api.membership_year(proposed.academic_year_id, p_instant);
    END IF;

    IF year_id IS NULL THEN
        year_id := gen_random_uuid();
        INSERT INTO ldc_identity.academic_year(academic_year_id, year_designation, starts_on, ends_on,
            applications_open, applications_close, late_opening, late_closing, late_criteria, membership_policy_edition_id)
        VALUES (year_id, proposed.year_designation, proposed.starts_on, proposed.ends_on, proposed.applications_open,
            proposed.applications_close, proposed.late_opening, proposed.late_closing, proposed.late_criteria,
            proposed.membership_policy_edition_id);
    ELSE
        SELECT * INTO previous FROM ldc_identity.academic_year WHERE academic_year_id = year_id FOR UPDATE;
        IF NOT FOUND THEN RETURN '{"error":"membership_not_found"}'; END IF;
        IF previous.membership_revision IS DISTINCT FROM (p_body->>'expected_revision')::bigint THEN
            RETURN '{"error":"conflict"}';
        END IF;
        -- Existing attempts and terms retain the calendar under which they were admitted.
        IF (previous.starts_on, previous.ends_on, previous.applications_open, previous.applications_close,
            previous.late_opening, previous.late_closing, previous.late_criteria) IS DISTINCT FROM
           (proposed.starts_on, proposed.ends_on, proposed.applications_open, proposed.applications_close,
            proposed.late_opening, proposed.late_closing, proposed.late_criteria)
           AND EXISTS (SELECT 1 FROM ldc_identity.membership_request WHERE academic_year_id = year_id) THEN
            RETURN '{"error":"calendar_in_use"}';
        END IF;
        IF (previous.starts_on, previous.ends_on) IS DISTINCT FROM (proposed.starts_on, proposed.ends_on)
           AND EXISTS (
               SELECT 1 FROM ldc_identity.calendar_interval i WHERE i.academic_year_id = year_id
                 AND (i.start_date < proposed.starts_on OR proposed.ends_on < i.end_date)
           ) THEN
            RETURN '{"error":"calendar_in_use"}';
        END IF;
        UPDATE ldc_identity.academic_year SET year_designation = proposed.year_designation,
            starts_on = proposed.starts_on, ends_on = proposed.ends_on,
            applications_open = proposed.applications_open, applications_close = proposed.applications_close,
            late_opening = proposed.late_opening, late_closing = proposed.late_closing, late_criteria = proposed.late_criteria,
            membership_policy_edition_id = proposed.membership_policy_edition_id,
            membership_revision = previous.membership_revision + 1
        WHERE academic_year_id = year_id;
    END IF;
    PERFORM ldc_service.write_audit(p_person, 'identity.membership.year_saved', 'academic_year', year_id,
        p_correlation, NULL, 'configuration.manage/membership_calendar');
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, year_id);
    RETURN ldc_identity_api.membership_year(year_id, p_instant);
EXCEPTION
    WHEN check_violation OR exclusion_violation OR data_exception THEN RETURN '{"error":"invalid_calendar"}';
END;
$$;

CREATE FUNCTION ldc_identity_api.submit_membership(
    p_person uuid, p_body jsonb, p_correlation uuid, p_instant timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_scope constant text := 'identity.membership.submit.v1';
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE year_row ldc_identity.academic_year%ROWTYPE;
DECLARE policy ldc_identity.review_policy_edition%ROWTYPE;
DECLARE student_id uuid;
DECLARE verified_case uuid;
DECLARE request_id uuid;
DECLARE renewing_id uuid;
DECLARE request_kind text := p_body->>'kind';
DECLARE program_id uuid := (p_body->>'program_id')::uuid;
DECLARE level_id uuid := (p_body->>'study_level_id')::uuid;
DECLARE academic_day date := (p_instant AT TIME ZONE 'Africa/Algiers')::date;
DECLARE intake text;
DECLARE statement text := btrim(p_body->>'academic_statement');
DECLARE evidence text := btrim(p_body->>'additional_evidence');
DECLARE justification text := btrim(p_body->>'late_justification');
BEGIN
    IF request_key IS NULL OR request_kind IS NULL OR request_kind NOT IN ('initial', 'renewal')
       OR length(statement) NOT BETWEEN 1 AND 2000 OR length(evidence) NOT BETWEEN 1 AND 2000
       OR length(justification) NOT BETWEEN 1 AND 2000 THEN
        RETURN '{"error":"invalid_input"}';
    END IF;
    SELECT s.student_identity_id INTO student_id FROM ldc_identity.student_identity s
    WHERE s.person_id = p_person FOR UPDATE;
    verified_case := ldc_identity_api.verified_request_at(student_id, p_instant);
    IF verified_case IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;
    request_id := ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body);
    IF request_id IS NOT NULL THEN RETURN ldc_identity_api.membership_case(request_id); END IF;

    SELECT * INTO year_row FROM ldc_identity.academic_year WHERE academic_year_id = (p_body->>'year_id')::uuid;
    IF NOT FOUND THEN RETURN '{"error":"membership_not_found"}'; END IF;
    intake := ldc_identity_api.membership_intake(p_instant, year_row.applications_open, year_row.applications_close,
        year_row.late_opening, year_row.late_closing);
    IF intake IS NULL THEN RETURN '{"error":"intake_closed"}'; END IF;
    IF intake = 'late' AND justification IS NULL THEN RETURN '{"error":"late_justification_required"}'; END IF;
    IF intake = 'regular' AND justification IS NOT NULL THEN RETURN '{"error":"invalid_input"}'; END IF;
    SELECT * INTO policy FROM ldc_identity_api.membership_policy(year_row.membership_policy_edition_id, p_instant);
    IF policy.review_policy_edition_id IS NULL THEN RETURN '{"error":"unavailable"}'; END IF;
    IF policy.review_policy_edition_id IS DISTINCT FROM (p_body->>'policy_edition_id')::uuid
       OR policy.terms_version IS DISTINCT FROM p_body->>'terms_version'
       OR p_body->'accept_terms' IS DISTINCT FROM 'true'::jsonb THEN RETURN '{"error":"membership_terms_required"}'; END IF;
    IF policy.requires_additional_evidence AND evidence IS NULL THEN RETURN '{"error":"membership_evidence_required"}'; END IF;
    IF NOT EXISTS (SELECT 1 FROM ldc_identity.academic_program_edition e
                   WHERE e.academic_program_edition_id = program_id AND (e.effective_from IS NULL OR e.effective_from <= academic_day)
                     AND (e.retired_on IS NULL OR academic_day < e.retired_on))
       OR NOT EXISTS (SELECT 1 FROM ldc_identity.study_level_edition e WHERE e.study_level_edition_id = level_id
                      AND e.effective_from <= academic_day AND (e.retired_on IS NULL OR academic_day < e.retired_on)) THEN
        RETURN '{"error":"invalid_vocabulary"}';
    END IF;
    SELECT membership_identity_id INTO renewing_id FROM ldc_identity.membership_identity WHERE student_identity_id = student_id;
    IF EXISTS (SELECT 1 FROM ldc_identity.annual_membership t WHERE t.membership_identity_id = renewing_id
               AND t.academic_year_id = year_row.academic_year_id) THEN
        RETURN '{"error":"term_exists"}';
    END IF;
    IF (request_kind = 'initial' AND renewing_id IS NOT NULL) OR (request_kind = 'renewal' AND NOT EXISTS (
        SELECT 1 FROM ldc_identity.annual_membership t JOIN ldc_identity.academic_year y USING (academic_year_id)
        WHERE t.membership_identity_id = renewing_id AND y.starts_on < year_row.starts_on
    )) THEN RETURN '{"error":"membership_kind_conflict"}'; END IF;
    IF EXISTS (SELECT 1 FROM ldc_identity.membership_request q WHERE q.student_identity_id = student_id
               AND q.academic_year_id = year_row.academic_year_id AND q.review_stage = 'pending' AND q.withdrawn_at IS NULL)
    THEN RETURN '{"error":"membership_pending"}'; END IF;

    request_id := gen_random_uuid();
    INSERT INTO ldc_identity.membership_request(membership_request_id, request_kind, submitted_at, academic_statement,
        terms_reviewed, terms_accepted_at, review_stage, review_policy_edition_id, late_basis, student_identity_id,
        academic_year_id, renewing_membership_id, program_edition_id, study_level_edition_id, verification_request_id,
        additional_evidence)
    VALUES (request_id, request_kind, p_instant, statement, policy.terms_version, p_instant, 'pending',
        policy.review_policy_edition_id, justification, student_id, year_row.academic_year_id, renewing_id, program_id,
        level_id, verified_case, evidence);
    PERFORM ldc_service.write_audit(p_person, 'identity.membership.submitted', 'membership_request', request_id,
        p_correlation, intake);
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, request_id);
    RETURN ldc_identity_api.membership_case(request_id);
END;
$$;

CREATE FUNCTION ldc_identity_api.change_membership_case(
    p_operation text, p_person uuid, p_issuer text, p_body jsonb, p_correlation uuid, p_instant timestamptz
) RETURNS jsonb LANGUAGE plpgsql SET search_path = pg_catalog AS $$
DECLARE request_id uuid := (p_body->>'request_id')::uuid;
DECLARE request_key uuid := (p_body->>'idempotency_key')::uuid;
DECLARE request_scope text := 'identity.' || p_operation || '.v1';
DECLARE request_row ldc_identity.membership_request%ROWTYPE;
DECLARE year_row ldc_identity.academic_year%ROWTYPE;
DECLARE target_person uuid;
DECLARE club_id uuid;
DECLARE decision_id uuid;
DECLARE term_id uuid;
DECLARE assessment_id uuid;
DECLARE assessment_contract regprocedure;
DECLARE outcome text := p_body->>'outcome';
DECLARE reason text := btrim(p_body->>'reason');
DECLARE authority constant text := 'membership.review/review/membership';
DECLARE historical_reviewer uuid;
DECLARE own_change boolean := p_operation = 'membership.withdraw';
BEGIN
    IF request_id IS NULL OR request_key IS NULL
       OR (p_operation = 'membership.decide' AND (outcome IS NULL OR outcome NOT IN ('approved', 'rejected')))
       OR (NOT own_change AND (reason IS NULL OR length(reason) NOT BETWEEN 1 AND 2000))
    THEN RETURN '{"error":"invalid_input"}'; END IF;

    SELECT q.* INTO request_row FROM ldc_identity.membership_request q
    JOIN ldc_identity.student_identity s USING (student_identity_id)
    WHERE q.membership_request_id = request_id AND (NOT own_change OR s.person_id = p_person)
    FOR UPDATE OF q;
    IF NOT FOUND THEN RETURN '{"error":"membership_not_found"}'; END IF;
    SELECT person_id INTO STRICT target_person FROM ldc_identity.student_identity
    WHERE student_identity_id = request_row.student_identity_id FOR UPDATE;
    IF NOT own_change THEN
        IF target_person = p_person THEN RETURN '{"error":"forbidden"}'; END IF;
        PERFORM 1 FROM ldc_identity.account_identity
        WHERE person_id = target_person AND provider_namespace = p_issuer AND external_subject IS NOT NULL
          AND access_standing = 'active' AND revoked_at IS NULL AND mailbox_confirmed_at <= p_instant
        FOR SHARE;
        IF NOT FOUND THEN RETURN '{"error":"forbidden"}'; END IF;
        p_instant := clock_timestamp();
        IF p_operation = 'membership.decide' AND (
            ldc_identity_api.verified_request_at(request_row.student_identity_id, p_instant) IS NULL
            OR EXISTS (SELECT 1 FROM ldc_identity.membership_review_recusal r
                       WHERE r.membership_request_id = request_id AND r.reviewer_person_id = p_person)
        ) THEN RETURN '{"error":"forbidden"}'; END IF;
    END IF;

    IF ldc_service.completed_identity_request(request_scope, p_person, request_key, p_body) IS NOT NULL THEN
        RETURN ldc_identity_api.membership_case(request_id, CASE WHEN NOT own_change THEN p_person END);
    END IF;
    IF request_row.review_stage <> 'pending' OR request_row.withdrawn_at IS NOT NULL
       OR EXISTS (SELECT 1 FROM ldc_identity.membership_decision WHERE membership_request_id = request_id) THEN
        RETURN '{"error":"conflict"}';
    END IF;

    IF own_change THEN
        UPDATE ldc_identity.membership_request SET review_stage = 'closed', withdrawn_at = p_instant
        WHERE membership_request_id = request_id;
        PERFORM ldc_service.write_audit(p_person, 'identity.membership.withdrawn', 'membership_request', request_id,
            p_correlation, 'self_service');
    ELSIF p_operation = 'membership.recuse' THEN
        IF EXISTS (SELECT 1 FROM ldc_identity.membership_review_recusal r
                   WHERE r.membership_request_id = request_id AND r.reviewer_person_id = p_person)
        THEN RETURN '{"error":"conflict"}'; END IF;
        historical_reviewer := ldc_service.write_audit(p_person, 'identity.membership.recused',
            'membership_request', request_id, p_correlation, NULL, authority);
        INSERT INTO ldc_identity.membership_review_recusal
            (membership_request_id, reviewer_person_id, reviewer_actor_id, recused_at, reason)
        VALUES (request_id, p_person, historical_reviewer, p_instant, reason);
    ELSE
        SELECT * INTO STRICT year_row FROM ldc_identity.academic_year WHERE academic_year_id = request_row.academic_year_id;
        IF p_instant >= (year_row.ends_on::timestamp AT TIME ZONE 'Africa/Algiers') THEN
            RETURN '{"error":"membership_year_ended"}';
        END IF;
        IF outcome = 'approved' THEN
            assessment_contract := to_regprocedure('ldc_finance.assess_membership_v1(uuid, uuid, uuid, timestamptz)');
            IF assessment_contract IS NULL OR NOT has_function_privilege(assessment_contract::oid, 'EXECUTE') THEN
                RETURN '{"error":"unavailable"}';
            END IF;
            IF request_row.terms_accepted_at IS NULL OR request_row.terms_reviewed IS NULL
               OR request_row.verification_request_id IS NULL THEN
                RETURN '{"error":"membership_terms_required"}';
            END IF;
            SELECT membership_identity_id INTO club_id FROM ldc_identity.membership_identity
            WHERE student_identity_id = request_row.student_identity_id;
            IF request_row.renewing_membership_id IS DISTINCT FROM club_id THEN
                RETURN '{"error":"membership_kind_conflict"}';
            END IF;
            IF EXISTS (SELECT 1 FROM ldc_identity.annual_membership
                       WHERE membership_identity_id = club_id AND academic_year_id = year_row.academic_year_id)
            THEN RETURN '{"error":"term_exists"}'; END IF;
            IF club_id IS NULL THEN
                club_id := gen_random_uuid();
                INSERT INTO ldc_identity.membership_identity
                    (membership_identity_id, permanent_ldc_number, first_admitted_at, student_identity_id)
                VALUES (club_id, 'LDC-' || club_id::text, p_instant, request_row.student_identity_id);
            END IF;
        END IF;

        historical_reviewer := ldc_service.write_audit(p_person, 'identity.membership.' || outcome,
            'membership_request', request_id, p_correlation, NULL, authority);
        decision_id := gen_random_uuid();
        INSERT INTO ldc_identity.membership_decision(membership_decision_id, outcome, decision_time, review_reason,
            membership_request_id, reviewer_actor_id)
        VALUES (decision_id, outcome, p_instant, reason, request_id, historical_reviewer);
        UPDATE ldc_identity.membership_request SET review_stage = 'closed' WHERE membership_request_id = request_id;

        IF outcome = 'approved' THEN
            term_id := gen_random_uuid();
            INSERT INTO ldc_identity.annual_membership(annual_membership_id, effective_from, effective_until,
                membership_decision_id, membership_identity_id, academic_year_id)
            VALUES (term_id, greatest(year_row.starts_on, (p_instant AT TIME ZONE 'Africa/Algiers')::date),
                year_row.ends_on, decision_id, club_id, year_row.academic_year_id);
            assessment_id := ldc_finance.assess_membership_v1(term_id, target_person, year_row.academic_year_id, p_instant);
            IF assessment_id IS NULL THEN RAISE SQLSTATE 'PMA01'; END IF;
            UPDATE ldc_identity.annual_membership SET finance_assessment_id = assessment_id WHERE annual_membership_id = term_id;
        END IF;
        PERFORM ldc_service.record_membership_decision(
            CASE WHEN outcome = 'rejected' THEN 'membership.rejected'
                 WHEN request_row.request_kind = 'renewal' THEN 'membership.renewed' ELSE 'membership.approved' END,
            decision_id, request_id, p_instant, p_correlation);
    END IF;
    PERFORM ldc_service.complete_identity_request(request_scope, p_person, request_key, p_body, request_id);
    RETURN ldc_identity_api.membership_case(request_id, CASE WHEN NOT own_change THEN p_person END);
END;
$$;

CREATE FUNCTION ldc_identity_api.membership_command(p_identity jsonb, p_operation text, p_body jsonb, p_correlation uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE issuer text := p_identity->>'issuer';
DECLARE subject uuid := (p_identity->>'subject')::uuid;
DECLARE email text := p_identity->>'email';
DECLARE epoch bigint := (p_identity->>'epoch')::bigint;
DECLARE proof text := p_identity->>'proof';
DECLARE confirmed bigint := (p_identity->>'confirmed')::bigint;
DECLARE aal text := p_identity->>'aal';
DECLARE person uuid;
DECLARE facts jsonb;
DECLARE instant timestamptz;
DECLARE result jsonb;
BEGIN
    IF p_correlation IS NULL OR NOT ldc_access.valid_identity_command(issuer, subject, email, epoch, proof,
       p_operation, confirmed, aal, p_identity->>'assurance') THEN RETURN '{"error":"forbidden"}'; END IF;
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[a-f0-9]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> ''
       OR issuer <> 'https://auth.fixture.invalid/auth/v1'
       OR NOT EXISTS (SELECT 1 FROM ldc_identity_api.membership_fixture_activation
                      WHERE server_started_at = pg_postmaster_start_time())
    THEN RETURN '{"error":"unavailable"}'; END IF;

    IF p_operation IN ('membership.submit', 'membership.withdraw', 'membership.decide',
                       'membership.recuse', 'membership.year.save') THEN
        -- Same lock as verification writes. This orders calendar and identity changes
        -- before evaluating eligibility and keeps each cross-owner mutation atomic.
        PERFORM pg_advisory_xact_lock(1303, 1);
    END IF;
    PERFORM 1 FROM ldc_identity.account_identity
    WHERE provider_namespace = issuer AND external_subject = subject::text FOR SHARE;
    facts := ldc_access.current_actor(issuer, subject, email, epoch, proof);
    person := (facts->>'person_id')::uuid;
    instant := clock_timestamp();
    IF person IS NULL THEN RETURN '{"error":"forbidden"}'; END IF;

    IF p_operation IN ('membership.queue', 'membership.review_case', 'membership.decide', 'membership.recuse') AND (
        aal IS DISTINCT FROM 'aal2' OR NOT EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') g
            WHERE g->>'role' IN ('board', 'president') AND g->'privileged' = 'true'::jsonb
              AND g->>'permission' = 'membership.review' AND g->>'operation' = 'review' AND g->>'scope' = 'membership'
        )
    ) THEN RETURN '{"error":"forbidden"}'; END IF;
    IF p_operation = 'membership.year.save' AND (
        aal IS DISTINCT FROM 'aal2' OR NOT EXISTS (
            SELECT 1 FROM jsonb_array_elements(facts->'grants') g
            WHERE g->'privileged' = 'true'::jsonb AND g->>'permission' = 'configuration.manage'
              AND g->>'operation' = 'manage' AND g->>'scope' = 'membership_calendar'
        )
    ) THEN RETURN '{"error":"forbidden"}'; END IF;

    CASE p_operation
    WHEN 'membership.year' THEN
        RETURN coalesce(ldc_identity_api.membership_year((p_body->>'year_id')::uuid, instant),
            '{"error":"membership_not_found"}');
    WHEN 'membership.years' THEN
        RETURN (
            SELECT coalesce(jsonb_agg(ldc_identity_api.membership_year(y.academic_year_id, instant)
                                      ORDER BY y.starts_on DESC), '[]')
            FROM (SELECT academic_year_id, starts_on FROM ldc_identity.academic_year
                  WHERE p_body->>'before' IS NULL OR starts_on < (p_body->>'before')::date
                  ORDER BY starts_on DESC LIMIT least(greatest((p_body->>'limit')::integer, 1), 100) + 1) y
        );
    WHEN 'membership.year.save' THEN RETURN ldc_identity_api.save_membership_year(person, p_body, p_correlation, instant);
    WHEN 'membership.submit' THEN RETURN ldc_identity_api.submit_membership(person, p_body, p_correlation, instant);
    WHEN 'membership.withdraw', 'membership.decide', 'membership.recuse' THEN
        RETURN ldc_identity_api.change_membership_case(p_operation, person, issuer, p_body, p_correlation, instant);
    WHEN 'membership.history' THEN RETURN ldc_identity_api.membership_cases(person, p_body, false, issuer);
    WHEN 'membership.queue' THEN
        PERFORM ldc_service.write_audit(person, 'identity.membership.queue_viewed', 'person', person,
            p_correlation, NULL, 'membership.review/review/membership');
        RETURN ldc_identity_api.membership_cases(person, p_body, true, issuer);
    WHEN 'membership.review_case' THEN
        SELECT ldc_identity_api.membership_case(q.membership_request_id, person) INTO result
        FROM ldc_identity.membership_request q JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE q.membership_request_id = (p_body->>'request_id')::uuid AND s.person_id <> person
          AND EXISTS (SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id = s.person_id
                      AND a.provider_namespace = issuer AND a.external_subject IS NOT NULL
                      AND a.access_standing = 'active' AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= instant);
        IF result IS NULL THEN RETURN '{"error":"membership_not_found"}'; END IF;
        PERFORM ldc_service.write_audit(person, 'identity.membership.case_viewed', 'membership_request',
            (p_body->>'request_id')::uuid, p_correlation, NULL, 'membership.review/review/membership');
        RETURN result;
    WHEN 'membership.terms' THEN RETURN ldc_identity_api.membership_terms(person, p_body, instant);
    WHEN 'membership.standing' THEN
        SELECT jsonb_build_object('id', m.membership_identity_id, 'permanent_number', m.permanent_ldc_number,
            'first_admitted_at', m.first_admitted_at)
        INTO result FROM ldc_identity.membership_identity m JOIN ldc_identity.student_identity s USING (student_identity_id)
        WHERE s.person_id = person;
        RETURN jsonb_build_object('identity', result, 'student_verified', facts->'student_verified',
            'active_membership', facts->'active_membership', 'current_term_id', facts->'annual_membership_id',
            'dues_satisfied', facts->'dues_satisfied', 'evaluated_at', facts->'evaluated_at');
    ELSE RETURN '{"error":"invalid_input"}';
    END CASE;
EXCEPTION
    -- The subtransaction also rolls back the decision, audit, new term and any E write.
    WHEN SQLSTATE 'PMA01' THEN RETURN '{"error":"unavailable"}';
    WHEN invalid_text_representation OR invalid_datetime_format OR datetime_field_overflow THEN
        RETURN '{"error":"invalid_input"}';
END;
$$;
GRANT EXECUTE ON FUNCTION ldc_identity_api.membership_command(jsonb, text, jsonb, uuid) TO ldc_app_runtime;
RESET ROLE;

-- Use E coverage whenever its authoritative function exists. The historical
-- projection is for the pre-finance baseline, before Package E installs its API.
GRANT SELECT (academic_year_id, finance_assessment_id) ON ldc_identity.annual_membership TO ldc_actor_reader;
SET LOCAL ROLE ldc_actor_reader;

CREATE FUNCTION ldc_access.read_membership_coverage(
    p_contract regprocedure, p_term uuid, p_person uuid, p_year uuid, p_assessment uuid, p_as_of timestamptz
) RETURNS boolean LANGUAGE plpgsql STABLE SET search_path = pg_catalog AS $$
BEGIN
    IF p_contract IS NULL OR NOT has_function_privilege(p_contract::oid, 'EXECUTE') THEN RETURN NULL; END IF;
    RETURN ldc_finance.membership_coverage_v1(p_term, p_person, p_year, p_assessment, p_as_of);
END;
$$;
REVOKE ALL ON FUNCTION ldc_access.read_membership_coverage(regprocedure, uuid, uuid, uuid, uuid, timestamptz)
FROM PUBLIC, anon, authenticated, service_role, ldc_app_runtime, ldc_worker_runtime;

CREATE OR REPLACE FUNCTION ldc_access.current_actor(
    p_issuer text, p_subject uuid, p_email text, p_epoch bigint, p_proof text
) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog
AS $actor$
DECLARE
    signing_key bytea;
    descriptor text;
    instant timestamptz := clock_timestamp();
    today date := (instant AT TIME ZONE 'Africa/Algiers')::date;
    stamp bigint := floor(extract(epoch FROM statement_timestamp()))::bigint;
    coverage_contract regprocedure := to_regprocedure('ldc_finance.membership_coverage_v1(uuid, uuid, uuid, uuid, timestamptz)');
BEGIN
    IF p_subject IS NULL OR p_email IS NULL OR length(p_email) > 73
       OR p_email COLLATE "C" !~ '^[a-z0-9.!#$%&''*+/=?^_`{|}~-]+@estin[.]dz$'
       OR p_epoch IS NULL OR p_epoch < stamp - 10 OR p_epoch > stamp + 2
       OR p_proof IS NULL OR p_proof !~ '^[0-9a-f]{64}$' THEN
        RETURN NULL;
    END IF;

    SELECT proof_key INTO signing_key FROM ldc_access.identity_trust WHERE issuer = p_issuer;
    IF NOT FOUND THEN RETURN NULL; END IF;
    descriptor := concat_ws(E'\n', 'ldc-identity-v1', p_issuer, p_subject::text, p_email,
                           pg_backend_pid()::text, pg_current_xact_id()::text, p_epoch::text);
    -- Hash both fixed-length MACs before comparison to avoid a useful MAC prefix oracle.
    IF sha256(extensions.hmac(convert_to(descriptor, 'UTF8'), signing_key, 'sha256'))
       IS DISTINCT FROM sha256(decode(p_proof, 'hex')) THEN
        RETURN NULL;
    END IF;

    RETURN (
      WITH effective_grants AS (
        SELECT g.role_grant_id, g.person_id, g.role_id, g.granted_at, g.grantor_actor_id
        FROM ldc_identity.role_grant g
        WHERE g.granted_at <= instant AND g.starts_at <= instant AND g.revoked_at IS NULL
          AND (g.ends_at IS NULL OR instant < g.ends_at)
      ), attached AS (
        SELECT a.person_id, s.student_identity_id, m.membership_identity_id
        FROM ldc_identity.account_identity a
        LEFT JOIN ldc_identity.student_identity s ON s.person_id = a.person_id
        LEFT JOIN ldc_identity.membership_identity m ON m.student_identity_id = s.student_identity_id
        WHERE a.provider_namespace = p_issuer AND a.external_subject = p_subject::text
          AND a.person_id IS NOT NULL AND lower(a.institutional_email COLLATE "C") = p_email
          AND a.mailbox_confirmed_at <= instant AND a.access_standing = 'active' AND a.revoked_at IS NULL
      ), review_evidence AS (
        SELECT a.student_identity_id, ldc_identity_api.verified_request_at(a.student_identity_id, instant) IS NOT NULL AS verified
        FROM ldc_identity.student_identity a
        WHERE a.person_id IN (SELECT person_id FROM attached)
           OR a.person_id IN (SELECT person_id FROM effective_grants WHERE role_id = 'president')
      ), student AS (
        SELECT a.*, COALESCE(e.verified, false) AS verified
        FROM attached a LEFT JOIN review_evidence e ON e.student_identity_id = a.student_identity_id
      ), effective_terms AS (
        SELECT m.annual_membership_id, i.student_identity_id, m.finance_assessment_id, m.academic_year_id
        FROM ldc_identity.annual_membership m
        JOIN ldc_identity.membership_identity i ON i.membership_identity_id = m.membership_identity_id
        JOIN ldc_identity.membership_decision d ON d.membership_decision_id = m.membership_decision_id
        JOIN ldc_identity.membership_request q ON q.membership_request_id = d.membership_request_id
             AND q.student_identity_id = i.student_identity_id
        JOIN ldc_identity.academic_year y ON y.academic_year_id = q.academic_year_id AND y.academic_year_id = m.academic_year_id
        WHERE m.effective_from <= today AND today < m.effective_until
          AND y.starts_on <= today AND today < y.ends_on AND d.decision_time <= instant
          AND d.outcome = 'approved' AND q.withdrawn_at IS NULL
      ), status AS (
        SELECT s.*, (
          SELECT CASE WHEN count(*) = 1 THEN (array_agg(t.annual_membership_id))[1] END
          FROM effective_terms t WHERE t.student_identity_id = s.student_identity_id
        ) AS annual_id
        FROM student s
      ), mandates AS (
        SELECT g.person_id, g.role_grant_id, m.term_start
        FROM ldc_identity.presidential_mandate m
        JOIN effective_grants g ON g.role_grant_id = m.role_grant_id AND g.role_id = 'president'
        JOIN ldc_identity.student_identity ms ON ms.person_id = g.person_id
        JOIN review_evidence e ON e.student_identity_id = ms.student_identity_id AND e.verified
        WHERE m.mandate_standing = 'effective' AND m.actual_end IS NULL
          AND m.term_start <= instant AND instant < m.term_end
          AND 1 = (SELECT count(*) FROM effective_terms t WHERE t.student_identity_id = ms.student_identity_id)
          AND EXISTS (
              SELECT 1 FROM ldc_identity.account_identity a WHERE a.person_id = g.person_id
              AND a.access_standing = 'active' AND a.revoked_at IS NULL AND a.mailbox_confirmed_at <= instant
              AND a.provider_namespace = p_issuer AND a.external_subject IS NOT NULL
              AND lower(a.institutional_email) ~ '@estin[.]dz$'
          )
      ), live_mandate AS (
        SELECT * FROM mandates WHERE (SELECT count(*) FROM mandates) = 1
      ), grants AS (
        SELECT DISTINCT r.role_designation AS role, r.privileged, p.permission_designation AS permission,
               p.permitted_operation AS operation, p.resource_scope AS scope
        FROM status s
        JOIN effective_grants g ON g.person_id = s.person_id
        JOIN ldc_identity.role r ON r.role_designation = g.role_id
        LEFT JOIN ldc_identity.role_permission rp ON rp.role_designation = r.role_designation
             AND rp.effective_from <= instant AND (rp.effective_until IS NULL OR instant < rp.effective_until)
        LEFT JOIN ldc_identity.permission p ON p.permission_designation = rp.permission_designation
        LEFT JOIN ldc_shared.historical_actor h ON h.historical_actor_id = g.grantor_actor_id
        WHERE s.verified AND (
          (NOT r.privileged AND r.role_designation <> 'president')
          OR (s.annual_id IS NOT NULL AND EXISTS (
             SELECT 1 FROM live_mandate m WHERE
               (r.role_designation = 'president' AND m.role_grant_id = g.role_grant_id AND r.privileged)
               OR (r.role_designation <> 'president' AND m.person_id = h.person_id AND g.granted_at >= m.term_start)
          ))
        )
      ), debt AS (
        SELECT o.financial_obligation_id, o.assessed_amount, s.person_id
        FROM status s JOIN ldc_finance.financial_obligation o ON o.annual_membership_id = s.annual_id
        JOIN effective_terms t ON t.annual_membership_id = s.annual_id AND t.finance_assessment_id IS NULL
        WHERE coverage_contract IS NULL AND to_regnamespace('ldc_finance_api') IS NULL
          AND o.assessed_at <= instant
      ), dues AS (
        SELECT CASE
          WHEN (SELECT count(*) FROM debt) <> 1 THEN NULL
          WHEN EXISTS (SELECT 1 FROM ldc_finance.refund_review r JOIN debt d ON d.financial_obligation_id = r.obligation_id)
            OR EXISTS (SELECT 1 FROM ldc_finance.payment_allocation a JOIN debt d ON d.financial_obligation_id = a.obligation_id
                       WHERE a.adjusted_allocation_id IS NOT NULL) THEN NULL
          ELSE d.assessed_amount <=
             COALESCE((
               SELECT sum(a.allocated_amount::numeric)
               FROM ldc_finance.payment_allocation a
               JOIN ldc_finance.payment_receipt r ON r.payment_receipt_id = a.payment_receipt_id
               WHERE a.obligation_id = d.financial_obligation_id AND r.payer_person_id = d.person_id
                 AND a.allocation_standing = 'effective' AND a.assigned_at <= instant
                 AND (SELECT sum(part.allocated_amount::numeric) FROM ldc_finance.payment_allocation part
                      WHERE part.payment_receipt_id = r.payment_receipt_id AND part.assigned_at <= instant
                        AND part.allocation_standing = 'effective') <= r.received_amount
                 AND NOT EXISTS (
                     SELECT 1 FROM ldc_finance.payment_allocation corrected
                     WHERE corrected.adjusted_allocation_id = a.payment_allocation_id
                        OR (corrected.payment_receipt_id = r.payment_receipt_id AND corrected.adjusted_allocation_id IS NOT NULL)
                 )
                 AND (SELECT v.finding = 'verified' AND EXISTS (
                        SELECT 1 FROM ldc_finance.verification_allocation v_a
                        WHERE v_a.payment_verification_id = v.payment_verification_id AND
                          v_a.payment_allocation_id = a.payment_allocation_id
                      ) FROM ldc_finance.payment_verification v
                      WHERE v.payment_receipt_id = r.payment_receipt_id
                        AND v.checked_at >= a.assigned_at AND v.checked_at <= instant
                      ORDER BY v.checked_at DESC, (v.finding = 'verified'), v.payment_verification_id LIMIT 1)
             ), 0)
             + COALESCE((
               SELECT sum(p.proposed_relief::numeric) FROM ldc_finance.waiver_proposal p
               JOIN ldc_finance.waiver_decision w ON w.waiver_proposal_id = p.waiver_proposal_id
               JOIN ldc_shared.historical_actor maker ON maker.historical_actor_id = p.proposer_actor_id
               JOIN ldc_shared.historical_actor checker ON checker.historical_actor_id = w.decision_actor_id
               WHERE p.obligation_id = d.financial_obligation_id AND w.decision = 'approved'
                 AND p.proposed_at <= w.decision_time AND w.decision_time <= instant
                 AND maker.person_id <> checker.person_id
             ), 0)
          END AS satisfied
        FROM debt d LIMIT 1
      )
      SELECT jsonb_build_object(
         'person_id', s.person_id, 'student_verified', s.verified, 'evaluated_at', instant,
         'annual_membership_id', s.annual_id,
         'club_identity', s.membership_identity_id IS NOT NULL,
         'active_membership', s.annual_id IS NOT NULL, 'dues_satisfied', CASE
           WHEN coverage_contract IS NOT NULL AND t.annual_membership_id IS NOT NULL THEN ldc_access.read_membership_coverage(
               coverage_contract, t.annual_membership_id, s.person_id, t.academic_year_id, t.finance_assessment_id, instant)
           ELSE (SELECT satisfied FROM dues) END,
         'grants', COALESCE((SELECT jsonb_agg(to_jsonb(g) ORDER BY g.role, g.permission) FROM grants g), '[]'::jsonb)
      )
      FROM status s LEFT JOIN effective_terms t ON t.annual_membership_id = s.annual_id
    );
END;
$actor$;
RESET ROLE;

