-- LDC Task 006B · private schemas and domains
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

CREATE SCHEMA ldc_shared;

REVOKE ALL ON SCHEMA ldc_shared FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_shared REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_shared REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_identity;

REVOKE ALL ON SCHEMA ldc_identity FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_identity REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_identity REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_event;

REVOKE ALL ON SCHEMA ldc_event FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_event REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_event REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_finance;

REVOKE ALL ON SCHEMA ldc_finance FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_finance REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_finance REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_comms;

REVOKE ALL ON SCHEMA ldc_comms FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_comms REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_comms REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_content;

REVOKE ALL ON SCHEMA ldc_content FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_content REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_content REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE SCHEMA ldc_ops;

REVOKE ALL ON SCHEMA ldc_ops FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_ops REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA ldc_ops REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;

CREATE DOMAIN ldc_shared.language_code AS text CHECK (VALUE IN ('en', 'fr', 'ar'));

CREATE DOMAIN ldc_shared.signed_money_dzd AS numeric CHECK (VALUE > '-Infinity'::numeric AND VALUE < 'Infinity'::numeric AND pg_catalog.scale(VALUE) <= 2);

CREATE DOMAIN ldc_shared.money_dzd AS numeric CHECK (VALUE >= 0 AND VALUE < 'Infinity'::numeric AND pg_catalog.scale(VALUE) <= 2);

REVOKE ALL ON DOMAIN ldc_shared.language_code, ldc_shared.signed_money_dzd, ldc_shared.money_dzd FROM PUBLIC, anon, authenticated, service_role;
