# LDC FastAPI foundation

FastAPI lives in `backend/app`. The existing Express implementation stays in `backend/src`. Supabase SQL migrations remain canonical. FastAPI never creates application tables at startup.

## Windows PowerShell setup

Run these from the repository root using Python 3.13. The FastAPI development environment is independent of the Express packages.

```powershell
python -m venv .cache/ldc-fastapi-venv
& .cache/ldc-fastapi-venv/Scripts/python.exe -m pip install './backend[test]'
Copy-Item -LiteralPath 'backend/.env.example' -Destination 'backend/.env' -NoClobber
Set-Location backend
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -m uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8000 --no-proxy-headers --no-access-log --env-file .env
```

To activate the environment from the repository root, run `& .cache/ldc-fastapi-venv/Scripts/Activate.ps1`. The commands above invoke the environment's Python directly and also work without activation.

`GET /health/live` starts without credentials. `GET /health/ready` returns 503 until a configured database opens a bounded transaction under the expected restricted principal. With local Auth enabled, readiness checks the identity interface and a valid, cached trusted JWKS. `GET /api/v1/me` requires a signed authenticated user token, confirmed institutional email and current linked database account. It returns account, email verification, reviewed student, permanent club identity, annual membership and separate dues indicators. It returns no database identifiers, email, financial amounts or raw permissions.

Development Swagger and OpenAPI are disabled by default. Set an ignored `LDC_DOCS_PASSWORD` of at least 16 characters to enable both behind HTTP Basic with username `developer`, on loopback only. Keep Uvicorn's raw access log and proxy-header processing disabled. The app controls both.

## Layout

| Path | Responsibility |
| --- | --- |
| `app/main.py` and `app/api/v1` | Factory, lifecycle, error contract, health and versioned HTTP routes |
| `app/core` and `app/middleware` | Settings, request IDs, timing, access log, CORS, security headers, request limits and trusted proxies |
| `app/security` | Supabase JWT verification, live mailbox confirmation, actor and authorization checks |
| `app/db` and `app/dependencies` | Async runtime engine, transaction and signed identity query, route guards |
| `app/modules` | Entry point for future business modules |
| `app/shared`, `app/workers` | Shared typed values, transactional operations, synthetic notification and file adapters, and the separate worker |
| `tests/unit`, `tests/security`, `tests/integration` | HTTP, authentication and isolated PostgreSQL acceptance tests |

## Environment and connection

