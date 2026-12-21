-- Synthetic catalog choices authorized only for the disposable test database.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[a-f0-9]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> ''
       OR NOT EXISTS (SELECT 1 FROM ldc_identity_api.membership_fixture_activation
                      WHERE server_started_at = pg_postmaster_start_time()) THEN
        RAISE EXCEPTION 'Wrong governance fixture target';
    END IF;
END;
$guard$;
INSERT INTO ldc_identity_api.governance_fixture_activation VALUES (pg_postmaster_start_time());

INSERT INTO ldc_identity.permission VALUES
    ('roles.manage', 'Manage synthetic roles', 'manage', 'governance_roles'),
    ('succession.manage', 'Manage synthetic succession', 'manage', 'presidential_succession'),
    ('audit.read', 'Read synthetic governance history', 'read', 'governance_history'),
    ('membership.directory.read', 'Read synthetic membership directory', 'read', 'membership_directory'),
    ('events.manage', 'Manage synthetic events', 'manage', 'event_administration');
INSERT INTO ldc_identity.role VALUES
    ('synthetic_events', 'Synthetic events coordinator', 'synthetic', true),
    ('synthetic_workspace_reader', 'Synthetic workspace reader', 'synthetic', true),
    ('synthetic_finance', 'Synthetic finance coordinator', 'synthetic', true),
    ('synthetic_activation_finance', 'Synthetic finance activation check', 'synthetic', true);
INSERT INTO ldc_identity.role_permission(role_designation, permission_designation, effective_from)
SELECT 'president', permission, now() FROM (VALUES ('roles.manage'), ('succession.manage'), ('audit.read'),
    ('membership.directory.read')) p(permission);
INSERT INTO ldc_identity.role_permission(role_designation, permission_designation, effective_from)
VALUES ('synthetic_events', 'events.manage', now()), ('synthetic_finance', 'finance.budget', now()),
    ('synthetic_workspace_reader', 'membership.directory.read', now()),
    ('synthetic_workspace_reader', 'audit.read', now()),
    ('synthetic_activation_finance', 'finance.budget', now());
INSERT INTO ldc_identity.governance_delegable_role
VALUES ('synthetic_events'), ('synthetic_finance'), ('synthetic_activation_finance'), ('synthetic_workspace_reader');

INSERT INTO ldc_identity.review_policy_edition(review_policy_edition_id, purpose, edition, evidence_rules,
    terms_version, terms_text, authority_evidence, confirmed_at, requires_additional_evidence)
VALUES ('00000000-0000-4000-8000-000000003519', 'membership', 'workspace-three',
    'Reuse synthetic identity verification', 'synthetic-v3-unassigned', 'Synthetic third edition',
    'Local development policy', now() - interval '1 day', false);

INSERT INTO ldc_identity.leadership_publication(role_grant_id, public_display_name, approved_at, approval_ref)
SELECT g.role_grant_id, 'Approved Fixture President', now(), 'synthetic publication approval'
FROM ldc_identity.role_grant g WHERE g.role_id = 'president';

CREATE SCHEMA governance_test;
GRANT USAGE ON SCHEMA governance_test TO ldc_fixture_test;
CREATE TABLE governance_test.outbox_fault (role_event_failure boolean PRIMARY KEY CHECK (role_event_failure));
GRANT INSERT, DELETE ON governance_test.outbox_fault TO ldc_fixture_test;

CREATE FUNCTION governance_test.fail_role_outbox() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
    IF NEW.event_kind = 'role.assigned' AND EXISTS (SELECT 1 FROM governance_test.outbox_fault) THEN
        RAISE EXCEPTION 'Synthetic governance outbox failure';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER governance_test_outbox_fault BEFORE INSERT ON ldc_ops.transactional_outbox
FOR EACH ROW EXECUTE FUNCTION governance_test.fail_role_outbox();

CREATE FUNCTION governance_test.set_account(p_subject uuid, p_standing text) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    UPDATE ldc_identity.account_identity SET access_standing = p_standing
    WHERE external_subject = p_subject::text AND external_subject IN (
        '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000006')
        AND provider_namespace = 'https://auth.fixture.invalid/auth/v1' AND p_standing IN ('active', 'suspended')
$$;

CREATE FUNCTION governance_test.reset_handover(p_request uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
DECLARE grant_id uuid;
BEGIN
    DELETE FROM ldc_identity.mandate_authority_event WHERE action = 'suspended' AND mandate_id IN (
        SELECT presidential_mandate_id FROM ldc_identity.presidential_mandate WHERE installed_by_request_id = p_request
    );
    DELETE FROM ldc_identity.presidential_mandate WHERE installed_by_request_id = p_request
        AND installed_at IS NOT NULL RETURNING role_grant_id INTO grant_id;
    IF grant_id IS NULL THEN RETURN; END IF;
    DELETE FROM ldc_identity.role_grant WHERE role_grant_id = grant_id;
    UPDATE ldc_identity.presidential_mandate SET mandate_standing = 'effective', actual_end = NULL
        WHERE presidential_mandate_id = '00000000-0000-4000-8000-000000001804';
    UPDATE ldc_identity.role_grant SET revoked_at = NULL, revoked_by_actor_id = NULL, revocation_reason = NULL
        WHERE role_grant_id = '00000000-0000-4000-8000-000000001404';
END;
$$;

CREATE FUNCTION governance_test.overlap_presidency() RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    WITH g AS (
        INSERT INTO ldc_identity.role_grant(role_grant_id, starts_at, ends_at, granted_at, person_id, role_id, grantor_actor_id)
        VALUES (gen_random_uuid(), now(), now() + interval '1 hour', now(),
            '00000000-0000-4000-8000-000000000106', 'president', '00000000-0000-4000-8000-000000000404')
        RETURNING role_grant_id
    )
    INSERT INTO ldc_identity.presidential_mandate(presidential_mandate_id, term_start, term_end, mandate_standing, role_grant_id)
    SELECT gen_random_uuid(), now(), now() + interval '1 hour', 'effective', g.role_grant_id FROM g
$$;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA governance_test FROM PUBLIC;
GRANT EXECUTE ON FUNCTION governance_test.set_account(uuid, text), governance_test.reset_handover(uuid),
    governance_test.overlap_presidency() TO ldc_fixture_test;
GRANT SELECT, INSERT, UPDATE, DELETE ON ldc_identity_api.governance_fixture_activation TO ldc_fixture_test;
CREATE POLICY governance_fixture_activation_test ON ldc_identity_api.governance_fixture_activation
    FOR ALL TO ldc_fixture_test USING (true);
GRANT SELECT ON ldc_identity.mandate_authority_event TO ldc_fixture_test;
CREATE POLICY governance_fixture_mandate_audit ON ldc_identity.mandate_authority_event
    FOR SELECT TO ldc_fixture_test USING (true);
