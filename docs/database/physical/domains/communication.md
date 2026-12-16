# Communication · PostgreSQL design

Preserve frozen union and original matching criteria. Current rights are checked before restricted reads. Keep person notice, delivery result and staff progress independent. Same-thread correlation is reviewed under Q24, and ambiguous inbound messages remain restricted.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_comms__announcement {
        uuid announcement_id PK
    }
    ldc_comms__announcement_edition {
        uuid announcement_edition_id PK
        timestamptz published_at
        uuid announcement_id FK
        uuid published_by_actor_id FK
    }
    ldc_comms__audience_criterion {
        uuid audience_criterion_id PK
        uuid announcement_edition_id FK
    }
    ldc_comms__recipient_snapshot {
        uuid recipient_snapshot_id PK
        uuid announcement_edition_id FK
        uuid person_id FK
    }
    ldc_comms__recipient_match {
        uuid recipient_snapshot_id PK, FK
        uuid audience_criterion_id PK, FK
    }
    ldc_comms__recipient_role_match {
        uuid recipient_snapshot_id PK, FK
        uuid role_grant_id PK, FK
        uuid audience_criterion_id PK, FK
    }
    ldc_comms__recipient_event_match {
        uuid recipient_snapshot_id PK, FK
        uuid event_registration_id PK, FK
        uuid audience_criterion_id PK, FK
    }
    ldc_comms__notification {
        uuid notification_id PK
        uuid recipient_snapshot_id FK
        uuid person_id FK
        uuid template_edition_id FK
        uuid reminder_occurrence_id FK
        uuid verification_decision_id FK
        uuid membership_decision_id FK
        uuid payment_verification_id FK
        uuid waiver_decision_id FK
        uuid event_registration_id FK
        uuid seat_reservation_id FK
        uuid waitlist_entry_id FK
        uuid refund_review_id FK
    }
    ldc_comms__notification_delivery {
        uuid notification_delivery_id PK
        uuid notification_id FK
    }
ldc_comms__announcement ||..o{ ldc_comms__announcement_edition : fk_c02_1
ldc_comms__announcement_edition ||..o{ ldc_comms__audience_criterion : fk_c04_1
ldc_comms__announcement_edition ||..o{ ldc_comms__recipient_snapshot : fk_c05_1
ldc_comms__recipient_snapshot |o..o{ ldc_comms__notification : fk_c07_1
ldc_comms__notification ||..o{ ldc_comms__notification_delivery : fk_c10_1
ldc_comms__recipient_snapshot ||..o{ ldc_comms__recipient_match : fk_rc11_1
ldc_comms__audience_criterion ||..o{ ldc_comms__recipient_match : fk_rc11_2
ldc_comms__recipient_snapshot ||..o{ ldc_comms__recipient_role_match : fk_rc12_1
ldc_comms__audience_criterion ||..o{ ldc_comms__recipient_role_match : fk_rc12_3
ldc_comms__recipient_match ||..o{ ldc_comms__recipient_role_match : fk_rc12_4
ldc_comms__recipient_snapshot ||..o{ ldc_comms__recipient_event_match : fk_rc13_1
ldc_comms__audience_criterion ||..o{ ldc_comms__recipient_event_match : fk_rc13_3
ldc_comms__recipient_match ||..o{ ldc_comms__recipient_event_match : fk_rc13_4
```

## Physical view 2

```mermaid
erDiagram
    direction LR
    ldc_comms__contact_conversation {
        uuid contact_conversation_id PK
    }
    ldc_comms__correspondence_item {
        uuid correspondence_item_id PK
        uuid conversation_id FK
        uuid handler_actor_id FK
    }
    ldc_comms__staff_read_progress {
        uuid staff_read_progress_id PK
        uuid conversation_id FK
        uuid reader_person_id FK
        uuid last_read_item_id FK
    }
    ldc_comms__correspondence_attempt {
        uuid correspondence_attempt_id PK
        uuid correspondence_item_id FK
        uuid staff_actor_id FK
    }
ldc_comms__contact_conversation ||..o{ ldc_comms__correspondence_item : fk_c14_1
ldc_comms__contact_conversation ||..o{ ldc_comms__staff_read_progress : fk_c15_1
ldc_comms__correspondence_item ||..o{ ldc_comms__staff_read_progress : fk_c15_3
ldc_comms__correspondence_item |o..o{ ldc_comms__correspondence_attempt : fk_c16_1
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).
