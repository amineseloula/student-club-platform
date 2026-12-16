# S — Shared concepts

Shared accountability and privacy concepts support all domains. A owns account lifecycle, D owns media disposition and E controls retained financial evidence. These shared facts preserve continuity without granting authority.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## S1 — Accountability and privacy

Historical attribution does not require continuing sign-in. Each verified privacy case can lead to several scoped dispositions, with only justified links retained. Administrative actions appear as domain decisions and protected audit evidence. S06 applies to both requested and scheduled actions, so RS06 allows a disposition without a request. S07 isolates authorized holds from account access. Survival and detachment constraints remain subject to qualified review.

```mermaid
erDiagram
    S01_HistoricalActor |o..o| A01_Person : RS01_attributes_person
    S02_AuditEvent }o..o| S01_HistoricalActor : RS02_records_actor
    S03_PrivacyRequest }o..o| A02_AccountIdentity : RS03_concerns_account
    S03_PrivacyRequest }o..o| D08_MediaSubject : RS04_represents_subject
    S03_PrivacyRequest }o..o{ D07_MediaAsset : RS05_identifies_media
    S03_PrivacyRequest |o..o{ S04_PrivacyDisposition : RS06_resolved_in_parts
    S04_PrivacyDisposition }o..|| S01_HistoricalActor : RS07_decided_by
    S04_PrivacyDisposition }o..o{ E16_LedgerPosting : RS08_preserves_finance
    S04_PrivacyDisposition }o..o{ A16_LeadershipMandate : RS09_preserves_mandate
    S04_PrivacyDisposition }o..o{ S02_AuditEvent : RS10_preserves_evidence
    S04_PrivacyDisposition }o..|| S06_RetentionPolicyEdition : RS11_applies_schedule
    S07_RetentionHold }o..|| S04_PrivacyDisposition : RS12_defers_disposition
    S07_RetentionHold }o..|| S01_HistoricalActor : RS13_hold_authorized_by
```

[Question references](../logical_modeling_prerequisites.md) · Q31 Q33 Q47
