-- LDC Task 006B · fail closed privileges
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

REVOKE ALL ON SCHEMA ldc_shared FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_shared FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_shared FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_identity FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_identity FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_identity FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_event FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_event FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_event FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_finance FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_finance FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_finance FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_comms FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_comms FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_comms FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_content FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_content FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_content FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON SCHEMA ldc_ops FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL TABLES IN SCHEMA ldc_ops FROM PUBLIC, anon, authenticated, service_role;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_ops FROM PUBLIC, anon, authenticated, service_role;

-- No runtime grants, application roles, views or RLS policies in this batch.
