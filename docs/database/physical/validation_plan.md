# Physical verification and later acceptance

These tests define the intended evidence for the later migration, policy and integration stages. The physical-design assessment is documented separately in the [report](../../../reports/005_physical_database_model.md).

| Test | Set up and exercise | Required outcome | Gate |
| --- | --- | --- | --- |
| PHY-01 | Clean replay and upgrade using isolated historical fixtures. Attempt duplicate, missing and mismatched keys. | Typed constraints, stable seed and replay, no orphan and documented recovery. | 006 |
| PHY-02 | Submit overprecision, nonfinite values, exact half-even ties and month-boundary postings. | Reject invalid input before coercion. Exact amounts and replay of frozen period and statement. | 006, Q41 |
| PHY-03 | Compete for equivalent temporal identifiers, two annual approvals and two successor installations. | No overlap or duplicate term, no orphan assessment, preserved authorized evidence. | 006–007, Q01/Q05/Q46 |
| PHY-04 | Race last seat, eligible FIFO and payment completion exactly at expiry. | One live claim and review where required. No late revival or alternative FIFO ordering. | 006–011 |
| PHY-05 | Consume feedback concurrently, revoke proof and search for metadata-to-participant correlations. | One use and detached content, independently valid proof lifecycle, minimized logs. | 006–007, Q21 |
| PHY-06 | Race a partial refund, alternate allocation, double posting and expense using common budget scope. | Exact conserving results, bounded authorization and independent approval with immutable postings. | 006–011, Q41/Q50 |
| PHY-07 | Replace scheduled content, change original audience and ingest ambiguous replies. | No outdated publication, new reader checked against original and current right, uncertainty routed to review. | 006–007, Q24 |
| PHY-08 | Reused connection, other-user resource and revoked actor. Seek restricted and withdrawn files via every delivery path. | Fresh scoped authorization, no stale context, no unapproved exposure or derivative delivery. | 007, Q26/Q28/Q37 |
| PHY-09 | Restore relational state, object versions and uncertain effects into isolation. | Restore no revoked access. Reconcile copies and pending effects. Record actual loss and elapsed recovery. | 007–011, Q31/Q33/Q34–Q37 |
| PHY-10 | Review query plans, rollback and retry under representative concurrency. | Workload and safety measurements with justified indexes. No deadlock that produces duplicate effects. | 006–011, Q39 |

Inventory the relevant environment, approved configuration and fixture version. Add assertions for rollback, policies and cross-user denial. Runtime execution and production readiness remain later verification gates.
