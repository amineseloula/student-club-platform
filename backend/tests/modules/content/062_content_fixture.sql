-- Disposable synthetic fixture for Work Package D (Content & Media).
-- Uses dedicated staff subjects (601, 604, 606) so existing A/E tests on 101/104/106 are untouched.
-- Never run against staging or production databases.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL
       OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'WP-D fixture requires the isolated socket-only test cluster';
    END IF;
END;
$guard$;

CREATE FUNCTION pg_temp.cid(n integer) RETURNS uuid LANGUAGE sql IMMUTABLE
AS $$ SELECT ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid $$;

INSERT INTO ldc_identity.role(role_designation,role_name,responsibility,privileged) VALUES
 ('cms_editor','CMS editor','Disposable content editing',false),
 ('cms_publisher','CMS publisher','Disposable content publication',false);
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from)
SELECT r,p,now()-interval '1 day' FROM (VALUES
 ('cms_editor','content.edit'),('cms_publisher','content.edit'),('cms_publisher','content.publish'),
 ('cms_publisher','consent.manage'),('cms_publisher','media.manage')) permissions(r,p);
INSERT INTO ldc_identity.person (person_id) VALUES
    (pg_temp.cid(60100)),
    (pg_temp.cid(60400)),
    (pg_temp.cid(60600))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.account_identity (
    account_identity_id, institutional_email, mailbox_confirmed_at,
    access_standing, revoked_at, person_id, provider_namespace, external_subject
) VALUES
    (pg_temp.cid(60110), 'fixture601@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(60100), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(601)::text),
    (pg_temp.cid(60410), 'fixture604@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(60400), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(604)::text),
    (pg_temp.cid(60610), 'fixture606@estin.dz', now() - interval '30 days', 'active', NULL,
     pg_temp.cid(60600), 'https://auth.fixture.invalid/auth/v1', pg_temp.cid(606)::text)
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.student_identity (student_identity_id, person_id) VALUES
    (pg_temp.cid(60120), pg_temp.cid(60100)),
    (pg_temp.cid(60420), pg_temp.cid(60400)),
    (pg_temp.cid(60620), pg_temp.cid(60600))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.academic_identifier_assignment (
    academic_identifier_assignment_id, academic_number, valid_from, verification_evidence,
    authorized_at, comparison_value, identifier_rule_edition_id, student_identity_id, authorized_actor_id
) VALUES
    (pg_temp.cid(60130), 'fixture-601', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-601', pg_temp.cid(901), pg_temp.cid(60120), pg_temp.cid(408)),
    (pg_temp.cid(60430), 'fixture-604', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-604', pg_temp.cid(901), pg_temp.cid(60420), pg_temp.cid(408)),
    (pg_temp.cid(60630), 'fixture-606', now() - interval '30 days', 'synthetic', now() - interval '30 days',
     'fixture-606', pg_temp.cid(901), pg_temp.cid(60620), pg_temp.cid(408))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_request (
    verification_request_id, submitted_at, evidence_description, review_progress,
    verification_purpose, submitted_identifier, review_policy_edition_id, student_identity_id
) VALUES
    (pg_temp.cid(60140), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-601', pg_temp.cid(900), pg_temp.cid(60120)),
    (pg_temp.cid(60440), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-604', pg_temp.cid(900), pg_temp.cid(60420)),
    (pg_temp.cid(60640), now() - interval '29 days', 'synthetic', 'closed', 'identity',
     'fixture-606', pg_temp.cid(900), pg_temp.cid(60620))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_decision (
    verification_decision_id, finding, decided_at, finding_basis, verification_request_id, reviewer_actor_id
) VALUES
    (pg_temp.cid(60150), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(60140), pg_temp.cid(408)),
    (pg_temp.cid(60450), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(60440), pg_temp.cid(408)),
    (pg_temp.cid(60650), 'verified', now() - interval '28 days', 'synthetic',
     pg_temp.cid(60640), pg_temp.cid(408))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.verification_assignment (verification_request_id, academic_identifier_assignment_id) VALUES
    (pg_temp.cid(60140), pg_temp.cid(60130)),
    (pg_temp.cid(60440), pg_temp.cid(60430)),
    (pg_temp.cid(60640), pg_temp.cid(60630))
ON CONFLICT DO NOTHING;

INSERT INTO ldc_identity.role_grant (
    role_grant_id, starts_at, ends_at, granted_at, person_id, role_id, grantor_actor_id, revoked_at
) VALUES
    (pg_temp.cid(60160), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(60100), 'cms_publisher', pg_temp.cid(408), NULL),
    (pg_temp.cid(60460), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(60400), 'cms_editor', pg_temp.cid(408), NULL),
    (pg_temp.cid(60660), now() - interval '10 days', now() + interval '20 days',
     now() - interval '10 days', pg_temp.cid(60600), 'cms_publisher', pg_temp.cid(408), NULL)
ON CONFLICT DO NOTHING;
