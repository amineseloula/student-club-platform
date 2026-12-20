-- Disposable membership scenarios and policy data, never production reference data.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'Wrong membership fixture target';
    END IF;
END;
$guard$;

INSERT INTO ldc_identity_api.membership_fixture_activation VALUES (pg_postmaster_start_time());
GRANT SELECT, UPDATE ON ldc_identity_api.membership_fixture_activation TO ldc_fixture_test;
CREATE POLICY membership_fixture_activation_test ON ldc_identity_api.membership_fixture_activation
    FOR ALL TO ldc_fixture_test USING (true);

CREATE FUNCTION pg_temp.fixture_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;

INSERT INTO ldc_identity.person(person_id)
SELECT pg_temp.fixture_id(4000+n) FROM generate_series(301, 325) n;
INSERT INTO ldc_identity.account_identity(account_identity_id, institutional_email, mailbox_confirmed_at,
    access_standing, person_id, provider_namespace, external_subject)
SELECT pg_temp.fixture_id(5000+n), 'fixture'||n||'@estin.dz', now()-interval '200 days', 'active',
    pg_temp.fixture_id(4000+n), 'https://auth.fixture.invalid/auth/v1', pg_temp.fixture_id(n)::text
FROM generate_series(301,325) n;
INSERT INTO ldc_identity.student_identity(student_identity_id, person_id)
SELECT pg_temp.fixture_id(6000+n), pg_temp.fixture_id(4000+n) FROM generate_series(301,325) n;
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id, academic_number, valid_from,
    verification_evidence, authorized_at, comparison_value, identifier_rule_edition_id, student_identity_id, authorized_actor_id)
SELECT pg_temp.fixture_id(7000+n), 'membership-student-'||n, now()-interval '190 days', 'synthetic',
    now()-interval '190 days', 'membership-student-'||n, pg_temp.fixture_id(901), pg_temp.fixture_id(6000+n),
    pg_temp.fixture_id(408) FROM generate_series(301,325) n;
INSERT INTO ldc_identity.verification_request(verification_request_id, submitted_at, evidence_description, review_progress,
    verification_purpose, submitted_identifier, review_policy_edition_id, student_identity_id)
SELECT pg_temp.fixture_id(8000+n), now()-interval '191 days', 'synthetic', 'closed', 'identity',
    'membership-student-'||n, pg_temp.fixture_id(900), pg_temp.fixture_id(6000+n) FROM generate_series(301,325) n;
INSERT INTO ldc_identity.verification_decision(verification_decision_id, finding, decided_at, finding_basis,
    verification_request_id, reviewer_actor_id)
SELECT pg_temp.fixture_id(9000+n), 'verified', now()-interval '190 days', 'synthetic',
    pg_temp.fixture_id(8000+n), pg_temp.fixture_id(408) FROM generate_series(301,325) n;
INSERT INTO ldc_identity.verification_assignment
SELECT pg_temp.fixture_id(8000+n), pg_temp.fixture_id(7000+n) FROM generate_series(301,325) n;

INSERT INTO ldc_identity.permission VALUES
    ('membership.review','Synthetic membership review','review','membership'),
    ('configuration.manage','Synthetic membership calendar','manage','membership_calendar');
INSERT INTO ldc_identity.role VALUES ('board','Synthetic membership reviewer','synthetic',true);
INSERT INTO ldc_identity.role_permission(role_designation, permission_designation, effective_from)
VALUES ('president','membership.review',now()-interval '1 day'),
       ('board','membership.review',now()-interval '1 day'),
       ('president','configuration.manage',now()-interval '1 day');
INSERT INTO ldc_identity.role_grant(role_grant_id, starts_at, ends_at, granted_at, person_id, role_id, grantor_actor_id)
VALUES (pg_temp.fixture_id(3510), now()-interval '1 day', now()+interval '1 day', now()-interval '1 day',
    pg_temp.fixture_id(106), 'board', pg_temp.fixture_id(404));

