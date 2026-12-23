-- Synthetic finance permissions, students, terms and one paid event for Task 013E only.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'Wrong finance fixture target';
    END IF;
END;
$guard$;

CREATE FUNCTION pg_temp.fixture_id(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid $$;

-- The fixture treasurer (person 101) records, verifies, proposes relief, reviews and pays refunds.
-- The fixture president (person 104) validates. The president also holds some treasury permissions,
-- only so the tests can prove that nobody approves their own proposal, payout or submission.
INSERT INTO ldc_identity.permission VALUES
    ('finance.record','Synthetic receipt recording','record','payment_receipt'),
    ('finance.allocate','Synthetic receipt allocation','allocate','payment_receipt'),
    ('finance.verify','Synthetic receipt verification','verify','payment_receipt'),
    ('finance.waive','Synthetic waiver proposal','propose','waiver_proposal'),
    ('finance.validate','Synthetic presidential finance decision','validate','finance_decision'),
    ('finance.refund_review','Synthetic refund review','review','refund_review'),
    ('finance.refund_execute','Synthetic refund payout','execute','refund_execution'),
    ('finance.budget','Synthetic budget management','manage','budget'),
    ('finance.read','Synthetic finance reporting','read','finance_report'),
    ('finance.export','Synthetic finance export','export','finance_report'),
    ('finance.fees','Synthetic fee edition management','manage','fee_edition'),
    ('finance.assess','Synthetic module caller for assessment and coverage','assess','financial_obligation');
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from) VALUES
    ('treasurer','finance.record',now()-interval '1 day'),
    ('treasurer','finance.allocate',now()-interval '1 day'),
    ('treasurer','finance.verify',now()-interval '1 day'),
    ('treasurer','finance.waive',now()-interval '1 day'),
    ('treasurer','finance.refund_review',now()-interval '1 day'),
    ('treasurer','finance.refund_execute',now()-interval '1 day'),
    ('president','finance.validate',now()-interval '1 day'),
    ('president','finance.waive',now()-interval '1 day'),
    ('president','finance.record',now()-interval '1 day'),
    ('president','finance.refund_execute',now()-interval '1 day'),
    ('treasurer','finance.budget',now()-interval '1 day'),
    ('treasurer','finance.read',now()-interval '1 day'),
    ('treasurer','finance.export',now()-interval '1 day'),
    ('president','finance.read',now()-interval '1 day'),
    ('treasurer','finance.fees',now()-interval '1 day');

-- Finance-only students 151-160 (token subjects 51-60), so other suites keep their dues facts.
INSERT INTO ldc_identity.person(person_id) SELECT pg_temp.fixture_id(150+n) FROM generate_series(1,10) n;
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
SELECT pg_temp.fixture_id(250+n),'fixture'||(50+n)||'@estin.dz',now()-interval '30 days','active',
       pg_temp.fixture_id(150+n),'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(50+n)::text
FROM generate_series(1,10) n;
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
SELECT pg_temp.fixture_id(350+n),pg_temp.fixture_id(150+n) FROM generate_series(1,10) n;

-- Approved annual terms for 151-160 in the synthetic year. Fee edition 905 charges 100.00 DZD.
INSERT INTO ldc_identity.membership_identity(membership_identity_id,permanent_ldc_number,first_admitted_at,student_identity_id)
SELECT pg_temp.fixture_id(1050+n),'FIN-'||n,now()-interval '10 days',pg_temp.fixture_id(350+n) FROM generate_series(1,10) n;
INSERT INTO ldc_identity.membership_request(membership_request_id,request_kind,submitted_at,review_stage,
    review_policy_edition_id,student_identity_id,academic_year_id,program_edition_id,study_level_edition_id)
SELECT pg_temp.fixture_id(1150+n),'initial',now()-interval '12 days','closed',pg_temp.fixture_id(900),
       pg_temp.fixture_id(350+n),pg_temp.fixture_id(904),pg_temp.fixture_id(902),pg_temp.fixture_id(903)
