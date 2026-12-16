-- Read-only checks for the verified staging target after migrations 012 and 013.
WITH
business_schemas AS (
    SELECT oid FROM pg_catalog.pg_namespace WHERE nspname IN (
        'ldc_identity','ldc_event','ldc_finance','ldc_comms','ldc_content','ldc_shared','ldc_ops'
    )
),
business_tables AS (
    SELECT c.oid,c.relrowsecurity
    FROM pg_catalog.pg_class c JOIN business_schemas s ON s.oid=c.relnamespace
    WHERE c.relkind IN ('r','p')
),
runtime_roles AS (
    SELECT oid,rolname,rolcanlogin,rolinherit,rolsuper,rolbypassrls,rolcreatedb,rolcreaterole,rolreplication
    FROM pg_catalog.pg_roles
    WHERE rolname IN ('anon','authenticated','service_role','ldc_app_runtime','ldc_worker_runtime')
),
technical_owners AS (
    SELECT oid,rolname,rolcanlogin,rolinherit,rolsuper,rolbypassrls,rolcreatedb,rolcreaterole,rolreplication
    FROM pg_catalog.pg_roles WHERE rolname IN ('ldc_actor_reader','ldc_service_owner')
),
capability_schemas AS (
    SELECT oid,nspname,nspowner FROM pg_catalog.pg_namespace WHERE nspname IN ('ldc_access','ldc_service')
),
capability_functions AS (
    SELECT p.*,n.nspname AS schema_name,n.nspowner AS schema_owner
    FROM pg_catalog.pg_proc p JOIN capability_schemas n ON n.oid=p.pronamespace
),
boundaries AS (
    SELECT p.oid,p.proname,p.schema_name,
           r.rolname,
           pg_catalog.has_function_privilege(r.oid,p.oid,'EXECUTE') AS actual,
           CASE r.rolname
                WHEN 'ldc_app_runtime' THEN p.proname IN (
                    'current_actor','submit','cancel','inbox','notification_history','audit_self'
                )
                WHEN 'ldc_worker_runtime' THEN p.proname IN ('claim','prepare_delivery','finish')
                ELSE false
           END AS expected
    FROM capability_functions p CROSS JOIN runtime_roles r
),
business_policies AS (
    SELECT p.polname,p.polroles FROM pg_catalog.pg_policy p JOIN business_tables t ON t.oid=p.polrelid
),
indexes AS (
    SELECT c.relname,i.indisvalid,i.indisunique,
           pg_catalog.pg_get_expr(i.indpred,i.indrelid) AS predicate
    FROM pg_catalog.pg_index i
    JOIN pg_catalog.pg_class c ON c.oid=i.indexrelid
    JOIN pg_catalog.pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='ldc_ops' AND c.relname IN ('idx_service_job_due','uk_service_open_lease')
)
SELECT jsonb_build_object(
    'read_only',current_setting('transaction_read_only'),
    'history',(SELECT jsonb_agg(version ORDER BY version) FROM supabase_migrations.schema_migrations),
    'business_tables',(SELECT count(*) FROM business_tables),
    'business_tables_with_rls',(SELECT count(*) FROM business_tables WHERE relrowsecurity),
    'business_direct_grants',(SELECT count(*) FROM business_tables t CROSS JOIN runtime_roles r
        WHERE pg_catalog.has_table_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
              OR pg_catalog.has_any_column_privilege(r.oid,t.oid,'SELECT,INSERT,UPDATE,REFERENCES')),
    'business_schema_grants',(SELECT count(*) FROM business_schemas s CROSS JOIN runtime_roles r
        WHERE pg_catalog.has_schema_privilege(r.oid,s.oid,'USAGE,CREATE')),
    'capability_schemas',(SELECT jsonb_object_agg(nspname,pg_catalog.pg_get_userbyid(nspowner))
        FROM capability_schemas),
    'capability_schema_acl_errors',(SELECT count(*) FROM capability_schemas n CROSS JOIN runtime_roles r
        WHERE pg_catalog.has_schema_privilege(r.oid,n.oid,'USAGE') <> (
            r.rolname='ldc_app_runtime' OR (r.rolname='ldc_worker_runtime' AND n.nspname='ldc_service')
        ) OR pg_catalog.has_schema_privilege(r.oid,n.oid,'CREATE')),
    'capability_function_counts',(SELECT jsonb_object_agg(schema_name,n)
        FROM (SELECT schema_name,count(*) AS n FROM capability_functions GROUP BY schema_name) counts),
    'direct_trust_access_grants',(SELECT count(*) FROM runtime_roles r
        WHERE pg_catalog.has_table_privilege(r.oid,'ldc_access.identity_trust','SELECT,INSERT,UPDATE,DELETE')
           OR pg_catalog.has_any_column_privilege(r.oid,'ldc_access.identity_trust','SELECT,INSERT,UPDATE,REFERENCES')),
    'trust_table_rls',(SELECT relrowsecurity FROM pg_catalog.pg_class WHERE oid='ldc_access.identity_trust'::regclass),
    'unsafe_technical_owners',(SELECT count(*) FROM technical_owners
        WHERE rolcanlogin OR rolinherit OR rolsuper OR rolbypassrls OR rolcreatedb OR rolcreaterole OR rolreplication),
    'function_scope_errors',(SELECT count(*) FROM capability_functions
        WHERE proowner<>schema_owner OR NOT coalesce(proconfig @> ARRAY['search_path=pg_catalog'],false)),
    'public_function_grants',(SELECT count(*) FROM capability_functions p
        CROSS JOIN LATERAL pg_catalog.aclexplode(coalesce(p.proacl,pg_catalog.acldefault('f',p.proowner))) a
        WHERE a.grantee=0 AND a.privilege_type='EXECUTE'),
    'acl_mismatches',(SELECT count(*) FROM boundaries WHERE actual<>expected),
    'app_exec',(SELECT array_agg(proname ORDER BY proname) FROM boundaries
        WHERE rolname='ldc_app_runtime' AND actual),
    'worker_exec',(SELECT array_agg(proname ORDER BY proname) FROM boundaries
        WHERE rolname='ldc_worker_runtime' AND actual),
    'service_owner_can_resolve_actor',(SELECT
        pg_catalog.has_schema_privilege(o.oid,n.oid,'USAGE')
        AND pg_catalog.has_function_privilege(o.oid,p.oid,'EXECUTE')
        FROM technical_owners o CROSS JOIN capability_schemas n CROSS JOIN capability_functions p
        WHERE o.rolname='ldc_service_owner' AND n.nspname='ldc_access'
              AND p.schema_name='ldc_access' AND p.proname='current_actor'),
    'unscoped_business_policies',(SELECT count(*) FROM business_policies
        WHERE NOT polroles <@ ARRAY(SELECT oid FROM technical_owners)),
    'policy_counts',(SELECT jsonb_object_agg(polname,n)
        FROM (SELECT polname,count(*) AS n FROM business_policies GROUP BY polname) policy_counts),
    'operation_indexes',(SELECT jsonb_agg(to_jsonb(indexes) ORDER BY relname) FROM indexes),
    'synthetic_entrypoints_with_guard',(SELECT count(*) FROM capability_functions
        WHERE schema_name='ldc_service' AND proname IN (
            'submit','cancel','inbox','notification_history','audit_self','claim','prepare_delivery','finish'
        ) AND prosrc LIKE '%PERFORM ldc_service.synthetic_only();%'),
    'synthetic_guard_has_local_conditions',(SELECT
        prosrc LIKE '%current_database() <> ''ldc_008_009_validation''%'
        AND prosrc LIKE '%current_setting(''cluster_name'')%'
        AND prosrc LIKE '%inet_server_addr() IS NOT NULL%'
        AND prosrc LIKE '%current_setting(''listen_addresses'')%'
        FROM capability_functions WHERE schema_name='ldc_service' AND proname='synthetic_only'),
    'synthetic_database_name_matches',current_database()='ldc_008_009_validation',
    'storage_private_buckets',(SELECT count(*) FROM storage.buckets WHERE NOT public AND id IN (
        'ldc-profile','ldc-event-media','ldc-site-media','ldc-announcement-files','ldc-gallery-private',
        'ldc-finance-proof','ldc-certificates','ldc-report-exports','ldc-quarantine'
    )),
    'storage_objects',(SELECT count(*) FROM storage.objects),
    'storage_deny_policies',(SELECT count(*) FROM pg_catalog.pg_policies WHERE schemaname='storage'
        AND tablename IN ('buckets','objects') AND policyname='ldc_private_asset_access_gated'
        AND permissive='RESTRICTIVE' AND cmd='ALL')
) AS capability_catalog;