INSERT INTO ldc_identity.review_policy_edition(review_policy_edition_id, purpose, edition, evidence_rules,
    terms_version, terms_text, authority_evidence, confirmed_at, requires_additional_evidence)
VALUES (pg_temp.fixture_id(3500), 'membership', 'one', 'Reuse the existing identity verification',
        'synthetic-v1', 'Synthetic membership terms for tests', 'Local development policy', now()-interval '200 days', false),
       (pg_temp.fixture_id(3501), 'membership', 'two', 'Supply a synthetic supplemental statement',
        'synthetic-v2', 'Revised synthetic terms for tests', 'Local development policy', now()-interval '200 days', true);

UPDATE ldc_identity.academic_year
SET applications_open = now()-interval '5 days', applications_close = now()+interval '5 days',
    membership_policy_edition_id = pg_temp.fixture_id(3500)
WHERE academic_year_id = pg_temp.fixture_id(904);
INSERT INTO ldc_identity.academic_year(academic_year_id, year_designation, starts_on, ends_on, applications_open,
    applications_close, late_opening, late_closing, late_criteria, membership_policy_edition_id)
SELECT pg_temp.fixture_id(f.n), 'Membership fixture '||f.n, f.starts_on, f.ends_on, f.opens, f.closes,
    f.late_opens, f.late_closes, CASE WHEN f.late_opens IS NOT NULL THEN 'Provide a late justification' END,
    pg_temp.fixture_id(CASE WHEN f.n = 3506 THEN 3501 ELSE 3500 END)
FROM ldc_identity.academic_year y CROSS JOIN LATERAL (VALUES
    (3502, y.ends_on, y.ends_on+100, now()-interval '5 days', now()+interval '5 days', NULL, NULL),
    (3503, y.starts_on-90, y.starts_on, now()-interval '100 days', now()-interval '90 days', NULL, NULL),
    (3504, y.ends_on+300, y.ends_on+400, now()-interval '15 days', now()-interval '6 days',
        now()-interval '5 days', now()+interval '5 days'),
    (3505, y.ends_on+450, y.ends_on+550, now()-interval '7 days', now()-interval '1 day', NULL, NULL),
    (3506, y.ends_on+600, y.ends_on+700, now()-interval '5 days', now()+interval '5 days', NULL, NULL),
    (3507, y.ends_on+750, y.ends_on+850, NULL, NULL, NULL, NULL)
) f(n,starts_on,ends_on,opens,closes,late_opens,late_closes)
WHERE y.academic_year_id = pg_temp.fixture_id(904);

INSERT INTO ldc_finance.annual_fee_edition(annual_fee_edition_id, dues_amount, effective_from, academic_year_id)
VALUES (pg_temp.fixture_id(3602), 150.00, now()-interval '30 days', pg_temp.fixture_id(3502)),
       (pg_temp.fixture_id(3604), 200.00, now()-interval '30 days', pg_temp.fixture_id(3504)),
       (pg_temp.fixture_id(3605), 275.50, now()-interval '30 days', pg_temp.fixture_id(3505));

INSERT INTO ldc_identity.calendar_interval (
    calendar_interval_id, interval_kind, label, start_date, end_date, academic_year_id
)
SELECT pg_temp.fixture_id(3517), 'term', 'Synthetic named term', ends_on-30, ends_on, academic_year_id
FROM ldc_identity.academic_year WHERE academic_year_id = pg_temp.fixture_id(3507);

INSERT INTO ldc_identity.membership_request(membership_request_id, request_kind, submitted_at, terms_reviewed,
    terms_accepted_at, review_stage, review_policy_edition_id, student_identity_id, academic_year_id,
    program_edition_id, study_level_edition_id, verification_request_id)
