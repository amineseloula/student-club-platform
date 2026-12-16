# Backend implementation conventions

Use Python 3.13, the pinned backend environment, FastAPI, SQLAlchemy async/Psycopg and the existing Supabase SQL history. Keep business invariants in owner operations and enforce durable integrity in PostgreSQL where applicable.

## Module layout and HTTP

Use `backend/app/modules/<owner>/` for that module's future `router.py`, `schemas.py`, `service.py` and focused domain/SQL interfaces. Split files when their responsibilities warrant it. Put module tests in `backend/tests/modules/<owner>/` and shared integration scenarios in `backend/tests/contracts/` or the existing PostgreSQL integration suite. Register routes through the shared versioned router. Keep health and sanitized errors in the application boundary.

Use `/api/v1`, plural resource paths, explicit command subresources for domain transitions and stable operation names. Proposed routes in the briefs should undergo owner and consumer review before implementation. Use typed Pydantic request/response classes, bounded input, `extra="forbid"` on writes, aware timestamps, exact DZD strings and safe response allowlists. Keep provider claims and SQL rows behind the API. Use existing `ApiError` and the `error.code`, `error.message`, `error.request_id` envelope. Deny anonymous/invalid credentials with 401 and current forbidden actions with 403. Use bounded 422 validation, approved 409 conflict and 503 dependency behavior. Use the shared keyset `PageWindow` and `Page` with deterministic sort and filter allowlists.

## Transactions, permissions and effects

- Reuse `CurrentActor`, the signed transaction and actor methods for live grants, owner checks, MFA and financial independence. Resolve resource ownership under protection. The source owner alone establishes authorization facts. A transaction owner applies authorization for the whole use case, including every protected downstream mutation. Keep critical Auth fail-closed under Q27. No permission code or alternate owner bypass enters a module without review.
- Keep database commands, historical actor evidence, required audit and outbox intents in one transaction. Audit uses stable IDs and safe evidence. Denied request telemetry follows existing sanitized logging. Use the scoped key and canonical input fingerprint for idempotent commands. Replay must recheck actor and scope. Reuse the effect key for semantic dedupe. Use consistent lock order and deterministic stable-ID tie breaks when several sources are locked. No external calls under DB locks.
- Publish reference-only `DomainEventV1` under its existing owning-module mapping. Extend the enum/version and published contracts with lead and consumer review. A future real worker handler must declare approved purpose, bounded attempts and lease, own narrow DB capability and effect reconciliation. Retry transient failures, preserve uncertain delivery and reject stale leases. Register through the existing worker design. The current registry and test job interfaces are synthetic.
- Use `dzd` for external amounts and the approved D043 ordering for calculated shares. Use UTC for instants and `Africa/Algiers` for configured local reporting boundaries. Use EN/FR/AR fallback against permitted variants and include returned language and fragment direction. Avoid localized text for database state or authorization values.
- Reuse synthetic private files for local work. A real media adapter requires parent scope, purpose limits, quarantine and scan, access and consent rechecks and retention approval. Use opaque references. Keep email capture synthetic until provider and approval evidence exists.

## Working synthetic example

This example uses the current event and value contracts and can run from `backend/` in the development environment.

```python
from datetime import UTC, datetime
from uuid import UUID

from app.shared.events import DomainEventV1, EventName
from app.shared.values import direction, dzd, localized

event = DomainEventV1(
    kind=EventName.RESERVATION_EXPIRED,
    producer="events",
    effect_id=UUID(int=101),
    resource_id=UUID(int=102),
    occurred_at=datetime(2030, 1, 15, 10, tzinfo=UTC),
    correlation_id=UUID(int=103),
)
locale, title = localized({"ar": "انتهى الحجز"}, "fr")
assert event.version == 1 and direction(locale) == "rtl"
assert format(dzd("275.50"), ".2f") == "275.50"
```

Run the contract tests for synthetic command envelopes and dependency responses. Use the existing shared-service and PostgreSQL cases as examples for protected writes, retry, rollback and lease behavior. Reference-only events still need the owner module's transaction to persist authorized effects.

## Windows setup and verification

Use the existing Python 3.13 environment if present. For a fresh checkout run from root:

```powershell
python -m venv .cache/ldc-fastapi-venv
& .cache/ldc-fastapi-venv/Scripts/python.exe -m pip install './backend[test]'
Copy-Item -LiteralPath backend/.env.example -Destination backend/.env -NoClobber
Push-Location backend
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -m uvicorn app.main:create_app --factory --host 127.0.0.1 --port 8000 --no-proxy-headers --no-access-log --env-file .env
Pop-Location
```

In a separate terminal, run these checks from root:

```powershell
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff check backend/app backend/tests
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff format --check backend/app backend/tests
Push-Location backend
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -B -m pytest -q -p no:cacheprovider tests/contracts
Pop-Location
python -B backend/tests/run_isolated_postgres.py --build
python -B backend/tests/run_isolated_postgres.py --case worker_entry_point
python -B backend/tests/run_isolated_postgres.py --case synthetic_email_retry_and_delivery_dedupe
```

Omit `--build` with the existing pinned test image. The Docker runner creates disposable network-disabled containers with a Unix socket and synthetic data. Keep the migration filenames immutable after review/application, reserve the next version with the lead, use the exact canonical table names, and test grants, RLS, upgrade and clean replay for SQL changes. Include unit tests for pure rules, real migrated PostgreSQL tests for durable invariants, and authority, fault and cross-user cases in security tests. Test targeted changes first and integrated shared changes before merge. [Developer setup](../../backend/README.md) · [Foundation report](../../reports/010_011_shared_services_workers_and_testing.md)
