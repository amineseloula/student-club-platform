# Global logical model

The diagram selects the key ownership boundaries from the [canonical catalog](relation_catalog.md). Parent participation indicates the minimum on an existing child. Parent-to-child minima that strengthen at publication, authorization or completion are in the [integrity catalog](integrity_constraints.md). PK and FK indicate the logical keys. Edge labels identify the corresponding key definitions.

```mermaid
erDiagram
    direction LR
    person {
        Identifier person_id PK
    }
    account_identity {
        Identifier account_identity_id PK
        Identifier person_id FK
    }
    student_identity {
        Identifier student_identity_id PK
        Identifier declared_study_level_id FK
        Identifier person_id FK
    }
    membership_identity {
        Identifier membership_identity_id PK
        Identifier student_identity_id FK
    }
    annual_membership {
        Identifier annual_membership_id PK
        Identifier membership_decision_id FK
        Identifier membership_identity_id FK
    }
    event_registration {
        Identifier event_registration_id PK
        Identifier event_id FK
        Identifier admission_policy_id FK
        Identifier event_schedule_id FK
        Identifier student_identity_id FK
        Identifier annual_membership_id FK
        Identifier cancellation_actor_id FK
    }
    seat_reservation {
        Identifier seat_reservation_id PK
        Identifier event_registration_id FK
        Identifier promoted_waitlist_entry_id FK
    }
    financial_obligation {
        Identifier financial_obligation_id PK
        Identifier annual_membership_id FK
        Identifier event_registration_id FK
        Identifier annual_fee_edition_id FK
    }
    payment_allocation {
        Identifier payment_allocation_id PK
        Identifier payment_receipt_id FK
        Identifier obligation_id FK
        Identifier adjusted_allocation_id FK
        Identifier attributed_actor_id FK
    }
    payment_receipt {
        Identifier payment_receipt_id PK
        Identifier payer_person_id FK
        Identifier recorder_actor_id FK
    }
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    refund_decision {
        Identifier refund_decision_id PK
        Identifier refund_review_id FK
        Identifier authorizer_actor_id FK
    }
    refund_execution {
        Identifier refund_execution_id PK
        Identifier refund_decision_id FK
        Identifier executor_actor_id FK
    }
    recipient_snapshot {
        Identifier recipient_snapshot_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    announcement_edition {
        Identifier announcement_edition_id PK
        Identifier announcement_id FK
        Identifier published_by_actor_id FK
    }
    announcement_read {
        Identifier announcement_read_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    announcement_attachment {
        Identifier announcement_edition_id PK, FK
        Identifier media_asset_id PK, FK
    }
    privacy_request {
        Identifier privacy_request_id PK
        Identifier account_identity_id FK
        Identifier media_subject_id FK
    }
    publication_review {
        Identifier publication_review_id PK
        Identifier consent_withdrawal_id FK
        Identifier reviewed_asset_id FK
        Identifier content_release_id FK
        Identifier replacement_asset_id FK
        Identifier reviewer_actor_id FK
        Identifier privacy_request_id FK
    }
    retention_policy_edition {
        Identifier retention_policy_edition_id PK
    }
    privacy_disposition {
        Identifier privacy_disposition_id PK
        Identifier privacy_request_id FK
        Identifier decider_actor_id FK
        Identifier retention_policy_edition_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    person |o..o{ account_identity : FK_A02_1
    student_identity ||..o| membership_identity : FK_A09_1
    membership_identity ||..o{ annual_membership : FK_A12_2
    student_identity ||..o{ event_registration : FK_B08_4
    event_registration ||..o| seat_reservation : FK_B09_1
    annual_membership |o..o| financial_obligation : FK_E01_1
    event_registration |o..o| financial_obligation : FK_E01_2
    financial_obligation ||..o{ payment_allocation : FK_E04_2
    payment_receipt ||..o{ payment_allocation : FK_E04_1
    seat_reservation |o..o| refund_review : FK_E08_2
    refund_decision ||..o{ refund_execution : FK_E11_1
    person ||..o{ recipient_snapshot : FK_C05_2
    announcement_edition ||..o{ announcement_read : FK_C06_1
    media_asset ||..o{ announcement_attachment : FK_RC07_2
    privacy_request |o..o{ publication_review : FK_D12_6
    retention_policy_edition ||..o{ privacy_disposition : FK_S04_3
    person |o..o| historical_actor : FK_S01_1
```

See the [domain views](README.md) for the main relation families. The [ownership matrix](cross_module_dependencies.md) and [transaction contracts](transaction_boundaries.md) describe cross-domain reads and writes.
