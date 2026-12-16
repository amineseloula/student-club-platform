# Task 006B migration execution plan

The agreed design scope remains 140 business and seven selected infrastructure structures. Planning does not constitute authorization to write or run migrations. The canonical [physical table catalog](../physical/table_catalog.md) and [dependency graph](../physical/migration_plan.md) control names, types and references. Use one reviewed migration history for the five-person team.

| Batch | Planned handoff | Scope and dependency |
| --- | --- | --- |
| 01 | Private schemas | Create module-owned app schemas and private operations namespace after approved PG/project verification. Keep them out of available public API schemas. |
| 02 | Value domains and controlled references | Prepare exact amount, language, time and identifier semantics, subject to reviewed types and rates. No unsupported extension or arbitrary institutional values. |
| 03 | Shared business structures | Keyed table skeletons for S accountability and retention. Defer references to later tables. |
| 04 | Identity and governance | Keyed A table skeletons and explicit nullable lifecycle. Confirm authority for actual transitions before operational use. |
| 05 | Events and reservations | Keyed B table skeletons for versioned offers, eligibility, capacity and histories. |
| 06 | Finance and accounting | Keyed E scopes for original obligations and money, approvals, adjusted allocations, authorized/actual refund shares, ledger and budgets. Existing allocation-matched branch only. |
| 07 | Communication | Keyed C editions, snapshot evidence, notices, delivery, conversation and read progress. |
| 08 | CMS and media | Keyed D release, content and reuse. No profile image association before amendment review. |
| 09 | Selected infrastructure | I01 I02 I03 I04 I05 I06 and I08. I07 and I09 stay outside initial migration. |
| 10 | Cross-schema FKs | Add required FK after both keys exist. Follow dependency graph for data fixtures. Preserve the A16/A17 cycle with both targets first, authorized predecessor loading and isolated validation. Preserve B15, D03, D07 and E04 recursive lineage with predecessor-first loading, actual cycle denial and no cascade. |
| 11 | Integrity constraints | Required keys, typed domains and local checks plus guarded transactions and later service prerequisites. Keep Q21/Q31/Q33/Q41/Q50 branches as documented. |
| 12 | Reviewed indexes | Retain key enforcement paths. Add secondary candidates only after appropriateness and duplication review. Use later fixture plans. |
| 13 | Approved reference data | Separate authorized definitions from synthetic lab data. Academic and role/policy values require real approval before processing. |
| 14 | Projected reads | Use scoped derived queries and only reviewed view candidates. No exposure without privilege and policy verification. |
| 15 | Minimum fail-closed privileges | Private schemas and no direct public grants on internal business tables. Prepare separate ownership/principal responsibilities without prematurely implementing Task 007 RLS and Storage policy. |
| 16 | Isolated validation | Fresh replay, approved upgrade, key/constraint tests, exact arithmetic and concurrency, rollback and restore. Fixtures synthetic and never a staging production data source. |

## Team workflow

- Use one versioned Supabase migration directory and single staging sequence with cross-module review. Preserve MLD/MPD IDs and English snake_case naming. Do not make manual untracked schema changes. Alterations and corrections require reviews across FK owners and affected security or finance flows.
- Validate each authorized batch from clean local tools and selected engine version, with configuration and repeatable synthetic fixtures separate from approved reference data. Never reset someone else’s database for reproduction. Link approval, dependency, verification, rollback/forward repair and persistence impacts to the change.
- Keep local and hosted staging distinct. Apply no change to future production without a separate approved environment and evidence gate. Use ignored environment files or an approved secrets manager, never personal or real student data in fixtures.
- No individual assignments or parallel module implementation until the shared foundation, transactions and policy contracts pass integration review. Task 007 owns real RLS and Storage policies. Receipt-only returns and profile image proposals require approved amendments before implementation.
