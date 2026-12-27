-- Disposable synthetic fixture for Work Package C (Communication & Notifications).
-- Uses dedicated staff subjects (501, 504, 506) so existing A/E tests on 101/104/106 are untouched.
-- Never run against staging or production databases.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL
       OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'WP-C fixture requires the isolated socket-only test cluster';
    END IF;
END;
$guard$;

-- Activate the local synthetic guard for ldc_comms_api.
INSERT INTO ldc_comms_api.comms_fixture_activation (server_started_at)
VALUES (pg_postmaster_start_time())
ON CONFLICT DO NOTHING;

CREATE FUNCTION pg_temp.cid(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;

-- 1. Fixture-only WP-C permissions & roles (production seeding requires team-lead approval).
INSERT INTO ldc_identity.permission (
    permission_designation, capability_name, permitted_operation, resource_scope
) VALUES
    ('communications.edit', 'Fixture edit announcements', 'edit', 'announcement'),
    ('communications.publish', 'Fixture publish announcements', 'publish', 'announcement'),
    ('notifications.self', 'Fixture own notifications', 'read', 'notification'),
    ('inbox.read', 'Fixture read contact inbox', 'read', 'contact_conversation'),
    ('inbox.reply', 'Fixture reply contact inbox', 'reply', 'contact_conversation')
ON CONFLICT (permission_designation) DO NOTHING;

-- Privileged = false for fixture isolation (mirrors 013a_lifecycle_fixture.sql);
-- WP-C routes and SQL still require verified student + AAL2 via _requires_any().
INSERT INTO ldc_identity.role (
    role_designation, role_name, responsibility, privileged
) VALUES
    ('comms_editor', 'Comms editor', 'Fixture announcement editor only', false),
    ('comms_publisher', 'Comms publisher', 'Fixture announcement publisher only', false),
    ('comms_staff_a', 'Comms staff A', 'Fixture inbox reader and replier A', false),
    ('comms_staff_b', 'Comms staff B', 'Fixture inbox reader B', false)
ON CONFLICT (role_designation) DO NOTHING;

INSERT INTO ldc_identity.role_permission (role_designation, permission_designation, effective_from) VALUES
    ('comms_editor', 'communications.edit', now() - interval '25 days'),
    ('comms_publisher', 'communications.publish', now() - interval '25 days'),
    ('comms_publisher', 'communications.edit', now() - interval '25 days'),
    ('comms_staff_a', 'inbox.read', now() - interval '25 days'),
    ('comms_staff_a', 'inbox.reply', now() - interval '25 days'),
    ('comms_staff_b', 'inbox.read', now() - interval '25 days')
ON CONFLICT DO NOTHING;

-- Dedicated WP-C staff accounts: subjects 501 (publisher), 504 (inbox read+reply), 506 (inbox read only).
INSERT INTO ldc_identity.person (person_id) VALUES
    (pg_temp.cid(50100)),
    (pg_temp.cid(50400)),
    (pg_temp.cid(50600))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.account_identity (
    account_identity_id, institutional_email, mailbox_confirmed_at,
    access_standing, revoked_at, person_id, provider_namespace, external_subject
) VALUES
    (pg_temp.cid(50110), 'fixture501@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(50100), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(501)::text),
    (pg_temp.cid(50410), 'fixture504@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(50400), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(504)::text),
    (pg_temp.cid(50610), 'fixture506@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(50600), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(506)::text)
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.student_identity (student_identity_id, person_id) VALUES
    (pg_temp.cid(50120), pg_temp.cid(50100)),
    (pg_temp.cid(50420), pg_temp.cid(50400)),
    (pg_temp.cid(50620), pg_temp.cid(50600))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.academic_identifier_assignment (
    academic_identifier_assignment_id, academic_number, valid_from, verification_evidence,
    authorized_at, comparison_value, identifier_rule_edition_id, student_identity_id, authorized_actor_id
) VALUES
    (pg_temp.cid(50130), 'fixture-501', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-501', pg_temp.cid(901), pg_temp.cid(50120), pg_temp.cid(408)),
    (pg_temp.cid(50430), 'fixture-504', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-504', pg_temp.cid(901), pg_temp.cid(50420), pg_temp.cid(408)),
    (pg_temp.cid(50630), 'fixture-506', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-506', pg_temp.cid(901), pg_temp.cid(50620), pg_temp.cid(408))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_request (
    verification_request_id, submitted_at, evidence_description, review_progress,
    verification_purpose, submitted_identifier, review_policy_edition_id, student_identity_id
) VALUES
    (pg_temp.cid(50140), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-501', pg_temp.cid(900), pg_temp.cid(50120)),
    (pg_temp.cid(50440), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-504', pg_temp.cid(900), pg_temp.cid(50420)),
    (pg_temp.cid(50640), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-506', pg_temp.cid(900), pg_temp.cid(50620))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_decision (
    verification_decision_id, finding, decided_at, finding_basis, verification_request_id, reviewer_actor_id
) VALUES
    (pg_temp.cid(50150), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(50140), pg_temp.cid(408)),
    (pg_temp.cid(50450), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(50440), pg_temp.cid(408)),
    (pg_temp.cid(50650), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(50640), pg_temp.cid(408))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_assignment (verification_request_id, academic_identifier_assignment_id) VALUES
    (pg_temp.cid(50140), pg_temp.cid(50130)),
    (pg_temp.cid(50440), pg_temp.cid(50430)),
    (pg_temp.cid(50640), pg_temp.cid(50630))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.role_grant (
    role_grant_id, starts_at, ends_at, granted_at, person_id, role_id, grantor_actor_id, revoked_at
) VALUES
    (pg_temp.cid(50160), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(50100), 'comms_publisher', pg_temp.cid(408), NULL),
    (pg_temp.cid(50460), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(50400), 'comms_staff_a', pg_temp.cid(408), NULL),
    (pg_temp.cid(50660), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(50600), 'comms_staff_b', pg_temp.cid(408), NULL)
ON CONFLICT DO NOTHING;

-- 2. Synthetic Q23 notification template catalogue (table-driven; not final approved matrix).
INSERT INTO ldc_comms.notification_template_edition (
    notification_template_edition_id, purpose, essential, effective_from, wording_guidance
) VALUES
    (pg_temp.cid(50201), 'account.verification.v1', true, now() - interval '10 days',
     'Essential student verification outcome.'),
    (pg_temp.cid(50202), 'account.membership.v1', true, now() - interval '10 days',
     'Essential membership decision outcome.'),
    (pg_temp.cid(50203), 'finance.payment_verification.v1', true, now() - interval '10 days',
     'Essential payment verification status (distinct from posting).'),
    (pg_temp.cid(50204), 'finance.waiver.v1', true, now() - interval '10 days',
     'Essential fee waiver decision outcome.'),
    (pg_temp.cid(50205), 'finance.refund_review.v1', true, now() - interval '10 days',
     'Essential refund review status (never claims repayment).'),
    (pg_temp.cid(50206), 'event.registration.v1', true, now() - interval '10 days',
     'Essential registration status update.'),
    (pg_temp.cid(50207), 'event.reservation_expiry.v1', true, now() - interval '10 days',
     'Essential unpaid hold expiry notice.'),
    (pg_temp.cid(50208), 'event.waitlist_promotion.v1', true, now() - interval '10 days',
     'Essential waitlist promotion notice.'),
    (pg_temp.cid(50209), 'event.reminder.v1', false, now() - interval '10 days',
     'Optional event reminder (24h and 1h defaults).'),
    (pg_temp.cid(50210), 'site.announcement.v1', false, now() - interval '10 days',
     'Optional announcement publication.')
ON CONFLICT DO NOTHING;

-- 3. Synthetic WP-B event, schedule, admission policy & registrations (read-only stubs for C tests).
INSERT INTO ldc_event.event (event_id, publication_standing, published_at, publisher_actor_id) VALUES
    (pg_temp.cid(50301), 'published', now() - interval '5 days', pg_temp.cid(404))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_event.event_schedule (
    event_schedule_id, effective_from, start, finish, location,
    registration_opens, registration_closes, cancellation_cutoff, event_id
) VALUES (
    pg_temp.cid(50302), now() - interval '5 days', now() + interval '48 hours', now() + interval '52 hours',
    'ESTIN Amphitheater (Synthetic)', now() - interval '5 days', now() + interval '24 hours',
    now() + interval '12 hours', pg_temp.cid(50301)
)
ON CONFLICT DO NOTHING;

INSERT INTO ldc_event.admission_policy (
    admission_policy_id, effective_from, eligibility, capacity_mode, seat_limit,
    waiting_enabled, price, certificate_enabled, reentry_permitted, event_id
) VALUES (
    pg_temp.cid(50303), now() - interval '5 days', 'verified_student', 'finite', 50,
    true, 0, false, true, pg_temp.cid(50301)
)
ON CONFLICT DO NOTHING;

-- 101 confirmed, 102 waiting (excluded!), 106 cancelled (excluded!).
INSERT INTO ldc_event.event_registration (
    event_registration_id, requested_at, registration_standing, eligibility_finding,
    confirmed_at, cancelled_at, event_id, admission_policy_id, event_schedule_id, student_identity_id
) VALUES
    (pg_temp.cid(50311), now() - interval '4 days', 'confirmed', 'eligible',
     now() - interval '4 days', NULL, pg_temp.cid(50301), pg_temp.cid(50303), pg_temp.cid(50302), pg_temp.cid(301)),
    (pg_temp.cid(50312), now() - interval '4 days', 'waiting', 'eligible',
     NULL, NULL, pg_temp.cid(50301), pg_temp.cid(50303), pg_temp.cid(50302), pg_temp.cid(302)),
    (pg_temp.cid(50316), now() - interval '4 days', 'cancelled', 'eligible',
     now() - interval '4 days', now() - interval '1 day', pg_temp.cid(50301), pg_temp.cid(50303), pg_temp.cid(50302), pg_temp.cid(306))
ON CONFLICT DO NOTHING;

-- 4. Synthetic WP-D media assets (public cleared, restricted, withdrawn).
INSERT INTO ldc_content.media_asset (
    media_asset_id, purpose, media_kind, measured_size, classification, clearance,
    approval_standing, submitted_at, withdrawn_at
) VALUES
    (pg_temp.cid(50401), 'announcement', 'image', 1024, 'public', 'public_cleared',
     'approved', now() - interval '3 days', NULL),
    (pg_temp.cid(50402), 'announcement', 'pdf', 2048, 'restricted', 'internal_only',
     'approved', now() - interval '3 days', NULL),
    (pg_temp.cid(50403), 'announcement', 'image', 1024, 'public', 'public_cleared',
     'approved', now() - interval '3 days', now() - interval '1 hour')
ON CONFLICT DO NOTHING;

-- 5. Test-only inspection and toggle helpers for ldc_fixture_test (mirrors cross_package_test).
GRANT USAGE ON SCHEMA ldc_comms TO ldc_fixture_test;
GRANT SELECT ON ldc_comms.reminder_occurrence TO ldc_fixture_test;
CREATE POLICY comms_fixture_read ON ldc_comms.reminder_occurrence FOR SELECT TO ldc_fixture_test USING (true);

CREATE SCHEMA comms_test;
GRANT USAGE ON SCHEMA comms_test TO ldc_fixture_test;
CREATE FUNCTION comms_test.set_recipient_revoked(p_revoked boolean) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_identity.role_grant
    SET revoked_at = CASE WHEN p_revoked THEN now() ELSE NULL END
    WHERE role_grant_id IN (
        '00000000-0000-4000-8000-000000001401'::uuid,
        '00000000-0000-4000-8000-000000001501'::uuid
    );
    UPDATE ldc_event.event_registration
    SET cancelled_at = CASE WHEN p_revoked THEN now() ELSE NULL END
    WHERE event_registration_id = '00000000-0000-4000-8000-000000050311'::uuid;
$$;
REVOKE ALL ON FUNCTION comms_test.set_recipient_revoked(boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION comms_test.set_recipient_revoked(boolean) TO ldc_fixture_test;

CREATE FUNCTION comms_test.historical_stage() RETURNS text
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT legacy_handling_stage FROM ldc_comms.contact_conversation
    WHERE contact_conversation_id = '00000000-0000-4000-8000-000000092001';
$$;
CREATE FUNCTION comms_test.advance_schedule(p_seconds integer) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_event.event_schedule SET start = start + make_interval(secs => p_seconds),
        finish = finish + make_interval(secs => p_seconds)
    WHERE event_schedule_id = '00000000-0000-4000-8000-000000050302';
$$;
CREATE FUNCTION comms_test.set_schedule_start(p_start timestamptz) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_event.event_schedule SET start = p_start, finish = p_start + interval '4 hours'
    WHERE event_schedule_id = '00000000-0000-4000-8000-000000050302';
$$;
REVOKE ALL ON FUNCTION comms_test.historical_stage(), comms_test.advance_schedule(integer),
    comms_test.set_schedule_start(timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION comms_test.historical_stage(), comms_test.advance_schedule(integer),
    comms_test.set_schedule_start(timestamptz) TO ldc_fixture_test;

CREATE FUNCTION comms_test.set_booking_stage(p_stage text) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_event.event_registration SET registration_standing=p_stage,
        confirmed_at=CASE WHEN p_stage='confirmed' THEN now() ELSE confirmed_at END,
        cancelled_at=CASE WHEN p_stage='cancelled' THEN now() END
    WHERE event_registration_id='00000000-0000-4000-8000-000000050312';
$$;
REVOKE ALL ON FUNCTION comms_test.set_booking_stage(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION comms_test.set_booking_stage(text) TO ldc_fixture_test;

-- Independent reply-exhaustion case. Public intake limits are exercised separately.
INSERT INTO ldc_comms.contact_conversation
    (contact_conversation_id, opened_at, subject, contact_name, reply_address, handling_stage)
VALUES ('00000000-0000-4000-8000-000000093001', now(), 'Exhaustion', 'Synthetic visitor',
        'retry@example.invalid', 'open');

-- Test-only observation of immutable publication attempts and their approval.
CREATE FUNCTION comms_test.publication_state(p_approval uuid) RETURNS jsonb
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT jsonb_build_object('active', a.invalidated_at IS NULL, 'job', j.state, 'outbox', o.state,
            'attempts', ARRAY(SELECT ja.outcome FROM ldc_ops.job_attempt ja
                              WHERE ja.job_id = j.job_id ORDER BY ja.attempt_number))
    FROM ldc_comms.announcement_schedule_approval a
    JOIN ldc_ops.transactional_outbox o ON o.effect_ref = a.announcement_schedule_approval_id::text
        AND o.producer_module = 'communications' AND o.event_kind = 'announcement.publish.synthetic.v1'
    JOIN ldc_ops.background_job j USING (intent_id)
    WHERE a.announcement_schedule_approval_id = p_approval;
$$;
REVOKE ALL ON FUNCTION comms_test.publication_state(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION comms_test.publication_state(uuid) TO ldc_fixture_test;
