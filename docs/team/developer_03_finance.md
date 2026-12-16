# Developer 03 · Finance and accounting

Own assessed obligations, receipt and approval evidence, financial effects, budgets and reporting. Start by supplying narrow A/B coverage contracts. Work with synthetic DZD values and reviewed actor fixtures.

## Functional requirements and approved rules

- Implement FR-FIN-001–018 and BR-FIN-001–008. Annual dues and reserved event quotes create one obligation per eligible source. A receipt is independently recorded, reconciled, allocated, verified and, with independent presidential approval, posted. Multiple installments may satisfy an obligation. One receipt can be divided among the same student's obligations. D037 allows no allocations at intake. Require proof and bound distinct effective portions by available funds.
- For operational coverage, count effective allocations verified by treasury plus approved waivers. Pending or rejected relief contributes zero. Approval of posting is a separate decision. A and B make their own eligibility/confirmation decisions. Preserve verified-versus-posting discrepancies for Q49 review, with no automatic entitlement reversal.
- D036/D038/D043 require exact DZD, half-even calculated shares and deterministic residual assignment by eligible error, explicit order and stable ID. Recompute after assigning each cent and reject infeasible bounds. Distinguish recognized posted effects, reserved commitments, budgets and operational balances. Annual allocations contain categories, with possible event subdivisions and concurrent categories per event. Split expenses exactly, serialize applicable limits, approve each overrun explicitly and convert each commitment to spend once.
- D028/D037/D039/D044 preserve reason, original receipt/allocations, reconciliation, authority and independent posting. Use distinct review, decision, execution and posted effects. Treasury reconciles, an independent president rules and a distinct authorized executor handles any approved payout. An expiry or club cancellation opens review only. Receipt-only returns require the three dedicated relations and original receipt evidence. Keep payout gated.
- D041/D042 preserve protected financial evidence and historical attribution. Official reports use recognized posted effects only and scoped evidence. Keep optional public summaries, export delivery and live operations behind their gates.

## Database ownership and guarded operations

Own `ldc_finance`. Use E01–E07/E28–E29 for obligation, fee, receipt, allocations, verification, waiver and reconciliation/hold. E08–E11/E31 preserve allocation refund history and origins, E32–E34 preserve receipt-only returns. E12–E17 are movement, evidence, independent disposition, posting and correction. E18–E25/E30 cover budget layers, revisions, commitments and spending. E26–E27 are statements and exports. Use adopted amendment keys and role-aware constraints. Shared I08 links export jobs. D07 owns asset lifecycles. E owns evidence association and access purpose.

Implement source-idempotent assessment and current coverage, receipt and allocation intake, authorized verification and relief, refund review initiation, independent posting and immutable correction, serialized budget revisions and commitments and repeatable scoped reports. Protect balances, maker/checker/beneficiary roles and all affected sources in a single transaction. Reject unsupported payouts and critical approval until approved. Use shared audit and reference-only events.

## Proposed API and authorization contract

| Proposed v1 route | Request and response | Authority |
| --- | --- | --- |
| `GET /api/v1/me/financial-obligations` | Window and scoped source → obligation amount, remaining amount and coverage state | Owner sees own authorized facts and receipts only |
| `POST /api/v1/finance/receipts` and `POST /api/v1/finance/receipts/{id}/verifications` | Payer/source refs, exact DZD string and evidence, or checked version and finding → receipt/verification ref and outcome | Scoped recorder and current treasury verifier respectively |
| `POST /api/v1/finance/obligations/{id}/waiver-proposals` and `POST /api/v1/finance/waiver-proposals/{id}/decisions` | Amount and basis, or reviewed version and decision → versioned relief references | Treasury proposes. Independently authorized president rules with required assurance. |
| `POST /api/v1/finance/movements` and `POST /api/v1/finance/movements/{id}/posting-decisions` | Direction, classification, splits and evidence, or reviewed version and finding → movement and decision refs | Scoped staff submits. Independent president decides. Ledger posting derives from authorized decision. |
| `GET /api/v1/finance/refund-reviews` | Scope and cursor → permitted review status slice and next action | Scoped treasury/review authority or a dedicated own-case projection |
| `POST /api/v1/finance/budgets/{id}/revisions` | Expected version, affected scope, limit and reason → versioned limits | Currently authorized finance authority under approved rules |
| `GET /api/v1/finance/statements` and `POST /api/v1/finance/statements/{id}/exports` | Period/scope, or approved PDF/XLSX request → snapshot or queued artifact status | Scoped finance users with proof and artifact access evaluated independently |

Routes are proposals. Gate critical actions centrally under Q27. Validate money as strings and use consistent decimal serialization. Avoid API routes for arbitrary obligation creation, refunds driven by notice messages or direct edits to the ledger.

## Interfaces, milestones and acceptance

Accept source-linked requests from A/B and supply narrowly scoped coverage at a versioned instant. Accept a B expiry/cancellation reference and affected amounts to open a review under coordinated locks. Notify C with references after commit. Expose sponsor value only through explicitly approved D projection. Reuse shared time, audit, actor, maker independence, idempotency, outbox, job and proof services.

1. Implement source assessment and coverage with A/B. Verify independent dues/seat semantics, partial sums, pending waiver excluded, duplicate retry, same-payer conservation and rollback.
2. Implement receipt verification, relief, discrepancy evidence and one refund review per applicable origin. Test concurrent allocations, late evidence, proof ACLs, independent actor checks and denied payout.
3. Implement posting, commitment/budget and correction primitives, then reports and synthetic exports. Verify exact residual reconciliation, nested limit races, maker overlap, immutable totals, UTC/Algiers reporting boundaries and scoped document denial.

Acceptance requires AT-FIN traceability, a shared funding/expiry race test, correction and audit preservation and a reconciled synthetic statement. Preserve Q16 absent-predicate authority, Q27 assurance, Q40–Q41 reporting and operating parameters, Q49 discrepancies and Q50/Q52 payout controls. Q31/Q33 and upload prerequisites apply to evidence. Source references are the [requirements](../requirements/functional_requirements.md), [approved decisions](../decisions/decision_register.md), [physical catalog](../database/physical/table_catalog.md) and [006B amendments](../database/physical/006b_approved_amendments.md).

## Files and delivery

Own proposed `backend/app/modules/finance/` and `backend/tests/modules/finance/`. Coordinate SQL versions, shared currency and worker contracts, A/B coverage, D proof access and C notification events. Use `feature/ldc-finance`. Deliver `reports/013_finance.md` with reconciled synthetic examples, guard and concurrency evidence and remaining monetary gates. Follow the [team plan](integration_plan.md) and [conventions](backend_conventions.md).
