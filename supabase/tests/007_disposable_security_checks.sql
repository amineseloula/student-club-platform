-- Run only in the isolated Task 007 cluster. The test Storage schema is a synthetic stand-in.
BEGIN;
SET LOCAL search_path = pg_catalog;

DO $target$
BEGIN
    IF current_database() <> 'ldc_007_validation'
       OR current_setting('cluster_name') <> 'ldc-007-security-20261216'
       OR inet_server_addr() IS NOT NULL OR current_setting('listen_addresses') <> ''
       OR current_setting('data_directory') <> '/ldc-security/pg' THEN
        RAISE EXCEPTION 'Task 007 requires the disposable socket-only cluster';
    END IF;
END;
$target$;

DO $access$
DECLARE
    forbidden text;
    schema_pattern text := 'ldc\_%';
BEGIN
    IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
         WHERE n.nspname LIKE schema_pattern AND c.relkind='r' AND c.relrowsecurity) <> 151 THEN
        RAISE EXCEPTION 'Expected 151 RLS-enabled tables';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_policy p JOIN pg_class c ON c.oid=p.polrelid
        JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname LIKE schema_pattern) THEN
        RAISE EXCEPTION 'Unexpected business table policy';
    END IF;
    IF (SELECT count(*) FROM pg_roles WHERE rolname IN ('ldc_app_runtime','ldc_worker_runtime')
        AND NOT (rolcanlogin OR rolinherit OR rolsuper OR rolbypassrls OR rolcreatedb OR rolcreaterole OR rolreplication)) <> 2 THEN
        RAISE EXCEPTION 'Unrestricted runtime role';
    END IF;
    SELECT r.rolname || ' ' || n.nspname INTO forbidden
      FROM pg_roles r CROSS JOIN pg_namespace n
     WHERE r.rolname IN ('anon','authenticated','service_role','ldc_app_runtime','ldc_worker_runtime')
       AND n.nspname LIKE schema_pattern AND has_schema_privilege(r.oid,n.oid,'USAGE,CREATE')
     LIMIT 1;
    IF forbidden IS NOT NULL THEN
        RAISE EXCEPTION 'Unexpected schema privilege for %', forbidden;
    END IF;
    SELECT r.rolname || ' ' || c.relname INTO forbidden
      FROM pg_roles r CROSS JOIN pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
     WHERE r.rolname IN ('anon','authenticated','service_role','ldc_app_runtime','ldc_worker_runtime')
       AND n.nspname LIKE schema_pattern AND c.relkind='r'
       AND (r.oid = c.relowner OR has_table_privilege(r.oid,c.oid,'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN')
           OR has_any_column_privilege(r.oid,c.oid,'SELECT, INSERT, UPDATE, REFERENCES'))
     LIMIT 1;
    IF forbidden IS NOT NULL THEN
        RAISE EXCEPTION 'Unexpected table or column privilege for %', forbidden;
    END IF;
END;
$access$;

INSERT INTO ldc_identity.person (person_id) VALUES ('00000000-0000-4000-8000-000000000701');
INSERT INTO storage.buckets (id) VALUES ('ldc-profile'), ('ldc-quarantine'), ('fixture-other-bucket');
INSERT INTO storage.objects (id, bucket_id) VALUES
    ('private-profile', 'ldc-profile'),
    ('private-quarantine', 'ldc-quarantine'),
    ('unrelated-object', 'fixture-other-bucket');

-- These permissive policies exist only for the disposable positive control.
CREATE POLICY fixture_allow ON storage.objects FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY fixture_allow ON storage.buckets FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);

SET LOCAL ROLE anon;
DO $anonymous$
BEGIN
    IF (SELECT array_agg(id ORDER BY id) FROM storage.objects) IS DISTINCT FROM ARRAY['unrelated-object'] THEN
        RAISE EXCEPTION 'Anonymous sees gated Storage metadata or the unrelated control was affected';
    END IF;
    BEGIN
        PERFORM 1 FROM ldc_identity.person;
        RAISE EXCEPTION 'Anonymous business access unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$anonymous$;
RESET ROLE;

SET LOCAL ROLE authenticated;
DO $authenticated$
BEGIN
    IF (SELECT array_agg(id ORDER BY id) FROM storage.buckets) IS DISTINCT FROM ARRAY['fixture-other-bucket'] THEN
        RAISE EXCEPTION 'Authenticated sees gated bucket metadata';
    END IF;
    BEGIN
        INSERT INTO storage.objects (id, bucket_id) VALUES ('unapproved', 'ldc-quarantine');
        RAISE EXCEPTION 'Quarantine write unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        UPDATE storage.objects SET bucket_id='ldc-profile' WHERE id='unrelated-object';
        RAISE EXCEPTION 'Replacement into protected bucket unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    DELETE FROM storage.objects WHERE id='private-quarantine';
    IF FOUND THEN RAISE EXCEPTION 'Restricted object deletion unexpectedly authorized'; END IF;
    BEGIN
        PERFORM 1 FROM ldc_finance.payment_receipt;
        RAISE EXCEPTION 'Financial read unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$authenticated$;
RESET ROLE;

SET LOCAL ROLE ldc_worker_runtime;
DO $worker$
BEGIN
    BEGIN
        PERFORM 1 FROM ldc_identity.person;
        RAISE EXCEPTION 'Worker identity access unexpectedly authorized';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$worker$;
RESET ROLE;

SELECT 'Task 007 role boundaries and isolated Storage deny/positive-control cases passed' AS outcome;
ROLLBACK;
