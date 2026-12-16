# B · Events and reservations

Finite and unlimited offers share one booking model. Only current claims consume seats. FIFO uses durable event-local order, rechecks eligibility and preserves the rank of a temporary skip. Keep the eight dimensions of publication, availability, registration, queue, payment satisfaction, ticket, attendance and certificate. Strict time comparison precedes paid confirmation. B14 carries event content without a person or attendance link, and B16 tracks a distinct one-time consumption. Certificate authority relies on attendance alone, regardless of feedback.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Catalogue, schedules and pinned offers

```mermaid
erDiagram
    direction LR
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    event_category {
        Identifier event_category_id PK
    }
    event_translation {
        Identifier event_translation_id PK
        Identifier event_id FK
    }
    event_schedule {
        Identifier event_schedule_id PK
        Identifier event_id FK
    }
    itinerary_item {
        Identifier itinerary_item_id PK
        Identifier event_schedule_id FK
    }
    admission_policy {
        Identifier admission_policy_id PK
        Identifier event_id FK
    }
    event_requirement {
        Identifier event_requirement_id PK
        Identifier admission_policy_id FK
    }
    event_publication {
        Identifier event_publication_id PK
        Identifier event_schedule_id FK
        Identifier admission_policy_id FK
        Identifier publisher_actor_id FK
    }
    event_publication_wording {
        Identifier event_publication_id PK, FK
        Identifier event_translation_id PK, FK
    }
    event_category |o..o{ event : FK_B01_1
    event ||..o{ event_translation : FK_B03_1
    event ||..o{ event_schedule : FK_B04_1
    event_schedule ||..o{ itinerary_item : FK_B05_1
    event ||..o{ admission_policy : FK_B06_1
    admission_policy ||..o{ event_requirement : FK_B07_1
    event_schedule ||..o{ event_publication : FK_B17_1
    admission_policy ||..o{ event_publication : FK_B17_2
    event_publication ||..o{ event_publication_wording : FK_B18_1
    event_translation ||..o{ event_publication_wording : FK_B18_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    event_publication {
        Identifier event_publication_id PK
        Identifier event_schedule_id FK
        Identifier admission_policy_id FK
        Identifier publisher_actor_id FK
    }
    media_asset |o..o{ event : FK_B01_2
    historical_actor |o..o{ event : FK_B01_3
    historical_actor |o..o{ event : FK_B01_4
    historical_actor ||..o{ event_publication : FK_B17_3
```

