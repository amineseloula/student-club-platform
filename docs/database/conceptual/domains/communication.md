# C — Communication

C owns communication history and preferences. It reports authoritative business outcomes supplied by the other domains and keeps delivery details separate from read status.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## C1 — Publishing and access

Define public, verified-student, active-member, role or participant targeting before release. Actual release determines the publication instant. Attachments reference reusable media and inherit any stricter parent conditions.

```mermaid
erDiagram
    C01_Announcement ||..|{ C02_AnnouncementEdition : RC01_has_edition
    C02_AnnouncementEdition ||..o{ C03_AnnouncementTranslation : RC02_expressed_in
    C03_AnnouncementTranslation }o..|| S05_Language : RC03_uses_language
    C02_AnnouncementEdition ||..o{ C04_AudienceSelection : RC04_selects
    C04_AudienceSelection }o..o{ A13_Role : RC05_selects_role
    C04_AudienceSelection }o..o{ B01_Event : RC06_selects_event
    C02_AnnouncementEdition }o..o{ D07_MediaAsset : RC07_attaches
    C02_AnnouncementEdition }o..o| S01_HistoricalActor : RC08_released_by
```

[Question references](../logical_modeling_prerequisites.md) · Q22 Q28 Q29 Q39 Q42

## C2 — Publication snapshot and reading

C05 is the dated person-to-edition association. Anonymous public visibility requires no visitor inventory. Keep one snapshot per selected person, including overlapping grounds. Reading is a separate fact and requires current permission. D031 requires original inclusion and a current original match, including requalification. New audiences need a new edition. Participant selection requires confirmation.

```mermaid
erDiagram
    C02_AnnouncementEdition ||..o{ C05_RecipientSnapshot : RC09_freezes
    C05_RecipientSnapshot }o..|| A01_Person : RC10_identifies
    C05_RecipientSnapshot }o..|{ C04_AudienceSelection : RC11_matched_via
    C05_RecipientSnapshot }o..o{ A15_RoleAssignment : RC12_matched_grant
    C05_RecipientSnapshot }o..o{ B08_Registration : RC13_matched_participation
    C06_AnnouncementReading }o..|| C02_AnnouncementEdition : RC14_tracks_edition
    C06_AnnouncementReading }o..|| A01_Person : RC15_read_by
    C07_Notification }o..o| C05_RecipientSnapshot : RC16_announces_to
```

[Question references](../logical_modeling_prerequisites.md) · Q22 Q23 Q31

## C3 — Notification choices and reminders

A reminder rule expresses a business offset. A scheduled occurrence expresses an intention for one participant. Its actual notice and delivery results are separate. Defaults are 24 hours and 1 hour before the applicable start. Opt-outs cannot silence essential account or registration notices.

```mermaid
erDiagram
    C07_Notification }o..|| A01_Person : RC17_addresses
    C07_Notification }o..|| C09_NotificationTemplate : RC18_uses_template
    C08_NotificationPreference }o..|| A01_Person : RC19_chosen_by
    C08_NotificationPreference }o..|| C09_NotificationTemplate : RC20_governs
    C07_Notification ||..o{ C10_NotificationDelivery : RC21_delivered_through
    B04_EventSchedule ||..o{ C11_ReminderRule : RC22_defines_offsets
    C11_ReminderRule ||..o{ C12_ScheduledReminder : RC23_generates_reminder
    C12_ScheduledReminder }o..|| B08_Registration : RC24_reminds
    C12_ScheduledReminder |o..o| C07_Notification : RC25_materializes_as
    C07_Notification }o..|| S05_Language : RC26_written_in
```

[Question references](../logical_modeling_prerequisites.md) · Q19 Q23 Q24 Q31 Q42

## C4 — Outcome sources

These are alternative typed grounds for a notice. Select the source appropriate to the outcome. Capture the occurrence meaning, even if the owner’s current standing later changes. Account verification and recovery handled externally need no fabricated business event. No delivery can perform an A, B or E decision.

```mermaid
erDiagram
    direction LR
    C07_Notification }o..o| A06_VerificationDecision : RC27_reports_verification
    C07_Notification }o..o| A11_MembershipDecision : RC28_reports_membership
    C07_Notification }o..o| E05_PaymentVerification : RC29_reports_payment
    C07_Notification }o..o| E07_WaiverDecision : RC30_reports_waiver
    C07_Notification }o..o| B08_Registration : RC31_reports_booking
    C07_Notification }o..o| B09_SeatReservation : RC32_reports_expiry
    C07_Notification }o..o| B10_WaitingEntry : RC33_reports_promotion
    C07_Notification }o..o| E08_RefundReview : RC34_reports_review
```

[Question references](../logical_modeling_prerequisites.md) · Q23 Q49 Q52

## C5 — Public contact

A public submission opens an internal thread. Staff correspondence and reply outcomes follow in order. D033 separates handling, staff reading progress and personal notifications. Keep the last read item within its thread. Record attempts, failures and ambiguous inbound matches awaiting authorized review. No member-to-member messaging or group conversation is introduced.

```mermaid
erDiagram
    C13_ContactConversation ||..|{ C14_CorrespondenceItem : RC35_contains_correspondence
    C14_CorrespondenceItem }o..o| S01_HistoricalActor : RC36_handled_by
    C15_StaffReadingProgress }o..|| C13_ContactConversation : RC37_tracks_conversation
    C15_StaffReadingProgress }o..|| A01_Person : RC38_belongs_to_reader
    C15_StaffReadingProgress }o..|| C14_CorrespondenceItem : RC39_last_read_item
    C16_CorrespondenceAttempt }o..o| C14_CorrespondenceItem : RC40_concerns_message
    C16_CorrespondenceAttempt }o..o| S01_HistoricalActor : RC41_assessed_by
```

[Question references](../logical_modeling_prerequisites.md) · Q24 Q31 Q44
