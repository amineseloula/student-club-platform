# Task 005 prerequisites

**PASS WITH BLOCKERS for settled logical scope.** Before finalizing the affected physical constraints resolve Q21, Q31, Q33, Q41 and Q50 in the [provisional register](provisional_constraints.md). The settled relations can inform later design after owner review. The physical model remains a separate deliverable.

| Design choice | Evaluation needed |
| --- | --- |
| Physical types and identifier generation | Choose lossless types for every logical domain, preserving submitted text and exact references. Evaluate UUID generation, imports, externally scoped IDs and surrogate versus stable domain keys. |
| DZD quantities, precision and range | Choose sufficient exact precision for two-place values, signed effects, totals and intermediate calculations. Match the approved half-even and remainder policy. Do not let physical rounding accept overprecision. |
| Time | Preserve wall-clock policy boundaries, business date and timezone-aware UTC instants. Test exact equality and DST/zone rules with historical fixtures. |
| Keys, appropriate indexes and temporal checks | Select mechanisms for mandatory FKs, composite and conditional uniqueness, non-overlap, nullable associations and ordered queries. Test equivalent numbers across versions. Choose covering indexes and extensions only after workload and deployment assessment. |
| Transactions and isolation | Decide locking, ordering, retry and consistency mechanisms for TX-01–TX-15. Verify aggregate bounds and races with concurrent transactions. Consider database functions, constraints and triggers where appropriate, and split authorization responsibilities explicitly. |
| RLS and auth boundary | Resolve Q26 and Q37. Establish trusted JWT-to-resource context, pooling and account revocation semantics, role grants and service isolation. Test cross-user reads, restore and denial paths in later work. |
| Migration and reference data | Sequence foundational configuration, identity, role and scoped reference data, independent joins and cyclic references with an explicit migration and validation order. Confirm ESTIN vocabulary and authoritative reference policies first. |
| Storage and files | Resolve Q28, Q29 and Q37. Design private/restricted/public object and version lifecycle, quarantine, withdrawal and artifact reproducibility. Retain safe provenance across databases and external objects. |
| Backup and restoration | Resolve Q34–Q36 and approved retention/disposition rules. Preserve consistent rows, external objects, durable outcomes and isolation before reapplying access. |
| Performance and deployment topology | Evaluate operating envelope, supported features and indexes after actual loads and service targets. Partitioning, worker topology and provider choices are later decisions. |

The [confirmation register](../../decisions/outstanding_confirmations.md) lists owners and evidence gates. Unsupported operations remain disabled where authority or values are missing. No MLD-level candidate selects a service-role connection.