FROM generate_series(1,10) n;
INSERT INTO ldc_identity.membership_decision(membership_decision_id,outcome,decision_time,review_reason,
    membership_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(1250+n),'approved',now()-interval '10 days','synthetic',pg_temp.fixture_id(1150+n),
       pg_temp.fixture_id(404)
FROM generate_series(1,10) n;
INSERT INTO ldc_identity.annual_membership(annual_membership_id,effective_from,effective_until,
    membership_decision_id,membership_identity_id)
SELECT pg_temp.fixture_id(1350+n),current_date-10,current_date+30,pg_temp.fixture_id(1250+n),pg_temp.fixture_id(1050+n)
FROM generate_series(1,10) n;

-- One paid event with a 2000.00 DZD quote: registrations for 151, 153-156, a cancelled one for 152.
INSERT INTO ldc_event.event(event_id,publication_standing,published_at)
VALUES (pg_temp.fixture_id(3001),'published',now()-interval '5 days');
INSERT INTO ldc_event.event_schedule(event_schedule_id,effective_from,start,finish,location,
    registration_closes,cancellation_cutoff,event_id)
VALUES (pg_temp.fixture_id(3002),now()-interval '5 days',now()+interval '20 days',now()+interval '21 days',
        'Synthetic location',now()+interval '10 days',now()+interval '15 days',pg_temp.fixture_id(3001));
INSERT INTO ldc_event.admission_policy(admission_policy_id,effective_from,eligibility,capacity_mode,seat_limit,
    waiting_enabled,price,certificate_enabled,reentry_permitted,event_id)
VALUES (pg_temp.fixture_id(3003),now()-interval '5 days','synthetic','limited',10,false,2000,false,false,
        pg_temp.fixture_id(3001));
INSERT INTO ldc_event.event_registration(event_registration_id,requested_at,registration_standing,eligibility_finding,
    cancelled_at,event_id,admission_policy_id,event_schedule_id,student_identity_id)
VALUES
    (pg_temp.fixture_id(3101),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
     pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(351)),
    (pg_temp.fixture_id(3102),now()-interval '1 day','cancelled','eligible',now()-interval '1 hour',
     pg_temp.fixture_id(3001),pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(352)),
    (pg_temp.fixture_id(3103),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
     pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(353)),
    (pg_temp.fixture_id(3104),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
     pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(354)),
    (pg_temp.fixture_id(3105),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
     pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(355)),
    (pg_temp.fixture_id(3106),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
     pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(356));
-- Module B's live seat holds (2000.00 DZD, payment due in a week) for the held registrations (audit E-A02).
INSERT INTO ldc_event.seat_reservation(seat_reservation_id,allocated_at,quoted_amount,payment_due,event_registration_id)
SELECT pg_temp.fixture_id(3210+n),now()-interval '1 day',2000,now()+interval '7 days',pg_temp.fixture_id(3100+n)
FROM (VALUES (1),(3),(5),(6)) v(n);
-- Student 154's debt was assessed while its hold was live, before the release below.
INSERT INTO ldc_finance.financial_obligation(financial_obligation_id,assessed_amount,assessed_at,event_registration_id)
VALUES (pg_temp.fixture_id(1954),2000,now()-interval '1 day',pg_temp.fixture_id(3104));
-- Module B released 154's unpaid seat at expiry (E3 opens one refund review for money received).
INSERT INTO ldc_event.seat_reservation(seat_reservation_id,allocated_at,quoted_amount,payment_due,released_at,
    release_basis,event_registration_id)
VALUES (pg_temp.fixture_id(3201),now()-interval '1 day',2000,now()-interval '2 hours',now()-interval '1 hour',
        'expired',pg_temp.fixture_id(3104));

-- Read-only access for test assertions.
GRANT USAGE ON SCHEMA ldc_finance TO ldc_fixture_test;
GRANT SELECT ON ldc_finance.financial_obligation, ldc_finance.payment_receipt, ldc_finance.payment_allocation
    TO ldc_fixture_test;
CREATE POLICY finance_fixture_obligation ON ldc_finance.financial_obligation FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY finance_fixture_receipt ON ldc_finance.payment_receipt FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY finance_fixture_allocation ON ldc_finance.payment_allocation FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY finance_fixture_outbox ON ldc_ops.transactional_outbox FOR SELECT TO ldc_fixture_test
    USING (producer_module = 'finance');

-- E4: one cleared finance proof and one quarantined upload, standing in for module D's media service.
INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,clearance,
    approval_standing,submitted_at)
