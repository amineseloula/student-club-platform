-- Read only. Run through the verified staging project's CLI db query --read-only.
WITH
application_schemas AS (
    SELECT oid, nspname, nspowner FROM pg_catalog.pg_namespace WHERE nspname LIKE 'ldc\_%'
),
application_tables AS (
    SELECT c.* FROM pg_catalog.pg_class c JOIN application_schemas s ON c.relnamespace=s.oid
    WHERE c.relkind IN ('r','p')
),
access_roles AS (
    SELECT oid, rolname, rolcanlogin, rolinherit, rolsuper, rolbypassrls,
           rolcreaterole, rolcreatedb, rolreplication
    FROM pg_catalog.pg_roles
    WHERE rolname IN ('anon','authenticated','service_role','ldc_app_runtime','ldc_worker_runtime')
),
runtime_groups AS (
    SELECT * FROM access_roles WHERE rolname IN ('ldc_app_runtime','ldc_worker_runtime')
),
approved_buckets(id) AS (
    VALUES ('ldc-profile'), ('ldc-event-media'), ('ldc-site-media'), ('ldc-announcement-files'), ('ldc-gallery-private'), ('ldc-finance-proof'), ('ldc-certificates'), ('ldc-report-exports'), ('ldc-quarantine')
),
storage_policies AS (
    SELECT tablename, policyname, permissive, roles, cmd, qual, with_check
    FROM pg_catalog.pg_policies WHERE schemaname='storage' AND tablename IN ('buckets','objects')
)
SELECT jsonb_build_object(
    'read_only', current_setting('transaction_read_only'),
    'schema_count', (SELECT count(*) FROM application_schemas),
    'table_count', (SELECT count(*) FROM application_tables),
    'rls_count', (SELECT count(*) FROM application_tables WHERE relrowsecurity),
    'application_policy_count', (SELECT count(*) FROM pg_catalog.pg_policy p
        JOIN application_tables t ON t.oid=p.polrelid),
    'restricted_role_names', ARRAY(SELECT rolname FROM access_roles ORDER BY rolname),
    'effective_schema_grant_count', (SELECT count(*) FROM access_roles r CROSS JOIN application_schemas s
        WHERE pg_catalog.has_schema_privilege(r.oid,s.oid,'USAGE,CREATE')),
    'effective_table_or_column_grant_count', (SELECT count(*) FROM access_roles r CROSS JOIN application_tables t
        WHERE t.relowner=r.oid OR pg_catalog.has_table_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER,MAINTAIN')
           OR pg_catalog.has_any_column_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE,REFERENCES')),
    'application_sequence_count', (SELECT count(*) FROM pg_catalog.pg_class c JOIN application_schemas s
        ON c.relnamespace=s.oid WHERE c.relkind='S'),
    'runtime_groups', ARRAY(SELECT to_jsonb(r)-'oid' FROM runtime_groups r ORDER BY r.rolname),
    'runtime_parent_membership_count', (SELECT count(*) FROM pg_catalog.pg_auth_members m
        JOIN runtime_groups r ON r.oid=m.member),
    'runtime_schema_create_count', (SELECT count(*) FROM runtime_groups
        WHERE pg_catalog.has_database_privilege(oid,current_database(),'CREATE')),
    'runtime_business_objects_owned_count', (SELECT count(*) FROM application_tables t JOIN runtime_groups r ON r.oid=t.relowner),
    'storage_policies', ARRAY(SELECT to_jsonb(p) FROM storage_policies p ORDER BY p.tablename,p.policyname),
    'private_buckets', ARRAY(SELECT b.id FROM storage.buckets b JOIN approved_buckets a ON a.id=b.id
        WHERE b.public IS FALSE ORDER BY b.id),
    'scoped_object_count', (SELECT count(*) FROM storage.objects o JOIN approved_buckets a ON a.id=o.bucket_id),
    'bucket_limits_set', (SELECT count(*) FROM storage.buckets b JOIN approved_buckets a ON a.id=b.id
        WHERE b.file_size_limit IS NOT NULL OR b.allowed_mime_types IS NOT NULL)
) AS security;
