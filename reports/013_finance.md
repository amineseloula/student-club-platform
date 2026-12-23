# Task 013E.1–E.4 · Obligations, receipts, verification, coverage, waivers, refunds, posting, budgets, statements and exports

**ESTIN Leisure & Discovery Club** · **Module E · Finance and accounting** · Developer 03

## Objective and baseline

Deliver milestone E1 of the [finance brief](../docs/team/developer_03_finance.md): source-linked obligations, recorded receipts and same-student allocation, following the identity module's guarded-command pattern. Sources are FR-FIN-001, 002, 004 and 017, BR-FIN-001 and 002, and decisions D013, D019, D036 and D037 in the [decision register](../docs/decisions/decision_register.md). The finance tables already existed in migration `20261216000300`. This milestone adds no table and changes no existing row or column.

E2 (below) adds treasury verification and the coverage contract for A and B. E3 adds waivers, refund reviews, refund decisions and payouts, posting approval and corrections. E4 adds budgets, budgeted expenses with overruns, statements, PDF/XLSX exports and the read-only Budget page. An allocation alone never counts as payment: only a verified allocation does.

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

## E3 · Waivers, refunds and posting

Migration `20261220001700_finance_relief_refunds_posting.sql` adds INSERT-only rights (with RLS policies) on `waiver_proposal`, `waiver_decision`, `refund_review`, `refund_reviewed_portion`, `refund_decision`, `refund_authorized_share`, `refund_execution`, `refund_execution_share`, `financial_movement`, `posting_decision`, `ledger_posting` and `financial_correction`. There is still no UPDATE or DELETE right: a status such as `paid` or `approved` is **derived** from later decision rows, never written over an earlier row. The columns `review_standing` (`open`), `financial_movement.review_standing` (`submitted`) and `correction_stage` (`submitted`) keep their insert-time value.

