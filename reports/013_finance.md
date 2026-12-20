# Task 013E.1–E.2 · Obligations, receipts, allocation, verification and coverage

**ESTIN Leisure & Discovery Club** · **Module E · Finance and accounting** · Developer 03

## Objective and baseline

Deliver milestone E1 of the [finance brief](../docs/team/developer_03_finance.md): source-linked obligations, recorded receipts and same-student allocation, following the identity module's guarded-command pattern. Sources are FR-FIN-001, 002, 004 and 017, BR-FIN-001 and 002, and decisions D013, D019, D036 and D037 in the [decision register](../docs/decisions/decision_register.md). The finance tables already existed in migration `20261216000300`. This milestone adds no table and changes no existing row or column.

E2 (below) adds treasury verification and the coverage contract for A and B. Waivers, refunds, posting, budgets and reports are later milestones (E3–E4). An allocation alone never counts as payment: only a verified allocation does.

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

## E2 · Verification and coverage

Migration `20261220001600_finance_verification_and_coverage.sql` adds:

- `verify_receipt` (FR-FIN-006): finding `verified` or `rejected`, an evidence assessment, a required discrepancy reason on rejection, and the exact list of allocation IDs reviewed. If that list differs from the receipt's current effective allocations, the call returns 409, so the verifier reloads. Verification and `verification_allocation` rows are insert-only. A later finding supersedes an earlier one. The verifier may not be the payer. A `verified` finding writes one reference-only `payment.verified` outbox intent through the new shared `ldc_service.record_payment_verification`, in the same transaction. Verification never implies posting approval (D014).
- `coverage` (FR-FIN-003, BR-FIN-001): the E → A/B contract already sketched in `backend/tests/contracts/conftest.py`. Fields: `status` (`satisfied`, `unsatisfied`, `denied`, `unavailable`), `obligation_id`, `source_version`, `as_of`, `assessed`, `verified`, `approved_relief` and `remaining`. Verified money uses the same rule as the existing `current_actor` dues projection, so `/me` `dues_satisfied` and finance coverage always agree. Unverified, rejected and stale allocations count zero, and so do pending or rejected waivers. A wrong person gets `denied` and no amounts. An open refund review or allocation correction gives `unavailable`. `source_version` counts the append-only facts behind the result.
- Staff and student obligation views gain `verified` and `coverage_status`.

`FinanceService.coverage(CoverageQuery)` is the call for A and B, in the same transaction as their seat or membership decision. New route: `POST /finance/receipts/{receipt_id}/verifications` (`finance.verify` · `verify` · `payment_receipt`, AAL2).

## API

All routes are under `/api/v1` and use the shared error envelope. Staff routes require AAL2 and the permission in both FastAPI and SQL.

| Method and route | Authority |
| --- | --- |
| `POST /finance/receipts` | `finance.record` · `record` · `payment_receipt` |
| `GET /finance/receipts/{receipt_id}` | `finance.record` or `finance.allocate` |
| `POST /finance/receipts/{receipt_id}/allocations` | `finance.allocate` · `allocate` · `payment_receipt` |
| `POST /finance/receipts/{receipt_id}/verifications` | `finance.verify` · `verify` · `payment_receipt` |
| `GET /finance/obligations/{obligation_id}` | `finance.record` or `finance.allocate` |
| `GET /finance/people/{person_id}/obligations` | `finance.record` or `finance.allocate`, keyset pages |
| `GET /me/financial-obligations` | Signed-in owner only, keyset pages |

`FinanceService.assess_obligation(Assessment)` is the A/B contract: `source_kind` (`annual_dues` or `event`), `source_id`, `person_id` and, for events, `quoted_amount`. Error codes: `not_found` 404, `conflict` 409, `different_student` 409, `receipt_exceeded` 409, `obligation_exceeded` 409, `invalid_input` 422, `operation_conflict` 409 for a reused key with a different payload.

## Files

| Files | Change |
| --- | --- |
| `supabase/migrations/20261220001500_finance_obligations_and_receipts.sql` | Guarded E1 interface |
| `supabase/migrations/20261220001600_finance_verification_and_coverage.sql` | E2 verification, coverage and a shared outbox helper |
| `backend/app/modules/finance/{__init__,schemas,service,router}.py` | Routes, exact-DZD schemas and the A/B assessment service |
| `backend/tests/modules/finance/{013e_finance_fixture.sql,test_obligations_and_receipts.py,test_verification_and_coverage.py}` | Synthetic finance students, terms, paid event registrations, and the E1 and E2 tests |
| `backend/app/api/v1/routes.py` | **Shared:** one `include_router` line |
| `backend/tests/run_isolated_postgres.py`, `run_native_postgres.py` | **Shared:** list migrations 015–016 and load the finance fixture |

## Verification

- **98 passed** (91 existing + 7 finance) on a fresh database and on a populated 13-migration baseline upgraded with migrations 014–016. The run used a Linux copy of the native runner on PostgreSQL 16.15 with TCP disabled and a Unix socket. **Not yet run:** the Windows Docker runner and PostgreSQL 17 (the Supabase version).
- `ruff check` and `ruff format --check` pass. `pytest -m "not postgres"`: 50 passed.
- Covered: concurrent dues assessment creates one obligation (AT-FIN-001); event quote replay and changed-quote conflict (AT-FIN-002); a retried receipt is stored once, `1.001` is rejected, an unsolicited receipt stays unallocated, and allocation gives no coverage (AT-FIN-004); a 3100 split of 100 + 2000 leaves 1000, with excess, cross-student, duplicate and concurrent allocations rejected (AT-FIN-017); self-recording, missing permission, AAL1 and anonymous calls denied; students see only their own obligations. E2 (AT-FIN-003/006): allocated but unverified money gives no coverage; a stale reviewed list returns 409; a rejection needs a reason and covers nothing; a later verification satisfies 100 + 2000 exactly, with `assessed = verified + relief + remaining` and `/me` `dues_satisfied` becoming true without posting; a retry adds no version and one outbox intent; wrong-person coverage is `denied` without amounts; self-verification, missing permission and AAL1 are denied.

## Decisions to confirm with the lead

1. Migration versions `001500` and `001600` were taken as the next numbers after `001400`. Rename them if another module reserved them.
2. Permission names: `finance.record` is from FR-FIN-004; `finance.allocate` and `finance.verify` are proposed. All exist only in the synthetic fixture.
3. Payment methods `cash`, `bank_transfer` and `other_manual`; allocation values `effective`/`original` match the existing fixture and `current_actor`.
4. Recorders and allocators may not act on their own payments.
5. Assessment authority: any active signed actor may call `assess_obligation`, because the amount and owner come from authoritative rows. A and B decide when to call it.
6. E2 adds `ldc_service.record_payment_verification` (a shared schema) for the `payment.verified` outbox intent, modelled on the identity helper. The recorder may also verify, as in the existing fixture; only payer self-verification is denied. Confirm whether a separate verifier is required.
7. A/B review of the coverage contract fields and of `unavailable` while refund reviews or corrections are open.
8. The report filename follows the brief (`013_finance.md`). The team guide names `013E_finance_and_accounting.md`.

## Remaining for later milestones

E2 reconciliation holds (E28/E29) and correction of allocations with independent redistribution (D037); receipt fund holds and returns in the available amount; Q41 rounding and Q50 unmatched returns remain gated; payment proof through D's media service.
