# C · Communication

Use edition, criterion, recipient, all matching evidence and current authorization separately. Union sees confirmed participants and applicable roles or verified/active status. Different dimensions capture notice occurrence, attempt outcome, personal read and contact handling. Stable thread and provider evidence determine permissible matching. A contact progress row belongs to one current authorized staff member and the same conversation as its cited item.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Publishing, audience definition and evidence

```mermaid
erDiagram
    direction LR
    announcement {
        Identifier announcement_id PK
    }
    announcement_edition {
        Identifier announcement_edition_id PK
        Identifier announcement_id FK
        Identifier published_by_actor_id FK
    }
    announcement_translation {
        Identifier announcement_translation_id PK
        Identifier announcement_edition_id FK
    }
    audience_criterion {
        Identifier audience_criterion_id PK
        Identifier announcement_edition_id FK
    }
    recipient_snapshot {
        Identifier recipient_snapshot_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    announcement_read {
        Identifier announcement_read_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    announcement_schedule_approval {
        Identifier announcement_schedule_approval_id PK
        Identifier announcement_edition_id FK
        Identifier approver_actor_id FK
    }
    audience_role {
        Identifier audience_criterion_id PK, FK
        Code role_id PK, FK
    }
    audience_event {
        Identifier audience_criterion_id PK, FK
        Identifier event_id PK, FK
    }
    announcement_attachment {
        Identifier announcement_edition_id PK, FK
        Identifier media_asset_id PK, FK
    }
    recipient_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    recipient_role_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier role_grant_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    recipient_event_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier event_registration_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    announcement ||..o{ announcement_edition : FK_C02_1
    announcement_edition ||..o{ announcement_translation : FK_C03_1
    announcement_edition ||..o{ audience_criterion : FK_C04_1
    announcement_edition ||..o{ recipient_snapshot : FK_C05_1
    announcement_edition ||..o{ announcement_read : FK_C06_1
    announcement_edition ||..o{ announcement_schedule_approval : FK_C17_1
    audience_criterion ||..o{ audience_role : FK_RC05_1
    audience_criterion ||..o{ audience_event : FK_RC06_1
    announcement_edition ||..o{ announcement_attachment : FK_RC07_1
    recipient_snapshot ||..o{ recipient_match : FK_RC11_1
    audience_criterion ||..o{ recipient_match : FK_RC11_2
    recipient_snapshot ||..o{ recipient_role_match : FK_RC12_1
```

### Additional internal relationships

```mermaid
erDiagram
    direction LR
    audience_criterion {
        Identifier audience_criterion_id PK
        Identifier announcement_edition_id FK
    }
    recipient_role_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier role_grant_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    recipient_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    recipient_snapshot {
        Identifier recipient_snapshot_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    recipient_event_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier event_registration_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    audience_criterion ||..o{ recipient_role_match : FK_RC12_3
    recipient_match ||..o{ recipient_role_match : FK_RC12_4
    recipient_snapshot ||..o{ recipient_event_match : FK_RC13_1
    audience_criterion ||..o{ recipient_event_match : FK_RC13_3
    recipient_match ||..o{ recipient_event_match : FK_RC13_4
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    announcement_edition {
        Identifier announcement_edition_id PK
        Identifier announcement_id FK
        Identifier published_by_actor_id FK
    }
    person {
        Identifier person_id PK
    }
    recipient_snapshot {
        Identifier recipient_snapshot_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    announcement_read {
        Identifier announcement_read_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    announcement_schedule_approval {
        Identifier announcement_schedule_approval_id PK
        Identifier announcement_edition_id FK
        Identifier approver_actor_id FK
    }
    role {
        Code role_designation PK
    }
    audience_role {
        Identifier audience_criterion_id PK, FK
        Code role_id PK, FK
    }
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    audience_event {
        Identifier audience_criterion_id PK, FK
        Identifier event_id PK, FK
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
    role_grant {
        Identifier role_grant_id PK
        Identifier person_id FK
        Code role_id FK
        Identifier grantor_actor_id FK
    }
    recipient_role_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier role_grant_id PK, FK
        Identifier audience_criterion_id PK, FK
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
    recipient_event_match {
        Identifier recipient_snapshot_id PK, FK
        Identifier event_registration_id PK, FK
        Identifier audience_criterion_id PK, FK
    }
    historical_actor |o..o{ announcement_edition : FK_C02_2
    person ||..o{ recipient_snapshot : FK_C05_2
    person ||..o{ announcement_read : FK_C06_2
    historical_actor ||..o{ announcement_schedule_approval : FK_C17_2
    role ||..o{ audience_role : FK_RC05_2
    event ||..o{ audience_event : FK_RC06_2
    media_asset ||..o{ announcement_attachment : FK_RC07_2
    role_grant ||..o{ recipient_role_match : FK_RC12_2
    event_registration ||..o{ recipient_event_match : FK_RC13_2
```

