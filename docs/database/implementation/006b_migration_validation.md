# Task 006B · Migration sequence and local validation

The nine forward-only Supabase migrations implement the approved 151-table design as SQL files. No staging login, link, query or mutation occurred. Local execution remains blocked on verified workstation-only isolation.

| Versioned file | Dependency and intended effect |
| --- | --- |
| 20261216000100_private_schemas_and_domains.sql | Private ownership schemas, exact domains and restricted defaults |
| 20261216000200_shared_and_identity_tables.sql | Shared attribution and identity/governance skeletons |
| 20261216000300_events_and_finance_tables.sql | Event and finance skeletons, including receipt-only structures |
| 20261216000400_communication_and_content_tables.sql | Communication and CMS skeletons, including D17 |
| 20261216000500_selected_operations_tables.sql | Seven selected infrastructure skeletons; I07 and I09 excluded |
| 20261216000600_foreign_keys.sql | Typed cross-schema foreign keys after all keys. A16/A17 and all four original recursion paths remain. |
| 20261216000700_local_integrity_constraints.sql | Domain-local and row-local checks, conditional uniqueness and accounting exclusivity |
| 20261216000800_approved_access_path_indexes.sql | Reviewed B-tree candidates, including the specified partial unread predicate. Deferred FIFO and duplicate key paths excluded. |
| 20261216000900_fail_closed_privileges.sql | Repeat final schema/table/sequence revocation for managed ordinary roles. All selected base tables already enable RLS. |

| Private schema | Tables |
| --- | --- |
| ldc_identity | 27 |
| ldc_event | 19 |
| ldc_comms | 23 |
| ldc_content | 23 |
| ldc_finance | 42 |
| ldc_ops | 7 |
| ldc_shared | 10 |

## Implementation choices and verification

- Retain approved types, nullability and no implicit business defaults. Every FK uses NO ACTION. Table creation precedes FK creation, preserving the A16/A17 dependency cycle and recursive lineage without broad deferral. No optional extension, privileged runtime role, custom function, trigger or policy is created.
- Finite exact numeric domains preserve two-place DZD and reject excess scale before any coercive precision declaration. Row checks enforce source exclusivity, selected bounds and complete keys. Aggregate allocations, financial approvals, queue order, profile history and certificates require later guarded commands.
- Stable language codes are implemented as a constrained domain. No reference INSERT is necessary. Actual seeds, policy dates, memberships, releases, upload limits, roles or real data are outside this migration scope. Test fixtures are separate and rollback-only.
- No view is emitted. Both ordinary security-invoker view candidates remain deferred until Task 007 verifies approved publication fields, view ownership, RLS behavior and current asset/consent scope. The remaining 12 projections remain scoped FastAPI read requirements.
- The [coverage manifest](006b_migration_manifest.json) records all tables, owning files, every column’s type and presence, key operands, explicit indexes and RLS. The [deferred invariants](006b_deferred_invariants.md) record future enforcement and tests. [Physical delta](../physical/006b_approved_amendments.md)

## Reproduce static checks

Use PostgreSQL grammar parser pglast 7.25 (server grammar reports 17.7) in isolated validation tooling. The following tests use files and exact arithmetic only. The SQL structural fixture parses but remains unexecuted.

```powershell
$env:PYTHONPATH = (Resolve-Path -LiteralPath '.cache/ldc-pg17-parser').Path
python -B supabase/tests/verify_006b_migrations.py
python -B supabase/tests/check_approved_rounding.py
```

## Conditional local execution

Task 006A proved Supabase CLI 3.6.0 on this Windows Docker runtime still published API and DB on wildcard addresses after applying the official dedicated-bridge loopback default. Task 006B checked that the same project-only bridge has no attached containers, no local listeners on the API/DB ports, the original ldc-local volumes remain, and no hosted link exists. Docker has not been reconfigured. No migrations were applied or replayed.

An owner-approved isolated local setup must first prove actual effective workstation-only access, not just configured Docker options. Check the actual bound interfaces and non-workstation denial without exposing service credentials. Confirm the intended disposable or safely preserved ldc-local target, PostgreSQL version, empty/no-real-data environment, approved SQL and no remote context or override. Only then deliberately enable local migrations in the local config, keep seeding disabled and run the CLI 3.6.0 local-default **migration up** from this repository without a remote option. Do not reset preserved volumes. CLI help on this version identifies migration up as local by default. [Supabase local/remote targeting](https://supabase.com/docs/guides/local-development/local-and-hosted-projects) · [Supabase isolation guidance](https://supabase.com/docs/guides/local-development)

After later authorized application, verify history, table counts, all column/constraint/index definitions, RLS, actual role ACLs and zero exposed views in system catalogs. Run [the rollback-only structural SQL fixture](../../../supabase/tests/006b_structural_checks.sql) with local psql after setting the session marker ldc.validation_target=ldc-local and verifying the actual target. The marker is a guardrail, not proof of isolation. Rehearse clean replay only on a separately confirmed disposable instance. No hosted push, login, link or provisioning belongs to this workflow.
