-- Scope these actors and fault injectors to the disposable account lifecycle suite.
DO $guard$
BEGIN
    IF ldc_identity_api.governance_fixture_enabled('https://auth.fixture.invalid/auth/v1') IS NOT TRUE THEN
        RAISE EXCEPTION 'Wrong account lifecycle fixture target';
    END IF;
END;
$guard$;
INSERT INTO ldc_identity_api.account_lifecycle_fixture_activation VALUES (pg_postmaster_start_time());

INSERT INTO ldc_identity.permission VALUES
    ('account.lifecycle.manage', 'Manage synthetic account standing', 'manage', 'account_lifecycle'),
    ('account.lifecycle.read', 'Inspect synthetic account standing history', 'read', 'account_lifecycle'),
    ('privacy.account.review', 'Review synthetic account deletion requests', 'review', 'account_deletion');
-- These fixture-only roles are independent of the presidency. The owner commands require AAL2.
INSERT INTO ldc_identity.role VALUES
    ('fixture_lifecycle_operator', 'Synthetic account operator', 'Fixture account lifecycle only', false),
    ('fixture_privacy_reviewer', 'Synthetic privacy reviewer', 'Fixture privacy review only', false);
INSERT INTO ldc_identity.role_permission(role_designation, permission_designation, effective_from) VALUES
    ('fixture_lifecycle_operator', 'account.lifecycle.manage', now()),
    ('fixture_lifecycle_operator', 'account.lifecycle.read', now()),
    ('fixture_privacy_reviewer', 'privacy.account.review', now());
INSERT INTO ldc_identity.role_grant(role_grant_id, starts_at, granted_at, person_id, role_id, grantor_actor_id)
SELECT gen_random_uuid(), now(), now(), person_id, role_id, '00000000-0000-4000-8000-000000000408'
FROM ldc_identity.account_identity JOIN (VALUES
    ('00000000-0000-4000-8000-000000000321', 'fixture_lifecycle_operator'),
    ('00000000-0000-4000-8000-000000000320', 'fixture_privacy_reviewer')
) staff(subject, role_id) ON external_subject = staff.subject;

CREATE SCHEMA lifecycle_test;
GRANT USAGE ON SCHEMA lifecycle_test TO ldc_fixture_test;
CREATE TABLE lifecycle_test.fault (stage text PRIMARY KEY CHECK (stage IN ('audit', 'outbox')));
GRANT SELECT, INSERT, DELETE ON lifecycle_test.fault TO ldc_fixture_test;

CREATE FUNCTION lifecycle_test.fail_audit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.action IN ('identity.account.suspended', 'identity.privacy_request.submitted')
       AND EXISTS (SELECT 1 FROM lifecycle_test.fault WHERE stage = 'audit') THEN
        RAISE EXCEPTION 'Synthetic account lifecycle audit failure';
    END IF;
    RETURN NEW;
END;
$$;
CREATE FUNCTION lifecycle_test.fail_outbox() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.event_kind IN ('account.suspended', 'privacy_request.submitted')
       AND EXISTS (SELECT 1 FROM lifecycle_test.fault WHERE stage = 'outbox') THEN
        RAISE EXCEPTION 'Synthetic account lifecycle outbox failure';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER lifecycle_test_fail_audit BEFORE INSERT ON ldc_shared.audit_event
FOR EACH ROW EXECUTE FUNCTION lifecycle_test.fail_audit();
CREATE TRIGGER lifecycle_test_fail_outbox BEFORE INSERT ON ldc_ops.transactional_outbox
FOR EACH ROW EXECUTE FUNCTION lifecycle_test.fail_outbox();

CREATE FUNCTION lifecycle_test.restore_presidency() RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_identity.account_identity SET access_standing = 'active'
        WHERE account_identity_id = '00000000-0000-4000-8000-000000000204' AND access_standing = 'suspended';
    UPDATE ldc_identity.presidential_mandate SET mandate_standing = 'effective'
        WHERE presidential_mandate_id = '00000000-0000-4000-8000-000000001804' AND mandate_standing = 'suspended';
$$;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA lifecycle_test FROM PUBLIC;
GRANT EXECUTE ON FUNCTION lifecycle_test.restore_presidency() TO ldc_fixture_test;

GRANT SELECT, UPDATE ON ldc_identity_api.account_lifecycle_fixture_activation TO ldc_fixture_test;
CREATE POLICY lifecycle_fixture_activation_test ON ldc_identity_api.account_lifecycle_fixture_activation
    FOR ALL TO ldc_fixture_test USING (true);
GRANT SELECT ON ldc_identity.account_lifecycle_event, ldc_shared.privacy_request, ldc_shared.privacy_disposition,
    ldc_shared.retention_hold TO ldc_fixture_test;
CREATE POLICY lifecycle_test_event ON ldc_identity.account_lifecycle_event FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY lifecycle_test_request ON ldc_shared.privacy_request FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY lifecycle_test_disposition ON ldc_shared.privacy_disposition FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY lifecycle_test_holds ON ldc_shared.retention_hold FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY lifecycle_test_outbox ON ldc_ops.transactional_outbox FOR SELECT TO ldc_fixture_test
    USING (producer_module = 'identity' AND (event_kind LIKE 'account.%' OR event_kind LIKE 'privacy_request.%'));

-- Populate the older representation before upgrading a 033 database to 034.
INSERT INTO ldc_identity.person(person_id) VALUES ('00000000-0000-4000-8000-000000006421');
INSERT INTO ldc_identity.account_identity(account_identity_id, institutional_email, mailbox_confirmed_at,
    access_standing, revoked_at, person_id, provider_namespace, external_subject)
VALUES ('00000000-0000-4000-8000-000000006422', 'fixture422@estin.dz', now() - interval '5 days',
    'active', now() - interval '1 day', '00000000-0000-4000-8000-000000006421',
    'https://auth.fixture.invalid/auth/v1', '00000000-0000-4000-8000-000000000422');