| Relation | Purpose |
| --- | --- |
| [announcement](../relation_catalog.md#l-c01) | A communication with its own editorial identity |
| [announcement_edition](../relation_catalog.md#l-c02) | One version offered for immediate or scheduled publication |
| [announcement_translation](../relation_catalog.md#l-c03) | Localized wording of an announcement edition |
| [audience_criterion](../relation_catalog.md#l-c04) | Target criterion for one edition |
| [recipient_snapshot](../relation_catalog.md#l-c05) | One identified recipient selected for an edition at publication |
| [announcement_read](../relation_catalog.md#l-c06) | Personal reading status for one accessible release |
| [announcement_schedule_approval](../relation_catalog.md#l-c17) | Bind scheduling authority to an immutable edition and its audience |
| [audience_role](../relation_catalog.md#l-rc05) | Preserve audience selection selects role role. |
| [audience_event](../relation_catalog.md#l-rc06) | Preserve audience selection selects event event. |
| [announcement_attachment](../relation_catalog.md#l-rc07) | Preserve announcement edition attaches media asset. |
| [recipient_match](../relation_catalog.md#l-rc11) | Preserve recipient snapshot matched via audience selection. |
| [recipient_role_match](../relation_catalog.md#l-rc12) | Preserve recipient snapshot matched grant role assignment. |
| [recipient_event_match](../relation_catalog.md#l-rc13) | Preserve recipient snapshot matched participation registration. |

## Notification history and reminders

```mermaid
erDiagram
    direction LR
    notification {
        Identifier notification_id PK
        Identifier recipient_snapshot_id FK
        Identifier person_id FK
        Identifier template_edition_id FK
        Identifier reminder_occurrence_id FK
        Identifier verification_decision_id FK
        Identifier membership_decision_id FK
        Identifier payment_verification_id FK
        Identifier waiver_decision_id FK
        Identifier event_registration_id FK
        Identifier seat_reservation_id FK
        Identifier waitlist_entry_id FK
        Identifier refund_review_id FK
    }
    notification_preference {
        Identifier notification_preference_id PK
        Identifier person_id FK
        Identifier template_edition_id FK
    }
    notification_template_edition {
        Identifier notification_template_edition_id PK
    }
    notification_delivery {
        Identifier notification_delivery_id PK
        Identifier notification_id FK
    }
    reminder_rule {
        Identifier reminder_rule_id PK
        Identifier event_schedule_id FK
    }
    reminder_occurrence {
        Identifier reminder_occurrence_id PK
        Identifier reminder_rule_id FK
        Identifier event_registration_id FK
    }
    notification_template_edition ||..o{ notification : FK_C07_3
    reminder_occurrence |o..o| notification : FK_C07_4
    notification_template_edition ||..o{ notification_preference : FK_C08_2
    notification ||..o{ notification_delivery : FK_C10_1
    reminder_rule ||..o{ reminder_occurrence : FK_C12_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    recipient_snapshot {
        Identifier recipient_snapshot_id PK
        Identifier announcement_edition_id FK
        Identifier person_id FK
    }
    notification {
        Identifier notification_id PK
        Identifier recipient_snapshot_id FK
        Identifier person_id FK
        Identifier template_edition_id FK
        Identifier reminder_occurrence_id FK
        Identifier verification_decision_id FK
        Identifier membership_decision_id FK
        Identifier payment_verification_id FK
        Identifier waiver_decision_id FK
        Identifier event_registration_id FK
        Identifier seat_reservation_id FK
        Identifier waitlist_entry_id FK
        Identifier refund_review_id FK
    }
    person {
        Identifier person_id PK
    }
    verification_decision {
        Identifier verification_decision_id PK
        Identifier verification_request_id FK
        Identifier reviewer_actor_id FK
    }
    membership_decision {
        Identifier membership_decision_id PK
        Identifier membership_request_id FK
        Identifier reviewer_actor_id FK
    }
    payment_verification {
        Identifier payment_verification_id PK
        Identifier payment_receipt_id FK
        Identifier verifier_actor_id FK
    }
    waiver_decision {
        Identifier waiver_decision_id PK
        Identifier waiver_proposal_id FK
        Identifier decision_actor_id FK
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
    waitlist_entry {
        Identifier waitlist_entry_id PK
        Identifier event_registration_id FK
    }
    recipient_snapshot |o..o{ notification : FK_C07_1
    person ||..o{ notification : FK_C07_2
    verification_decision |o..o{ notification : FK_C07_5
    membership_decision |o..o{ notification : FK_C07_6
    payment_verification |o..o{ notification : FK_C07_7
    waiver_decision |o..o{ notification : FK_C07_8
    event_registration |o..o{ notification : FK_C07_9
    seat_reservation |o..o{ notification : FK_C07_10
    waitlist_entry |o..o{ notification : FK_C07_11
```

```mermaid
erDiagram
    direction LR
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    notification {
        Identifier notification_id PK
        Identifier recipient_snapshot_id FK
        Identifier person_id FK
        Identifier template_edition_id FK
        Identifier reminder_occurrence_id FK
        Identifier verification_decision_id FK
        Identifier membership_decision_id FK
        Identifier payment_verification_id FK
        Identifier waiver_decision_id FK
        Identifier event_registration_id FK
        Identifier seat_reservation_id FK
        Identifier waitlist_entry_id FK
        Identifier refund_review_id FK
    }
    person {
        Identifier person_id PK
    }
    notification_preference {
        Identifier notification_preference_id PK
        Identifier person_id FK
        Identifier template_edition_id FK
    }
    event_schedule {
        Identifier event_schedule_id PK
        Identifier event_id FK
    }
    reminder_rule {
        Identifier reminder_rule_id PK
        Identifier event_schedule_id FK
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
    reminder_occurrence {
        Identifier reminder_occurrence_id PK
        Identifier reminder_rule_id FK
        Identifier event_registration_id FK
    }
    refund_review |o..o{ notification : FK_C07_12
    person ||..o{ notification_preference : FK_C08_1
    event_schedule ||..o{ reminder_rule : FK_C11_1
    event_registration ||..o{ reminder_occurrence : FK_C12_2
```

| Relation | Purpose |
| --- | --- |
| [notification](../relation_catalog.md#l-c07) | An individual notice about a committed outcome |
| [notification_preference](../relation_catalog.md#l-c08) | A person’s channel choice for an optional notice class |
| [notification_template_edition](../relation_catalog.md#l-c09) | Versioned communication purpose and wording |
| [notification_delivery](../relation_catalog.md#l-c10) | Business outcome for one notice and channel |
| [reminder_rule](../relation_catalog.md#l-c11) | An offset chosen for a scheduled event |
| [reminder_occurrence](../relation_catalog.md#l-c12) | One intended reminder for a participant under a rule |

## Public contact and staff activity

```mermaid
erDiagram
    direction LR
    contact_conversation {
        Identifier contact_conversation_id PK
    }
    correspondence_item {
        Identifier correspondence_item_id PK
        Identifier conversation_id FK
        Identifier handler_actor_id FK
    }
    staff_read_progress {
        Identifier staff_read_progress_id PK
        Identifier conversation_id FK
        Identifier reader_person_id FK
        Identifier last_read_item_id FK
    }
    correspondence_attempt {
        Identifier correspondence_attempt_id PK
        Identifier correspondence_item_id FK
        Identifier staff_actor_id FK
    }
    contact_conversation ||..o{ correspondence_item : FK_C14_1
    contact_conversation ||..o{ staff_read_progress : FK_C15_1
    correspondence_item ||..o{ staff_read_progress : FK_C15_3
    correspondence_item |o..o{ correspondence_attempt : FK_C16_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    correspondence_item {
        Identifier correspondence_item_id PK
        Identifier conversation_id FK
        Identifier handler_actor_id FK
    }
    person {
        Identifier person_id PK
    }
    staff_read_progress {
        Identifier staff_read_progress_id PK
        Identifier conversation_id FK
        Identifier reader_person_id FK
        Identifier last_read_item_id FK
    }
    correspondence_attempt {
        Identifier correspondence_attempt_id PK
        Identifier correspondence_item_id FK
        Identifier staff_actor_id FK
    }
    historical_actor |o..o{ correspondence_item : FK_C14_2
    person ||..o{ staff_read_progress : FK_C15_2
    historical_actor |o..o{ correspondence_attempt : FK_C16_2
```

| Relation | Purpose |
| --- | --- |
| [contact_conversation](../relation_catalog.md#l-c13) | A public inquiry and its staff handling history |
| [correspondence_item](../relation_catalog.md#l-c14) | One inbound, outbound or follow-up message |
| [staff_read_progress](../relation_catalog.md#l-c15) | One authorized reader’s position in one contact thread |
| [correspondence_attempt](../relation_catalog.md#l-c16) | One outbound attempt or incoming matching assessment |
