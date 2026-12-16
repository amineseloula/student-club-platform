-- Task 006B synthetic fixture. Run only in a confirmed isolated ldc-local session.
-- Set the local session marker only after verifying the target as documented.
BEGIN;
SET LOCAL search_path = pg_catalog;

DO $check_target$
BEGIN
    IF pg_catalog.current_setting('ldc.validation_target', true) IS DISTINCT FROM 'ldc-local' THEN
        RAISE EXCEPTION 'Set the validation marker after verifying the isolated ldc-local target';
    END IF;
END;
$check_target$;

INSERT INTO ldc_identity.person (person_id)
VALUES ('00000000-0000-4000-8000-000000000601');
INSERT INTO ldc_identity.student_identity (student_identity_id, person_id)
VALUES ('00000000-0000-4000-8000-000000000606', '00000000-0000-4000-8000-000000000601');
INSERT INTO ldc_identity.role (role_designation, role_name, responsibility, privileged)
VALUES ('fixture_only_role', 'Synthetic unassigned role', 'Rollback fixture', false);
INSERT INTO ldc_identity.account_identity
    (account_identity_id, person_id, access_standing, provider_namespace, external_subject)
VALUES (
    '00000000-0000-4000-8000-000000000602', '00000000-0000-4000-8000-000000000601',
    'fixture_disabled', 'fixture_only_provider', 'fixture_only_subject'
);

DO $invalid$
BEGIN
    BEGIN
        INSERT INTO ldc_identity.person (person_id)
        VALUES ('00000000-0000-4000-8000-000000000601');
        RAISE EXCEPTION 'Duplicate PK unexpectedly accepted';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO ldc_identity.student_identity (student_identity_id, person_id)
        VALUES ('00000000-0000-4000-8000-000000000607', '00000000-0000-4000-8000-000000000601');
        RAISE EXCEPTION 'Duplicate person alternate key unexpectedly accepted';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO ldc_event.event_translation (event_translation_id, language_code, event_id, title, description, presentation_standing, wording_version)
        VALUES ('00000000-0000-4000-8000-000000000609', 'en',
                '00000000-0000-4000-8000-000000000699', 'Fixture', 'Synthetic', 'fixture', 1);
        RAISE EXCEPTION 'Unknown event FK unexpectedly accepted';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO ldc_identity.account_identity (account_identity_id)
        VALUES ('00000000-0000-4000-8000-000000000604');
        RAISE EXCEPTION 'Missing mandatory value unexpectedly accepted';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;
    BEGIN
        PERFORM 'unapproved-locale'::ldc_shared.language_code;
        RAISE EXCEPTION 'Unknown language unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        PERFORM 1.001::ldc_shared.money_dzd;
        RAISE EXCEPTION 'Overprecision unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        PERFORM 'NaN'::numeric::ldc_shared.money_dzd;
        RAISE EXCEPTION 'NaN unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        PERFORM 'Infinity'::numeric::ldc_shared.signed_money_dzd;
        RAISE EXCEPTION 'Infinite signed amount unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        PERFORM (-1.00)::ldc_shared.money_dzd;
        RAISE EXCEPTION 'Negative nonnegative money unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO ldc_finance.financial_obligation (financial_obligation_id, assessed_amount, assessed_at)
        VALUES ('00000000-0000-4000-8000-000000000605', 2.00, '2026-12-16 00:00:00+00');
        RAISE EXCEPTION 'Missing exclusive obligation origin unexpectedly accepted';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO ldc_identity.account_identity
            (account_identity_id, access_standing, provider_namespace, external_subject)
        VALUES ('00000000-0000-4000-8000-000000000603', 'fixture_disabled',
                'fixture_only_provider', 'fixture_only_subject');
        RAISE EXCEPTION 'Duplicate complete provider binding unexpectedly accepted';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        DELETE FROM ldc_identity.person
        WHERE person_id = '00000000-0000-4000-8000-000000000601';
        RAISE EXCEPTION 'Referenced person deletion unexpectedly accepted';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_views WHERE schemaname IN
        ('ldc_identity', 'ldc_event', 'ldc_finance', 'ldc_content', 'ldc_comms', 'ldc_shared', 'ldc_ops')) THEN
        RAISE EXCEPTION 'Unexpected app view before policy verification';
    END IF;
END;
$invalid$;

SET LOCAL ROLE anon;
DO $anon$
BEGIN
    BEGIN
        PERFORM 1 FROM ldc_identity.person;
        RAISE EXCEPTION 'Anonymous schema read unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$anon$;
RESET ROLE;

SET LOCAL ROLE authenticated;
DO $authenticated$
BEGIN
    BEGIN
        PERFORM 1 FROM ldc_finance.payment_receipt;
        RAISE EXCEPTION 'Authenticated schema read unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        UPDATE ldc_event.event_feedback SET comment = 'fixture_only';
        RAISE EXCEPTION 'Ordinary feedback update unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$authenticated$;
RESET ROLE;

ROLLBACK;
