# Shared concepts · PostgreSQL design

Protected attribution, versioned retention policy, holds and separate dispositions survive when justified. Current access is tracked and revoked through A. Reapply approved disposition before restored access. Q31/Q33 govern particular metadata and surviving linkage.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_shared__historical_actor {
        uuid historical_actor_id PK
        uuid person_id FK
    }
    ldc_shared__audit_event {
        uuid audit_event_id PK
        uuid historical_actor_id FK
        uuid succession_request_id FK
        uuid refund_review_id FK
    }
    ldc_shared__privacy_request {
        uuid privacy_request_id PK
        uuid account_identity_id FK
        uuid media_subject_id FK
    }
    ldc_shared__privacy_disposition {
        uuid privacy_disposition_id PK
        uuid privacy_request_id FK
        uuid decider_actor_id FK
        uuid retention_policy_edition_id FK
    }
    ldc_shared__retention_policy_edition {
        uuid retention_policy_edition_id PK
    }
    ldc_shared__retention_hold {
        uuid retention_hold_id PK
        timestamptz effective_from
        uuid privacy_disposition_id FK
        uuid authorizer_actor_id FK
    }
    ldc_shared__disposition_posting {
        uuid privacy_disposition_id PK, FK
        uuid ledger_posting_id PK, FK
    }
    ldc_shared__disposition_mandate {
        uuid privacy_disposition_id PK, FK
        uuid presidential_mandate_id PK, FK
    }
    ldc_shared__disposition_audit {
        uuid privacy_disposition_id PK, FK
        uuid audit_event_id PK, FK
    }
ldc_shared__historical_actor |o..o{ ldc_shared__audit_event : fk_s02_1
ldc_shared__privacy_request |o..o{ ldc_shared__privacy_disposition : fk_s04_1
ldc_shared__historical_actor ||..o{ ldc_shared__privacy_disposition : fk_s04_2
ldc_shared__retention_policy_edition ||..o{ ldc_shared__privacy_disposition : fk_s04_3
ldc_shared__privacy_disposition ||..o{ ldc_shared__retention_hold : fk_s07_1
ldc_shared__historical_actor ||..o{ ldc_shared__retention_hold : fk_s07_2
ldc_shared__privacy_disposition ||..o{ ldc_shared__disposition_posting : fk_rs08_1
ldc_shared__privacy_disposition ||..o{ ldc_shared__disposition_mandate : fk_rs09_1
ldc_shared__privacy_disposition ||..o{ ldc_shared__disposition_audit : fk_rs10_1
ldc_shared__audit_event ||..o{ ldc_shared__disposition_audit : fk_rs10_2
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).
