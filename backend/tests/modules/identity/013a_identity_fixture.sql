-- Synthetic policy, rule and reviewer data for Task 013A only.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> '' THEN
        RAISE EXCEPTION 'Wrong identity fixture target';
    END IF;
END;
$guard$;

INSERT INTO ldc_identity.identifier_rule_edition(identifier_rule_edition_id,rule_code,edition,
    approved_specification,confirmed_at,active_from)
VALUES ('00000000-0000-4000-8000-000000001391','synthetic_exact','one','exact_text_v1',
    now()-interval '2 days',now()-interval '2 days');
INSERT INTO ldc_identity.review_policy_edition(review_policy_edition_id,purpose,edition,evidence_rules,
    authority_evidence,confirmed_at)
VALUES ('00000000-0000-4000-8000-000000001392','synthetic_student_identity','one','Test descriptions only',
    'Disposable fixture',now()-interval '2 days');
INSERT INTO ldc_identity.program_edition_label(academic_program_edition_id, language_code, translated_program_label)
VALUES ('00000000-0000-4000-8000-000000000902', 'fr', 'Filière de test');

INSERT INTO ldc_identity.permission VALUES
    ('identity.verification.review','Synthetic board verification','review','student_verification');
INSERT INTO ldc_identity.role_permission(role_designation,permission_designation,effective_from)
VALUES ('president','identity.verification.review',now()-interval '1 day');

GRANT SELECT (account_identity_id,person_id,external_subject) ON ldc_identity.account_identity TO ldc_fixture_test;
GRANT SELECT ON ldc_identity.person, ldc_identity.student_identity, ldc_identity.verification_request,
   ldc_identity.verification_decision, ldc_identity.academic_identifier_assignment TO ldc_fixture_test;
CREATE POLICY identity_fixture_account ON ldc_identity.account_identity FOR SELECT TO ldc_fixture_test
    USING (provider_namespace = 'https://auth.fixture.invalid/auth/v1' AND substring(external_subject from 25) >= '000000000100');
CREATE POLICY identity_fixture_person ON ldc_identity.person FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY identity_fixture_student ON ldc_identity.student_identity FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY identity_fixture_request ON ldc_identity.verification_request FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY identity_fixture_decision ON ldc_identity.verification_decision FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY identity_fixture_assignment ON ldc_identity.academic_identifier_assignment FOR SELECT TO ldc_fixture_test USING (true);
GRANT USAGE ON SCHEMA ldc_identity_api TO ldc_fixture_test;
GRANT EXECUTE ON FUNCTION ldc_identity_api.before_user_created(jsonb) TO ldc_fixture_test;
GRANT USAGE ON SCHEMA ldc_service TO ldc_fixture_test;
GRANT SELECT ON ldc_ops.transactional_outbox, ldc_ops.idempotency_record TO ldc_fixture_test;
CREATE POLICY identity_fixture_outbox ON ldc_ops.transactional_outbox FOR SELECT TO ldc_fixture_test
    USING (producer_module = 'identity');
CREATE POLICY identity_fixture_receipt ON ldc_ops.idempotency_record FOR SELECT TO ldc_fixture_test
    USING (operation_scope LIKE 'identity.verification.%');

INSERT INTO ldc_identity.academic_program_edition(academic_program_edition_id, program_code, program_label, effective_from)
VALUES ('00000000-0000-4000-8000-000000001393', 'fixture_history', 'Earlier synthetic program', current_date - 10);
INSERT INTO ldc_identity.study_level_edition(study_level_edition_id, level_code, level_label, effective_from)
VALUES ('00000000-0000-4000-8000-000000001394', 'fixture_history', 'Earlier synthetic study level', current_date - 10);
GRANT SELECT, UPDATE (retired_on) ON ldc_identity.academic_program_edition, ldc_identity.study_level_edition TO ldc_fixture_test;
CREATE POLICY identity_fixture_program ON ldc_identity.academic_program_edition FOR ALL TO ldc_fixture_test
    USING (academic_program_edition_id = '00000000-0000-4000-8000-000000001393');
CREATE POLICY identity_fixture_level ON ldc_identity.study_level_edition FOR ALL TO ldc_fixture_test
    USING (study_level_edition_id = '00000000-0000-4000-8000-000000001394');

-- Inject a scoped audit failure so tests can prove the whole guarded command rolls back.
CREATE FUNCTION ldc_shared.identity_fixture_audit_failure() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF current_setting('ldc_test.fail_identity_audit', true) = 'on' AND NEW.action LIKE 'identity.%' THEN
        RAISE EXCEPTION 'Synthetic audit write failure';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER identity_fixture_audit_failure BEFORE INSERT ON ldc_shared.audit_event
FOR EACH ROW EXECUTE FUNCTION ldc_shared.identity_fixture_audit_failure();

CREATE FUNCTION ldc_ops.identity_fixture_outbox_failure() RETURNS trigger LANGUAGE plpgsql SET search_path = pg_catalog AS $$
BEGIN
    IF current_setting('ldc_test.fail_identity_outbox', true) = 'on' AND NEW.producer_module = 'identity' THEN
        RAISE EXCEPTION 'Synthetic outbox write failure';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER identity_fixture_outbox_failure BEFORE INSERT ON ldc_ops.transactional_outbox
FOR EACH ROW EXECUTE FUNCTION ldc_ops.identity_fixture_outbox_failure();