Settings use the `LDC_` prefix. Keep database credentials and proof keys in ignored server configuration. Use a restricted runtime login whose only application role is `ldc_app_runtime`. Never pass migration, owner, worker or Supabase service credentials to FastAPI. The runtime verifies the effective PostgreSQL login and membership on checkout for each transaction. Use a direct connection or a session-mode pooler with a small connection budget. Hosted DSNs require verified TLS and an explicit CA bundle. Transaction-pooler port 6543 is rejected. The local Auth harness uses socket-only PostgreSQL. Hosted Auth remains disabled in settings until the approved deployment adaptation exists. [Database access strategy](../docs/database/implementation/database_access_strategy.md) · [SQLAlchemy PostgreSQL driver](https://docs.sqlalchemy.org/en/20/dialects/postgresql.html)

## Authentication and authorization

1. The trusted Supabase issuer's JWKS verifies an allowlisted asymmetric signature, exact issuer and audience, valid time claims, UUID subject and session. Keys expire from the bounded cache, and an unfamiliar key can trigger a controlled refresh. URL headers inside JWTs are ignored as key sources.
2. The backend queries Auth's live user endpoint using the same bearer token and a publishable key. The provider subject must match, and provider-owned `email_confirmed_at` and the exact `estin.dz` domain are required.
3. Within one database transaction, the backend signs a short-lived identity proof bound to PostgreSQL's backend PID and transaction ID. A narrowly scoped security-definer function validates the HMAC and reads only that account's current identity and authorization evidence. The GUC used for the statement timeout carries no identity. A DB login alone cannot sign a new proof. The app and private database configuration must hold the same random per-environment key with restricted access.
4. Current grants, their effective permission scopes, revocation dates and current leadership determine capabilities. Privileged capabilities require verified AAL2. A trusted TOTP AMR timestamp supports comparing observed freshness, while critical operations remain denied until approved action-bound step-up evidence exists. A refresh is not a new factor challenge. Owner IDs and maker identities must be resolved server-side from actual resources. Student review, permanent identity, current membership and dues are separate. Dues involving missing or unresolved evidence remain unknown or unsatisfied. [Supabase user evidence](https://supabase.com/docs/guides/auth/users) · [Supabase JWT claims](https://supabase.com/docs/guides/auth/jwt-fields)

## Middleware and adding a protected route

The outer boundary assigns a request ID, resolves the client from the socket and configured trusted proxies, checks the rate and body limits, and wraps CORS and API dispatch. It adds security and timing headers and logs a fixed-schema event with status, route template, duration and request ID. It omits request paths that do not match a template, query strings, bodies and headers. Normal errors use the same sanitized JSON envelope. The in-memory limiter is per process, bounded, and unsuitable as a shared rate budget across instances. The body limit applies to JSON/API transport rather than Storage upload policy.

Add business routes under the owning module and include them from the versioned router. Use the identity and permission dependencies, plus the authoritative resource-owner and independent-party checks. Keep all work inside that request's transaction. Reuse the request ID for future audit correlation, and keep business audit details in a separately reviewed, protected persistence path. Never accept arbitrary actor context or permit a repository call to widen its caller's authority.

## Tests

From the repository root:

```powershell
& .cache/ldc-fastapi-venv/Scripts/python.exe -m ruff check backend/app backend/tests
Set-Location backend
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -B -m pytest -q -p no:cacheprovider -m 'not postgres'
Set-Location ..
python -B backend/tests/run_isolated_postgres.py --build
```

The last command expects Docker Desktop's local Linux engine and the cached Supabase PostgreSQL 17.12 image used by Tasks 006B/007. It builds the test dependencies from a pinned Python image, then runs PostgreSQL and FastAPI tests in two network-disabled containers sharing only a temporary Unix socket. The suite uses synthetic signed JWTs and an in-process synthetic Auth HTTP endpoint with real signatures and real PostgreSQL. The runner applies the migrations locally and deletes only its labeled disposable resources afterward.

## Shared services and local workers

Tasks 010 and 011 reuse the existing PostgreSQL outbox, attempts, leases, idempotency, notifications and audit tables. The worker has a separate entry point and uses `LDC_WORKER_DATABASE_URL` for a dedicated `ldc_worker_runtime` login. The runtime database functions permit only verified disposable local synthetic use. Start FastAPI separately. The PostgreSQL test runner provisions the local roles, fixtures and network-disabled containers without exposing credentials or ports.

```powershell
# From the repository root. A focused test starts the worker as a separate process
# against a verified local fixture and checks that it consumes scheduled work.
python -B backend/tests/run_isolated_postgres.py --case worker_entry_point

# Exercise the synthetic email retry and in-memory capture adapter.
python -B backend/tests/run_isolated_postgres.py --case synthetic_email_retry_and_delivery_dedupe

# From backend/, in a verified disposable environment where a separate worker URL is configured.
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -B -m app.workers --once
# Omit --once to poll until Ctrl+C.
```

To register a new job, define its versioned minimal Pydantic contract and a handler with bounded execution in `app/workers/runner.py`. Add the matching database capability and a lease/retry test before enabling that kind. For a future protected endpoint, use the current-actor or permission dependency, then call the owning module inside the existing request transaction. Keep the domain change, audit and outbox intent together. For an example, use `Operations.publish_synthetic` with an owner-declared `DomainEventV1` or `Operations.submit` with the synthetic notification command. Supply a durable effect reference, scoped request key and the server request ID. `Operations.audit_self` demonstrates signed audit attribution and `notification_history` demonstrates self-scoped history. Run the PostgreSQL integration cases to verify a successful commit and a failed audit rollback. [Shared service contracts and examples](../docs/database/implementation/010_011_shared_services.md)

Use `app/shared/files.py` with a test-only upload policy and synthetic scanner to exercise quarantine, release, opaque delivery handles, references and cleanup. A missing or unavailable scanner leaves the file quarantined. The file service does not contact Supabase. The approved business upload settings, Storage delivery, notification providers and restricted audiences remain gated. [Activation checklist](../docs/database/implementation/010_011_staging_activation.md)

## Hosted prerequisites

Migrations 012 and 013 were tested locally only. Migration 012 requires supported `extensions.pgcrypto`, already observed in staging preflight. An authorized operator must review the migration, identity code vocabulary and hosted connection mode (Q26), confirm Auth trust settings (Q37), provision the database-side issuer/key and least-privilege login through a protected parameterized procedure, and approve MFA/step-up settings (Q27) before enabling hosted authentication. No key is seeded by migrations. Migration 013 includes only local synthetic work and needs separately reviewed real job capabilities before any hosted worker activation. [Task 007 access boundary](../docs/security/007_database_access_and_storage.md) · [Staging checklist](../docs/database/implementation/010_011_staging_activation.md)
