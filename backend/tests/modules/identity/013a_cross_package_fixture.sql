-- Only the verified disposable cluster can simulate an authorized C database reader.
DO $guard$
BEGIN
    IF ldc_identity_api.account_lifecycle_fixture_enabled('https://auth.fixture.invalid/auth/v1') IS NOT TRUE THEN
        RAISE EXCEPTION 'Wrong cross-package fixture target';
    END IF;
END;
$guard$;
GRANT ldc_announcement_audience_reader TO ldc_fixture_test;

CREATE SCHEMA cross_package_test;
GRANT USAGE ON SCHEMA cross_package_test TO ldc_fixture_test;
CREATE FUNCTION cross_package_test.set_fixture_mailbox(p_subject integer, p_restore boolean) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_identity.account_identity SET institutional_email =
        CASE WHEN p_restore THEN 'fixture' || p_subject::text || '@estin.dz' ELSE 'invalid space@estin.dz' END
    WHERE account_identity_id = ('00000000-0000-4000-8000-' || lpad((200 + p_subject)::text, 12, '0'))::uuid
        AND p_subject IN (2, 4)
        AND provider_namespace = 'https://auth.fixture.invalid/auth/v1';
$$;
REVOKE ALL ON FUNCTION cross_package_test.set_fixture_mailbox(integer, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION cross_package_test.set_fixture_mailbox(integer, boolean) TO ldc_fixture_test;
