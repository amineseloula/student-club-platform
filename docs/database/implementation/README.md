# Database implementation preparation

**Task 006B:** The [approved migrations and static validation](006b_migration_validation.md) cover 151 tables. The previous 147-table plan below is the 006A baseline. The [new physical amendment](../physical/006b_approved_amendments.md) defines the affected rows. Local execution remains gated by verified workstation-only isolation.

Task 006A prepares the reviewed database design, local tooling and a safe staging handoff. The project owner reports manually creating ldc-staging. Local setup is independent of hosted access. The 147-table settled proposal remains the starting scope for review.

| Document | Purpose |
| --- | --- |
| [Final amendment proposals](final_amendment_proposals.md) | Q21, Q31, Q33, Q41, Q50 and profile-media proposals with authority gates |
| [Windows environment](environment_setup.md) | Actual tool versions and local service evidence |
| [Supabase configuration](supabase_configuration.md) | Pinned CLI, local settings, environment variables and hosted verification |
| [Database access strategy](database_access_strategy.md) | Q26 design recommendation and verification |
| [Migration execution plan](migration_execution_plan.md) | Dependency sequence and team workflow for later authorization |
| [Local development](local_development.md) | Reproducible isolated CLI procedure |
| [Backup and recovery](backup_and_recovery_plan.md) | Q34 and Q35 evidence and recovery gates |
| [Security prerequisites](security_prerequisites.md) | Secret, Storage, role and policy boundaries |
| [Readiness gates](implementation_readiness.md) | Distinct generation, execution, staging and real-data gates |

The [Task 006A report](../../../reports/006A_supabase_environment_preparation.md) records what ran and the issues that remain. Task 006B requires owner review.
