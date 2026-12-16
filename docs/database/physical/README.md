# LDC PostgreSQL physical database model

Task 005 · 16 December 2026 · **PASS WITH BLOCKERS**

The complete brief is reflected in 29 physical-model documents. The selected design proposes **147 tables**, comprising 140 business tables and seven infrastructure tables. I07 and I09 remain documented provisional candidates outside the initial migration scope. [Task 005 report](../../../reports/005_physical_database_model.md)

| Topic | Documents |
| --- | --- |
| Physical structure | [Conventions](modeling_conventions.md), [schema architecture](schema_architecture.md), [global diagram](global_mpd.md), [canonical table catalog](table_catalog.md), [physical dictionary](physical_data_dictionary.md), [transformation map](logical_to_physical_mapping.md) |
| Integrity and behavior | [Key strategy](key_strategy.md), [constraints](constraint_catalog.md), [indexes](index_catalog.md), [transactions](transaction_design.md), [derived views and queries](derived_views.md) |
| Supabase preparation | [Auth](auth_integration.md), [Storage](storage_design.md), [per-table RLS](rls_preparation.md), [infrastructure selection](infrastructure_persistence.md), [extension evaluation](extension_requirements.md) |
| Migration and evidence | [Dependency-ordered migration plan](migration_plan.md), [reference data](reference_data_plan.md), [provisional constraints](provisional_constraints.md), [implementation prerequisites](implementation_prerequisites.md), [requirements trace](requirements_traceability.md), [scenario review](scenario_validation.md) |
| Domain diagrams | [Identity and governance](domains/identity_and_governance.md), [events and reservations](domains/events_and_reservations.md), [communication](domains/communication.md), [CMS and media](domains/cms_and_media.md), [finance and accounting](domains/finance_and_accounting.md), [shared concepts](domains/shared_concepts.md) |

The preliminary companion documents remain useful for [storage types](storage_types.md), [connection alternatives](access_and_storage.md), [recovery design](migration_and_recovery.md), [evidence gates](open_decisions.md) and [later fixture checks](validation_plan.md). The [complete index catalog](index_catalog.md), [constraint catalog](constraint_catalog.md) and [migration plan](migration_plan.md) govern over the earlier short proposals. Task 006 and Task 007 require their own reviewed authorization and gates.
