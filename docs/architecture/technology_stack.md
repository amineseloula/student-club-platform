# Technology stack and selection status

The [decision register](../decisions/decision_register.md) sets direction. The [system architecture](system_architecture.md) defines interactions and the [security design](security_architecture.md) the required trust boundaries. This document records selection status for planning. No dependency versions, purchases, infrastructure sizes or credentials are specified. No package has been installed by Task 002.

## Baseline and candidates

| Area | Confirmed direction or existing asset | Proposed implementation choices | Pending verification or choice |
|---|---|---|---|
| Client | React in `frontend/` is the consolidation target. Retain existing JavaScript and TypeScript components and both alternate clients for review. English default, French, Arabic and RTL. | One Supabase JavaScript client for Auth, shared typed REST client for FastAPI and common i18n, direction and date helpers. | Route compatibility and callback handling Q38, parity Q39 and Q48. No new router or rewrite assumed. |
| API | FastAPI on Python replaces Express in a later task. One modular application. | Pydantic input and response models, SQLAlchemy mappings and transaction management, PostgreSQL-compatible driver such as Psycopg, PyJWT and Cryptography for verification, structured logging and common `/api/v1` OpenAPI contracts. | Driver and sync/async strategy depend on transaction, pooling and RLS tests under Q26. Verify Auth signing and assurance Q27 and Q37. |
| Identity | Supabase Auth for institutional email/password, confirmation, sessions and MFA. | Provider-side restriction plus backend enrollment and current-state authorization. | Exact hooks, factors, callbacks, configuration and key rotation Q27 and Q37. |
| Persistence | Supabase PostgreSQL, RLS, database constraints and transactions. Use version-controlled SQL migrations. | One reviewed Supabase migration stream, ORM mappings reflecting it, isolated migration and runtime principals. | Project topology, connection and role strategy Q26 and Q37. |
| Files | Supabase Storage for bytes and PostgreSQL for metadata. Quarantine, scanning and access control required. | Pillow for safe image transformations after validation. Purpose-specific policies and isolated scanning. | No scanning provider chosen. Confirm resource bounds, residency, unavailable-scanner behavior and backups Q28–Q29 and Q32–Q37. |
| Jobs | Shared persistent worker and durable scheduling, retries and duplicate prevention. Transactional email and in-app delivery. | PostgreSQL transactional outbox, leased persistent jobs, idempotent handlers and a dedicated process sharing domain code. | Email provider, sender domain, inbound handling and worker hosting Q24–Q25. No broker is assumed. |
| Reports | Monthly and annual PDF and Excel output, exact DZD. | ReportLab for PDF and OpenPyXL for Excel. Validate spreadsheet safety and Arabic text shaping, fonts, RTL layout and totals before acceptance. | Confirm renderer suitability, export access and the reporting calendar under Q39 and Q41. D036 fixes posting-period recognition. |
| Edge and operations | Separate local, staging and production, rate limiting, protected logs and recovery. | Use shared distributed limits when multiple API instances could evade local counters. Expose structured telemetry with sanitized identifiers. | Counter backend, hosting, alerting, capacity, storage backup and recovery objectives Q34–Q37 and Q39. |
| Development | Git and GitHub workflow, documented API contracts, automated integration and security testing. | GitHub Actions, OpenAPI contract checks, Pytest for Python tests and Ruff for linting and formatting. Test with isolated PostgreSQL policies, Auth and Storage fixtures. | Select compatible versions and lock dependencies in the appropriate implementation task after review. |

The existing Express health service and prototype adapters are present-day evidence only. Older team material remains useful for delivery practices. FastAPI, the official React client and Supabase supersede conflicting architecture assumptions in that material.

## One schema history

**Proposed source of truth** — A single ordered, reviewed SQL migration history under the future `supabase/migrations/` directory. It will cover schema, constraints, indexes, grants, RLS, policies and database-side helpers. The directory name describes a future convention. Task 002 creates no schema artifacts.

1. The designated migration coordinator reserves a unique ordered change for each approved design delta. Review dependencies, data impact, security and recovery with the affected module owner and a second reviewer. Rebase or reorder unapplied collisions before merge.
2. Keep SQLAlchemy mappings synchronized with reviewed SQL. Disable runtime schema creation. Do not introduce an independent ORM migration history, duplicate dashboard edits or an application startup migration path. Reconcile any authorized emergency change back into the same reviewed stream with explicit drift checks.
3. Test clean replay and an upgrade from the preceding baseline, including constraint failures, grant and policy tests and ORM compatibility. Track applied identities and checksums. Never edit already applied history. Repair through a new reviewed change.
4. Promote the same reviewed sequence through isolated environments with restricted migration credentials and approval gates. Test compatible rollout, rollback where safe or an explicit forward repair and backup restoration plan. Keep environment secrets, provider settings, binary backups and data fixtures out of schema history.

## Selection gates

Compare proposed packages and providers against required behavior, license, maintenance, team support, operational cost, data location and recovery. Confirm driver behavior under pooling, request-scoped identity and background work before choosing it. Validate mail delivery feedback, scanner isolation and non-production routing with synthetic data. Record accepted choices and reasons in the [decision register](../decisions/decision_register.md). The [roadmap](development_roadmap.md) places setup, migrations and testing in future tasks.
