# S · Shared concepts and accountability

An S01 actor supplies protected attribution. It never becomes a live credential. Scope each verified request or routine schedule by purpose and category. Record the policy edition applied, evidence and holds with review conditions, affected references, approved physical disposal and restore safeguards. Field-level survival and detachment remain provisional.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Attribution and dispositions

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    audit_event {
        Identifier audit_event_id PK
        Identifier historical_actor_id FK
        Identifier succession_request_id FK
        Identifier refund_review_id FK
    }
    privacy_request {
        Identifier privacy_request_id PK
        Identifier account_identity_id FK
        Identifier media_subject_id FK
    }
    privacy_disposition {
        Identifier privacy_disposition_id PK
        Identifier privacy_request_id FK
        Identifier decider_actor_id FK
        Identifier retention_policy_edition_id FK
    }
    retention_policy_edition {
        Identifier retention_policy_edition_id PK
    }
    retention_hold {
        Identifier retention_hold_id PK
        Identifier privacy_disposition_id FK
        Identifier authorizer_actor_id FK
    }
    privacy_request_asset {
        Identifier privacy_request_id PK, FK
        Identifier media_asset_id PK, FK
    }
    disposition_posting {
        Identifier privacy_disposition_id PK, FK
        Identifier ledger_posting_id PK, FK
    }
    disposition_mandate {
        Identifier privacy_disposition_id PK, FK
        Identifier presidential_mandate_id PK, FK
    }
    disposition_audit {
        Identifier privacy_disposition_id PK, FK
        Identifier audit_event_id PK, FK
    }
    historical_actor |o..o{ audit_event : FK_S02_1
    privacy_request |o..o{ privacy_disposition : FK_S04_1
    historical_actor ||..o{ privacy_disposition : FK_S04_2
    retention_policy_edition ||..o{ privacy_disposition : FK_S04_3
    privacy_disposition ||..o{ retention_hold : FK_S07_1
    historical_actor ||..o{ retention_hold : FK_S07_2
    privacy_request ||..o{ privacy_request_asset : FK_RS05_1
    privacy_disposition ||..o{ disposition_posting : FK_RS08_1
    privacy_disposition ||..o{ disposition_mandate : FK_RS09_1
    privacy_disposition ||..o{ disposition_audit : FK_RS10_1
    audit_event ||..o{ disposition_audit : FK_RS10_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    person {
        Identifier person_id PK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    succession_request {
        Identifier succession_request_id PK
        Identifier outgoing_mandate_id FK
        Identifier nominee_membership_id FK
    }
    audit_event {
        Identifier audit_event_id PK
        Identifier historical_actor_id FK
        Identifier succession_request_id FK
        Identifier refund_review_id FK
    }
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    account_identity {
        Identifier account_identity_id PK
        Identifier person_id FK
    }
    privacy_request {
        Identifier privacy_request_id PK
        Identifier account_identity_id FK
        Identifier media_subject_id FK
    }
    media_subject {
        Identifier media_subject_id PK
        Identifier person_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    privacy_request_asset {
        Identifier privacy_request_id PK, FK
        Identifier media_asset_id PK, FK
    }
    ledger_posting {
        Identifier ledger_posting_id PK
        Identifier posting_decision_id FK
    }
    disposition_posting {
        Identifier privacy_disposition_id PK, FK
        Identifier ledger_posting_id PK, FK
    }
    presidential_mandate {
        Identifier presidential_mandate_id PK
        Identifier role_grant_id FK
        Identifier installed_by_request_id FK
    }
    disposition_mandate {
        Identifier privacy_disposition_id PK, FK
        Identifier presidential_mandate_id PK, FK
    }
    person |o..o| historical_actor : FK_S01_1
    succession_request |o..o{ audit_event : FK_S02_2
    refund_review |o..o{ audit_event : FK_S02_3
    account_identity |o..o{ privacy_request : FK_S03_1
    media_subject |o..o{ privacy_request : FK_S03_2
    media_asset ||..o{ privacy_request_asset : FK_RS05_2
    ledger_posting ||..o{ disposition_posting : FK_RS08_2
    presidential_mandate ||..o{ disposition_mandate : FK_RS09_2
```

| Relation | Purpose |
| --- | --- |
| [historical_actor](../relation_catalog.md#l-s01) | Protected attribution of an authorized individual or system operation |
| [audit_event](../relation_catalog.md#l-s02) | Time-specific evidence of an administrative, access or security outcome |
| [privacy_request](../relation_catalog.md#l-s03) | Controlled case for account deletion, media removal or other authorized rights handling |
| [privacy_disposition](../relation_catalog.md#l-s04) | Decision and action for one information scope under an applicable retention rule |
| [retention_policy_edition](../relation_catalog.md#l-s06) | One version of a retention rule for a purpose and category |
| [retention_hold](../relation_catalog.md#l-s07) | One authorized exception delaying disposition within a defined scope |
| [privacy_request_asset](../relation_catalog.md#l-rs05) | Preserve privacy request identifies media media asset. |
| [disposition_posting](../relation_catalog.md#l-rs08) | Preserve privacy disposition preserves finance ledger posting. |
| [disposition_mandate](../relation_catalog.md#l-rs09) | Preserve privacy disposition preserves mandate leadership mandate. |
| [disposition_audit](../relation_catalog.md#l-rs10) | Preserve privacy disposition preserves evidence audit event. |
