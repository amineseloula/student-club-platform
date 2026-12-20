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
    ('finance.refund_execute','Synthetic refund payout','execute','refund_execution');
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
    ('president','finance.refund_execute',now()-interval '1 day');

-- Finance-only students 151-156 (token subjects 51-56), so other suites keep their dues facts.
INSERT INTO ldc_identity.person(person_id) SELECT pg_temp.fixture_id(150+n) FROM generate_series(1,6) n;
INSERT INTO ldc_identity.account_identity(account_identity_id,institutional_email,mailbox_confirmed_at,
    access_standing,person_id,provider_namespace,external_subject)
SELECT pg_temp.fixture_id(250+n),'fixture'||(50+n)||'@estin.dz',now()-interval '30 days','active',
       pg_temp.fixture_id(150+n),'https://auth.fixture.invalid/auth/v1',pg_temp.fixture_id(50+n)::text
FROM generate_series(1,6) n;
INSERT INTO ldc_identity.student_identity(student_identity_id,person_id)
SELECT pg_temp.fixture_id(350+n),pg_temp.fixture_id(150+n) FROM generate_series(1,6) n;

-- Approved annual terms for 151-156 in the synthetic year. Fee edition 905 charges 100.00 DZD.
INSERT INTO ldc_identity.membership_identity(membership_identity_id,permanent_ldc_number,first_admitted_at,student_identity_id)
SELECT pg_temp.fixture_id(1050+n),'FIN-'||n,now()-interval '10 days',pg_temp.fixture_id(350+n) FROM generate_series(1,6) n;
INSERT INTO ldc_identity.membership_request(membership_request_id,request_kind,submitted_at,review_stage,
    review_policy_edition_id,student_identity_id,academic_year_id,program_edition_id,study_level_edition_id)
SELECT pg_temp.fixture_id(1150+n),'initial',now()-interval '12 days','closed',pg_temp.fixture_id(900),
       pg_temp.fixture_id(350+n),pg_temp.fixture_id(904),pg_temp.fixture_id(902),pg_temp.fixture_id(903)
FROM generate_series(1,6) n;
INSERT INTO ldc_identity.membership_decision(membership_decision_id,outcome,decision_time,review_reason,
    membership_request_id,reviewer_actor_id)
SELECT pg_temp.fixture_id(1250+n),'approved',now()-interval '10 days','synthetic',pg_temp.fixture_id(1150+n),
       pg_temp.fixture_id(404)
FROM generate_series(1,6) n;
INSERT INTO ldc_identity.annual_membership(annual_membership_id,effective_from,effective_until,
    membership_decision_id,membership_identity_id)
SELECT pg_temp.fixture_id(1350+n),current_date-10,current_date+30,pg_temp.fixture_id(1250+n),pg_temp.fixture_id(1050+n)
FROM generate_series(1,6) n;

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
