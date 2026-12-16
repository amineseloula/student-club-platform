# Dependency-ordered Task 006 handoff

Use the [actual Task 006B migration sequence](../implementation/006b_migration_validation.md) for the approved 151-table set. All table skeletons precede cross-schema foreign keys.

All referenced targets exist before FK addition. This design uses a two-pass creation sequence, so the table skeleton pass does not have to split business modules across migrations for an incidental cross-reference. Graph order below applies to importing validated rows or loading dependent fixtures after skeleton creation. A table or SCC may be empty. State-dependent minima still require a valid authorized command.

```mermaid
flowchart LR
    Environment --> Domains
    Domains --> TableSkeletons
    TableSkeletons --> CandidateKeys
    CandidateKeys --> ForeignKeyValidation
    ForeignKeyValidation --> GuardTests
    GuardTests --> ApprovedReferenceData
    ApprovedReferenceData --> ReplayAndUpgrade
    ReplayAndUpgrade --> Task007
```

| Phase | Work and acceptance |
| --- | --- |
| Platform prerequisites | Confirm PostgreSQL version, authorized isolated project, roles and connectivity. No extension is required. Request optional extension support only if independently chosen. |
| Namespaces and domains | Create the approved private schemas and date, amount and code-domain semantics. Verify required key type compatibility. |
| Skeletons and key constraints | Build 140 business tables and the seven selected infrastructure tables after MPD approval, with PKs, candidate keys, nullability and local checks. Stage shared references and identity/governance, events, finance, communications, CMS/media and shared accountability in the dependency plan. No cyclic target constraints yet. |
| Cross-module FK pass | Add FKs once both endpoints and candidate keys exist. Validate conditional presence and migration integrity. Reject invalid orphan or scope data. |
| Guard and index pass | Use coordinated authorized operations for cross-row rules. Add documented justified indexes and test locks/ranges. Do not enable the remaining provisional branches. |
| Derived read models | Prepare typed scoped queries and two private view candidates. Test RLS behavior before any Task 007 exposure. |
| Approved reference data | Load confirmed stable codes and policy versions as their own migration group. No arbitrary authority or legal duration. Synthetic fixtures use a separate repeatable development-only path. |
| Verification and cutover | Prove clean replay, safe upgrade and rollback/forward recovery in isolation. Validate constraints, duplicates, permission gates and representative workloads. Task 007 owns actual policy and Storage changes. |

## Actual table dependency order for eligible data fixtures

Computed from the 286 proposed logical FK mappings after excluding provisional I07 and I09 from the initial 147-table plan. Each row lists one mutually dependent component or a standalone table. Lower stages provide prerequisites of later stages. Stage names are documentation IDs, not migration filenames.