| Operation | Rule enforced in SQL |
| --- | --- |
| `propose_waiver` (FR-FIN-010) | `finance.waive`. Exact positive amount and a justification. Relief + effective allocations + approved relief + other **pending** proposals ≤ assessed debt, else `relief_exceeded` 409. Nobody proposes relief of their own debt. |
| `decide_waiver` | `finance.validate`. `approved` or `rejected` (reason required). One decision per proposal (409). The proposer and the debtor may not decide (D013). The cap is checked again on approval. Writes a `waiver.decided` outbox intent for C. Approved relief enters coverage through the existing E1/E2 rule; pending and rejected count zero. |
| `open_refund_review` (FR-FIN-018/011) | `finance.refund_review`. Cause `expiry`, `cancellation`, `late_payment` or `other`, plus a basis. Without a list, it reviews every DZD of this obligation's effective allocations not already under review; an explicit list may only name this obligation's allocations. Money is never reviewed twice (`refund_exceeded` / `nothing_to_review`). With `expired_reservation_id` (B's released seat for the same registration), a repeat returns the same single review. Coverage of the obligation becomes `unavailable`; other obligations paid by the same receipt are untouched. Writes `refund_review.opened`. Each portion shows whether treasury has verified it. |
| `decide_refund` | `finance.validate`. `authorized` with shares per reviewed portion, or `declined`. A reason is always required. Cumulative authorized shares per portion ≤ reviewed amount, so a later decision fits only what remains. The review opener (read from the shared audit trail) and the debtor may not decide. Writes `refund.decided`. |
| `execute_refund` | `finance.refund_execute`. Shares, method, payout evidence and return time. Cumulative payouts per portion ≤ that decision's authorized share (a race gives one success and one 409). The authorizer and the debtor may not pay. Each payout creates a submitted `expense`/`refund` movement that still needs posting approval. Writes `refund.executed`. |
| `submit_movement` (FR-FIN-005, receipts only) | `finance.record`. Only a receipt whose latest verification is `verified`. One live submission per receipt; a new version is allowed only after a rejection. The amount is the receipt amount, so allocations never add income (AT-FIN-008). |
| `decide_posting` (FR-FIN-007/008) | `finance.validate`, with the reviewed `expected_version` (stale → 409). The approver may not be the originator, payer, recorder, verifier or refund beneficiary. Approval writes exactly one `ledger_posting` with the Algiers accounting date, and a `ledger.posted` intent. Rejection keeps verification and coverage and sets `discrepancy_disposition = open` (AT-FIN-007): no cancellation, refund or ledger credit. |
| `open_correction` (FR-FIN-009) | `finance.record`. Links a full reversal of the original posting and an optional replacement amount, both keeping the original economic date. One live correction per posting. The replacement posts only after its reversal is approved. The original posting is never changed. |
| `ledger_totals` | Official income, expense and net from approved postings only, by accounting-date period `[from, to)`. Reversals subtract. |
| `waiver`, `refund_review`, `refund_reviews`, `movement`, `correction` | Staff views for any finance permission (AAL2). |

New lock classes follow the same fixed order as E1/E2: 1505 per refund review, 1506 per movement, 1507 per original posting (receipt 1503 and obligation 1504 are still taken first where they apply). A new shared helper, `ldc_service.record_finance_event`, writes the reference-only outbox intents and refuses any other event name. `FinanceService.open_refund_review(RefundReviewCreate)` is the call for module B's expiry or cancellation transaction.

## E4 · Budgets, statements and exports

Migration `20261220001800_finance_budgets_reports_exports.sql` adds no table. It grants INSERT/SELECT on the existing budget, commitment, overrun, statement and export tables to `ldc_finance_owner`, adds guarded functions, and replaces `decide_posting`, `open_correction` and `command`. Spending states are derived, never edited: a share is **committed** while its movement has no posting decision, **posted** once `posting_budget_use` rows exist, and **released** after a rejection. Lock 1508 (one per plan) is always taken last and serializes every limit check in that plan; lock 1509 serializes creating categories and plans.

| Operation | Rule enforced in SQL |
| --- | --- |
| `create_category`, `create_budget` (FR-FIN-012) | `finance.budget`. Unique category label. A plan has a designation, a period of at most 366 days that overlaps no other plan, a first limit and a reason. Each limit is a `budget_revision` edition. |
| `allocate_budget` | Under a plan: one allocation per category. Under a category allocation: one per event. The same event may sit under several categories. Children never exceed their parent (`budget_exceeded` 409); a duplicate is a conflict. |
| `revise_budget` | A new edition, never an edit. A level never drops below what it already handed to children, and its parent must still fit. Earlier splits stay. |
| `submit_expense` (FR-FIN-005/013) | `finance.record`. Shares (1–20, distinct) must add up to the amount exactly; every share is in one plan covering the economic date; an event share names its own parent category allocation. Proof must be a D media asset with purpose `finance_proof`, clearance `cleared`, and not withdrawn, deleted or purged (`proof_required` 422). Each breached level (plan, category or event, counting committed and posted spend) gives `budget_exceeded` unless an overrun justification is given; then one `overrun_request` per breached level is stored with the level's current edition. Shares are reserved as commitments. |
| `decide_overrun` | `finance.validate`. One decision, not by the requester. An approval becomes **stale** when that level is revised later. |
| `decide_posting` (changed) | Approval is refused with `overrun_unapproved` 409 unless every overrun of the expense is approved and not stale. Approval converts the reservations into `posting_budget_use` once; an approved reversal subtracts the original's use. Rejection releases the reservations. |
| `open_correction` (changed) | A budgeted expense is corrected by a reversal and a new expense submission, not by a replacement amount (`invalid_input`), so the new amount is checked against the budget again. |
| `issue_statement`, `statement`, `statements` (FR-FIN-014) | `finance.read`. Monthly (from the 1st) or annual. The period is `[local midnight of from_date, local midnight after through_date)` in Africa/Algiers, and only postings approved before `as_of` are frozen into `statement_posting`. Official totals come from those postings; pending and rejected submissions, approved relief and verified collections are shown separately as operational measures. |
| `request_export`, `export_file` (FR-FIN-015) | `finance.export`. A `report_export` row (`pdf` or `xlsx`). The file is rendered on demand from the frozen statement, and only for the requester, who must still hold `finance.export` at download time. |
| `categories`, `budgets`, `budget`, `expense` | Staff views for any finance permission (AAL2). |

Exports (`backend/app/modules/finance/exports.py`) use only the Python standard library, so no package was added. The XLSX writer stores every text as an inline string and never writes formula elements, and text starting with `=`, `+`, `-`, `@`, tab or carriage return gets a leading `'` (CSV/formula injection). The PDF is a plain A4 text report (Helvetica, 54 lines per page). Downloads send `Cache-Control: no-store`, `X-Content-Type-Options: nosniff` and an attachment filename.

The board **Budget page** (`frontend/src/pages/board/Budget/BudgetPage.jsx`) now reads `GET /finance/budgets` and `GET /finance/ledger/totals` through a new `frontend/src/services/financeApi.js` instead of the mock. It shows the year's net result, this month's income and expenses, the current plan's available amount, and used/limit bars per event and per category. It stays read-only, and it shows a clear message when the account lacks a finance role or its second factor. The API has no posting list yet, so the "recent transactions" panel became "per category".

## API

All routes are under `/api/v1` and use the shared error envelope. Staff routes require AAL2 and the permission in both FastAPI and SQL.

| Method and route | Authority |
| --- | --- |
| `POST /finance/receipts` | `finance.record` · `record` · `payment_receipt` |
| `GET /finance/receipts/{receipt_id}` | Any finance permission |
| `POST /finance/receipts/{receipt_id}/allocations` | `finance.allocate` · `allocate` · `payment_receipt` |
| `POST /finance/receipts/{receipt_id}/verifications` | `finance.verify` · `verify` · `payment_receipt` |
| `GET /finance/obligations/{obligation_id}` | Any finance permission |
| `GET /finance/people/{person_id}/obligations` | Any finance permission, keyset pages |
| `GET /me/financial-obligations` | Signed-in owner only, keyset pages |
| `POST /finance/obligations/{obligation_id}/waiver-proposals` | `finance.waive` · `propose` · `waiver_proposal` |
| `GET /finance/waiver-proposals/{proposal_id}` | Any finance permission |
| `POST /finance/waiver-proposals/{proposal_id}/decisions` | `finance.validate` · `validate` · `finance_decision` |
| `POST /finance/refund-reviews` | `finance.refund_review` · `review` · `refund_review` |
| `GET /finance/refund-reviews` and `/finance/refund-reviews/{review_id}` | Any finance permission, keyset pages, optional `obligation_id` |
| `POST /finance/refund-reviews/{review_id}/decisions` | `finance.validate` |
| `POST /finance/refund-decisions/{decision_id}/executions` | `finance.refund_execute` · `execute` · `refund_execution` |
| `POST /finance/movements` and `GET /finance/movements/{movement_id}` | `finance.record` (submit); any finance permission (read) |
| `POST /finance/movements/{movement_id}/posting-decisions` | `finance.validate` |
| `POST /finance/postings/{posting_id}/corrections` and `GET /finance/corrections/{correction_id}` | `finance.record` (open); any finance permission (read) |
| `GET /finance/ledger/totals?from_date=&to_date=` | Any finance permission |
| `GET`, `POST /finance/categories` | Any finance permission (read); `finance.budget` · `manage` · `budget` (create) |
| `GET`, `POST /finance/budgets` and `GET /finance/budgets/{budget_id}` | Any finance permission (read); `finance.budget` (create) |
| `POST /finance/budget-levels/{parent_id}/allocations` and `/finance/budget-levels/{level_id}/revisions` | `finance.budget` |
| `POST /finance/expenses` and `GET /finance/expenses/{movement_id}` | `finance.record` (submit); any finance permission (read) |
| `POST /finance/overruns/{overrun_id}/decisions` | `finance.validate` |
| `POST`, `GET /finance/statements` and `GET /finance/statements/{statement_id}` | `finance.read` · `read` · `finance_report` |
| `POST /finance/statements/{statement_id}/exports` and `GET /finance/exports/{export_id}/file` | `finance.export` · `export` · `finance_report` (download: requester only) |

`FinanceService.assess_obligation(Assessment)` is the A/B contract: `source_kind` (`annual_dues` or `event`), `source_id`, `person_id` and, for events, `quoted_amount`. Error codes: `not_found` 404, `conflict` 409, `different_student` 409, `receipt_exceeded` 409, `obligation_exceeded` 409, `relief_exceeded` 409, `refund_exceeded` 409, `nothing_to_review` 409, `budget_exceeded` 409, `overrun_unapproved` 409, `proof_required` 422, `invalid_input` 422, `operation_conflict` 409 for a reused key with a different payload.

## Files

| Files | Change |
| --- | --- |
| `supabase/migrations/20261220001500_finance_obligations_and_receipts.sql` | Guarded E1 interface |
| `supabase/migrations/20261220001600_finance_verification_and_coverage.sql` | E2 verification, coverage and a shared outbox helper |
| `supabase/migrations/20261220001700_finance_relief_refunds_posting.sql` | E3 waivers, refunds, posting, corrections, ledger totals and a shared finance outbox helper |
| `supabase/migrations/20261220001800_finance_budgets_reports_exports.sql` | E4 budgets, expenses, overruns, statements and exports; replaces `decide_posting`, `open_correction` and `command` |
| `backend/app/modules/finance/{__init__,schemas,service,router,exports}.py` | Routes, exact-DZD schemas, the A/B assessment service and the standard-library PDF/XLSX writers |
| `backend/tests/modules/finance/{013e_finance_fixture.sql,test_obligations_and_receipts.py,test_verification_and_coverage.py,test_relief_refunds_posting.py,test_budgets_reports_exports.py}` | Synthetic finance students 151–156, terms, paid event registrations, one expired seat, E3/E4 permissions, a second event, cleared and quarantined proof assets, two postings on the February/March boundary, and the E1–E4 tests |
| `backend/app/api/v1/routes.py` | **Shared:** one `include_router` line |
| `backend/tests/run_isolated_postgres.py`, `run_native_postgres.py` | **Shared:** list migrations 015–018 and load the finance fixture |
| `frontend/src/pages/board/Budget/BudgetPage.jsx`, `frontend/src/services/financeApi.js` | Budget page on real data; finance API client |
| `frontend/src/services/authService.js` | **Shared:** one import and one `financeApi` export line |

## Verification

- **102 passed** (91 existing + 11 finance) on a fresh database and on a populated 13-migration baseline upgraded with migrations 014–017. The finance suite also passed 6 repeated runs in a row (an ordering bug in an early E3 test draft was fixed). The run used a Linux copy of the native runner on PostgreSQL 16.15 with TCP disabled and a Unix socket. **Not yet run:** the Windows Docker runner and PostgreSQL 17 (the Supabase version).
- `ruff check` and `ruff format --check` pass. `pytest -m "not postgres"`: 50 passed.
- Covered: concurrent dues assessment creates one obligation (AT-FIN-001); event quote replay and changed-quote conflict (AT-FIN-002); a retried receipt is stored once, `1.001` is rejected, an unsolicited receipt stays unallocated, and allocation gives no coverage (AT-FIN-004); a 3100 split of 100 + 2000 leaves 1000, with excess, cross-student, duplicate and concurrent allocations rejected (AT-FIN-017); self-recording, missing permission, AAL1 and anonymous calls denied; students see only their own obligations. E2 (AT-FIN-003/006): allocated but unverified money gives no coverage; a stale reviewed list returns 409; a rejection needs a reason and covers nothing; a later verification satisfies 100 + 2000 exactly, with `assessed = verified + relief + remaining` and `/me` `dues_satisfied` becoming true without posting; a retry adds no version and one outbox intent; wrong-person coverage is `denied` without amounts; self-verification, missing permission and AAL1 are denied.
- E3 covered: AT-FIN-010 (1500 verified on 2000; pending and rejected 500 waivers leave 500 due; approval satisfies without changing verified money; excess, duplicate decision, missing reason, self-approval, own-debt proposal, student and AAL1 denied; a full approved dues waiver makes `/me` `dues_satisfied` true). AT-FIN-018 (a 900 mixed receipt, 800 on the expired 2000 hold: repeated expiry gives one 800 review, the dues part stays satisfied, event coverage becomes `unavailable`, money cannot be reviewed twice). AT-FIN-011 (authorize 600 of 800, pay 400 then 200, reject 1 more; a later decision only within the remaining 200; two racing 150 payouts give one 200 and one 409; reviewer authorizing and authorizer paying are denied; nothing posts until approval, then expense rises by exactly 400). AT-FIN-007/008 (submit before verification and a duplicate submission conflict; rejection keeps verification and coverage, opens a discrepancy and adds nothing; the resubmitted version posts once and income rises by exactly 3000 for a receipt with a 2000 allocation; stale version, replay and self-approval handled). AT-FIN-009 (reversal + 2900 replacement; the replacement waits for the reversal; the original posting stays unchanged; net = 2900; yesterday's period excludes today's postings; the finance owner has no UPDATE/DELETE and the runtime no INSERT on ledger tables).
- SQL checks as superuser: `ldc_app_runtime` can execute only `ldc_finance_api.command`, not the new helpers; `ldc_finance_owner` cannot insert audit rows directly; `record_finance_event` rejects unknown event names.

- E4: **106 passed** (102 + 4 E4 tests) on a fresh database, four times in a row, and in upgrade mode. Covered: AT-FIN-012 (500,000 split 250k/150k/100k; 80k + 70k under the first category leaves 100k; the plan stays 500k; one event under two categories; a revision keeps the splits and cannot go below them; full plan, duplicate, child above parent, overlapping plan and missing rights refused). AT-FIN-013 (two racing 700 charges on a 1000 event allocation give one 200 and one `budget_exceeded`; rejection releases the reservation; a replayed approval consumes the spend once; an overrun needs approval by someone else, a revision makes the approval stale and blocks posting again; 12,000 split 9,000 + 3,000 posts once to each category; wrong parent, unbalanced shares, a date outside the plan and quarantined proof refused). AT-FIN-014 (a posting at 23:59:59 on 28 February belongs to February, one at 00:00 on 1 March to March; annual totals reconcile). AT-FIN-015 (PDF and XLSX show the same 111.00; formula-like text is a prefixed inline string with no formula element; the president without `finance.export` and a student get 403).
- E4 SQL checks: the runtime cannot execute the new functions or insert budget rows; the finance owner cannot update or delete budget revisions or overrun decisions, and cannot change D's media rows.
- Frontend: `eslint` passes on the changed files and `vite build` succeeds. The page was not opened against a running backend (that needs Supabase settings).

## Audit corrections

An independent audit of `main` at `97387ac` (PR 64 merged with Package A) found 17 issues, E-A01 to E-A17. Corrections use the reserved migration range 021–029 and never edit migrations 001–020. Each step lists the finding IDs it closes, and each correction has a regression test that fails without it.

### Step 1 · Money safety (migration `20261220002100_finance_audit_money_safety.sql`)

| Finding | Correction | Regression test (`test_audit_money_safety.py`) |
| --- | --- | --- |
| **E-A03** (HIGH) duplicate economic receipts | `record_receipt` takes a new lock 1510 on the normalized reference (case and spaces ignored), then refuses `duplicate_receipt` 409. A bank reference is unique among bank transfers. For cash and manual receipts, the same payer, amount, reference and Algiers day is a duplicate unless `distinct_payment_reason` is given; that reason is kept in the audit trail. A bank reference can never be declared distinct. Same-key retries still return the original receipt. | `test_duplicate_economic_receipts_are_refused`: spacing and case variants, a racing pair (one 200, one 409), a cash duplicate, a declared distinct slip, a different amount |
| **E-A04** (HIGH) posting ignores later verification | New `posting_guard`, called by `decide_posting` before an approval under the receipt, movement and plan locks. Receipt income posts only if the latest verification is still the positive one that existed at submission and covers exactly the receipt's current allocations; otherwise `verification_changed` 409. Rejection stays possible, and a resubmission binds to the current review. | `test_posting_rechecks_current_verification`: an allocation added after review, a later rejection, and a later fresh review all block the old submission; the resubmitted version posts once |
| **E-A06** (HIGH) refunds without reconciliation | `decide_refund` (authorization) and `execute_refund` lock the reviewed money's receipts (1503 before 1505, the same order as verification) and require every named portion to be verified by the latest treasury finding (`unreconciled_funds` 409). Opening a review and declining stay possible. | `test_refunds_need_reconciled_money`: unverified money cannot be authorized; after verification it can; a later rejection blocks the payout until money is verified again |
| **E-A07** (HIGH, finance part) proof not rechecked | `posting_guard` rechecks every proof attached to the movement (or its receipt): still `finance_proof`, `cleared`, not withdrawn, deleted or purged; otherwise `proof_required` 422. D's own attachment and retrieval permissions stay with module D. | `test_budget_reductions_and_posting_rechecks`: proof withdrawn after submission blocks posting |
| **E-A10** (HIGH) unsafe budget revision | `revise_budget` refuses a reduction below what is already reserved plus spent at that level (`budget_exceeded`), and accepts `expected_revisions` (the revision count the editor saw) to refuse edits made from an outdated view (`conflict`). `posting_guard` also re-evaluates every limit the expense touches with its current edition: already spent plus this expense may exceed a limit only under an approved overrun bound to that current edition. | Same test: reductions below reserved and below spent refused, a stale edit refused, a current edit accepted |

Other changes: new error codes in `service.py`; optional `distinct_payment_reason` on receipts and `expected_revisions` on revisions (both sent only when given, so earlier retries replay unchanged); test receipts now carry distinct references, as distinct real payments do; the finance fixture adds students 157–160 with paid seats 3107–3110 and a withdrawable cleared proof 3303; the shared runner lists migration 021.

Verification: 143 passed (139 existing + 4) on a fresh database and when upgrading populated 013 and 019 baselines (PostgreSQL 16.15, Unix socket, TCP disabled). With migration 021 replaced by an empty file, all 4 new tests fail. `ldc_app_runtime` still executes only `ldc_finance_api.command`; all new and replaced functions belong to `ldc_finance_owner`.

### Step 2 · Callers, read scope, fee editions and holds (migration `20261220002200_finance_audit_callers_fees_holds.sql`)

| Finding | Correction | Regression test (`test_audit_callers_fees_holds.py`) |
| --- | --- | --- |
| **E-A09** (HIGH) internal operations open to any caller | In `command`, `assess_obligation` and `coverage` now require the acting principal to be the person the source belongs to (the student's own registration or membership transaction), or a caller holding the new capability `finance.assess` (`assess`/`financial_obligation`). Assess still checks the source owner, and coverage still answers `denied` for a foreign source. Staff permissions do not grant these contracts. A keeps its narrower 020 entry points. | `test_assessment_and_coverage_need_the_owner_or_a_module_caller`: another student, the treasurer and the president are refused; the owner and the module caller get the same single debt |
| **E-A17** (MEDIUM) club totals behind any finance grant | `ledger_totals` needs `finance.read`; `budgets` and `budget` need `finance.read` or `finance.budget`, in both FastAPI (`Reader`, new `PlanReader`) and SQL (`required` now accepts alternatives such as `finance.read|finance.budget`). | `test_club_totals_need_an_explicit_read_scope`: a clerk holding only `finance.record` cannot see totals or plans but keeps the clerk's own scope |
| **E-A01** (HIGH) no fee administration | New `create_fee_edition`, `close_fee_edition` and `fee_editions` (permission `finance.fees`, `manage`/`fee_edition`), with routes `GET`/`POST /finance/fee-editions` and `POST /finance/fee-editions/{id}/closures`. An edition never starts in the past and never overlaps another edition of the same academic year (lock 1511 per year). An open edition is closed once, from now on (the only update allowed, on `effective_until`). Existing debts keep their edition and amount. | `test_fee_editions_are_dated_and_never_overlap`: overlap, past start and missing permission refused; rollover (close, then new edition); replays; an existing 100.00 debt unchanged |
| **E-A02** (HIGH, finance part) event debts without a live hold | A new event debt needs B's unreleased seat hold for that registration, inside its payment window. The hold's frozen quote is the debt and must equal the caller's quote (`hold_required` 409, `conflict` 409). An expiry review requires an `expired_reservation_id`, and the seat must be this obligation's own registration, released with basis `expired`. This is checked **before** the replay, so another obligation can never obtain an existing case. | `test_event_debts_need_a_live_hold_with_its_frozen_quote`, `test_expiry_review_needs_its_own_released_seat` |

Shared or cross-module changes in 022 (please confirm): column SELECT on `ldc_identity.academic_year` (id, designation, dates) and more columns of B's `ldc_event.seat_reservation` (allocated time, quote, payment due, release basis); an INSERT policy and a one-time-close UPDATE policy on `ldc_finance.annual_fee_edition`. B still owns the atomic hold, confirm and expiry transitions (shared transactional locking needs B's lock order).

Test data: live holds for the held registrations; student 154's debt is now assessed in the fixture while its hold was live, before the release; a second event 3005 (price 1800) with no hold, an overdue hold and a 1500 frozen quote; a synthetic module caller (subject 2, `finance.assess`) and a verified clerk (student 157, `finance.record` only).

Verification: 148 passed on a fresh database and when upgrading populated 013 and 019 baselines. With migration 022 replaced by an empty file, the 4 database-side tests fail; the read-scope test checks the FastAPI side.

### Step 3 · Reconciliation, held funds, corrections and refund cases (migration `20261220002300_finance_audit_reconciliation_corrections.sql`)

| Finding | Correction | Regression test (`test_audit_reconciliation_corrections.py`) |
| --- | --- | --- |
| **E-A05** (HIGH) no reconciliation, holds or compensating corrections | New `allocation_live`: an allocation counts while it is effective and no compensating reversal names it. Every cap, verification, refund and posting rule now reads live allocations. New `reconcile_receipt` (`finance.verify`) records a treasury reconciliation (D037): `allocated` names live allocations and their exact total; `reserved_for_review` holds unallocated money so it cannot be allocated; `available` records checked unallocated money; `returned` answers `policy_pending` 409 because the Q50 procedure for unmatched money is not approved. `release_fund_hold` releases a hold once, with a reason. `authorize_redistribution` (`finance.validate`) records the independent authorization once; the reconciler and the payer cannot authorize. No materiality threshold is approved, so every redistribution needs it. `correct_allocation` (`finance.allocate`) never edits the original: it adds a `reversal` row and, if asked, a `replacement` row (same student, never more than the original or the target's remaining debt). It needs an authorized `allocated` reconciliation of that allocation with instructions, refuses money in a refund case, and the corrector cannot be the authorizer. A replacement counts for coverage only after a new verification names it. The receipt view shows held, available, reconciliations and each row's kind, link and live state. | `test_holds_and_compensating_allocation_corrections`: a hold blocks allocation, `returned` is closed, a hold is released once; correction refused without reconciliation and before authorization; the original stays, the reversal and replacement point to it, the receipt is conserved; dues coverage drops at once, event coverage rises only after re-verification; an outdated verification is refused |
| **E-A08** (HIGH, finance part) expiry case and coverage | Opening the expiry case again for the same seat now adds money credited after the case opened to the **same** case while it is undecided (audit `finance.refund_review.evidence_appended`, `evidence_version` in the view). After a decision, nothing is added: `policy_pending` 409 until the Q49/Q52 rules are approved. Coverage is `unavailable` only while a case is open at the evaluation instant (opened, and not yet decided with every authorized amount paid). Refunded money no longer counts (`returned`). Deadlines, pauses and escalation stay disabled (Q49/Q52). | `test_expiry_case_takes_later_money_and_resolves`: one case, a late payment joins it (800 → 1300, version 2), replay keeps the same case, coverage unknown while open and known again after the decision, later money after the decision waits |
| **E-A11** (MEDIUM) replacement expense not linked | `submit_expense` accepts `correction_id`. The correction must exist, its original must be a posted budgeted expense, its reversal must not be rejected, and it takes one replacement. The replacement is stored with nature `replacement` and linked once on the correction (the only update allowed, on `replacement_movement_id`). It still passes every proof and limit check, and posts only after its reversal. | `test_replacement_expense_names_its_correction`: unknown correction refused, link visible on the correction, a second replacement refused, early posting refused, posting after the reversal |

Shared or cross-module notes for Step 3 (please confirm): no shared object changed. The identity projections in migrations 012, 014 and 019 (owned by A) still treat any corrected receipt as unknown for `dues_satisfied`; that is conservative, and A can switch to `membership_coverage_v1`, which now follows the live and re-verified rules. Module B still owns the actual expiry consumer; the test releases seat 3220 on B's behalf through a fixture-only grant.

Verification: 151 passed (148 + 3) on a fresh database and when upgrading populated 013 and 019 baselines. With migration 023 replaced by an empty file, all 3 new tests fail. `ldc_app_runtime` still executes only `ldc_finance_api.command` and holds no privilege on the new tables.

### Step 4 · Statement figures, exports and the Budget page (migration `20261220002400_finance_audit_statements_exports.sql`)

| Finding | Correction | Regression test |
| --- | --- | --- |
| **E-A12** (HIGH) verified collections ignore later findings | `statement_view` counts an allocation once, in the period of its first positive check, and only if the finding in effect at the statement's cutoff still verifies it (new `allocation_verified(allocation, instant)` and `first_verified_at`). A later rejection, a newer review that leaves it out, or a reversal removes it from that instant on. Every operational figure is rebuilt only from facts dated at or before `as_of`, and a new `measure_scope` says how each one is scoped (pending: open at `as_of`; rejected and relief: decided in the period; collections: as above). | `test_audit_statements_exports.py::test_verified_collections_follow_the_finding_at_the_cutoff`: a rejection lowers a new statement by 100.00, the earlier statement keeps its figure |
| **E-A13** (MEDIUM) export fidelity and outcome | `exports.py`: the budget-use section is exported; an amount above 15 significant digits is written as exact text in XLSX; PDF rows are wrapped (at cell borders, then spaces), never cut; text outside the built-in font's Windows-1252 letters is written as its Unicode code (`<U+0627>`) instead of being lost, and XLSX keeps the original. `request_export` now records `requested`; the download route records `available` only after a successful rendition, or `failed` (answered 503 without raising, so the record is kept). An available export never changes again. | `test_exports_keep_budget_use_rows`, `test_pdf_wraps_long_text_and_keeps_other_scripts`, `test_xlsx_never_rounds_large_amounts` (no database), the outcome lifecycle in the statement test, and the E4 export test now expects `requested` before download |
| **E-A16** (MEDIUM) Budget page uses UTC and floats | New `frontend/src/pages/board/Budget/budgetMath.js`: the reporting year, month and current plan follow the Algiers civil date; money is kept as whole centimes (BigInt) and shown exactly; only the progress-bar percentage is approximate. `BudgetPage.jsx` uses it. | `budgetMath.test.js` (Node's built-in runner, `node --test src/pages/board/Budget/budgetMath.test.js`, no new package): 23:30 UTC on 31 January and 31 December, plan choice, exact sums |

Still open for E-A13: real Arabic glyphs in the PDF need an embedded font file (a new asset); please decide whether the club wants one. E-S02 was not done in step 4; it is closed in round 2 step B below. E-S03 (timing and size limits) is still open.

Verification: 155 passed (151 + 4) on a fresh database and when upgrading populated 013 and 019 baselines; 53 non-database tests pass; frontend lint, build and the 3 Node tests pass. With migration 024 replaced by an empty file, the statement test and the updated E4 export test fail. `ldc_app_runtime` still executes only `command` and cannot update `report_export`.

## Audit round 2 · Independent verification of PR 70

Amine verified PR 70 (head `ad70996`, proposed merge `17f8286`) on PostgreSQL 17.12 and answered **BLOCK**: all 202 tests passed, but independent checks reproduced four defects and two runner and rollout gaps. This round fixes them in two new migrations, **025** and **026**, inside the reserved range 021–029. Migrations 001–024 and 030–032 are byte-for-byte unchanged. Every correction has a regression test that reproduces the defect and fails without its migration.

### The six blockers

| # | Defect found by the verification | Correction | Regression test | Without the fix |
| --- | --- | --- | --- | --- |
| 1 | **E-A06** refund authorization and payout used current verification, not a recorded reconciliation | 025: new `refund_basis(allocation)`, the latest `allocated` reconciliation that names the allocation. It counts only while the allocation is verified, no verification of its receipt is newer, and every allocation it examined is still live. `decide_refund` needs a basis for every authorized portion, and the authorizer cannot be the reconciler (`forbidden`). `execute_refund` needs the basis to be the one in force when the decision was made (`reviewed_at <= decided_at`): new verification or reconciliation evidence after a decision needs a new decision. Both checks run under the receipt locks (1503 before 1505). The review view shows `reconciliation_id` per portion. | `test_audit_money_safety.py::test_refunds_need_reconciled_money`: verified but unreconciled money is refused; after reconciliation it is authorized; a later rejection, a re-verification, and a newer reconciliation each block the old decision's payout; a new decision on current evidence is paid | fails (verified-only money is authorized) |
| 2 | **E-S02 / E-A12** an issued statement changed: a concurrent, earlier-dated verification moved verified collections from 75.00 to 175.00 | 026: new insert-only table `ldc_finance.statement_snapshot` (one row per statement: `figures`, `frozen_at`, `snapshot_basis`). `issue_statement` freezes every figure in the issuing transaction. `statement_view` reads the snapshot, and downloads render from it. Statements issued before 026 are frozen once by the migration, from facts dated at or before their cutoff, and marked `upgrade`. The PDF and XLSX show a `Frozen` row. | `test_audit_round2_statements.py::test_an_issued_statement_keeps_its_figures` (two connections: a verification is recorded but not committed, the statement is issued, then the verification commits) | fails: the same statement reads 125.00 instead of 75.00 |
| 3 | **E-A05 / E-A08** a refund from one receipt consumed another receipt's verified coverage | 025: new `returned_from(allocation, at)` and `verified_net_to(obligation, at)`. Each verified live allocation counts minus what was paid back from that same allocation. Coverage uses it. Receipts show `returned` in total and per allocation. | `test_audit_round2_refunds_fees.py::test_a_return_reduces_only_its_own_allocation`: two 50.00 receipts on one dues debt; the first is paid back; rejecting the first receipt keeps 50.00 verified (the verification saw 0.00) | fails |
| 4 | **E-A01** two closures of one fee edition both returned success and both were audited | 025: `close_fee_edition` reads the edition again after the year lock (1511) and writes the audit and the completed request only when its own update closed the edition; otherwise `conflict`. | `test_conflicting_fee_closures_cannot_both_succeed`: both requests are held behind the year lock, then released: one 200 and one 409, the loser's retry is still 409, the winner's retry replays | fails: `[200, 200]` |
| 5 | Native runner `run_native_postgres.py` chose fixture boundaries by list position; `--upgrade-from 13` loaded the governance fixture before 030 | New `upgrade_plan()` picks the baseline by migration number (the 030–033 baselines also hold 001–020) and loads each fixture group once the migration it needs (018, 019, 030, 031, 032, 034) is applied. A baseline that already holds newer migrations applies the older pending 021–026 afterwards. Amine's `--upgrade-from 32/33` and acceptance fixture (from `main`) use the same plan. The suite timeout is 300 s (the review measured 121–138 s on Windows for 202 tests). | Every path below ran with this same function (the Linux harness imports it) | the stock 013 schedule aborted before pytest |
| 6 | No proof of the migration-history rollout for a database that already has 032 | Tested with the real Supabase CLI on a disposable database (procedure below) | `supabase db push` default, `--include-all --dry-run`, real push, `migration list`, then the full suite on that database | — |

### Partially fixed items reviewed again

| Finding | Round 2 | Status after round 2 |
| --- | --- | --- |
| E-A10 budget edits from a stale view | `expected_revisions` is now **required**, in both the API schema (422) and SQL (`invalid_input`). Regression test: an edit without it is refused. | fixed for finance |
| E-A11 rejected replacement occupied the slot for good | `submit_expense`: only a replacement whose posting was **rejected** frees the slot; a pending or posted one keeps it. The link moves once to the resubmission (a new UPDATE policy that only allows moving away from a rejected replacement), the rejected movement and its rejection stay, and the move is audited (`finance.correction.replacement_resubmitted`). Test: `test_a_rejected_replacement_can_be_resubmitted`. | fixed |
| E-A02 null deadline, hold allocated after the instant | `assess` needs a hold with `payment_due` set and `allocated_at <= instant`. Test: `test_an_event_debt_needs_a_hold_with_a_deadline` (fixture seat 3224 has no deadline). | finance part fixed; B still owns the transitions |
| E-A13 export acceptance | New test `test_a_failed_rendition_is_recorded_and_access_is_rechecked`: an injected render failure answers 503 and leaves the export `failed` (never `available`); a user without `finance.export` gets 403 for a known export id; the next successful download makes it `available`. Downloads now come from the frozen snapshot, so they no longer drift. | finance part fixed; Arabic glyphs still need a font decision; no XLSX reader round trip (no workbook package is installed, and adding one needs approval) |
| E-A08 `source_version` has no as-of filter | Not changed. `refund_reviewed_portion` has no time column, so a dated count needs a schema change. Coverage amounts are dated correctly. | open, recorded |
| E-A17 protected detail reads use the generic finance guard | Not changed: the approved read scope for receipts and obligations is a governance decision (A with E). | needs A |
| E-A14, E-A15, E-S01, E-S03, E-A07 (D part), E-A09 (B contract) | No finance change possible without the other owners. | see "Needs other owners" |

### Migration-history procedure for a database that already has 032

Supabase's planner refuses local migrations older than the newest one recorded on the database. Migrations 021–026 are older than 030–032, so a normal push stops. The safe procedure, proven on a **disposable** database only (never the online Supabase):

1. Back up and use a disposable copy first. Check the history: `supabase migration list --db-url <copy>`. Expected: remote has 001–020 and 030–034; 021–026 are local only.
2. Dry run without the flag: `supabase db push --db-url <copy> --dry-run`. Observed: error `DbPushMissingRemoteError`, "Found local migration files to be inserted before the last migration on remote database", listing exactly 021–026.
3. Dry run with the flag: `supabase db push --db-url <copy> --dry-run --include-all`. Observed: "Would push these migrations" with exactly the six files 021–026, no seeds and no roles.
4. Apply: `supabase db push --db-url <copy> --include-all`. Observed: the six files applied in order, then `migration list` shows all 31 versions on both sides and a new dry run says "Remote database is up to date".
5. Run the complete suite against that database. Observed: 217 passed.
6. Only after Amine approves, repeat steps 1–4 on the real project, reading the dry-run list before answering the prompt. The history then records the SQL that actually ran.

The disposable copy was built with the team runner's schedule for a baseline holding 001–020 and 030–034 (all synthetic fixtures loaded, 021–026 left pending), and its history was recorded with `supabase migration repair --status applied` for those 25 versions. The same check was first run with history through 032, before `main` gained 033 and 034, with the same result. CLI 2.122.1 was installed in a scratch folder only; the project gained no package.

### Round 2 results

The branch was rebased onto `main` at `4be5507` (Package A PRs 71–73, migrations 033 and 034, which do not touch finance objects). Results on the rebased branch:

| Check | Result |
| --- | --- |
| Complete backend, fresh replay 001–026, 030–034 | 217 passed |
| Populated upgrades `--upgrade-from` 13, 19, 20, 30, 31, 32, 33 (team schedule by migration number) | 217 passed each |
| Supabase CLI history path (history through 034, then `--include-all` 021–026) | 217 passed |
| Without 025: the four new round 2 tests and the refund test | 5 fail |
| Without 026: the statement test | fails, 75.00 becomes 125.00 |
| Statement issued before 026, then 026 applied | frozen at its figure, marked `upgrade` |
| Privileges | `ldc_app_runtime` still executes only `command`; nobody can update or delete `statement_snapshot`; `ldc_finance_owner` can only select and insert |
| Non-database tests, `ruff check`, `ruff format --check` | 53 passed, clean |
| Package A live browser tests (disposable FastAPI and PostgreSQL, clean database) | 11 passed |
| Frontend: eslint on the Budget page, `node --test` budget math, `vite build` | clean, 3 passed, built |

Database version: these runs used **PostgreSQL 16.15**, the version available in this workspace (the browser spec's title says 17.12, but the server here was 16.15). The 17.12 run is for the next independent verification.

Test changes, so the reviewer can check them: `test_refunds_need_reconciled_money` now also refuses verified-but-unreconciled money and payouts after newer evidence; `test_refund_review_decision_and_partial_payouts` records the reconciliation before the decision (one added step, no assertion removed); the budget tests send `expected_revisions`. The finance fixture adds a far-future synthetic academic year 906 (fee race only) and student 157's seat 3224 with no deadline. No test was removed or skipped, and Package A tests are unchanged.

Shared files touched in round 2 (please confirm, Amine): `backend/tests/run_native_postgres.py` (schedule by migration number, timeout; your 032/033 options and acceptance fixture kept) and `backend/tests/run_isolated_postgres.py` (inventory lists 025 and 026 beside your 033 and 034).

### Needs other owners (not changed by finance)

- **E-A14** (C, Shared): finance emits `waiver.decided`, `refund_review.opened`, `refund.decided`, `refund.executed` and `ledger.posted`, while `backend/app/shared/events.py` names `waiver.approved`, and the worker has no finance consumer. The names and the consumer must be agreed with C and Shared before notifications are delivered.
- **E-A15** (frontend owners): the treasurer screens in `frontend/src/admin/` and the routes in `frontend/src/App.jsx` are prototypes with in-memory data. They are outside the finance folders, so they were not changed. Proposal: label them "Prototype, not connected" or hide them until each is connected to the finance API (which now has every operation they need).
- **E-A02 / E-A08** (B): the actual hold-confirm and expiry transitions and B's expiry call into finance.
- **E-A07** (D): attachment and retrieval permissions for finance proofs.
- **E-S01** (governance, Amine): may the president both authorize a refund and approve its posting? Until confirmed, this overlap is not treated as verified.
- **E-A17 detail reads** (A with E): the approved scope for reading receipts, obligations and person debts. Until then they keep the generic finance guard.
- **E-S03** (E with Shared operations): representative report size, timing and workbook-reader limits.
- **Arabic PDF text** (team decision): embedding a font file is a new asset; until then non-Latin text in the PDF is written as `<U+XXXX>` codes and kept exactly in XLSX.
- **Release** (Amine): use the `--include-all` procedure in rounds 3 to 5 (nine files, 021–029) with Supabase CLI pinned to 2.122.1, after a dry run on a disposable copy. CLI 3.6.0 selected none of the missing files in Amine's check.
- **Migration numbers** (team): 029 was the last number reserved for finance. Any further finance migration needs a number agreed with the team first.
- **E-A08 `source_version` as-of** (E, schema change): the evidence version still counts evidence after the evaluation instant. A dated count needs a time column on refund portions, so it waits for a schema decision.

## Audit round 3 · Second independent verification of PR 70

Amine verified PR 70 again (head `a0dd297`, proposed merge `0743776`) on **PostgreSQL 17.12** and answered **BLOCK**. All 217 tests passed and the six round 2 blockers passed their original checks, including the migration-history rehearsal with Supabase CLI 2.122.1. Two refund defects found outside the suite still block the merge. This round fixes both in one new migration, **027** (`20261220002700_finance_audit_round3_refund_authority_balances.sql`), inside the reserved range 021–029. Migrations 001–026 and 030–034 are byte-for-byte unchanged. 027 adds no table, policy, grant or lock: it replaces five finance functions and adds three read-only helpers.

### The two blockers

| # | Defect found by the verification | Correction (027) | Regression test | Without 027 |
| --- | --- | --- | --- | --- |
| 1 | **E-A06 / D039** a stale authorization stranded the whole refund amount. After newer verification and reconciliation, the old decision correctly could not pay (`unreconciled_funds`), but a fresh decision for the same 800.00 got `refund_exceeded`, because the cap subtracted every past authorization (`authorized_on`, 017) | New `decision_current(decision, portion)`: an authorization stays usable only while the reconciliation the portion stands on is the one in force when it was decided (same rule as payout in 025). New `committed_on(portion)`: money already paid back, plus the unpaid part of decisions that are still usable. The unpaid part of an unusable decision is **released**. New `released_by(decision)` shows how much. `decide_refund` now caps on `committed_on`, and before the new decision it writes one audit event `finance.refund.authority_released` for each earlier decision whose unpaid authority it releases. Old decisions, their amounts and executions are never changed. Evidence times are server clock times and the basis only moves forward, so a released decision can never become usable again: it cannot pay, and its amount cannot be counted twice. The review view adds `committed` and `available` per portion, `current` and `released` per decision, and the status `reauthorization_needed`. | `test_audit_round3_refund_authority_balances.py::test_stale_full_authority_can_be_authorized_again` (full 100.00 stranded, two fresh decisions race and exactly one wins, release audited once, fresh decision paid, old one still blocked, nothing more authorizable) and `::test_stale_partial_authority_releases_only_the_unpaid_part` (40.00 paid, 60.00 released, 61.00 refused, 60.00 authorized and paid) | fresh decision: `409 refund_exceeded` |
| 2 | **E-A05 / BR-FIN-001/004/007** returned money still counted against the balance. After one of two 50.00 receipts was paid back and its verification rejected, coverage and the Package A bridge correctly said 50.00 was still due, but the obligation showed 0.00 outstanding, a new 50.00 payment got `obligation_exceeded`, and a 50.00 waiver got `relief_exceeded`, because those used gross allocations (015/016, 017, 023) | `allocated_to(obligation)` now counts each live allocation minus what was paid back from that same allocation (the same netting as coverage in 025). It is the single amount behind the obligation balance, the payment allocation limit, the allocation-correction limit and both waiver limits, so they all agree with coverage. A receipt's own limit (`allocated_from`) stays gross, so returned money can never be allocated again. The obligation view keeps `allocated` as the gross history and adds `returned`; `outstanding` is net. The student's own view shows `returned` too. | `::test_returned_dues_can_be_paid_or_waived_again`, through **Package A's real approval and 020 bridge**: student 166 applies, the board approves (real assessment), two 50.00 receipts make dues satisfied, one is reconciled, refunded and its verification rejected; membership stays active with dues unsatisfied; staff and student views show 50.00 returned and 50.00 outstanding; reusing the returned receipt gives `receipt_exceeded` and 60.00 gives `obligation_exceeded`; a 50.00 waiver proposal is accepted (then rejected); a new 50.00 payment is accepted and verified, and Package A reports dues satisfied again; after that, 1.00 more relief or payment is refused | outstanding `0.00`, payment `409 obligation_exceeded`, waiver `409 relief_exceeded` |

### Decisions made before 025 (legacy authorizations)

A decision recorded before 025 has no treasury reconciliation basis, so it cannot pay after 025, and until 027 its unpaid part was stranded too. With 027 it follows the same rule: what it already paid stays counted, and its unpaid part is released. Rehearsal on a disposable database built at the step 4 commit (`8c8d771`, migrations through 024 with 030–034), using that commit's own refund tests to create three old decisions (600.00 paid, 500.00 paid, and 200.00 with only 150.00 paid), then 025, 026 and 027 applied:

- The two fully paid decisions keep their amounts and release nothing. The partly paid one releases exactly 50.00. The portion's committed authority goes from 800.00 to 750.00, so 50.00 becomes available.
- Through the API: the old decision's payout is refused (`unreconciled_funds`). After a new reconciliation, a fresh decision for 51.00 is refused (`refund_exceeded`), and one for 50.00 is authorized and paid. The portion ends at 800.00 returned of 800.00, and the old decision is unchanged.

### Migration-history procedure (Supabase CLI **2.122.1**, pinned)

The procedure from round 2 is unchanged, now with **seven** pending files, 021–027. It was rehearsed again on a disposable database with history 001–020 and 030–034 (25 versions, all synthetic fixtures loaded):

1. `supabase --version` must print **2.122.1**. Amine found that CLI **3.6.0** listed the missing files but its dry runs said "up to date" and selected none, even with `--include-all`. So the rollout uses 2.122.1, or a newer CLI only after the same rehearsal has passed with it.
2. `supabase migration list --db-url <copy>`: 021–027 are local only.
3. `supabase db push --db-url <copy> --dry-run` refuses with `DbPushMissingRemoteError` and lists exactly 021–027.
4. `supabase db push --db-url <copy> --dry-run --include-all` prints "Would push these migrations" with exactly the seven files 021–027 in order, no seeds and no roles. **Check all seven names before going on.**
5. `supabase db push --db-url <copy> --include-all` applies them in order. History then has 32 versions on both sides, and a new dry run says "Remote database is up to date".
6. Run the complete suite on that copy: 220 passed.
7. Only after Amine approves: repeat on the real project with the same pinned CLI, reading the dry-run list before answering the prompt.

### Round 3 results (PostgreSQL 16.15 in this workspace; Amine's runs use 17.12)

| Check | Result |
| --- | --- |
| Complete backend, fresh replay 001–027, 030–034 | 220 passed |
| Populated upgrades `--upgrade-from` 13, 19, 20, 30, 31, 32, 33 | 220 passed each |
| Supabase CLI 2.122.1 history path (history through 034, then `--include-all` 021–027) | 7 files applied, 32 versions, empty final plan, 220 passed |
| Without 027: the three new tests | 3 fail. Amine's exact codes reproduce: `refund_exceeded`, outstanding `0.00`, `obligation_exceeded`, `relief_exceeded` |
| Legacy decisions from before 025, then 025–027 | unpaid part released, paid amounts kept, fresh decision limited to the released amount (above) |
| Privileges | `ldc_app_runtime` still executes only `command`; the three new helpers belong to `ldc_finance_owner` and are not executable by the runtime |
| Non-database tests, `ruff check`, `ruff format --check` | 53 passed, clean |

Every round 1 and round 2 correction is kept: the earlier tests all still pass unchanged. Test changes in round 3: one new test file with the three tests above. The finance fixture adds finance-only students 161–163 (approved terms 1361–1363) and student 166 (verified, not a member, used for the real Package A approval). No test was removed or skipped, and no Package A test was changed.

Shared file touched (please confirm, Amine): `backend/tests/run_isolated_postgres.py`, whose inventory now lists 027 after 026. One line.

## Audit round 4 · Third independent verification of PR 70

Amine verified PR 70 a third time (head `597054c`, proposed merge `b64ff5a`) on **PostgreSQL 17.12** and answered **BLOCK** with one new finding. Both round 3 blockers were resolved, and all 220 tests passed on 17.12. Migration 027 made a replacement refund possible but left the completed case open, so coverage stayed on hold. This round fixes that in one new migration, **028** (`20261220002800_finance_audit_round4_refund_case_closure.sql`), inside the reserved range 021–029. Migrations 001–027 and 030–034 are byte-for-byte unchanged. 028 adds no table, policy, grant or lock: it replaces `review_open_at` and the review view, and adds one read-only helper.

### The blocker

| Defect found by the verification | Correction (028) | Regression test | Without 028 |
| --- | --- | --- | --- |
| **E-A06 / E-A08** a refund paid in full through a replacement authorization stayed `open = true`. In the reviewer's case, 20.00 of a 50.00 decision was paid, newer evidence released 30.00, and a fresh decision paid it. `review_open_at` (023) compared every share **ever** authorized (80.00) with the amount paid (50.00), so the case never closed. Coverage (025) holds while a case is open, so it stayed `unavailable` even after a fresh payment settled the dues, and Package A reported `dues_satisfied = null` | New `unusable_since(decision, portion)`: the instant an authorization stopped being usable. That is the first newer verification of the receipt or newer `allocated` reconciliation naming the allocation, or the decision's own time for a decision made before 025, which never had a basis. It is NULL while the decision is usable (same rule as 027's `decision_current`). `review_open_at(review, at)` now says a case is open while it is undecided, or while some authorization has an unpaid share that **no newer decision has replaced**. An unusable share is replaced by any decision on the case made after it became unusable: a fresh authorization or a decline. So a case **waiting for reauthorization stays open**, and a fully paid replacement **closes** it. Only decisions, payouts and evidence dated at or before the instant count, so answers for past instants do not change. The review status agrees: a case closed by a decline after stale authority reads `declined` (or `paid` if something was already paid back). | `test_audit_round4_refund_case_closure.py::test_a_replaced_refund_closes_its_case_and_settlement_restores_coverage`, through **Package A's real approval and 020 bridge** (student 167): two 50.00 receipts make dues satisfied; 20.00 of a 50.00 refund is paid; newer evidence leaves the case `reauthorization_needed` and **open**, coverage `unavailable`, Package A `dues_satisfied = null`; the replacement pays 30.00 and the case is `paid` and **closed**, with both decisions and payouts kept; coverage reports 50.00 returned and 50.00 outstanding (`unsatisfied`), and Package A says `false`; a fresh verified 50.00 payment gives `satisfied` and Package A says **`true`**. Also `::test_a_decline_after_stale_authority_closes_the_case` (student 163): a decline after stale authority closes the case unpaid, and coverage is satisfied again. | `paid` with `open = true`; the decline case stays open |

### Decisions made before 025 and past instants

Rehearsed on a disposable database built at the step 4 commit (`8c8d771`, migrations through 024 with 030–034). That commit's own finance suite (31 tests) created the old refund cases, including a 200.00 decision with only 150.00 paid. Then 025, 026, 027 and 028 were applied:

- **History is unchanged.** `review_open_at` was evaluated for every case at 23 instants (before opening, at opening, at and just after every decision, at every payout, and with no limit) before the upgrade and again after 028. All 23 answers were identical.
- **The legacy case through the API:** after the upgrade it reads `reauthorization_needed` and open, and the old decision's payout is refused (`unreconciled_funds`). After a new reconciliation it is still open. A fresh decision for the released 50.00 is authorized and paid, and the case is `paid` and closed, with `available` 0.00 and the old 200.00 decision kept. Evaluated just before the replacement decision, the case is still open; evaluated afterwards it is closed. All earlier instants keep their old answers.

### Migration-history procedure (Supabase CLI **2.122.1**, pinned)

Unchanged from round 3, now with **eight** pending files, 021–028. On a disposable database with history 001–020 and 030–034 (25 versions), the default dry run refuses with `DbPushMissingRemoteError` and lists 021–028. `--include-all --dry-run` lists exactly those eight files in order, with no seeds and no roles: **check all eight names**. The push applies them, history then has **33** versions on both sides, the final dry run is empty, and the complete suite passes on that database (results below). The real project still waits for Amine's approval and uses the same pinned CLI.

### Round 4 results (PostgreSQL 16.15 in this workspace; Amine's runs use 17.12)

| Check | Result |
| --- | --- |
| Complete backend, fresh replay 001–028, 030–034 | 222 passed |
| Populated upgrades `--upgrade-from` 13, 19, 20, 30, 31, 32, 33 | 222 passed each. In one of five runs of the `--upgrade-from 20` path, two shared worker tests failed (`test_shared_services.py::test_concurrent_idempotency_and_claiming` and `test_cross_package_integration.py::test_cross_package_shared_delivery_suppresses_unusable_institutional_recipient`): one job was claimed twice, and a delivery was sent instead of suppressed. Both are job-timing checks in shared code that finance does not touch. The other four runs of that path, and every other run, passed all 222. Reported for Amine; not changed. |
| Supabase CLI 2.122.1 history path (history through 034, then `--include-all` 021–028) | 8 files applied, 33 versions, empty final plan, 222 passed |
| Without 028: the two new tests | 2 fail (`paid` with `open = true`; the declined case stays open) |
| Legacy decisions from before 025, then 025–028 | past answers identical at 23 instants; the legacy case closes after its replacement is paid |
| Privileges | `ldc_app_runtime` still executes only `command`; `unusable_since` belongs to `ldc_finance_owner` and is not executable by the runtime |
| Non-database tests, `ruff check`, `ruff format --check` | 53 passed, clean |

Every earlier correction is kept, and all earlier tests pass unchanged. Test changes in round 4: one new test file with the two tests above, and fixture student 167 (verified, not a member, used for the real Package A approval). No test was removed or skipped, and no Package A test was changed.

Shared file touched (please confirm, Amine): `backend/tests/run_isolated_postgres.py`, whose inventory now lists 028 after 027. One line.

## Audit round 5 · Fourth independent verification of PR 70 (consolidated refund lifecycle)

Amine verified PR 70 a fourth time (head `a5f9e85`, proposed merge `c228eb5`) on **PostgreSQL 17.12**: the round 4 scenario passed end to end, and all 222 tests passed. Two adjacent cases still failed, and he asked for one consolidated refund lifecycle instead of more case-by-case fixes. Migration **029** (`20261220002900_finance_audit_round5_refund_lifecycle.sql`) is the **last number in the reserved range 021–029**. Any further migration needs a number agreed with the team first. Migrations 001–028 and 030–034 are byte-for-byte unchanged. 029 adds no table, policy, grant or lock, and changes no decision, share, execution or audit row.

### What was wrong

| Defect found by the verification | Why it happened |
| --- | --- |
| A review with two portions read `paid` with `open = true` while the older portion still needed a new decision | 027/028 computed the status from the **latest** authorization only, but the open flag from **all** shares. The two rules disagreed when a newer decision on a different portion was paid before the older one went stale. |
| A declined pre-025 case reopened after a later verification, and the same query at the decline's own timestamp changed from closed to open | 028's `unusable_since` used the decision time only while no later evidence existed. A later verification moved that instant past the decline, so the decline no longer counted, even for earlier cutoffs. |

### One lifecycle (029)

Every refund answer now comes from the same per-share state at one instant:

1. **Did the authorization ever have a basis?** `refund_basis_at(allocation, at)` is the 025 refund basis evaluated only on facts dated at or before `at`. A decision with no basis at its own decision time (any pre-025 authorization without a recorded reconciliation) is unusable **from its decision time**, whatever evidence comes later. Later evidence can no longer move that point.
2. **When did a usable authorization stop being usable?** `unusable_since(decision, portion)` is the first later verification of the receipt, the first later `allocated` reconciliation naming the allocation, or the first reversal of an allocation its basis examined. It is NULL while the decision is usable. Facts are insert-only and dated by the server clock, so once this instant is reached it never changes.
3. **The state of each authorized share at an instant** (`share_state_at`):
   - **paid:** fully paid back by that instant;
   - **usable:** unpaid and still payable;
   - **resolved:** unusable, and addressed by a later decline or by a later authorization **of the same portion**;
   - **awaiting:** unusable and not yet addressed.
4. **The review at an instant** (`review_state_at`): `under_review` until its first decision; `reauthorization_needed` if any share is awaiting; `authorized` or `partially_paid` if any share is still payable; otherwise `declined` (nothing paid back) or `paid`. **Open** means one of the first four, and **status and open are computed from the same state at the same instant**, so they always agree.
5. **Everyone reads the same rule:** coverage (and so the Package A 020 bridge), the review view's `status` and `open`, the refund cap and released amounts (027's `decision_current`), and payout. `execute_refund` now checks `decision_current` instead of its own copy of the basis test; the 025 decision checks are unchanged.

A decline addresses only shares that were already unusable when it was made. A share that is still payable stays payable, so a decline never silently cancels authority that the payout step would still honor.

### Regression matrix

| Dimension | Where it is tested |
| --- | --- |
| Single portion | round 3 (`test_stale_full_authority…`, `test_stale_partial_authority…`), round 4 (both tests), round 5 `test_evidence_before_authorization…` |
| Multiple portions | round 5 `test_an_older_portion_waiting_for_reauthorization_keeps_the_case_open` (the reviewer's first case); round 2 `test_a_return_reduces_only_its_own_allocation`; round 3 `test_returned_dues…` |
| Full and partial payout | full: round 3 full, round 5 multi-portion; partial: round 3 partial (40/60), round 4 (20/30), round 5 single (30 paid, rest declined) |
| Stale and replacement authorizations, concurrent decisions | round 3 (race: one wins, release audited once), round 4, round 5 multi-portion |
| Evidence after the authorization / before it | after: every stale case; before: round 5 single portion (reconciled, re-verified, authorization refused, reconciled again, then authorized) |
| Current and legacy authorizations | current: all tests; legacy: rehearsal below (no repository test can create a pre-025 decision) |
| Declined cases | round 4 (decline after stale, nothing paid → `declined`), round 5 (decline after 30.00 paid → `paid`, 30.00 owed again), legacy rehearsal |
| Verification after closure | round 5, both tests: the closed case stays closed and the old decision still cannot pay |
| History at earlier instants | round 5, both tests: Package A's 020 bridge is asked about every earlier instant again after each later event (late verification, settlement): the answers never change (`True, None, None, False` then `False, True`) |
| Final settlement and Package A coverage | round 3, round 4 and round 5: Package A's participant contract goes from `null` (case open) to `false` (dues reopened) to **`true`** after a fresh verified payment |

### Legacy rehearsal

On a disposable database built at the step 4 commit (`8c8d771`, migrations through 024 with 030–034), that commit's own finance suite (31 tests) created the old refund cases, including a decision without any reconciliation, paid in part. Then 025–029 were applied:

- **History is unchanged.** `review_open_at` was evaluated for every case at 23 instants before the upgrade and again after 029, and all 23 answers were identical.
- **The reviewer's second case:** the legacy case read `reauthorization_needed` and open. An independent decline closed it (`paid`, because part had been paid back, and `open = false`). A later verification of the receipt then **kept it closed**, and the old decision's payout was still refused (`unreconciled_funds`). The state and open flag at each of the case's six earlier instants were identical before and after that later verification.

### Migration-history procedure (Supabase CLI **2.122.1**, pinned)

Unchanged, now with **nine** pending files, 021–029. On a disposable database with history 001–020 and 030–034 (25 versions), the default dry run refuses with `DbPushMissingRemoteError` and lists 021–029. `--include-all --dry-run` lists exactly those nine in order, with no seeds and no roles: **check all nine names**. The push applies them, history has **34** versions on both sides, the final dry run is empty, and the complete suite passes (results below).

### Round 5 results (PostgreSQL 16.15 in this workspace; Amine's runs use 17.12)

| Check | Result |
| --- | --- |
| Complete backend, fresh replay 001–029, 030–034 | 224 passed |
| Populated upgrades `--upgrade-from` 13, 19, 20, 30, 31, 32, 33 | 224 passed each, first run on every path |
| Supabase CLI 2.122.1 history path (history through 034, then `--include-all` 021–029) | 9 files applied, 34 versions, empty final plan, 224 passed |
| Without 029 | the multi-portion test fails exactly as reported (`paid` with `open = true`). The single-portion test also passes on 028; it guards the evidence-first and decline-after-partial-payout path against future changes |
| Legacy decisions from before 025, then 025–029 | open flags identical at 23 instants; the declined legacy case stays closed after a later verification, with identical earlier answers |
| Privileges | `ldc_app_runtime` still executes only `command`; the new helpers belong to `ldc_finance_owner` and are not executable by the runtime |
| Non-database tests, `ruff check`, `ruff format --check` | 53 passed, clean |

Every earlier correction is kept, and all earlier tests pass unchanged. Test changes in round 5: one new test file with the two tests above, and fixture students 168–169 (verified, not members, used for the real Package A approval). The shared worker timing issue reported in round 4 was reproduced by Amine on unchanged `main` and is tracked separately.

Shared file touched (please confirm, Amine): `backend/tests/run_isolated_postgres.py`, whose inventory now lists 029 after 028. One line.

## Decisions to confirm with the lead

1. Migration versions `001500` and `001600` were taken as the next numbers after `001400`. Rename them if another module reserved them.
2. Permission names: `finance.record` is from FR-FIN-004; `finance.allocate` and `finance.verify` are proposed. All exist only in the synthetic fixture.
3. Payment methods `cash`, `bank_transfer` and `other_manual`; allocation values `effective`/`original` match the existing fixture and `current_actor`.
4. Recorders and allocators may not act on their own payments.
5. Assessment authority: any active signed actor may call `assess_obligation`, because the amount and owner come from authoritative rows. A and B decide when to call it.
6. E2 adds `ldc_service.record_payment_verification` (a shared schema) for the `payment.verified` outbox intent, modelled on the identity helper. The recorder may also verify, as in the existing fixture; only payer self-verification is denied. Confirm whether a separate verifier is required.
7. A/B review of the coverage contract fields. Since audit step 3, coverage is `unavailable` only while a refund case is open at the evaluation instant; corrections count through re-verified replacements.
8. The report filename follows the brief (`013_finance.md`). The team guide names `013E_finance_and_accounting.md`.
9. E3 migration version `001700`.
10. E3 permission names (synthetic fixture only): `finance.validate` is from FR-FIN-007; `finance.waive`, `finance.refund_review` and `finance.refund_execute` are proposed. In the fixture the president also holds `finance.waive`, `finance.record` and `finance.refund_execute`, only to prove self-approval is denied.
11. Value sets chosen where the docs only name the idea: waiver `approved`/`rejected` (as in the existing fixture and `current_actor`); refund `authorized`/`declined`; posting `approved`/`rejected`; review causes `expiry`, `cancellation`, `late_payment`, `other`; movement `income`/`expense` and `original`/`refund`/`reversal`/`replacement` (data dictionary E12).
12. Shared changes: a new `ldc_service.record_finance_event` helper; column SELECT on `ldc_shared.audit_event` (action, subject, actor; only `finance.%` rows) to find who opened a refund review, because `refund_review` has no opener column; column SELECT on B's `ldc_event.seat_reservation` (id, registration, released time).
13. Independence rules: the posting approver must differ from the originator, payer, recorder, verifier and refund beneficiary, but the president may both authorize a refund and approve its posting (a club has one president). Confirm.
14. B integration: `open_refund_review` currently needs `finance.refund_review`. B's expiry operation may need a dedicated authority (FR-FIN-018 says "E via authorized B expiry operation").
15. E4 migration version `001800`.
16. E4 permission names: `finance.read` and `finance.export` are from FR-FIN-014/015; `finance.budget` (`manage`/`budget`) is proposed.
17. D's media values `purpose = 'finance_proof'` and `clearance = 'cleared'` are assumed; module D should confirm them. Shared change: column SELECT on `ldc_content.media_asset` (id, purpose, clearance, withdrawal and deletion times) and on `ldc_event.event(event_id)`.
18. A plan is stored as `active` when created; there is no plan approval workflow yet.
19. Exports are rendered on demand from the frozen statement; no file is stored (`artifact` stays empty), so a download can never show newer data than the statement.
20. A budgeted expense is corrected by reversal plus a new submission (no replacement amount).
21. Shared frontend change: `authService.js` exports `financeApi` beside `identityApi`, using the same API base URL setting.

## Remaining for later milestones

- Not in E4: the public summary (FR-FIN-016); income submissions other than receipts; a posting list endpoint for a "recent transactions" panel; screens for the treasurer to create plans, expenses and exports (the API exists); a plan approval workflow; export retention.
- Not in E3: expense and non-receipt income submissions with proof through D's media service (FR-FIN-005); review deadlines, missing-evidence pauses and escalation (FR-FIN-018 needs the RE70 history relation or an approved standing change); receipt-only returns (E32–E34); refund-review closure that would make coverage available again; C notification delivery (only outbox intents are written).
- From E1/E2: reconciliation holds (E28/E29) and allocation corrections with independent redistribution (D037); Q41 rounding and Q50 unmatched returns stay gated.