VALUES (pg_temp.fixture_id(3301),'finance_proof','document',1024,'restricted','cleared','approved',now()-interval '1 day'),
       (pg_temp.fixture_id(3302),'finance_proof','document',1024,'restricted','quarantined','pending',now()-interval '1 day');

-- E4: two historical postings around the Algiers local start of March 2026 (AT-FIN-014). The second is
-- posted exactly at 2026-03-01 00:00 local time with a February economic date: it belongs to March only.
INSERT INTO ldc_finance.financial_movement(financial_movement_id,direction,nature,amount,description,effective_date,
    review_standing,originator_actor_id,submitted_at,submission_version)
VALUES (pg_temp.fixture_id(3401),'income','original',111,'=SUM(A1:A2) synthetic February income','2026-02-10','submitted',
        pg_temp.fixture_id(401),'2026-02-20 10:00 Africa/Algiers',1),
       (pg_temp.fixture_id(3402),'income','original',222,'Synthetic boundary income','2026-02-15','submitted',
        pg_temp.fixture_id(401),'2026-02-25 10:00 Africa/Algiers',1);
INSERT INTO ldc_finance.posting_decision(posting_decision_id,decision,decided_at,basis,financial_movement_id,
    approver_actor_id)
VALUES (pg_temp.fixture_id(3403),'approved','2026-02-28 23:59:59 Africa/Algiers','synthetic',pg_temp.fixture_id(3401),
        pg_temp.fixture_id(404)),
       (pg_temp.fixture_id(3404),'approved','2026-03-01 00:00:00 Africa/Algiers','synthetic',pg_temp.fixture_id(3402),
        pg_temp.fixture_id(404));
INSERT INTO ldc_finance.ledger_posting(ledger_posting_id,posted_at,accounting_date,posting_decision_id)
VALUES (pg_temp.fixture_id(3405),'2026-02-28 23:59:59 Africa/Algiers','2026-02-28',pg_temp.fixture_id(3403)),
       (pg_temp.fixture_id(3406),'2026-03-01 00:00:00 Africa/Algiers','2026-03-01',pg_temp.fixture_id(3404));

-- E4: a second synthetic event, so one category can fund two events.
INSERT INTO ldc_event.event(event_id,publication_standing,published_at)
VALUES (pg_temp.fixture_id(3004),'published',now()-interval '5 days');

-- Audit corrections: students 157-160 hold paid seats on event 3001 (fresh sources for the audit tests).
INSERT INTO ldc_event.event_registration(event_registration_id,requested_at,registration_standing,eligibility_finding,
    cancelled_at,event_id,admission_policy_id,event_schedule_id,student_identity_id)
SELECT pg_temp.fixture_id(3100+n),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3001),
       pg_temp.fixture_id(3003),pg_temp.fixture_id(3002),pg_temp.fixture_id(350+n)
FROM generate_series(7,10) n;
INSERT INTO ldc_event.seat_reservation(seat_reservation_id,allocated_at,quoted_amount,payment_due,event_registration_id)
SELECT pg_temp.fixture_id(3210+n),now()-interval '1 day',2000,now()+interval '7 days',pg_temp.fixture_id(3100+n)
FROM generate_series(7,10) n;
-- A cleared proof that the tests withdraw on D's behalf (audit E-A07 recheck at posting).
INSERT INTO ldc_content.media_asset(media_asset_id,purpose,media_kind,measured_size,classification,clearance,
    approval_standing,submitted_at)
