-- Task 007. Create credential-free privilege groups with closed application access.
SET LOCAL search_path = pg_catalog;

CREATE ROLE ldc_app_runtime NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
CREATE ROLE ldc_worker_runtime NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;

COMMENT ON ROLE ldc_app_runtime IS 'FastAPI privilege group. Business access requires a reviewed guarded interface and trusted context.';
COMMENT ON ROLE ldc_worker_runtime IS 'Worker privilege group. Effect access requires reviewed job-specific interfaces.';

REVOKE ALL ON SCHEMA ldc_identity, ldc_event, ldc_comms, ldc_content, ldc_finance, ldc_shared, ldc_ops
    FROM ldc_app_runtime, ldc_worker_runtime;
REVOKE ALL ON ALL TABLES IN SCHEMA ldc_identity, ldc_event, ldc_comms, ldc_content, ldc_finance, ldc_shared, ldc_ops
    FROM ldc_app_runtime, ldc_worker_runtime;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA ldc_identity, ldc_event, ldc_comms, ldc_content, ldc_finance, ldc_shared, ldc_ops
    FROM ldc_app_runtime, ldc_worker_runtime;
