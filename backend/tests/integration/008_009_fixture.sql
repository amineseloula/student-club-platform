-- Disposable Task 008/009 synthetic-only identity and governance rows.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR current_setting('listen_addresses') <> '' OR inet_server_addr() IS NOT NULL
       OR (current_setting('data_directory') <> '/ldc-test/pg'
           AND NOT (current_setting('data_directory') ~ '^[A-Za-z]:/.+/[.]cache/013a-[a-z0-9_]+/data$'
               AND current_setting('unix_socket_directories') ~ '^[A-Za-z]:/.+/[.]cache/013a-pg-[0-9a-f]{10}$')) THEN
        RAISE EXCEPTION 'Synthetic fixture requires the verified socket-only Task 008/009 cluster';
    END IF;
END;
$guard$;

CREATE FUNCTION pg_temp.fixture_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;

INSERT INTO ldc_identity.person(person_id) SELECT pg_temp.fixture_id(100+n) FROM generate_series(1,8) n;
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,revoked_at,person_id,provider_namespace,external_subject)
SELECT pg_temp.fixture_id(200+n), 'fixture'||n||'@estin.dz', now()-interval '30 days',
       CASE WHEN n=3 THEN 'suspended' WHEN n=5 THEN 'revoked' ELSE 'active' END,
       CASE WHEN n=5 THEN now()-interval '1 day' END,
       pg_temp.fixture_id(100+n), 'https://auth.fixture.invalid/auth/v1', pg_temp.fixture_id(n)::text
FROM generate_series(1,8) n;

INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
SELECT pg_temp.fixture_id(300+n),pg_temp.fixture_id(100+n) FROM generate_series(1,8) n;
INSERT INTO ldc_shared.historical_actor(historical_actor_id,actor_kind,authority_description,person_id)
SELECT pg_temp.fixture_id(400+n),'fixture','Synthetic test evidence',pg_temp.fixture_id(100+n)
FROM generate_series(1,8) n;
INSERT INTO ldc_identity.review_policy_edition(review_policy_edition_id,purpose,edition,evidence_rules,authority_evidence)
VALUES (pg_temp.fixture_id(900),'fixture','one','fixture only','synthetic');
INSERT INTO ldc_identity.identifier_rule_edition(identifier_rule_edition_id,rule_code,edition,approved_specification,active_from)
VALUES (pg_temp.fixture_id(901),'fixture','one','fixture only',now()-interval '40 days');
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id,academic_number,valid_from,
    verification_evidence,authorized_at,comparison_value,identifier_rule_edition_id,student_identity_id,authorized_actor_id)
SELECT pg_temp.fixture_id(500+n),'fixture-'||n,now()-interval '30 days','synthetic',now()-interval '30 days',
       'fixture-'||n,pg_temp.fixture_id(901),pg_temp.fixture_id(300+n),pg_temp.fixture_id(408)
FROM generate_series(1,8) n WHERE n<>7;
INSERT INTO ldc_identity.verification_request(verification_request_id,submitted_at,evidence_description,review_progress,
    verification_purpose,submitted_identifier,review_policy_edition_id,student_identity_id)
SELECT pg_temp.fixture_id(600+n),now()-interval '29 days','synthetic','closed','identity',
       'fixture-'||n,pg_temp.fixture_id(900),pg_temp.fixture_id(300+n)