VALUES (pg_temp.fixture_id(3303),'finance_proof','document',1024,'restricted','cleared','approved',now()-interval '1 day');
GRANT USAGE ON SCHEMA ldc_content TO ldc_fixture_test;
GRANT SELECT (media_asset_id), UPDATE (withdrawn_at) ON ldc_content.media_asset TO ldc_fixture_test;
CREATE POLICY finance_fixture_media_read ON ldc_content.media_asset FOR SELECT TO ldc_fixture_test
    USING (media_asset_id = '00000000-0000-4000-8000-000000003303');
CREATE POLICY finance_fixture_media_withdraw ON ldc_content.media_asset FOR UPDATE TO ldc_fixture_test
    USING (media_asset_id = '00000000-0000-4000-8000-000000003303')
    WITH CHECK (media_asset_id = '00000000-0000-4000-8000-000000003303');

-- Audit E-A09: a synthetic module-caller principal (subject 2) holds the dedicated assessment capability,
-- standing in for A/B service calls made on a student's behalf. It holds no finance staff permission.
INSERT INTO ldc_identity.role VALUES ('finance_caller','Synthetic module caller','synthetic',false);
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from)
VALUES ('finance_caller','finance.assess',now()-interval '1 day');
INSERT INTO ldc_identity.role_grant(role_grant_id,starts_at,ends_at,granted_at,person_id,role_id,grantor_actor_id,revoked_at)
VALUES (pg_temp.fixture_id(1460),now()-interval '1 day',NULL,now()-interval '1 day',pg_temp.fixture_id(102),
        'finance_caller',pg_temp.fixture_id(404),NULL);

-- Audit E-A02: a second paid event whose current price (1800) differs from an earlier frozen quote (1500).
-- 3120: student 158 registered without a hold; 3121: student 159 with an overdue hold; 3122: student 160 with
-- a live hold quoted 1500 before the price changed.
INSERT INTO ldc_event.event(event_id,publication_standing,published_at)
VALUES (pg_temp.fixture_id(3005),'published',now()-interval '5 days');
INSERT INTO ldc_event.event_schedule(event_schedule_id,effective_from,start,finish,location,
    registration_closes,cancellation_cutoff,event_id)
VALUES (pg_temp.fixture_id(3006),now()-interval '5 days',now()+interval '20 days',now()+interval '21 days',
        'Synthetic location',now()+interval '10 days',now()+interval '15 days',pg_temp.fixture_id(3005));
INSERT INTO ldc_event.admission_policy(admission_policy_id,effective_from,eligibility,capacity_mode,seat_limit,
    waiting_enabled,price,certificate_enabled,reentry_permitted,event_id)
VALUES (pg_temp.fixture_id(3007),now()-interval '5 days','synthetic','limited',10,false,1800,false,false,
        pg_temp.fixture_id(3005));
INSERT INTO ldc_event.event_registration(event_registration_id,requested_at,registration_standing,eligibility_finding,
    cancelled_at,event_id,admission_policy_id,event_schedule_id,student_identity_id)
SELECT pg_temp.fixture_id(3112+n),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3005),
       pg_temp.fixture_id(3007),pg_temp.fixture_id(3006),pg_temp.fixture_id(350+n)
FROM generate_series(8,10) n;
INSERT INTO ldc_event.seat_reservation(seat_reservation_id,allocated_at,quoted_amount,payment_due,event_registration_id)
VALUES (pg_temp.fixture_id(3222),now()-interval '3 days',1500,now()-interval '1 hour',pg_temp.fixture_id(3121)),
       (pg_temp.fixture_id(3223),now()-interval '3 days',1500,now()+interval '7 days',pg_temp.fixture_id(3122));