SELECT pg_temp.fixture_id(9000+n), 'initial', submitted, 'synthetic-v1', submitted, 'pending', pg_temp.fixture_id(3500),
    pg_temp.fixture_id(6000+n), pg_temp.fixture_id(year_n), pg_temp.fixture_id(902), pg_temp.fixture_id(903),
    pg_temp.fixture_id(8000+n)
FROM (VALUES (322, 3505, now()-interval '4 days'), (323, 3503, now()-interval '95 days'))
    v(n, year_n, submitted);

GRANT SELECT ON ldc_identity.academic_year, ldc_identity.annual_membership, ldc_identity.membership_identity,
             ldc_identity.membership_request, ldc_identity.membership_decision, ldc_identity.membership_review_recusal
TO ldc_fixture_test;
CREATE POLICY membership_fixture_members ON ldc_identity.membership_identity FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_years ON ldc_identity.academic_year FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_terms ON ldc_identity.annual_membership FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_requests ON ldc_identity.membership_request FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_decisions ON ldc_identity.membership_decision FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_recusals ON ldc_identity.membership_review_recusal FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY membership_fixture_receipts ON ldc_ops.idempotency_record FOR SELECT TO ldc_fixture_test
    USING (operation_scope LIKE 'identity.membership.%');
GRANT EXECUTE ON FUNCTION ldc_identity_api.membership_intake(timestamptz,timestamptz,timestamptz,timestamptz,timestamptz)
TO ldc_fixture_test;

GRANT SELECT (role_grant_id), UPDATE (revoked_at) ON ldc_identity.role_grant TO ldc_fixture_test;
CREATE POLICY membership_fixture_reviewer ON ldc_identity.role_grant FOR ALL TO ldc_fixture_test
    USING (role_grant_id = '00000000-0000-4000-8000-000000003510');
GRANT UPDATE (valid_until) ON ldc_identity.academic_identifier_assignment TO ldc_fixture_test;
CREATE POLICY membership_fixture_ended_verification ON ldc_identity.academic_identifier_assignment
    FOR UPDATE TO ldc_fixture_test USING (
        academic_identifier_assignment_id = '00000000-0000-4000-8000-000000007325'
    );

CREATE FUNCTION ldc_finance.membership_fixture_assessment_failure() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.annual_membership_id IS NOT NULL
       AND current_setting('ldc_test.fail_membership_assessment', true) = 'on' THEN
        RAISE SQLSTATE 'PMA01';
    END IF;
    RETURN NULL;
END;
$$;
CREATE TRIGGER membership_fixture_assessment_failure AFTER INSERT ON ldc_finance.financial_obligation
FOR EACH ROW EXECUTE FUNCTION ldc_finance.membership_fixture_assessment_failure();

-- Exercise the private interfaces with their real caller roles from the restricted fixture connection.
CREATE SCHEMA membership_contract_test;
GRANT USAGE ON SCHEMA membership_contract_test TO ldc_fixture_test;
CREATE FUNCTION membership_contract_test.coverage(uuid, uuid, uuid, uuid, timestamptz) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    RETURN ldc_finance.membership_coverage_v1($1, $2, $3, $4, $5);
END;
$$;
CREATE FUNCTION membership_contract_test.assess(uuid, uuid, uuid, timestamptz) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    RETURN ldc_finance.assess_membership_v1($1, $2, $3, $4);
END;
$$;
ALTER FUNCTION membership_contract_test.coverage(uuid, uuid, uuid, uuid, timestamptz) OWNER TO ldc_actor_reader;
ALTER FUNCTION membership_contract_test.assess(uuid, uuid, uuid, timestamptz) OWNER TO ldc_identity_owner;
REVOKE ALL ON FUNCTION membership_contract_test.coverage(uuid, uuid, uuid, uuid, timestamptz),
    membership_contract_test.assess(uuid, uuid, uuid, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION membership_contract_test.coverage(uuid, uuid, uuid, uuid, timestamptz),
    membership_contract_test.assess(uuid, uuid, uuid, timestamptz) TO ldc_fixture_test;