FROM generate_series(1,8) n WHERE n<>7;
INSERT INTO ldc_identity.verification_decision(verification_decision_id,finding,decided_at,finding_basis,
    verification_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(700+n),'verified',now()-interval '28 days','synthetic',
       pg_temp.fixture_id(600+n),pg_temp.fixture_id(408)
FROM generate_series(1,8) n WHERE n<>7;
INSERT INTO ldc_identity.verification_assignment(verification_request_id,academic_identifier_assignment_id)
SELECT pg_temp.fixture_id(600+n),pg_temp.fixture_id(500+n) FROM generate_series(1,8) n WHERE n<>7;

INSERT INTO ldc_identity.academic_program_edition(academic_program_edition_id,program_label,program_code)
VALUES (pg_temp.fixture_id(902),'Synthetic program','fixture');
INSERT INTO ldc_identity.study_level_edition(study_level_edition_id,level_code,level_label,effective_from)
VALUES (pg_temp.fixture_id(903),'fixture','Synthetic level',current_date-90);
INSERT INTO ldc_identity.academic_year(academic_year_id,year_designation,starts_on,ends_on)
VALUES (pg_temp.fixture_id(904),'Synthetic year',current_date-60,current_date+60);
INSERT INTO ldc_identity.membership_identity(membership_identity_id,permanent_ldc_number,first_admitted_at,student_identity_id)
SELECT pg_temp.fixture_id(1000+n),'FIX-'||n,now()-interval '20 days',pg_temp.fixture_id(300+n)
FROM (VALUES (1),(4),(6),(8)) v(n);
INSERT INTO ldc_identity.membership_request(membership_request_id,request_kind,submitted_at,review_stage,
    review_policy_edition_id,student_identity_id,academic_year_id,program_edition_id,study_level_edition_id)
SELECT pg_temp.fixture_id(1100+n),'initial',now()-interval '24 days','closed',
       pg_temp.fixture_id(900),pg_temp.fixture_id(300+n),pg_temp.fixture_id(904),
       pg_temp.fixture_id(902),pg_temp.fixture_id(903)
FROM (VALUES (1),(4),(6),(8)) v(n);
INSERT INTO ldc_identity.membership_decision(membership_decision_id,outcome,decision_time,review_reason,
    membership_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(1200+n),'approved',now()-interval '20 days','synthetic',
       pg_temp.fixture_id(1100+n),pg_temp.fixture_id(408)
FROM (VALUES (1),(4),(6),(8)) v(n);
INSERT INTO ldc_identity.annual_membership(annual_membership_id,effective_from,effective_until,
    membership_decision_id,membership_identity_id)
SELECT pg_temp.fixture_id(1300+n),current_date-20,CASE WHEN n=8 THEN current_date-1 ELSE current_date+20 END,
       pg_temp.fixture_id(1200+n),pg_temp.fixture_id(1000+n)
FROM (VALUES (1),(4),(6),(8)) v(n);

INSERT INTO ldc_identity.role VALUES
    ('president','Fixture president','synthetic',true),
    ('treasurer','Fixture treasurer','synthetic',true),
    ('editor','Fixture editor','synthetic',false),
    ('expired','Fixture expired','synthetic',true),
    ('revoked','Fixture revoked','synthetic',true);
INSERT INTO ldc_identity.permission VALUES
    ('content.read','Fixture content','read','content'),
    ('receipts.review','Fixture receipts','review','receipt'),
    ('old.read','Fixture old','read','old');
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from) VALUES
    ('editor','content.read',now()-interval '25 days'),
    ('treasurer','receipts.review',now()-interval '25 days'),
    ('expired','old.read',now()-interval '25 days'),
    ('revoked','old.read',now()-interval '25 days');
INSERT INTO ldc_identity.role_grant(role_grant_id,starts_at,ends_at,granted_at,person_id,role_id,grantor_actor_id,revoked_at)
VALUES
    (pg_temp.fixture_id(1404),now()-interval '15 days',now()+interval '20 days',now()-interval '15 days',
     pg_temp.fixture_id(104),'president',pg_temp.fixture_id(408),NULL),
    (pg_temp.fixture_id(1401),now()-interval '10 days',now()+interval '10 days',now()-interval '10 days',
     pg_temp.fixture_id(101),'treasurer',pg_temp.fixture_id(404),NULL),
    (pg_temp.fixture_id(1501),now()-interval '10 days',NULL,now()-interval '10 days',
     pg_temp.fixture_id(101),'editor',pg_temp.fixture_id(404),NULL),
    (pg_temp.fixture_id(1601),now()-interval '10 days',now()-interval '1 day',now()-interval '10 days',
     pg_temp.fixture_id(101),'expired',pg_temp.fixture_id(404),NULL),
    (pg_temp.fixture_id(1701),now()-interval '10 days',NULL,now()-interval '10 days',
     pg_temp.fixture_id(101),'revoked',pg_temp.fixture_id(404),now()-interval '1 day');
INSERT INTO ldc_identity.presidential_mandate(presidential_mandate_id,term_start,term_end,mandate_standing,role_grant_id)
VALUES (pg_temp.fixture_id(1804),now()-interval '15 days',now()+interval '20 days','effective',pg_temp.fixture_id(1404));

INSERT INTO ldc_finance.annual_fee_edition(annual_fee_edition_id,dues_amount,effective_from,academic_year_id)
VALUES (pg_temp.fixture_id(905),100,now()-interval '30 days',pg_temp.fixture_id(904));
INSERT INTO ldc_finance.financial_obligation(financial_obligation_id,assessed_amount,assessed_at,
    annual_membership_id,annual_fee_edition_id)
SELECT pg_temp.fixture_id(1900+n),100,now()-interval '19 days',pg_temp.fixture_id(1300+n),pg_temp.fixture_id(905)
FROM (VALUES (1),(6)) v(n);
INSERT INTO ldc_finance.payment_receipt(payment_receipt_id,received_amount,received_at,method,receipt_reference,
    recording_time,payer_person_id,recorder_actor_id)
VALUES (pg_temp.fixture_id(2001),75,now()-interval '4 days','cash','synthetic',now()-interval '4 days',
        pg_temp.fixture_id(101),pg_temp.fixture_id(401));
INSERT INTO ldc_finance.payment_allocation(payment_allocation_id,allocated_amount,assigned_at,allocation_standing,
    payment_receipt_id,obligation_id,attributed_actor_id,adjustment_kind)
VALUES (pg_temp.fixture_id(2101),75,now()-interval '3 days','effective',pg_temp.fixture_id(2001),
        pg_temp.fixture_id(1901),pg_temp.fixture_id(401),'original');
INSERT INTO ldc_finance.payment_verification(payment_verification_id,checked_at,finding,evidence_assessment,payment_receipt_id,verifier_actor_id)
VALUES (pg_temp.fixture_id(2201),now()-interval '2 days','verified','synthetic',pg_temp.fixture_id(2001),pg_temp.fixture_id(401));
INSERT INTO ldc_finance.verification_allocation VALUES (pg_temp.fixture_id(2201),pg_temp.fixture_id(2101));
INSERT INTO ldc_finance.waiver_proposal(waiver_proposal_id,proposed_relief,justification,proposed_at,obligation_id,proposer_actor_id)
VALUES (pg_temp.fixture_id(2301),25,'synthetic',now()-interval '4 days',pg_temp.fixture_id(1901),pg_temp.fixture_id(401));
INSERT INTO ldc_finance.waiver_decision(waiver_decision_id,decision,decision_time,waiver_proposal_id,decision_actor_id)
VALUES (pg_temp.fixture_id(2401),'approved',now()-interval '3 days',pg_temp.fixture_id(2301),pg_temp.fixture_id(404));
