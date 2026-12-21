DO $guard$
BEGIN
    IF ldc_identity_api.governance_fixture_enabled('https://auth.fixture.invalid/auth/v1') IS NOT TRUE THEN
        RAISE EXCEPTION 'Wrong acceptance fixture target';
    END IF;
END;
$guard$;

INSERT INTO ldc_identity.permission VALUES
    ('configuration.club.manage', 'Manage synthetic club identity', 'manage', 'club_identity');
INSERT INTO ldc_identity.role_permission(role_designation, permission_designation, effective_from)
VALUES ('president', 'configuration.club.manage', now());

INSERT INTO ldc_identity.review_policy_edition(review_policy_edition_id, purpose, edition, evidence_rules,
    terms_version, terms_text, authority_evidence, confirmed_at, requires_additional_evidence)
VALUES ('00000000-0000-4000-8000-000000003520', 'membership', 'workspace-four',
    'Provide the synthetic supplementary attestation', 'synthetic-v3-unassigned', 'Synthetic third edition',
    'Local development policy', now() - interval '1 day', true);

GRANT SELECT ON ldc_identity.enrollment_identifier_claim, ldc_identity.club_configuration_edition TO ldc_fixture_test;
CREATE POLICY enrollment_claim_fixture_read ON ldc_identity.enrollment_identifier_claim
    FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY club_settings_fixture_read ON ldc_identity.club_configuration_edition
    FOR SELECT TO ldc_fixture_test USING (true);
GRANT ldc_club_identity_reader TO ldc_fixture_test WITH INHERIT FALSE, SET TRUE;
