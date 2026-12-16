# B — Events and reservations

B owns the published offer, capacity and attendance. An individual can be entirely eligible as a student without joining. The student, active-member and satisfied-dues modes are increasingly restrictive.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## B1 — Publication and offer

Publication is separate from accepting applications. Preserve schedule and policy editions when dates, fees or seat terms change. Requirements and itinerary items are repeated, ordered or classified business facts. An event category carries no financial authority. D028 requires accountable whole-event cancellation and preservation of terms. Stop promotion and reminders on closure.

```mermaid
erDiagram
    direction LR
    B01_Event }o..o| B02_EventCategory : RB01_classified_as
    B01_Event ||..o{ B03_EventTranslation : RB02_described_in
    B03_EventTranslation }o..|| S05_Language : RB03_localized_in
    B01_Event ||..o{ B04_EventSchedule : RB04_scheduled_by
    B04_EventSchedule ||..o{ B05_ItineraryItem : RB05_orders
    B01_Event ||..o{ B06_AdmissionPolicy : RB06_governed_by
    B06_AdmissionPolicy ||..o{ B07_EventRequirement : RB07_specifies
    B01_Event }o..o| D07_MediaAsset : RB08_illustrated_by
    B01_Event }o..o| S01_HistoricalActor : RB09_published_by
    B01_Event }o..o| S01_HistoricalActor : RB29_cancelled_by
```

[Question references](../logical_modeling_prerequisites.md) · Q18 Q19 Q28 Q39 Q42 Q43 Q47

## B2 — Registration and capacity

The person reached through academic status must be the registrant. A member gate also needs RA17 and the correct annual term. A queue claim consumes nothing. On promotion the same registration acquires a seat, never a second booking. B09 covers a live paid hold and the continued claim after confirmation. D029 preserves skipped ranks, permits eligible tail reentry and caps promoted payment time. Completion at the cutoff expires the claim.

```mermaid
erDiagram
    direction LR
    A01_Person ||..o{ B08_Registration : RB10_registers
    B08_Registration }o..|| B01_Event : RB11_requests_place
    B08_Registration }o..|| B06_AdmissionPolicy : RB12_evaluated_under
    B08_Registration }o..|| B04_EventSchedule : RB13_uses_schedule
    B08_Registration }o..|| A03_StudentIdentity : RB14_qualifies_through
    B08_Registration }o..o| A12_AnnualMembership : RB15_relies_on
    B08_Registration ||..o| B09_SeatReservation : RB16_claims
    B08_Registration ||..o{ B10_WaitingEntry : RB17_queues
    B10_WaitingEntry |o..o| B09_SeatReservation : RB18_promotes_into
    B08_Registration }o..o| S01_HistoricalActor : RB30_withdrawn_by
```

[Question references](../logical_modeling_prerequisites.md) · Q07 Q10 Q18 Q19 Q43

## B3 — Participation evidence

A QR redemption supplies an optional route to the same original observation as manual admission. An amendment changes the current finding without adding attendance. Feedback and proof each depend on confirmed presence and are independent of each other. RB25 now records at most one eligibility use per attendance. RB28 attaches a response to an event only. No enduring link connects B14 and B16. Suspended, revoked and replacement certificates preserve one history with at most one effective proof.

```mermaid
erDiagram
    B08_Registration ||..o{ B11_Ticket : RB19_entitles
    B08_Registration ||..o| B12_AttendanceRecord : RB20_admits
    B11_Ticket |o..o| B12_AttendanceRecord : RB21_redeemed_for
    B12_AttendanceRecord }o..|| S01_HistoricalActor : RB22_observed_by
    B12_AttendanceRecord ||..o{ B13_AttendanceCorrection : RB23_amended_by
    B13_AttendanceCorrection }o..|| S01_HistoricalActor : RB24_corrected_by
    B12_AttendanceRecord ||..o| B16_FeedbackEligibilityUse : RB25_consumes_feedback_eligibility
    B12_AttendanceRecord ||..o{ B15_EventCertificate : RB26_qualifies_proof
    B15_EventCertificate }o..o| D07_MediaAsset : RB27_represented_by
    B14_EventFeedback }o..|| B01_Event : RB28_evaluates_event
    B15_EventCertificate }o..o| B15_EventCertificate : RB31_replaces_proof
```

[Question references](../logical_modeling_prerequisites.md) · Q20 Q21 Q31
