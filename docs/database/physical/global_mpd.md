# Global PostgreSQL physical model

The selective diagram uses a double underscore between a schema and table name. Edges use canonical FK aliases. A column can be an FK to a table outside the selective diagram. Participation shown is for stored row presence and uniqueness. [Constraint catalog](constraint_catalog.md) records state-dependent minima, exact money and authorization scopes.

```mermaid
erDiagram
    direction LR
    ldc_identity__person {
        uuid person_id PK
    }
    ldc_identity__account_identity {
        uuid account_identity_id PK
        uuid person_id FK
    }
    ldc_identity__student_identity {
        uuid student_identity_id PK
        uuid declared_study_level_id FK
        uuid person_id FK
    }
    ldc_identity__annual_membership {
        uuid annual_membership_id PK
        uuid membership_decision_id FK
        uuid membership_identity_id FK
    }
    ldc_event__event_registration {
        uuid event_registration_id PK
        uuid event_id FK
        uuid admission_policy_id FK
        uuid event_schedule_id FK
        uuid student_identity_id FK
        uuid annual_membership_id FK
        uuid cancellation_actor_id FK
    }
    ldc_event__seat_reservation {
        uuid seat_reservation_id PK
        numeric quoted_amount
        timestamptz payment_due
        uuid event_registration_id FK
        uuid promoted_waitlist_entry_id FK
    }
    ldc_comms__recipient_snapshot {
        uuid recipient_snapshot_id PK
        uuid announcement_edition_id FK
        uuid person_id FK
    }
    ldc_content__media_asset {
        uuid media_asset_id PK
        uuid source_asset_id FK
        uuid supplier_actor_id FK
    }
    ldc_finance__financial_obligation {
        uuid financial_obligation_id PK
        numeric assessed_amount
        uuid annual_membership_id FK
        uuid event_registration_id FK
        uuid annual_fee_edition_id FK
    }
    ldc_finance__payment_receipt {
        uuid payment_receipt_id PK
        numeric received_amount
        uuid payer_person_id FK
        uuid recorder_actor_id FK
    }
    ldc_finance__payment_allocation {
        uuid payment_allocation_id PK
        numeric allocated_amount
        uuid payment_receipt_id FK
        uuid obligation_id FK
        uuid adjusted_allocation_id FK
        uuid attributed_actor_id FK
    }
    ldc_finance__ledger_posting {
        uuid ledger_posting_id PK
        timestamptz posted_at
        uuid posting_decision_id FK
    }
    ldc_shared__historical_actor {
        uuid historical_actor_id PK
        uuid person_id FK
    }
    ldc_shared__privacy_disposition {
        uuid privacy_disposition_id PK
        uuid privacy_request_id FK
        uuid decider_actor_id FK
        uuid retention_policy_edition_id FK
    }
ldc_identity__person |o..o{ ldc_identity__account_identity : fk_a02_1
ldc_identity__person ||..o| ldc_identity__student_identity : fk_a03_2
ldc_identity__student_identity ||..o{ ldc_event__event_registration : fk_b08_4
ldc_identity__annual_membership |o..o{ ldc_event__event_registration : fk_b08_5
ldc_shared__historical_actor |o..o{ ldc_event__event_registration : fk_b08_6
ldc_event__event_registration ||..o| ldc_event__seat_reservation : fk_b09_1
ldc_identity__person ||..o{ ldc_comms__recipient_snapshot : fk_c05_2
ldc_content__media_asset |o..o{ ldc_content__media_asset : fk_d07_1
ldc_shared__historical_actor |o..o{ ldc_content__media_asset : fk_d07_2
ldc_identity__annual_membership |o..o| ldc_finance__financial_obligation : fk_e01_1
ldc_event__event_registration |o..o| ldc_finance__financial_obligation : fk_e01_2
ldc_identity__person ||..o{ ldc_finance__payment_receipt : fk_e03_1
ldc_shared__historical_actor ||..o{ ldc_finance__payment_receipt : fk_e03_2
ldc_finance__payment_receipt ||..o{ ldc_finance__payment_allocation : fk_e04_1
ldc_finance__financial_obligation ||..o{ ldc_finance__payment_allocation : fk_e04_2
ldc_finance__payment_allocation |o..o{ ldc_finance__payment_allocation : fk_e04_3
ldc_shared__historical_actor ||..o{ ldc_finance__payment_allocation : fk_e04_4
ldc_identity__person |o..o| ldc_shared__historical_actor : fk_s01_1
ldc_shared__historical_actor ||..o{ ldc_shared__privacy_disposition : fk_s04_2
```

## Cross-module dependency directions

```mermaid
flowchart LR
    Identity --> Events
    Identity --> Finance
    Events --> Finance
    Finance --> Events
    Identity --> Communication
    Events --> Communication
    Finance --> Communication
    Content --> Events
    Content --> Communication
    Accountability --> Identity
    Accountability --> Finance
    Accountability --> Content
```

Arrows depict authoritative facts consumed, not migration order. Bidirectional service coordination does not imply unrestricted writes or simultaneous ownership. See [transactions](transaction_design.md) and [migration order](migration_plan.md).