-- Audit E-A17: student 157 (subject 57) also works as a finance clerk who records receipts but holds no
-- read or budget scope.
INSERT INTO ldc_identity.role VALUES ('finance_clerk','Synthetic finance clerk','synthetic',true);
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from)
VALUES ('finance_clerk','finance.record',now()-interval '1 day');
INSERT INTO ldc_identity.role_grant(role_grant_id,starts_at,ends_at,granted_at,person_id,role_id,grantor_actor_id,revoked_at)
VALUES (pg_temp.fixture_id(1461),now()-interval '1 day',NULL,now()-interval '1 day',pg_temp.fixture_id(157),
        'finance_clerk',pg_temp.fixture_id(404),NULL);
-- Staff routes need a verified student: the clerk's identity is verified like the foundation fixture's people.
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id,academic_number,valid_from,
    verification_evidence,authorized_at,comparison_value,identifier_rule_edition_id,student_identity_id,authorized_actor_id)
VALUES (pg_temp.fixture_id(557),'fixture-57',now()-interval '30 days','synthetic',now()-interval '30 days',
        'fixture-57',pg_temp.fixture_id(901),pg_temp.fixture_id(357),pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_request(verification_request_id,submitted_at,evidence_description,review_progress,
    verification_purpose,submitted_identifier,review_policy_edition_id,student_identity_id)
VALUES (pg_temp.fixture_id(657),now()-interval '29 days','synthetic','closed','identity','fixture-57',
        pg_temp.fixture_id(900),pg_temp.fixture_id(357));
INSERT INTO ldc_identity.verification_decision(verification_decision_id,finding,decided_at,finding_basis,
    verification_request_id,reviewer_actor_id)
VALUES (pg_temp.fixture_id(757),'verified',now()-interval '28 days','synthetic',pg_temp.fixture_id(657),
        pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_assignment(verification_request_id,academic_identifier_assignment_id)
VALUES (pg_temp.fixture_id(657),pg_temp.fixture_id(557));

-- Audit E-A08: the test plays module B and releases student 160's seat at expiry after payment started.
GRANT USAGE ON SCHEMA ldc_event TO ldc_fixture_test;
GRANT SELECT (seat_reservation_id), UPDATE (released_at, release_basis) ON ldc_event.seat_reservation
    TO ldc_fixture_test;
CREATE POLICY finance_fixture_seat_read ON ldc_event.seat_reservation FOR SELECT TO ldc_fixture_test
    USING (seat_reservation_id = '00000000-0000-4000-8000-000000003220');
CREATE POLICY finance_fixture_seat_expire ON ldc_event.seat_reservation FOR UPDATE TO ldc_fixture_test
    USING (seat_reservation_id = '00000000-0000-4000-8000-000000003220')
    WITH CHECK (seat_reservation_id = '00000000-0000-4000-8000-000000003220');

-- Audit round 2 (E-A01): a synthetic future year whose fee edition the race test closes twice at once. No
-- membership term uses it, so no other suite's fee lookup changes.
INSERT INTO ldc_identity.academic_year(academic_year_id,year_designation,starts_on,ends_on)
VALUES (pg_temp.fixture_id(906),'Synthetic fee race year',current_date+3000,current_date+3365);

-- Audit round 2 (E-A02): student 157 holds a seat on event 3005 that has no payment deadline. Finance must not
-- assess a debt from it.
INSERT INTO ldc_event.event_registration(event_registration_id,requested_at,registration_standing,eligibility_finding,
    cancelled_at,event_id,admission_policy_id,event_schedule_id,student_identity_id)
VALUES (pg_temp.fixture_id(3123),now()-interval '1 day','held','eligible',NULL,pg_temp.fixture_id(3005),
        pg_temp.fixture_id(3007),pg_temp.fixture_id(3006),pg_temp.fixture_id(357));
INSERT INTO ldc_event.seat_reservation(seat_reservation_id,allocated_at,quoted_amount,payment_due,event_registration_id)
VALUES (pg_temp.fixture_id(3224),now()-interval '1 day',1500,NULL,pg_temp.fixture_id(3123));

-- Audit round 3 (E-A06): finance-only students 161-163 (token subjects 61-63) with approved terms 1361-1363,
-- fresh dues for the refund authority tests.
INSERT INTO ldc_identity.person(person_id) SELECT pg_temp.fixture_id(150+n) FROM generate_series(11,13) n;
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
SELECT pg_temp.fixture_id(250+n),'fixture'||(50+n)||'@estin.dz',now()-interval '30 days','active',
       pg_temp.fixture_id(150+n),'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(50+n)::text
FROM generate_series(11,13) n;
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
SELECT pg_temp.fixture_id(350+n),pg_temp.fixture_id(150+n) FROM generate_series(11,13) n;
INSERT INTO ldc_identity.membership_identity(membership_identity_id,permanent_ldc_number,first_admitted_at,student_identity_id)
SELECT pg_temp.fixture_id(1050+n),'FIN-'||n,now()-interval '10 days',pg_temp.fixture_id(350+n) FROM generate_series(11,13) n;
INSERT INTO ldc_identity.membership_request(membership_request_id,request_kind,submitted_at,review_stage,
    review_policy_edition_id,student_identity_id,academic_year_id,program_edition_id,study_level_edition_id)
SELECT pg_temp.fixture_id(1150+n),'initial',now()-interval '12 days','closed',pg_temp.fixture_id(900),
       pg_temp.fixture_id(350+n),pg_temp.fixture_id(904),pg_temp.fixture_id(902),pg_temp.fixture_id(903)
FROM generate_series(11,13) n;
INSERT INTO ldc_identity.membership_decision(membership_decision_id,outcome,decision_time,review_reason,
    membership_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(1250+n),'approved',now()-interval '10 days','synthetic',pg_temp.fixture_id(1150+n),
       pg_temp.fixture_id(404)
FROM generate_series(11,13) n;
INSERT INTO ldc_identity.annual_membership(annual_membership_id,effective_from,effective_until,
    membership_decision_id,membership_identity_id)
SELECT pg_temp.fixture_id(1350+n),current_date-10,current_date+30,pg_temp.fixture_id(1250+n),pg_temp.fixture_id(1050+n)
FROM generate_series(11,13) n;

-- Audit round 3 (E-A05): student 166 (subject 66) is verified but not yet a member. The test applies through
-- Package A and the board approves, so the dues come from the real approval and its Finance assessment.
INSERT INTO ldc_identity.person(person_id) VALUES (pg_temp.fixture_id(166));
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
VALUES (pg_temp.fixture_id(266),'fixture66@estin.dz',now()-interval '30 days','active',pg_temp.fixture_id(166),
        'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(66)::text);
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
VALUES (pg_temp.fixture_id(366),pg_temp.fixture_id(166));
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id,academic_number,valid_from,
    verification_evidence,authorized_at,comparison_value,identifier_rule_edition_id,student_identity_id,authorized_actor_id)
VALUES (pg_temp.fixture_id(566),'fixture-66',now()-interval '30 days','synthetic',now()-interval '30 days',
        'fixture-66',pg_temp.fixture_id(901),pg_temp.fixture_id(366),pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_request(verification_request_id,submitted_at,evidence_description,review_progress,
    verification_purpose,submitted_identifier,review_policy_edition_id,student_identity_id)
VALUES (pg_temp.fixture_id(666),now()-interval '29 days','synthetic','closed','identity','fixture-66',
        pg_temp.fixture_id(900),pg_temp.fixture_id(366));
INSERT INTO ldc_identity.verification_decision(verification_decision_id,finding,decided_at,finding_basis,
    verification_request_id,reviewer_actor_id)
VALUES (pg_temp.fixture_id(766),'verified',now()-interval '28 days','synthetic',pg_temp.fixture_id(666),
        pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_assignment(verification_request_id,academic_identifier_assignment_id)
VALUES (pg_temp.fixture_id(666),pg_temp.fixture_id(566));

-- Audit round 4 (E-A06/E-A08): student 167 (subject 67), verified but not yet a member, for the refund case
-- closure test through Package A's real approval.
INSERT INTO ldc_identity.person(person_id) VALUES (pg_temp.fixture_id(167));
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
VALUES (pg_temp.fixture_id(267),'fixture67@estin.dz',now()-interval '30 days','active',pg_temp.fixture_id(167),
        'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(67)::text);
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
VALUES (pg_temp.fixture_id(367),pg_temp.fixture_id(167));
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id,academic_number,valid_from,
    verification_evidence,authorized_at,comparison_value,identifier_rule_edition_id,student_identity_id,authorized_actor_id)
VALUES (pg_temp.fixture_id(567),'fixture-67',now()-interval '30 days','synthetic',now()-interval '30 days',
        'fixture-67',pg_temp.fixture_id(901),pg_temp.fixture_id(367),pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_request(verification_request_id,submitted_at,evidence_description,review_progress,
    verification_purpose,submitted_identifier,review_policy_edition_id,student_identity_id)
VALUES (pg_temp.fixture_id(667),now()-interval '29 days','synthetic','closed','identity','fixture-67',
        pg_temp.fixture_id(900),pg_temp.fixture_id(367));
INSERT INTO ldc_identity.verification_decision(verification_decision_id,finding,decided_at,finding_basis,
    verification_request_id,reviewer_actor_id)
VALUES (pg_temp.fixture_id(767),'verified',now()-interval '28 days','synthetic',pg_temp.fixture_id(667),
        pg_temp.fixture_id(408));
INSERT INTO ldc_identity.verification_assignment(verification_request_id,academic_identifier_assignment_id)
VALUES (pg_temp.fixture_id(667),pg_temp.fixture_id(567));

-- Audit round 5 (E-A06/E-A08): students 168-169 (subjects 68-69), verified but not yet members, for the refund
-- lifecycle matrix through Package A's real approval.
INSERT INTO ldc_identity.person(person_id) SELECT pg_temp.fixture_id(n) FROM generate_series(168,169) n;
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
SELECT pg_temp.fixture_id(n+100),'fixture'||(n-100)||'@estin.dz',now()-interval '30 days','active',
       pg_temp.fixture_id(n),'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(n-100)::text
FROM generate_series(168,169) n;
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
SELECT pg_temp.fixture_id(n+200),pg_temp.fixture_id(n) FROM generate_series(168,169) n;
INSERT INTO ldc_identity.academic_identifier_assignment(academic_identifier_assignment_id,academic_number,valid_from,
    verification_evidence,authorized_at,comparison_value,identifier_rule_edition_id,student_identity_id,authorized_actor_id)
SELECT pg_temp.fixture_id(n+400),'fixture-'||(n-100),now()-interval '30 days','synthetic',now()-interval '30 days',
       'fixture-'||(n-100),pg_temp.fixture_id(901),pg_temp.fixture_id(n+200),pg_temp.fixture_id(408)
FROM generate_series(168,169) n;
INSERT INTO ldc_identity.verification_request(verification_request_id,submitted_at,evidence_description,review_progress,
    verification_purpose,submitted_identifier,review_policy_edition_id,student_identity_id)
SELECT pg_temp.fixture_id(n+500),now()-interval '29 days','synthetic','closed','identity','fixture-'||(n-100),
       pg_temp.fixture_id(900),pg_temp.fixture_id(n+200)
FROM generate_series(168,169) n;
INSERT INTO ldc_identity.verification_decision(verification_decision_id,finding,decided_at,finding_basis,
    verification_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(n+600),'verified',now()-interval '28 days','synthetic',pg_temp.fixture_id(n+500),
       pg_temp.fixture_id(408)
FROM generate_series(168,169) n;
INSERT INTO ldc_identity.verification_assignment(verification_request_id,academic_identifier_assignment_id)
SELECT pg_temp.fixture_id(n+500),pg_temp.fixture_id(n+400) FROM generate_series(168,169) n;
