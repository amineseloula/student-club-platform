# Migration and recovery design

```mermaid
flowchart LR
    VerifyEnvironment --> DefineDomains
    DefineDomains --> CreateKeyedTables
    CreateKeyedTables --> ValidateReferences
    ValidateReferences --> ReviewConstraints
    ReviewConstraints --> LoadApprovedReferences
    LoadApprovedReferences --> VerifyReplay
    VerifyReplay --> TestPolicies
```

| Stage | Migration design | Review evidence |
| --- | --- | --- |
| Environment | Confirm project identity, engine and features, migration ownership, temporary connection and isolation. | Wrong-environment prevention and controlled recovery checkpoint. |
| Types and tables | Create typed tables with stable PK and alternate keys first. Keep required logical presence and sensitive columns in private schemas. | Verify all mapped types, key count, compatible nullability and prerequisite features. |
| References | Add cross-table FKs after referenced targets exist. Validate staged rows. Use deferrable checks only where a demonstrated lifecycle requires them. | Verify cycles and historical dependencies. Deny dangling references, operator cascades and incompatible links. |
| Guarding | Sequence reviewed constraint checks, indexes and authorized entry points. Extend upgrades with data preflight, backfill, validation and enforcement where needed. | Concurrency fixtures, rollback/retry and invariant checks for settled scope. |
| Reference data | Load approved languages, policy and capability values only when confirmed. Keep synthetic fixtures apart. Version approved dated data. | Repeat seed produces the same result. Verify authority, dates and provenance. |
| Replay and handoff | Rehearse clean replay, upgrade, protected evidence and failure recovery independently of production. Review privilege exposure before service use. | Record expected and actual results. Task 007 tests policy enforcement. |

## Recovery

Supabase database backups cover database state and storage metadata. Object bytes need coordinated backup and restoration. Q34–Q36 are open for copy cadence, retained copies, recovery tolerances, hosting and actual location. [Supabase database backups](https://supabase.com/docs/guides/platform/backups)

1. Capture a reviewed checkpoint with schema version, trusted project identity, object-version inventory, work-intent state and authorized copy scope.
2. Restore database and objects into isolation with external delivery and payout effects disabled. Check object/version integrity, references and authoritative financial and identity evidence.
3. Reapply effective revocations, withdrawals, holds and authorized dispositions before enabling access. Approve field-level irreversible actions only once confirmed.
4. Reconcile pending leases and uncertain outcomes before releasing work. A timeout indicates uncertainty. Cross-check provider evidence before any resend or second cash action.
5. Measure loss and elapsed recovery time, compare with approved tolerances and record decision to resume. Rehearse forward repair and any coordinated restoration against affected evidence. No RPO, RTO or numeric schedule is assumed.
