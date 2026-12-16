-- Synthetic controller permissions exist only in this disposable fixture.
DO $guard$
BEGIN
    IF current_database() <> 'ldc_008_009_validation'
       OR current_setting('cluster_name') !~ '^ldc-008-009-pg-[0-9a-f]{10}$'
       OR inet_server_addr() IS NOT NULL THEN RAISE EXCEPTION 'Wrong fixture target'; END IF;
END;
$guard$;
INSERT INTO ldc_comms.notification_template_edition
  (notification_template_edition_id,purpose,essential,effective_from,wording_guidance)
VALUES
 ('00000000-0000-4000-8000-000000009001','synthetic.optional.v1',false,now()-interval '1 day','Synthetic'),
 ('00000000-0000-4000-8000-000000009002','synthetic.mandatory.v1',true,now()-interval '1 day','Synthetic');
GRANT USAGE ON SCHEMA ldc_identity,ldc_ops,ldc_shared TO ldc_fixture_test;
GRANT SELECT (external_subject,access_standing),UPDATE (access_standing) ON ldc_identity.account_identity TO ldc_fixture_test;
CREATE POLICY fixture_status_read ON ldc_identity.account_identity FOR SELECT TO ldc_fixture_test
USING (external_subject='00000000-0000-4000-8000-000000000002');
CREATE POLICY fixture_status_write ON ldc_identity.account_identity FOR UPDATE TO ldc_fixture_test
USING (external_subject='00000000-0000-4000-8000-000000000002')
WITH CHECK (external_subject='00000000-0000-4000-8000-000000000002');
GRANT SELECT ON ldc_ops.background_job,ldc_ops.job_attempt,ldc_ops.worker_lease,
    ldc_ops.delivery_deduplication,ldc_shared.audit_event,ldc_shared.historical_actor TO ldc_fixture_test;
CREATE POLICY fixture_job_read ON ldc_ops.background_job FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY fixture_attempt_read ON ldc_ops.job_attempt FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY fixture_lease_read ON ldc_ops.worker_lease FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY fixture_delivery_read ON ldc_ops.delivery_deduplication FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY fixture_audit_read ON ldc_shared.audit_event FOR SELECT TO ldc_fixture_test USING (true);
CREATE POLICY fixture_history_read ON ldc_shared.historical_actor FOR SELECT TO ldc_fixture_test USING (true);
ALTER TABLE ldc_shared.audit_event ADD CONSTRAINT fixture_reject_audit
CHECK (subject_description::jsonb->>'correlation' IS DISTINCT FROM '00000000-0000-4000-8000-000000009999');
INSERT INTO ldc_comms.notification_preference
  (notification_preference_id,channel,optional_delivery_enabled,changed_at,person_id,template_edition_id)
VALUES ('00000000-0000-4000-8000-000000009003','email',true,now()-interval '1 day',
        '00000000-0000-4000-8000-000000000101','00000000-0000-4000-8000-000000009001');