| Relation | Purpose |
| --- | --- |
| [event](../relation_catalog.md#l-b01) | One club activity from planning to closure |
| [event_category](../relation_catalog.md#l-b02) | Classification for discovering activities |
| [event_translation](../relation_catalog.md#l-b03) | Event presentation in one language |
| [event_schedule](../relation_catalog.md#l-b04) | One dated plan for activity times and booking cutoffs |
| [itinerary_item](../relation_catalog.md#l-b05) | One ordered stage of an event plan |
| [admission_policy](../relation_catalog.md#l-b06) | Effective terms controlling an event offer |
| [event_requirement](../relation_catalog.md#l-b07) | An individual participation instruction or prerequisite |
| [event_publication](../relation_catalog.md#l-b17) | Pin released schedule, terms and wording. Resolve the event through the schedule and require the policy to match. |
| [event_publication_wording](../relation_catalog.md#l-b18) | Reproduce exact published text for each released language |

## Bookings and the waiting list

```mermaid
erDiagram
    direction LR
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
    waitlist_entry {
        Identifier waitlist_entry_id PK
        Identifier event_registration_id FK
    }
    event_registration ||..o| seat_reservation : FK_B09_1
    waitlist_entry |o..o| seat_reservation : FK_B09_2
    event_registration ||..o{ waitlist_entry : FK_B10_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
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
    admission_policy {
        Identifier admission_policy_id PK
        Identifier event_id FK
    }
    event_schedule {
        Identifier event_schedule_id PK
        Identifier event_id FK
    }
    student_identity {
        Identifier student_identity_id PK
        Identifier declared_study_level_id FK
        Identifier person_id FK
    }
    annual_membership {
        Identifier annual_membership_id PK
        Identifier membership_decision_id FK
        Identifier membership_identity_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    event ||..o{ event_registration : FK_B08_1
    admission_policy ||..o{ event_registration : FK_B08_2
    event_schedule ||..o{ event_registration : FK_B08_3
    student_identity ||..o{ event_registration : FK_B08_4
    annual_membership |o..o{ event_registration : FK_B08_5
    historical_actor |o..o{ event_registration : FK_B08_6
```

| Relation | Purpose |
| --- | --- |
| [event_registration](../relation_catalog.md#l-b08) | An individual student’s attempt to secure one event place |
| [seat_reservation](../relation_catalog.md#l-b09) | Capacity claimed for an admitted or temporarily held registration |
| [waitlist_entry](../relation_catalog.md#l-b10) | A dated place in the event’s queue |

## Admission and independent participation evidence

```mermaid
erDiagram
    direction LR
    ticket {
        Identifier ticket_id PK
        Identifier event_registration_id FK
    }
    attendance_record {
        Identifier attendance_record_id PK
        Identifier event_registration_id FK
        Identifier redeemed_ticket_id FK
        Identifier observer_actor_id FK
    }
    attendance_correction {
        Identifier attendance_correction_id PK
        Identifier attendance_record_id FK
        Identifier correcting_actor_id FK
    }
    event_feedback {
        Identifier event_feedback_id PK
        Identifier event_id FK
    }
    event_certificate {
        Identifier event_certificate_id PK
        Identifier attendance_record_id FK
        Identifier rendition_asset_id FK
        Identifier replaced_certificate_id FK
    }
    feedback_eligibility_use {
        Identifier feedback_eligibility_use_id PK
        Identifier attendance_record_id FK
    }
    certificate_status_event {
        Identifier certificate_status_event_id PK
        Identifier event_certificate_id FK
        Identifier attendance_correction_id FK
        Identifier decider_actor_id FK
    }
    ticket |o..o| attendance_record : FK_B12_2
    attendance_record ||..o{ attendance_correction : FK_B13_1
    attendance_record ||..o{ event_certificate : FK_B15_1
    event_certificate |o..o{ event_certificate : FK_B15_3
    attendance_record ||..o| feedback_eligibility_use : FK_B16_1
    event_certificate ||..o{ certificate_status_event : FK_B19_1
    attendance_correction |o..o{ certificate_status_event : FK_B19_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    event_registration {
        Identifier event_registration_id PK
        Identifier event_id FK
        Identifier admission_policy_id FK
        Identifier event_schedule_id FK
        Identifier student_identity_id FK
        Identifier annual_membership_id FK
        Identifier cancellation_actor_id FK
    }
    ticket {
        Identifier ticket_id PK
        Identifier event_registration_id FK
    }
    attendance_record {
        Identifier attendance_record_id PK
        Identifier event_registration_id FK
        Identifier redeemed_ticket_id FK
        Identifier observer_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    attendance_correction {
        Identifier attendance_correction_id PK
        Identifier attendance_record_id FK
        Identifier correcting_actor_id FK
    }
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    event_feedback {
        Identifier event_feedback_id PK
        Identifier event_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    event_certificate {
        Identifier event_certificate_id PK
        Identifier attendance_record_id FK
        Identifier rendition_asset_id FK
        Identifier replaced_certificate_id FK
    }
    certificate_status_event {
        Identifier certificate_status_event_id PK
        Identifier event_certificate_id FK
        Identifier attendance_correction_id FK
        Identifier decider_actor_id FK
    }
    event_registration ||..o{ ticket : FK_B11_1
    event_registration ||..o| attendance_record : FK_B12_1
    historical_actor ||..o{ attendance_record : FK_B12_3
    historical_actor ||..o{ attendance_correction : FK_B13_2
    event ||..o{ event_feedback : FK_B14_1
    media_asset |o..o{ event_certificate : FK_B15_2
    historical_actor ||..o{ certificate_status_event : FK_B19_3
```

| Relation | Purpose |
| --- | --- |
| [ticket](../relation_catalog.md#l-b11) | A unique event admission entitlement for a confirmation |
| [attendance_record](../relation_catalog.md#l-b12) | Original observation of attendance for a registration |
| [attendance_correction](../relation_catalog.md#l-b13) | A reasoned subsequent change to the attendance finding |
| [event_feedback](../relation_catalog.md#l-b14) | Optional evaluation by a confirmed attendee |
| [event_certificate](../relation_catalog.md#l-b15) | Issued evidence of attendance at a certificate-enabled event |
| [feedback_eligibility_use](../relation_catalog.md#l-b16) | Consumption of the one feedback opportunity for an attendance |
| [certificate_status_event](../relation_catalog.md#l-b19) | Preserve repeated suspension, clearance or revocation decisions |
