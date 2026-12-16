# LDC logical database model

Task 004 · 16 December 2026 · **PASS WITH BLOCKERS**

The settled model covers 102 conceptual entities, 225 associations and 518 dictionary entries. It contains **140 business relations** and **nine infrastructure candidates**. The owner-approved baseline is D001–D039. Five narrowly scoped constraints remain provisional. See the [report](../../../reports/004_logical_database_model.md) and [logical open constraints](provisional_constraints.md).

| Domain | Business relations | Diagrams |
| --- | ---: | --- |
| A | 27 | [Domain A](domains/identity_and_governance.md) |
| B | 19 | [Domain B](domains/events_and_reservations.md) |
| C | 23 | [Domain C](domains/communication.md) |
| D | 22 | [Domain D](domains/cms_and_media.md) |
| E | 39 | [Domain E](domains/finance_and_accounting.md) |
| S | 10 | [Domain S](domains/shared_concepts.md) |

- Use the [conventions](modeling_conventions.md), [global model](global_mld.md), [canonical relation catalog](relation_catalog.md), [compact relational schema](relational_schema.md) and [dictionary](logical_data_dictionary.md).
- Review [conceptual transformation](conceptual_to_logical_mapping.md), [normalization](normalization_analysis.md), [integrity](integrity_constraints.md), [derived values](derived_data_catalog.md) and [all 13 simplification evaluations](simplification_decisions.md).
- Check [ownership](cross_module_dependencies.md), [transactions](transaction_boundaries.md), [security](security_and_privacy_classification.md) and [infrastructure](infrastructure_persistence.md).
- Follow [requirements and acceptance traceability](requirements_traceability.md), [scenario walkthroughs](scenario_validation.md) and [physical design prerequisites](physical_modeling_prerequisites.md).

The documentation structure follows the brief. Use domain subdiagrams to inspect key attributes and cardinalities. The global view is selective. Application and physical design remain at their existing gates.
