# Task 013E.1 · Obligations, receipts and allocation

**ESTIN Leisure & Discovery Club** · **Module E · Finance and accounting** · Developer 03

## Objective and baseline

Deliver milestone E1 of the [finance brief](../docs/team/developer_03_finance.md): source-linked obligations, recorded receipts and same-student allocation, following the identity module's guarded-command pattern. Sources are FR-FIN-001, 002, 004 and 017, BR-FIN-001 and 002, and decisions D013, D019, D036 and D037 in the [decision register](../docs/decisions/decision_register.md). The finance tables already existed in migration `20261216000300`. This milestone adds no table and changes no existing row or column.

Verification, coverage for A and B, waivers, refunds, posting, budgets and reports are later milestones (E2–E4). Until E2, an allocation never counts as payment: `dues_satisfied` stays false after allocation.

## Database and privileges

Migration `20261220001500_finance_obligations_and_receipts.sql` adds:

- A login-less `ldc_finance_owner` role and the `ldc_finance_api` schema. The application runtime can execute only `ldc_finance_api.command(identity, operation, body, correlation)`.
- INSERT-only rights on `financial_obligation`, `payment_receipt` and `payment_allocation`. No UPDATE or DELETE right exists, so original finance rows are never edited. Column-level SELECT on the identity and event rows that prove a source, its person and its quote.
- Reuse of existing shared services: `ldc_access.valid_identity_command` and `current_actor` for the signed actor, `ldc_service.write_audit` for audit and historical attribution, and `ldc_service.completed_identity_request`/`complete_identity_request` for idempotent replay under the finance scopes `finance.receipt.record.v1` and `finance.receipt.allocate.v1`.
- The same synthetic gate as identity: finance commands run only on the disposable `ldc_008_009_validation` cluster with the fixture issuer. Hosted use stays closed.

| Operation | Rule enforced in SQL |
| --- | --- |
| `assess_obligation` | Called by A or B inside their transaction (no HTTP route). One obligation per source under an advisory lock. Dues: approved term, owner check and exactly one applicable fee edition; a replay returns the original amount. Event: uncancelled registration, owner check and quote equal to the admission price; a changed quote returns 409. |
| `record_receipt` | Exact positive DZD (at most two decimals), `cash`, `bank_transfer` or `other_manual`, reference text, received time not in the future, known payer. A receipt may stay unallocated (D037). The recorder may not be the payer. |
| `allocate_receipt` | 1–20 distinct obligations, all of the payer (D019). Total ≤ unallocated receipt amount and each part ≤ amount still due after effective allocations and approved relief (D037). Allocations are inserted as `effective`/`original`. |
| `receipt`, `obligation`, `person_obligations` | Staff views for `finance.record` or `finance.allocate` holders. |
| `my_obligations` | The signed-in student's own obligations, amounts only. |

Concurrency uses transaction advisory locks in a fixed order (source; then receipt, then obligations by ID), because the runtime holds no UPDATE right for row locks. Later finance writers to the same receipt or obligation must take the same locks.

## API

All routes are under `/api/v1` and use the shared error envelope. Staff routes require AAL2 and the permission in both FastAPI and SQL.

| Method and route | Authority |
| --- | --- |
| `POST /finance/receipts` | `finance.record` · `record` · `payment_receipt` |
| `GET /finance/receipts/{receipt_id}` | `finance.record` or `finance.allocate` |
| `POST /finance/receipts/{receipt_id}/allocations` | `finance.allocate` · `allocate` · `payment_receipt` |
| `GET /finance/obligations/{obligation_id}` | `finance.record` or `finance.allocate` |
| `GET /finance/people/{person_id}/obligations` | `finance.record` or `finance.allocate`, keyset pages |
| `GET /me/financial-obligations` | Signed-in owner only, keyset pages |

`FinanceService.assess_obligation(Assessment)` is the A/B contract: `source_kind` (`annual_dues` or `event`), `source_id`, `person_id` and, for events, `quoted_amount`. Error codes: `not_found` 404, `conflict` 409, `different_student` 409, `receipt_exceeded` 409, `obligation_exceeded` 409, `invalid_input` 422, `operation_conflict` 409 for a reused key with a different payload.

## Files

| Files | Change |
| --- | --- |
| `supabase/migrations/20261220001500_finance_obligations_and_receipts.sql` | Guarded E1 interface |
| `backend/app/modules/finance/{__init__,schemas,service,router}.py` | Routes, exact-DZD schemas and the A/B assessment service |
| `backend/tests/modules/finance/{013e_finance_fixture.sql,test_obligations_and_receipts.py}` | Synthetic finance students, terms, a paid event and the E1 tests |
| `backend/app/api/v1/routes.py` | **Shared:** one `include_router` line |
| `backend/tests/run_isolated_postgres.py`, `run_native_postgres.py` | **Shared:** list migration 015 and load the finance fixture |

## Verification

- **96 passed** (91 existing + 5 finance) on a fresh database and on a populated 13-migration baseline upgraded with migrations 014 and 015. The run used a Linux copy of the native runner on PostgreSQL 16.15 with TCP disabled and a Unix socket. **Not yet run:** the Windows Docker runner and PostgreSQL 17 (the Supabase version).
- `ruff check` and `ruff format --check` pass. `pytest -m "not postgres"`: 50 passed.
- Covered: concurrent dues assessment creates one obligation (AT-FIN-001); event quote replay and changed-quote conflict (AT-FIN-002); a retried receipt is stored once, `1.001` is rejected, an unsolicited receipt stays unallocated, and allocation gives no coverage (AT-FIN-004); a 3100 split of 100 + 2000 leaves 1000, with excess, cross-student, duplicate and concurrent allocations rejected (AT-FIN-017); self-recording, missing permission, AAL1 and anonymous calls denied; students see only their own obligations.

## Decisions to confirm with the lead

1. Migration version `001500` was taken as the next number after `001400`. Rename it if another module reserved it.
2. Permission names: `finance.record` is from FR-FIN-004; `finance.allocate` is proposed. Both exist only in the synthetic fixture.
3. Payment methods `cash`, `bank_transfer` and `other_manual`; allocation values `effective`/`original` match the existing fixture and `current_actor`.
4. Recorders and allocators may not act on their own payments.
5. Assessment authority: any active signed actor may call `assess_obligation`, because the amount and owner come from authoritative rows. A and B decide when to call it.
6. The report filename follows the brief (`013_finance.md`). The team guide names `013E_finance_and_accounting.md`.

## Remaining for later milestones

E2 verification and the A/B coverage contract; correction of allocations with reconciliation (D037); receipt fund holds and returns in the available amount; Q41 rounding and Q50 unmatched returns remain gated; payment proof through D's media service.
