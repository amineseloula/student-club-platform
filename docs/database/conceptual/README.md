# LDC conceptual database model

The [approved Task 006B amendment](006b_approved_amendments.md) extends the historical catalog with receipt-only review, decision and execution, and a versioned profile image use.

Task 003, amended in Task 003C · Leisure & Discovery Club, ESTIN · 15 December 2026

**Conceptual model complete.** One MERISE-style MCD describes six domains for one club. All 77 individual acceptance cases have an explicit responsibility and all nine joint scenarios have a conceptual walkthrough. All 18 logical directions are approved. Five specific constraints remain provisional. See [outstanding confirmations](../../decisions/outstanding_confirmations.md) and [preparation guidance](../logical_preparation/simplification_guidelines.md).

## Read the model

1. Start with the [global view](global_mcd.md) and [modeling conventions](modeling_conventions.md). Use the diagram labels to search the catalogs for a stable occurrence or a named association.
2. Look up definitions in the [entity catalog](entity_catalog.md), participation in the [association catalog](association_catalog.md) and each attribute in the [data dictionary](data_dictionary.md). These are canonical. The [conditional constraints](conceptual_constraints.md) qualify lifetime counts.
3. Follow a business operation through [cross-module paths](cross_module_relationships.md), [lifecycle views](lifecycle_models.md) and [scenario validation](scenario_validation.md). The [technical inventory](technical_persistence_inventory.md) separates external and infrastructure responsibility.
4. Check [requirements and acceptance coverage](requirements_traceability.md), [logical modeling prerequisites](logical_modeling_prerequisites.md) and the historical [Task 003 report](../../../reports/003_conceptual_database_model.md). No subsequent design stage is included.

| Submodel | Entities | Associations owned | Dictionary entries |
| --- | --- | --- | --- |
| [A · Identity and governance](domains/identity_and_governance.md) | 21 | 36 | 111 |
| [B · Events and reservations](domains/events_and_reservations.md) | 16 | 31 | 91 |
| [C · Communication](domains/communication.md) | 16 | 41 | 66 |
| [D · CMS and media](domains/cms_and_media.md) | 14 | 34 | 67 |
| [E · Finance and accounting](domains/finance_and_accounting.md) | 28 | 70 | 141 |
| [S · Shared concepts](domains/shared_concepts.md) | 7 | 13 | 42 |
| **Total** | 102 | 225 | 518 |

Ownership is counted once even where a diagram consumes another domain’s concept. The dictionary counts the attributes on RA35, RE25 and RE69 under their stewards. The six domain documents contain 25 detailed ER diagrams in 24 topic sections. The global diagram is a selective overview. Each of the 16 business lifecycles is separate. Use a Mermaid-capable reader and zoom for wider views.

## Baseline

The [approved decisions](../../decisions/decision_register.md) govern, including D022–D039. [Requirements](../../requirements/functional_requirements.md), [quality criteria](../../requirements/non_functional_requirements.md), [rules](../../requirements/business_rules.md), [scope](../../requirements/scope.md), [module responsibilities](../../architecture/module_boundaries.md) and the [Task 002B review](../../../reports/002B_conceptual_blockers_resolution.md) define the boundaries. The [question register](../../decisions/open_questions.md) records the current disposition for each approved direction. Former prototype assumptions do not supersede these decisions. No approval of candidate design choices or new operational policy is implied.
