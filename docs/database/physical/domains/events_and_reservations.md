# Events and reservations · PostgreSQL design

Capture exact effective offer, eligibility and payment deadline. Preserve the event guard, one live claim and FIFO eligible promotion. Paid equality expires. Ticket observation and correction coexist without duplicate attendance. Keep B14 detached from B16 and certificate eligibility independent. Q21 governs editing and retained linkage.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_event__event {
        uuid event_id PK
        timestamptz published_at
        uuid event_category_id FK
        uuid cover_asset_id FK
        uuid publisher_actor_id FK
        uuid cancellation_actor_id FK
    }
    ldc_event__event_translation {
        uuid event_translation_id PK
        uuid event_id FK
    }
    ldc_event__event_schedule {
        uuid event_schedule_id PK
        timestamptz effective_from
        uuid event_id FK
    }
    ldc_event__admission_policy {
        uuid admission_policy_id PK
        timestamptz effective_from
        numeric price
        uuid event_id FK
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
    ldc_event__waitlist_entry {
        uuid waitlist_entry_id PK
        uuid event_registration_id FK
    }
    ldc_event__event_publication {
        uuid event_publication_id PK
        uuid event_schedule_id FK
        uuid admission_policy_id FK
        uuid publisher_actor_id FK
    }
ldc_event__event ||..o{ ldc_event__event_translation : fk_b03_1
ldc_event__event ||..o{ ldc_event__event_schedule : fk_b04_1
ldc_event__event ||..o{ ldc_event__admission_policy : fk_b06_1
ldc_event__event ||..o{ ldc_event__event_registration : fk_b08_1
ldc_event__admission_policy ||..o{ ldc_event__event_registration : fk_b08_2
ldc_event__event_schedule ||..o{ ldc_event__event_registration : fk_b08_3
ldc_event__event_registration ||..o| ldc_event__seat_reservation : fk_b09_1
ldc_event__waitlist_entry |o..o| ldc_event__seat_reservation : fk_b09_2
ldc_event__event_registration ||..o{ ldc_event__waitlist_entry : fk_b10_1
ldc_event__event_schedule ||..o{ ldc_event__event_publication : fk_b17_1
ldc_event__admission_policy ||..o{ ldc_event__event_publication : fk_b17_2
```

## Physical view 2

```mermaid
erDiagram
    direction LR
    ldc_event__event_registration {
        uuid event_registration_id PK
        uuid event_id FK
        uuid admission_policy_id FK
        uuid event_schedule_id FK
        uuid student_identity_id FK
        uuid annual_membership_id FK
        uuid cancellation_actor_id FK
    }
    ldc_event__ticket {
        uuid ticket_id PK
        uuid event_registration_id FK
    }
    ldc_event__attendance_record {
        uuid attendance_record_id PK
        uuid event_registration_id FK
        uuid redeemed_ticket_id FK
        uuid observer_actor_id FK
    }
    ldc_event__attendance_correction {
        uuid attendance_correction_id PK
        uuid attendance_record_id FK
        uuid correcting_actor_id FK
    }
    ldc_event__event_feedback {
        uuid event_feedback_id PK
        uuid event_id FK
    }
    ldc_event__event_certificate {
        uuid event_certificate_id PK
        uuid attendance_record_id FK
        uuid rendition_asset_id FK
        uuid replaced_certificate_id FK
    }
    ldc_event__feedback_eligibility_use {
        uuid feedback_eligibility_use_id PK
        uuid attendance_record_id FK
    }
    ldc_event__certificate_status_event {
        uuid certificate_status_event_id PK
        uuid event_certificate_id FK
        uuid attendance_correction_id FK
        uuid decider_actor_id FK
    }
ldc_event__event_registration ||..o{ ldc_event__ticket : fk_b11_1
ldc_event__event_registration ||..o| ldc_event__attendance_record : fk_b12_1
ldc_event__ticket |o..o| ldc_event__attendance_record : fk_b12_2
ldc_event__attendance_record ||..o{ ldc_event__attendance_correction : fk_b13_1
ldc_event__attendance_record ||..o{ ldc_event__event_certificate : fk_b15_1
ldc_event__event_certificate |o..o{ ldc_event__event_certificate : fk_b15_3
ldc_event__attendance_record ||..o| ldc_event__feedback_eligibility_use : fk_b16_1
ldc_event__event_certificate ||..o{ ldc_event__certificate_status_event : fk_b19_1
ldc_event__attendance_correction |o..o{ ldc_event__certificate_status_event : fk_b19_2
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).
