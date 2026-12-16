# Transactions and concurrency

Use short, explicitly bounded transactions. Begin review with Read Committed plus stable aggregate guards for authoritative writes, followed by a fresh state read after acquiring the guard. Serializable is a candidate for commands needing multi-source invariant protection. Validate the selected strategy with two independent sessions on the actual engine. On a serialization failure or deadlock, retry the full command with a stable operation identity and current authorization. Report bounded failure and re-read outcome when maximum retries are reached. [Transaction isolation](https://www.postgresql.org/docs/17/transaction-iso.html) · [Row locking](https://www.postgresql.org/docs/17/explicit-locking.html)

Propose lock acquisition in a documented global order for each interacting family. Begin with affected relationship roots that always exist, guard by immutable keys and sort identical root kinds by key. An A/E or B/E operation must never invert the common order when competing with another route, including background work. Where a guard for a nonexistent row is required, lock a stable parent or use a reviewed scope guard. Test deadlocks and retries. Avoid a design that locks only an absent row or counts under two unrelated locks.

| MLD boundary | Serialization point | Protected checks and atomic writes | Retry, failure or side effects |
| --- | --- | --- | --- |
| TX-01 | Stable student row plus confirmed comparison-class guard. | Verify external equivalence edition and dates under lock. Record original evidence, review and period change together. | Conflicting activation fails or is routed to review. Publish committed evidence only. |
| TX-02 | Stable student and target year scope, then reviewed decision, annual membership and financial obligation. | Check final request and window. Recheck board authority. Create or reuse permanent number, exactly one term and one new charge where applicable, plus an outbox intent. | Duplicate approval produces the same result. A failed obligation creation rolls back the term. |
| TX-03 | Stable singleton club guard, current grant, mandate and succession response. | Verify exact nominee, dates, standing and fresh assurance. Enforce no overlap and preserve failed or suspended authority evidence. | No successor if invalid. After a lost response reconcile committed transition before retry. |
| TX-04 | Event aggregate, student/event attempt and applicable booking records. | Recheck active terms, last seat and eligible FIFO order before allocating. Record seat, correct-paid obligation if needed and intent in one commit. | One live claim per event/person. A provider or worker cannot take an eligible waiter's place. |
| TX-05 | Event/hold plus affected obligation/receipt state in common lock order. | Fresh decisive clock and verified exact coverage. Equality expires. Atomically release once and create required refund review and eligible promotion effect. Confirm only when timely and still eligible. | Ordinary retries cannot switch expiry into confirmation. Late evidence reconciles under review. |
| TX-06 | Same event, booking and affected original money guards as TX-04 and TX-05. | Validate actor and cutoff, preserve terms, stop relevant inventory and tickets and freeze financial review origin and notification work. | Cancel once. Whole-event closure fences workers. Queued notices recheck eligibility of the intended action. |
| TX-07 | Confirmed registration and original attendance. | Check issue/redemption/attendance or authorized correction. Serialize effective certificate per attendance. Consume feedback eligibility and insert detached content atomically. | One original admission and one feedback response. Never use shared audit correlation for detached content. |
| TX-08 | Announcement or content item, exact edition, approved schedule and trusted release snapshot. | Evaluate publisher and pinned content. Freeze every audience match and delivery intent or abandon obsolete work. Verify related object eligibility and publish scope. | For consistent membership/role inputs across owners, use an explicitly consistent transaction snapshot with a validated authorization/freshness guard. Test racing revoke, withdrawal and release. |
| TX-09 | Affected receipt and obligation roots, original allocations and review ceilings. | Validate treasury reconciliation, distinct approver and fund partitions. Preserve accepted adjustment and new verification evidence. Keep applicable return review unique. | Disputed covered rights trigger review. Unknown unmatched-return authority blocks payout. |
| TX-10 | Receipt and affected allocations, review/decision, actual execution, then movement and ledger keys, using shared order with TX-09. | Reserve and consume authorized portions under one guard. Record confirmed execution separately from posting. Require independent posting and recognize once. | Uncertain external cash movement remains in review. Use protected references and reconciliation; never issue a second payout solely from timeout. |
| TX-11 | Affected financial movement, annual/category/event roots and selected budget revisions in stable order. | Recheck split, each applicable limit and overrun. Reserve once on cleared submission, convert once on posting or release on rejection. Link reversals to their immutable original. | Concurrent drafts cannot each spend the same remaining budget. Unknown residual policy remains gated. |
| TX-12 | Affected consent grant, asset versions and release/use scope. | Record scope-specific withdrawal and fence affected delivery. Schedule authorized reference review and external cleanup with durable evidence. | Ordinary file delete is external. Retain uncertainty and validate originals, derivatives and affected authorities. |
| TX-13 | Stable account and privacy case, affected dispositions and active hold scope. | Fence access, record authorized action by purpose and coordinate service revocation, cleanup and restore suppression. | Recheck approved purposes/holds before irreversible action. Retry does not restore access or discard earlier evidence. |
| TX-14 | Authorized statement creation and an explicit consistent posting cutoff/snapshot. | Freeze authorized statement context and distinct posting selection. Export requests carry separate outcomes. Recheck private delivery at use. | Failed rendering leaves an outcome and preserves the prior statement. Reconcile version and format. |
| TX-15 | Authorized conversation and message/order scope; each inbound source occurrence. | Check verified references, thread access and deduplication. Persist ordered messages, attempts and same-thread personal progress. | Ambiguous links remain in restricted review. Provider success, failure and uncertain outcomes stay distinct. |

## External effects and recovery

A domain command records its authoritative decision and outbox intent in the same commit. Storage, email and external payout may be reconciled asynchronously. Use provider-specific correlation only once verified, persist the current attempt or lease generation and disallow stale finalization. Independent jobs may support skip-locked claiming after provider validation. Domain-level FIFO must use its original queue order and the event guard. No external call is assumed to share the PostgreSQL transaction.


## Shared lock ordering for the proposal

Before a multi-module mutation, discover affected roots with a read. Acquire applicable locks in the same global rank order across every command, sorting stable IDs within each rank. Proposed order is club/configuration, event, identity/account and grant, editorial item/conversation/consent scope, financial receipt and obligation, movement and budget, then dependent execution/decision/work rows. This is a design for review. Verify each authorization and root after acquisition. If the affected set changes, rollback and retry from discovery. Remove lock inversions found by the concurrency fixture. Do not require locks for unrelated domains. For authorization that could change during work, preserve tested conflict coordination through the same effective account or role root when appropriate.

## Operation-to-relation handoff

Each route uses the common ordering above and its MLD transaction contract, including decisive authority and fresh clock, idempotent effect, retry or rollback and reconciliation of uncertain external callbacks.

| Command | Atomic boundary | Physical relation IDs | Scope and failure evidence |
| --- | --- | --- | --- |
| Membership approval | TX-02 | A03 A08 A09 A10 A11 A12 E01 I01 | Board authorizes one pending attempt. Response retry reuses resulting term and fee. |
| Annual dues creation | TX-02 | E01 E02 A12 I01 | Apply the approved annual edition, unique source. Roll back with failed term or notice intent. |
| Role assignment and revocation | TX-03 | A01 A13 A14 A15 A16 A24 S02 | Current grantor and role scope. Retain approved grant and revoked history. Deny old/grantless operator. |
| Presidential succession | TX-03 | A15 A16 A17 A18 A24 S02 | Exact nominee, standing and assurance. Conflicting requests cannot overlap. Record failure. |
| Event registration | TX-04 | B01 B06 B08 B09 B10 E01 | Same applicant and event, approved settings and eligible capacity. A replay adds no duplicate attempt effect. |
| Final seat | TX-04 | B01 B08 B09 B10 E01 | Event guard and eligible FIFO prevent two seats. No charge on failed allocation. |
| Waiting-list promotion | TX-04 TX-05 | B08 B09 B10 I01 | Choose earliest eligible waiter under protected scope. Preserve skipped order and original quote. |
| Payment verification | TX-05 | E01 E03 E04 E05 RE12 B09 | Check original receipts and explicit verified portions. Increment coverage once; reject exact-cutoff confirmation. |
| Reservation confirmation | TX-05 | B08 B09 B11 E01 E05 E07 I01 | Require timely full approved coverage under guard. At most one valid credential. No inferred ledger effect. |
| Reservation expiry | TX-05 | B08 B09 B10 E08 E09 I01 | Recheck actual funds and time, release once, create review and promotion intent as applicable. |
| Refund review creation | TX-05 TX-09 | E08 E09 E28 E29 E31 | Reviewable reason and original money only. Reconcile late evidence under original case. |
| Refund execution recording | TX-10 | E09 E10 E11 RE25 RE69 I01 | Consume exact amount within approved residual. Verify distinct authorized actor and ambiguous provider effects. |
| Accounting posting | TX-10 TX-11 | E12 E15 E16 E17 E30 | Require independent approval and immutable source. Prevent duplicate recognition or reversal. |
| Budget commitment creation | TX-11 | E18 E19 E20 E21 E22 E23 RE68 | Verify compatible parent, all limits and approved shares. Reserve scoped capacity once. |
| Commitment conversion | TX-11 | E16 E21 E22 E23 E30 | Recheck on posting. Release or convert with attribution exactly once. |
| Announcement publication | TX-08 | C02 C04 C05 RC11 RC12 RC13 I01 | Freeze union and record original match. Check current release authority, edition and assets. Invalidate stale work. |
| CMS release | TX-08 | D03 D05 D16 RD09 D07 I01 | Pin chosen locale versions, validate consent and actor, reapprove replacement. Plan retries around actual release state. |
| Feedback eligibility | TX-07 | B12 B14 B16 | Atomic consumption and detached content. No linked author evidence. Concurrent retry denied or safely recognized without correlation. |
| Consent withdrawal | TX-12 | D07 D09 D10 D11 D12 S04 I01 | Individual grant, all affected uses and derivatives, durable reconciliation and protected evidence. Never widen prior access. |

See [scenario validation](scenario_validation.md) and [later acceptance fixtures](validation_plan.md).