| Order | Component | Earlier dependencies |
| --- | --- | --- |
| 1 | ldc_identity.person | — |
| 2 | ldc_identity.account_identity | 1 |
| 3 | ldc_identity.study_level_edition | — |
| 4 | ldc_identity.student_identity | 1, 3 |
| 5 | ldc_identity.identifier_rule_edition | — |
| 6 | ldc_shared.historical_actor | 1 |
| 7 | ldc_identity.academic_identifier_assignment | 4, 5, 6 |
| 8 | ldc_identity.review_policy_edition | — |
| 9 | ldc_identity.academic_program_edition | — |
| 10 | ldc_identity.verification_request | 3, 4, 8, 9 |
| 11 | ldc_identity.verification_decision | 6, 10 |
| 12 | ldc_identity.academic_year | — |
| 13 | ldc_identity.membership_identity | 4 |
| 14 | ldc_identity.membership_request | 3, 4, 8, 9, 12, 13 |
| 15 | ldc_identity.membership_decision | 6, 14 |
| 16 | ldc_identity.annual_membership | 13, 15 |
| 17 | ldc_identity.role | — |
| 18 | ldc_identity.permission | — |
| 19 | ldc_identity.role_grant | 1, 6, 17 |
| 20 | ldc_identity.presidential_mandate, ldc_identity.succession_request | 13, 19 |
| 21 | ldc_identity.succession_response | 6, 20 |
| 22 | ldc_identity.club_configuration_edition | 6 |
| 23 | ldc_identity.calendar_interval | 12 |
| 24 | ldc_event.event_category | — |
| 25 | ldc_content.media_asset | 6 |
| 26 | ldc_event.event | 6, 24, 25 |
| 27 | ldc_event.event_translation | 26 |
| 28 | ldc_event.event_schedule | 26 |
| 29 | ldc_event.itinerary_item | 28 |
| 30 | ldc_event.admission_policy | 26 |
| 31 | ldc_event.event_requirement | 30 |
| 32 | ldc_event.event_registration | 4, 6, 16, 26, 28, 30 |
| 33 | ldc_event.waitlist_entry | 32 |
| 34 | ldc_event.seat_reservation | 32, 33 |
| 35 | ldc_event.ticket | 32 |
| 36 | ldc_event.attendance_record | 6, 32, 35 |
| 37 | ldc_event.attendance_correction | 6, 36 |
| 38 | ldc_event.event_feedback | 26 |
| 39 | ldc_event.event_certificate | 25, 36 |
| 40 | ldc_event.feedback_eligibility_use | 36 |
| 41 | ldc_comms.announcement | — |
| 42 | ldc_comms.announcement_edition | 6, 41 |
| 43 | ldc_comms.announcement_translation | 42 |
| 44 | ldc_comms.audience_criterion | 42 |
| 45 | ldc_comms.recipient_snapshot | 1, 42 |
| 46 | ldc_comms.announcement_read | 1, 42 |
| 47 | ldc_comms.notification_template_edition | — |
| 48 | ldc_comms.reminder_rule | 28 |
| 49 | ldc_comms.reminder_occurrence | 32, 48 |
| 50 | ldc_finance.payment_receipt | 1, 6 |
| 51 | ldc_finance.payment_verification | 6, 50 |
| 52 | ldc_finance.annual_fee_edition | 12 |
| 53 | ldc_finance.financial_obligation | 16, 32, 52 |
| 54 | ldc_finance.waiver_proposal | 6, 53 |
| 55 | ldc_finance.waiver_decision | 6, 54 |
| 56 | ldc_finance.refund_review | 34, 53 |
| 57 | ldc_comms.notification | 1, 11, 15, 32, 33, 34, 45, 47, 49, 51, 55, 56 |
| 58 | ldc_comms.notification_preference | 1, 47 |
| 59 | ldc_comms.notification_delivery | 57 |
| 60 | ldc_comms.contact_conversation | — |
| 61 | ldc_comms.correspondence_item | 6, 60 |
| 62 | ldc_comms.staff_read_progress | 1, 60, 61 |
| 63 | ldc_comms.correspondence_attempt | 6, 61 |
| 64 | ldc_content.partner | — |
| 65 | ldc_content.content_item | 26, 64 |
| 66 | ldc_content.content_locale | 65 |
| 67 | ldc_content.content_revision | 6 |
| 68 | ldc_content.content_release | 6, 65 |
| 69 | ldc_content.album_placement | 25, 68 |
| 70 | ldc_content.media_subject | 1 |
| 71 | ldc_content.depiction | 25, 70 |
| 72 | ldc_content.consent_grant | 70 |
| 73 | ldc_content.consent_withdrawal | 72 |
| 74 | ldc_shared.privacy_request | 2, 70 |
| 75 | ldc_content.publication_review | 6, 25, 68, 73, 74 |
| 76 | ldc_content.sponsorship | 64 |
| 77 | ldc_finance.payment_allocation | 6, 50, 53 |
| 78 | ldc_finance.refund_reviewed_portion | 56, 77 |
| 79 | ldc_finance.refund_decision | 6, 56 |
| 80 | ldc_finance.refund_execution | 6, 79 |
| 81 | ldc_finance.financial_category | — |
| 82 | ldc_finance.financial_movement | 6, 50, 80, 81 |
| 83 | ldc_finance.supporting_document | 25, 50, 82 |
| 84 | ldc_finance.posting_decision | 6, 82 |
| 85 | ldc_finance.ledger_posting | 84 |
| 86 | ldc_finance.financial_correction | 6, 82, 85 |
| 87 | ldc_finance.annual_budget | — |
| 88 | ldc_finance.category_allocation | 81, 87 |
| 89 | ldc_finance.event_allocation | 26, 88 |
| 90 | ldc_finance.budget_revision | 6, 87, 88, 89 |
| 91 | ldc_finance.expense_distribution | 82, 88, 89 |
| 92 | ldc_finance.financial_commitment | 91 |
| 93 | ldc_finance.overrun_request | 6, 82, 90 |
| 94 | ldc_finance.overrun_decision | 6, 93 |
| 95 | ldc_finance.financial_statement | — |
| 96 | ldc_finance.report_export | 6, 25, 95 |
| 97 | ldc_finance.receipt_reconciliation | 6, 50 |
| 98 | ldc_shared.audit_event | 6, 20, 56 |
| 99 | ldc_shared.retention_policy_edition | — |
| 100 | ldc_shared.privacy_disposition | 6, 74, 99 |
| 101 | ldc_shared.retention_hold | 6, 100 |
| 102 | ldc_identity.mandate_authority_event | 6, 20, 98 |
| 103 | ldc_event.event_publication | 6, 28, 30 |
| 104 | ldc_event.event_publication_wording | 27, 103 |
| 105 | ldc_content.album_access_grant | 1, 6, 68 |
| 106 | ldc_finance.receipt_fund_hold | 56, 77, 97 |
| 107 | ldc_content.release_schedule_approval | 6, 68 |
| 108 | ldc_comms.announcement_schedule_approval | 6, 42 |
| 109 | ldc_event.certificate_status_event | 6, 37, 39 |
| 110 | ldc_finance.posting_budget_use | 85, 91 |
| 111 | ldc_finance.refund_review_origin | 26, 32, 50, 56 |
| 112 | ldc_identity.verification_assignment | 7, 10 |
| 113 | ldc_identity.role_permission | 17, 18 |
| 114 | ldc_comms.audience_role | 17, 44 |
| 115 | ldc_comms.audience_event | 26, 44 |
| 116 | ldc_comms.announcement_attachment | 25, 42 |
| 117 | ldc_comms.recipient_match | 44, 45 |
| 118 | ldc_comms.recipient_role_match | 19, 44, 45, 117 |
| 119 | ldc_comms.recipient_event_match | 32, 44, 45, 117 |
| 120 | ldc_content.release_wording | 67, 68 |
| 121 | ldc_content.release_related_article | 65, 68 |
| 122 | ldc_content.release_embed | 25, 68 |
| 123 | ldc_content.sponsorship_movement | 76, 82 |
| 124 | ldc_content.consent_asset_scope | 25, 72 |
| 125 | ldc_content.consent_release_scope | 68, 72 |
| 126 | ldc_content.consent_evidence | 25, 72 |
| 127 | ldc_finance.verification_allocation | 51, 77 |
| 128 | ldc_finance.refund_execution_share | 78, 80 |
| 129 | ldc_finance.verification_document | 51, 83 |
| 130 | ldc_finance.statement_posting | 85, 95 |
| 131 | ldc_finance.statement_public_summary | 68, 95 |
| 132 | ldc_shared.privacy_request_asset | 25, 74 |
| 133 | ldc_shared.disposition_posting | 85, 100 |
| 134 | ldc_shared.disposition_mandate | 20, 100 |
| 135 | ldc_shared.disposition_audit | 98, 100 |
| 136 | ldc_identity.program_edition_label | 9 |
| 137 | ldc_finance.reconciliation_allocation | 77, 97 |
| 138 | ldc_finance.distribution_budget_revision | 90, 91 |
| 139 | ldc_finance.refund_authorized_share | 78, 79 |
| 140 | ldc_ops.transactional_outbox | — |
| 141 | ldc_ops.background_job | 140 |
| 142 | ldc_ops.job_attempt | 141 |
| 143 | ldc_ops.delivery_deduplication | 59 |
| 144 | ldc_ops.idempotency_record | — |
| 145 | ldc_ops.worker_lease | 141 |
| 146 | ldc_ops.export_job_link | 96, 141 |

### Cyclic and recursive loads

- A16 and A17 form a presidency/installation cycle. Create both tables and key constraints before FKs. Authorization permits a predecessor mandate without an installer; load the authorized predecessor, request and response, then bind a validated successor. Require explicit staged reconciliation for history whose valid import needs deferred FK validation.
- B15, D03, D07 and E04 have self-references for replacement, restoration, derivative or compensation lineage. Load original rows first or stage authorized lineage links and validate before acceptance. A cycle in actual lineage is invalid.
- The structural phase creates empty tables. Reference-data import is distinct from isolated test fixtures and from Task 007 grants/RLS. On upgrades, inspect populated parent/child paths and validate staged values. Locks, function proposals and policy design are not implemented in this task.

Use the [existing recovery plan](migration_and_recovery.md) for isolation, copies, revocation and replay. No SQL is generated.
