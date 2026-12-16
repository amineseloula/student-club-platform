# Logical data dictionary

The [logical domains](modeling_conventions.md) apply independent of storage types. A presence rule can strengthen at a named transition. Derived values have a separate [catalog](derived_data_catalog.md). Data classification follows the most restrictive underlying evidence. A concept’s complete attribute mapping appears in the [transformation matrix](conceptual_to_logical_mapping.md).

| Relation | Attribute | Domain and vocabulary | Presence | Key or dependency | Conceptual origin | Meaning |
| --- | --- | --- | --- | --- | --- | --- |
| L-A01 | `person_id` | Identifier | Mandatory | PK | A01 · Person reference | Identifies this person across its history. |
| L-A01 | `preferred_name` | Text | Optional | — | A01 · Preferred name | Name used on authorized profile views. |
| L-A01 | `biography` | Text | Optional | — | A01 · Biography | Optional self-description. |
| L-A01 | `profile_contact` | Text | Optional | — | A01 · Profile contact | Contact information supplied for permitted club use. |
| L-A01 | `preferred_language_code` | LanguageCode | Optional | — | RA10 | Person prefers Language through RA10. |
| L-A02 | `account_identity_id` | Identifier | Mandatory | PK | A02 · Account identity reference | Identifies this account identity across its history. |
| L-A02 | `institutional_email` | Text | Optional | — | A02 · Institutional email | Required during enrollment and live access, verified exact estin.dz domain |
| L-A02 | `mailbox_confirmed_at` | Instant | Optional | — | A02 · Mailbox confirmed at | When institutional ownership was confirmed. |
| L-A02 | `access_standing` | Code · A02.access_standing | Mandatory | — | A02 · Access standing | Whether ordinary use is permitted. |
| L-A02 | `revoked_at` | Instant | Optional | — | A02 · Revoked at | When further use was withdrawn. |
| L-A02 | `person_id` | Identifier | Optional | FK-A02-1 | RA01 | Account identity references Person through RA01. |
| L-A02 | `provider_namespace` | Code · A02.provider_namespace | Optional | unique when present | Supporting logical fact | Recorded provider namespace for account identity. |
| L-A02 | `external_subject` | ExternalAuth | Optional | unique when present | Supporting logical fact | Recorded external subject for account identity. |
| L-A03 | `student_identity_id` | Identifier | Mandatory | PK | A03 · Student identity reference | Identifies this student identity across its history. |
| L-A03 | `declared_study_level_id` | Identifier | Optional | FK-A03-1 | A03 · Study year | Latest separately reported study level where supplied. The reviewed evidence lives on each request. |
| L-A03 | `person_id` | Identifier | Mandatory | FK-A03-2 · AK | RA02 | Student identity references Person through RA02. |
| L-A04 | `academic_identifier_assignment_id` | Identifier | Mandatory | PK | A04 · Academic identifier assignment reference | Identifies this academic identifier assignment across its history. |
| L-A04 | `academic_number` | Text | Mandatory | — | A04 · Academic number | Original student number as submitted to ESTIN verification. |
| L-A04 | `valid_from` | Instant | Mandatory | — | A04 · Valid from | Beginning of the recognized assignment. |
| L-A04 | `valid_until` | Instant | Optional | — | A04 · Valid until | End of use by this person. |
| L-A04 | `verification_evidence` | Text | Mandatory | — | A04 · Verification evidence | Basis on which the number was accepted. |
| L-A04 | `authorized_at` | Instant | Mandatory | — | A04 · Authorized at | When the authorized change was recorded. |
| L-A04 | `comparison_value` | Text | Mandatory | — | A04 · Comparison value | Result under approved equivalence rules, preserving the submitted academic number. |
| L-A04 | `identifier_rule_edition_id` | Identifier | Mandatory | FK-A04-1 | A04 · Rule edition | Institutional validation and comparison policy used for this assignment. |
| L-A04 | `student_identity_id` | Identifier | Mandatory | FK-A04-2 | RA03 | Academic identifier assignment references Student identity through RA03. |
| L-A04 | `authorized_actor_id` | Identifier | Mandatory | FK-A04-3 | RA04 | Academic identifier assignment authorized by Historical actor through RA04. |
| L-A05 | `verification_request_id` | Identifier | Mandatory | PK | A05 · Verification request reference | Identifies this verification request across its history. |
| L-A05 | `submitted_at` | Instant | Mandatory | — | A05 · Submitted at | When the student asked for review. |
| L-A05 | `evidence_description` | Text | Mandatory | — | A05 · Evidence description | Submitted proof and its protected provenance under the reviewed policy. |
| L-A05 | `review_progress` | Code · A05.review_progress | Mandatory | — | A05 · Review progress | Whether the request still awaits review. |
| L-A05 | `verification_purpose` | Code · A05.verification_purpose | Mandatory | — | A05 · Verification purpose | Distinct basis of the pending review, including identifier change. |
| L-A05 | `submitted_identifier` | Text | Mandatory | — | A05 · Submitted identifier | Unaltered claim, including leading zeros and any ambiguous spelling. |
| L-A05 | `review_policy_edition_id` | Identifier | Mandatory | FK-A05-1 | A05 · Policy edition | Verification requirements used for this attempt. |
| L-A05 | `withdrawn_at` | Instant | Optional | — | A05 · Withdrawn at | Withdrawal closing this attempt. |
| L-A05 | `student_identity_id` | Identifier | Mandatory | FK-A05-2 | RA05 | Verification request references Student identity through RA05. |
| L-A05 | `program_edition_id` | Identifier | Optional | FK-A05-3 | RA08 | Verification request declares Academic program through RA08. |
| L-A05 | `study_level_edition_id` | Identifier | Optional | FK-A05-4 | RA32 | Verification request declares level Study level through RA32. |
| L-A06 | `verification_decision_id` | Identifier | Mandatory | PK | A06 · Verification decision reference | Identifies this verification decision across its history. |
| L-A06 | `finding` | Code · A06.finding | Mandatory | — | A06 · Finding | Board finding on the identity claim. |
| L-A06 | `decided_at` | Instant | Mandatory | — | A06 · Decided at | When the board reached its finding. |
| L-A06 | `finding_basis` | Text | Mandatory | — | A06 · Finding basis | Justification supporting the outcome. |
| L-A06 | `verification_request_id` | Identifier | Mandatory | FK-A06-1 · AK | RA06 | Verification decision references Verification request through RA06. |
| L-A06 | `reviewer_actor_id` | Identifier | Mandatory | FK-A06-2 | RA07 | Verification decision decided by Historical actor through RA07. |
| L-A07 | `academic_program_edition_id` | Identifier | Mandatory | PK | A07 · Academic program reference | Identifies this academic program across its history. |
| L-A07 | `program_label` | Text | Mandatory | — | A07 · Program label | Official program designation for the dated code. |
| L-A07 | `effective_from` | Date | Optional | unique when present | A07 · Effective from | First applicable calendar day. |
| L-A07 | `retired_on` | Date | Optional | — | A07 · Retired on | End of availability for new claims. |
| L-A07 | `program_code` | Text | Mandatory | unique when present | A07 · Program code | ESTIN code for the applicable dated program edition. |
| L-A08 | `academic_year_id` | Identifier | Mandatory | PK | A08 · Academic year reference | Identifies this academic year across its history. |
| L-A08 | `year_designation` | Code · A08.year_designation | Mandatory | AK | A08 · Year designation | Human designation of the target year. |
| L-A08 | `starts_on` | Date | Mandatory | — | A08 · Starts on | Beginning of the academic period. |
| L-A08 | `ends_on` | Date | Mandatory | — | A08 · Ends on | End of that period. |
| L-A08 | `applications_open` | Instant | Optional | — | A08 · Applications open | Inclusive start of regular intake. |
| L-A08 | `applications_close` | Instant | Optional | — | A08 · Applications close | Exclusive end of regular intake. |
| L-A08 | `late_opening` | Instant | Optional | — | A08 · Late opening | First instant of the configured late window. |
| L-A08 | `late_closing` | Instant | Optional | — | A08 · Late closing | End of the late submission interval. |
| L-A08 | `late_criteria` | Text | Optional | — | A08 · Late criteria | Conditions applied to late applications. |
| L-A09 | `membership_identity_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable local membership identity. |
| L-A09 | `permanent_ldc_number` | OpaqueReference | Mandatory | AK | A09 · Permanent LDC number | Identifies this club membership identity across its history. |
| L-A09 | `first_admitted_at` | Instant | Mandatory | — | A09 · First admitted at | When permanent affiliation first arose. |
| L-A09 | `student_identity_id` | Identifier | Mandatory | FK-A09-1 · AK | RA11 | Club membership identity references Student identity through RA11. |
| L-A10 | `membership_request_id` | Identifier | Mandatory | PK | A10 · Membership request reference | Identifies this membership request across its history. |
| L-A10 | `request_kind` | Code · A10.request_kind | Mandatory | — | A10 · Request kind | Initial application or renewal |
| L-A10 | `submitted_at` | Instant | Mandatory | — | A10 · Submitted at | When the applicant lodged this attempt. |
| L-A10 | `academic_statement` | Text | Optional | — | A10 · Academic statement | Submitted academic evidence and exact wording examined for this attempt. |
| L-A10 | `terms_reviewed` | Text | Optional | — | A10 · Terms reviewed | Membership terms presented for this attempt. |
| L-A10 | `terms_accepted_at` | Instant | Optional | — | A10 · Terms accepted at | When the applicant accepted the applicable version. |
| L-A10 | `review_stage` | Code · A10.review_stage | Mandatory | — | A10 · Review stage | Progress toward a board disposition. |
| L-A10 | `review_policy_edition_id` | Identifier | Mandatory | FK-A10-1 | A10 · Policy edition | Terms and intake policy applicable at submission. |
| L-A10 | `late_basis` | Text | Optional | — | A10 · Late basis | Evidence qualifying this attempt for the late window. |
| L-A10 | `withdrawn_at` | Instant | Optional | — | A10 · Withdrawn at | End of a withdrawn application. |
| L-A10 | `student_identity_id` | Identifier | Mandatory | FK-A10-2 | RA12 | Membership request references Student identity through RA12. |
| L-A10 | `academic_year_id` | Identifier | Mandatory | FK-A10-3 | RA13 | Membership request targets Academic year through RA13. |
| L-A10 | `renewing_membership_id` | Identifier | Optional | FK-A10-4 | RA19 | Membership request renews Club membership identity through RA19. |
| L-A10 | `program_edition_id` | Identifier | Mandatory | FK-A10-5 | RA33 | Membership request submits program Academic program through RA33. |
| L-A10 | `study_level_edition_id` | Identifier | Mandatory | FK-A10-6 | RA34 | Membership request submits level Study level through RA34. |
| L-A11 | `membership_decision_id` | Identifier | Mandatory | PK | A11 · Membership decision reference | Identifies this membership decision across its history. |
| L-A11 | `outcome` | Code · A11.outcome | Mandatory | — | A11 · Outcome | Approval or rejection |
| L-A11 | `decision_time` | Instant | Mandatory | — | A11 · Decision time | When approval or refusal became effective. |
| L-A11 | `review_reason` | Text | Mandatory | — | A11 · Review reason | Authorized rationale for approval or refusal. |
| L-A11 | `membership_request_id` | Identifier | Mandatory | FK-A11-1 · AK | RA14 | Membership decision references Membership request through RA14. |
| L-A11 | `reviewer_actor_id` | Identifier | Mandatory | FK-A11-2 | RA15 | Membership decision reviewed by Historical actor through RA15. |
| L-A12 | `annual_membership_id` | Identifier | Mandatory | PK | A12 · Annual membership reference | Identifies this annual membership across its history. |
| L-A12 | `effective_from` | Date | Mandatory | — | A12 · Effective from | First effective day of the approved term. |
| L-A12 | `effective_until` | Date | Mandatory | — | A12 · Effective until | End of entitlement for this term. |
| L-A12 | `membership_decision_id` | Identifier | Mandatory | FK-A12-1 · AK | RA16 | Annual membership references Membership decision through RA16. |
| L-A12 | `membership_identity_id` | Identifier | Mandatory | FK-A12-2 | RA17 | Annual membership references Club membership identity through RA17. |
| L-A13 | `role_designation` | Code · A13.role_designation | Mandatory | PK | A13 · Role designation | Identifies this role across its history. |
| L-A13 | `role_name` | Text | Mandatory | — | A13 · Role name | Human title of the responsibility. |
| L-A13 | `responsibility` | Text | Mandatory | — | A13 · Responsibility | Duties delegated through this role. |
| L-A13 | `privileged` | Boolean | Mandatory | — | A13 · Privileged | Whether privileged-account assurance applies. |
| L-A14 | `permission_designation` | Code · A14.permission_designation | Mandatory | PK | A14 · Permission designation | Identifies this permission across its history. |
| L-A14 | `capability_name` | Text | Mandatory | — | A14 · Capability name | Business name of the capability. |
| L-A14 | `permitted_operation` | Text | Mandatory | — | A14 · Permitted operation | Action the capability permits. |
| L-A14 | `resource_scope` | Text | Mandatory | — | A14 · Resource scope | Class of records or situations covered. |
| L-A15 | `role_grant_id` | Identifier | Mandatory | PK | A15 · Role assignment reference | Identifies this role assignment across its history. |
| L-A15 | `starts_at` | Instant | Mandatory | — | A15 · Starts at | Start of delegated authority. |
| L-A15 | `ends_at` | Instant | Optional | — | A15 · Ends at | Scheduled or actual loss of authority. |
| L-A15 | `granted_at` | Instant | Mandatory | — | A15 · Granted at | When the grant decision was made. |
| L-A15 | `revocation_reason` | Text | Optional | — | A15 · Revocation reason | Why the grant was ended early. |
| L-A15 | `person_id` | Identifier | Mandatory | FK-A15-1 | RA22 | Role assignment references Person through RA22. |
| L-A15 | `role_id` | Code | Mandatory | FK-A15-2 | RA23 | Role assignment confers Role through RA23. |
| L-A15 | `grantor_actor_id` | Identifier | Mandatory | FK-A15-3 | RA25 | Role assignment issued by Historical actor through RA25. |
| L-A15 | `revoked_at` | Instant | Optional | — | Supporting logical fact | Recorded revoked at for role grant. |
| L-A16 | `presidential_mandate_id` | Identifier | Mandatory | PK | A16 · Leadership mandate reference | Identifies this leadership mandate across its history. |
| L-A16 | `term_start` | Instant | Mandatory | — | A16 · Term start | Planned beginning of the presidency. |
| L-A16 | `term_end` | Instant | Mandatory | — | A16 · Term end | Planned limit of the presidency. |
| L-A16 | `mandate_standing` | Code · A16.mandate_standing | Mandatory | — | A16 · Mandate standing | Whether scheduled, effective or ended. |
| L-A16 | `actual_end` | Instant | Optional | — | A16 · Actual end | Observed cessation if different from plan. |
| L-A16 | `role_grant_id` | Identifier | Mandatory | FK-A16-1 · AK | RA26 | Leadership mandate references Role assignment through RA26. |
| L-A16 | `installed_by_request_id` | Identifier | Optional | FK-A16-2 · unique when present | RA31 | Leadership mandate references Succession request through RA31. |
| L-A17 | `succession_request_id` | Identifier | Mandatory | PK | A17 · Succession request reference | Identifies this succession request across its history. |
| L-A17 | `proposed_at` | Instant | Mandatory | — | A17 · Proposed at | When the incumbent made the offer. |
| L-A17 | `proposed_start` | Instant | Mandatory | — | A17 · Proposed start | Requested handover instant. |
| L-A17 | `proposed_end` | Instant | Mandatory | — | A17 · Proposed end | Requested end of the next mandate. |
| L-A17 | `proposal_outcome` | Code · A17.proposal_outcome | Mandatory | — | A17 · Proposal outcome | Progress or disposition of this offer. |
| L-A17 | `offer_expires` | Instant | Optional | — | A17 · Offer expires | Last point for responding if policy defines one. |
| L-A17 | `outgoing_mandate_id` | Identifier | Mandatory | FK-A17-1 | RA27 | Succession request references Leadership mandate through RA27. |
| L-A17 | `nominee_membership_id` | Identifier | Mandatory | FK-A17-2 | RA28 | Succession request nominates Club membership identity through RA28. |
| L-A17 | `outcome_at` | Instant | Optional | — | Supporting logical fact | Recorded outcome at for succession request. |
| L-A17 | `closure_evidence` | Evidence | Optional | — | Supporting logical fact | Recorded closure evidence for succession request. |
| L-A18 | `succession_response_id` | Identifier | Mandatory | PK | A18 · Succession response reference | Identifies this succession response across its history. |
| L-A18 | `response` | Code · A18.response | Mandatory | — | A18 · Response | Acceptance or refusal |
| L-A18 | `responded_at` | Instant | Mandatory | — | A18 · Responded at | When the candidate communicated the decision. |
| L-A18 | `assurance_finding` | Code · A18.assurance_finding | Mandatory | — | A18 · Assurance finding | Evidence of sufficient assurance without secret material. |
| L-A18 | `succession_request_id` | Identifier | Mandatory | FK-A18-1 · AK | RA29 | Succession response references Succession request through RA29. |
| L-A18 | `responder_actor_id` | Identifier | Mandatory | FK-A18-2 | RA30 | Succession response given by Historical actor through RA30. |
| L-A19 | `club_configuration_edition_id` | Identifier | Mandatory | PK | A19 · Club configuration edition reference | Identifies this club configuration edition across its history. |
| L-A19 | `club_name` | Text | Mandatory | — | A19 · Club name | Authorized name of the single club. |
| L-A19 | `effective_from` | Instant | Mandatory | — | A19 · Effective from | Beginning of this settings edition. |
| L-A19 | `effective_until` | Instant | Optional | — | A19 · Effective until | When this edition was superseded. |
| L-A19 | `calendar_policy` | Text | Optional | — | A19 · Calendar policy | Approved interpretation of club calendar settings. |
| L-A19 | `issuer_actor_id` | Identifier | Mandatory | FK-A19-1 | RA21 | Club configuration edition issued by Historical actor through RA21. |
| L-A20 | `calendar_interval_id` | Identifier | Mandatory | PK | A20 · Calendar interval reference | Identifies this calendar interval across its history. |
| L-A20 | `interval_kind` | Code · A20.interval_kind | Mandatory | — | A20 · Interval kind | Purpose of this period such as term or closure. |
| L-A20 | `label` | Text | Mandatory | — | A20 · Label | Name displayed in the club calendar. |
| L-A20 | `start_date` | Date | Mandatory | — | A20 · Start date | First affected calendar day. |
| L-A20 | `end_date` | Date | Mandatory | — | A20 · End date | End of the calendar period. |
| L-A20 | `academic_year_id` | Identifier | Mandatory | FK-A20-1 | RA20 | Calendar interval references Academic year through RA20. |
| L-A21 | `study_level_edition_id` | Identifier | Mandatory | PK | A21 · Study level reference | Identifies one study level. |
| L-A21 | `level_code` | Text | Mandatory | AK | A21 · Level code | Institution-approved study level. |
| L-A21 | `level_label` | Text | Mandatory | — | A21 · Level label | Approved description for this level. |
| L-A21 | `effective_from` | Date | Mandatory | AK | A21 · Effective from | Start of availability. |
| L-A21 | `retired_on` | Date | Optional | — | A21 · Retired on | End of availability for new claims. |
| L-A22 | `identifier_rule_edition_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-A22 | `rule_code` | Code · A22.rule_code | Mandatory | AK | Supporting logical fact | Recorded rule code for identifier rule edition. |
| L-A22 | `edition` | Code · A22.edition | Mandatory | AK | Supporting logical fact | Recorded edition for identifier rule edition. |
| L-A22 | `confirmed_at` | Instant | Optional | — | Supporting logical fact | Recorded confirmed at for identifier rule edition. |
| L-A22 | `approved_specification` | Evidence | Mandatory | — | Supporting logical fact | Recorded approved specification for identifier rule edition. |
| L-A22 | `active_from` | Instant | Mandatory | — | Supporting logical fact | Recorded active from for identifier rule edition. |
| L-A22 | `active_until` | Instant | Optional | — | Supporting logical fact | Recorded active until for identifier rule edition. |
| L-A23 | `review_policy_edition_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-A23 | `purpose` | Code · A23.purpose | Mandatory | AK | Supporting logical fact | Recorded purpose for review policy edition. |
| L-A23 | `edition` | Code · A23.edition | Mandatory | AK | Supporting logical fact | Recorded edition for review policy edition. |
| L-A23 | `evidence_rules` | Evidence | Mandatory | — | Supporting logical fact | Recorded evidence rules for review policy edition. |
| L-A23 | `terms_version` | Text | Optional | — | Supporting logical fact | Recorded terms version for review policy edition. |
| L-A23 | `terms_text` | Text | Optional | — | Supporting logical fact | Recorded terms text for review policy edition. |
| L-A23 | `authority_evidence` | Evidence | Mandatory | — | Supporting logical fact | Recorded authority evidence for review policy edition. |
| L-A23 | `confirmed_at` | Instant | Optional | — | Supporting logical fact | Recorded confirmed at for review policy edition. |
| L-A24 | `mandate_authority_event_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-A24 | `mandate_id` | Identifier | Optional | FK-A24-1 | Supporting logical fact | Recorded mandate id for mandate authority event. |
| L-A24 | `succession_request_id` | Identifier | Optional | FK-A24-2 | Supporting logical fact | Recorded succession request id for mandate authority event. |
| L-A24 | `audit_event_id` | Identifier | Mandatory | FK-A24-3 · AK | Supporting logical fact | Recorded audit event id for mandate authority event. |
| L-A24 | `action` | Code · A24.action | Mandatory | — | Supporting logical fact | Recorded action for mandate authority event. |
| L-A24 | `approver_actor_id` | Identifier | Optional | FK-A24-4 | Supporting logical fact | Recorded approver actor id for mandate authority event. |
| L-A24 | `authority_evidence` | Evidence | Optional | — | Supporting logical fact | Recorded authority evidence for mandate authority event. |
| L-B01 | `event_id` | Identifier | Mandatory | PK | B01 · Event reference | Identifies this event across its history. |
| L-B01 | `publication_standing` | Code · B01.publication_standing | Mandatory | — | B01 · Publication standing | Release or withdrawal of public presentation. |
| L-B01 | `published_at` | Instant | Optional | — | B01 · Published at | When the event was released. |
| L-B01 | `cancelled_at` | Instant | Optional | — | B01 · Cancelled at | When the activity was called off. |
| L-B01 | `cancellation_reason` | Text | Optional | — | B01 · Cancellation reason | Grounds for cancellation. |
| L-B01 | `cancellation_terms_applied` | Text | Optional | — | B01 · Cancellation terms applied | Edition or terms governing an event closure. |
| L-B01 | `event_category_id` | Identifier | Optional | FK-B01-1 | RB01 | Event classified as Event category through RB01. |
| L-B01 | `cover_asset_id` | Identifier | Optional | FK-B01-2 | RB08 | Event illustrated by Media asset through RB08. |
| L-B01 | `publisher_actor_id` | Identifier | Optional | FK-B01-3 | RB09 | Event published by Historical actor through RB09. |
| L-B01 | `cancellation_actor_id` | Identifier | Optional | FK-B01-4 | RB29 | Event cancelled by Historical actor through RB29. |
| L-B02 | `event_category_id` | Identifier | Mandatory | PK | B02 · Event category reference | Identifies this event category across its history. |
| L-B02 | `category_label` | Text | Mandatory | — | B02 · Category label | Discovery label used in the event catalog. |
| L-B02 | `retired_on` | Date | Optional | — | B02 · Retired on | End of availability for new events. |
| L-B03 | `event_translation_id` | Identifier | Mandatory | PK | B03 · Event translation reference | Identifies this event translation across its history. |
| L-B03 | `title` | Text | Mandatory | — | B03 · Title | Event name in this language. |
| L-B03 | `description` | Text | Optional | — | B03 · Description | Localized detail for attendees. |
| L-B03 | `presentation_standing` | Code · B03.presentation_standing | Mandatory | — | B03 · Presentation standing | Whether this wording is eligible for display. |
| L-B03 | `event_id` | Identifier | Mandatory | FK-B03-1 · AK | RB02 | Event translation references Event through RB02. |
| L-B03 | `language_code` | LanguageCode | Mandatory | AK | RB03 | Event translation localized in Language through RB03. |
| L-B03 | `wording_version` | Ordinal | Mandatory | AK | Supporting logical fact | Positive immutable edition number within the event and language. |
| L-B04 | `event_schedule_id` | Identifier | Mandatory | PK | B04 · Event schedule reference | Identifies this event schedule across its history. |
| L-B04 | `effective_from` | Instant | Mandatory | AK | B04 · Effective from | When this version became applicable. |
| L-B04 | `start` | Instant | Mandatory | — | B04 · Start | Planned start of the activity. |
| L-B04 | `finish` | Instant | Mandatory | — | B04 · Finish | Planned end of the activity. |
| L-B04 | `location` | Text | Mandatory | — | B04 · Location | Venue or gathering point. |
| L-B04 | `registration_opens` | Instant | Optional | — | B04 · Registration opens | First admission request time. |
| L-B04 | `registration_closes` | Instant | Mandatory | — | B04 · Registration closes | Booking cutoff. |
| L-B04 | `cancellation_cutoff` | Instant | Mandatory | — | B04 · Cancellation cutoff | Boundary before which the participant may cancel. |
| L-B04 | `payment_deadline_rule` | Text | Optional | — | B04 · Payment deadline rule | How to determine a paid hold’s due instant. |
| L-B04 | `latest_admissible_payment` | Instant | Optional | — | B04 · Latest admissible payment | Absolute cap for a paid promotion. |
| L-B04 | `promotion_window` | Duration | Optional | — | B04 · Promotion window | Payment interval offered on promotion. |
| L-B04 | `event_id` | Identifier | Mandatory | FK-B04-1 · AK | RB04 | Event schedule references Event through RB04. |
| L-B05 | `itinerary_item_id` | Identifier | Mandatory | PK | B05 · Itinerary item reference | Identifies this itinerary item across its history. |
| L-B05 | `position` | Ordinal | Mandatory | AK | B05 · Position | Order among planned stops. |
| L-B05 | `stage_description` | Text | Mandatory | — | B05 · Stage description | What takes place at this stage. |
| L-B05 | `meeting_place` | Text | Optional | — | B05 · Meeting place | Where participants meet. |
| L-B05 | `planned_time` | Instant | Optional | — | B05 · Planned time | Planned occurrence of this stop. |
| L-B05 | `event_schedule_id` | Identifier | Mandatory | FK-B05-1 · AK | RB05 | Itinerary item references Event schedule through RB05. |
| L-B06 | `admission_policy_id` | Identifier | Mandatory | PK | B06 · Admission policy reference | Identifies this admission policy across its history. |
| L-B06 | `effective_from` | Instant | Mandatory | AK | B06 · Effective from | Start of applicability of these terms. |
| L-B06 | `eligibility` | Code · B06.eligibility | Mandatory | — | B06 · Eligibility | Verified student, active member or active member with satisfied dues |
| L-B06 | `capacity_mode` | Code · B06.capacity_mode | Mandatory | — | B06 · Capacity mode | Finite or unlimited |
| L-B06 | `seat_limit` | Ordinal | Optional | — | B06 · Seat limit | Positive for finite capacity only |
| L-B06 | `waiting_enabled` | Boolean | Mandatory | — | B06 · Waiting enabled | Whether eligible students may queue when full. |
| L-B06 | `price` | Money | Mandatory | — | B06 · Price | Zero for free events |
| L-B06 | `certificate_enabled` | Boolean | Mandatory | — | B06 · Certificate enabled | Whether confirmed attendees may obtain proof. |
| L-B06 | `cancellation_terms` | Text | Optional | — | B06 · Cancellation terms | Published conditions and approved deductions governing the offer. |
| L-B06 | `reentry_permitted` | Boolean | Mandatory | — | B06 · Reentry permitted | Whether a former claimant may rejoin an open queue. |
| L-B06 | `event_id` | Identifier | Mandatory | FK-B06-1 · AK | RB06 | Admission policy references Event through RB06. |
| L-B07 | `event_requirement_id` | Identifier | Mandatory | PK | B07 · Event requirement reference | Identifies this event requirement across its history. |
| L-B07 | `instruction` | Text | Mandatory | — | B07 · Instruction | What a participant is asked to observe or provide. |
| L-B07 | `requirement_kind` | Code · B07.requirement_kind | Mandatory | — | B07 · Requirement kind | Nature of the instruction or condition. |
| L-B07 | `admission_policy_id` | Identifier | Mandatory | FK-B07-1 | RB07 | Event requirement references Admission policy through RB07. |
| L-B08 | `event_registration_id` | Identifier | Mandatory | PK | B08 · Registration reference | Identifies this registration across its history. |
| L-B08 | `requested_at` | Instant | Mandatory | — | B08 · Requested at | When the individual applied for a place. |
| L-B08 | `registration_standing` | Code · B08.registration_standing | Mandatory | — | B08 · Registration standing | Current outcome of this participation attempt. |
| L-B08 | `eligibility_finding` | Code · B08.eligibility_finding | Mandatory | — | B08 · Eligibility finding | Result of checking the required admission facts. |
| L-B08 | `confirmed_at` | Instant | Optional | — | B08 · Confirmed at | When the participant gained confirmation. |
| L-B08 | `cancelled_at` | Instant | Optional | — | B08 · Cancelled at | When the booking ended by cancellation. |
| L-B08 | `cancellation_basis` | Text | Optional | — | B08 · Cancellation basis | Authority or cause for that cancellation. |
| L-B08 | `event_id` | Identifier | Mandatory | FK-B08-1 | RB11 | Registration requests place Event through RB11. |
| L-B08 | `admission_policy_id` | Identifier | Mandatory | FK-B08-2 | RB12 | Registration evaluated under Admission policy through RB12. |
| L-B08 | `event_schedule_id` | Identifier | Mandatory | FK-B08-3 | RB13 | Registration uses schedule Event schedule through RB13. |
| L-B08 | `student_identity_id` | Identifier | Mandatory | FK-B08-4 | RB14 | Registration qualifies through Student identity through RB14. |
| L-B08 | `annual_membership_id` | Identifier | Optional | FK-B08-5 | RB15 | Registration relies on Annual membership through RB15. |
| L-B08 | `cancellation_actor_id` | Identifier | Optional | FK-B08-6 | RB30 | Registration withdrawn by Historical actor through RB30. |
| L-B09 | `seat_reservation_id` | Identifier | Mandatory | PK | B09 · Seat reservation reference | Identifies this seat reservation across its history. |
| L-B09 | `allocated_at` | Instant | Mandatory | — | B09 · Allocated at | When capacity was first consumed. |
| L-B09 | `quoted_amount` | Money | Mandatory | — | B09 · Quoted amount | Agreed amount when the place was offered. |
| L-B09 | `payment_due` | Instant | Optional | — | B09 · Payment due | Exclusive cutoff for this specific paid hold. |
| L-B09 | `released_at` | Instant | Optional | — | B09 · Released at | When the claim stopped consuming capacity. |
| L-B09 | `release_basis` | Code · B09.release_basis | Optional | — | B09 · Release basis | Why the place was freed. |
| L-B09 | `event_registration_id` | Identifier | Mandatory | FK-B09-1 · AK | RB16 | Seat reservation references Registration through RB16. |
| L-B09 | `promoted_waitlist_entry_id` | Identifier | Optional | FK-B09-2 · unique when present | RB18 | Seat reservation references Waiting entry through RB18. |
| L-B10 | `waitlist_entry_id` | Identifier | Mandatory | PK | B10 · Waiting entry reference | Identifies this waiting entry across its history. |
| L-B10 | `joined_at` | Instant | Mandatory | — | B10 · Joined at | When the student entered the queue. |
| L-B10 | `arrival_order` | Ordinal | Mandatory | — | B10 · Arrival order | Durable relative priority at admission. |
| L-B10 | `queue_standing` | Code · B10.queue_standing | Mandatory | — | B10 · Queue standing | Whether still waiting, promoted or withdrawn. |
| L-B10 | `last_eligibility_finding` | Code · B10.last_eligibility_finding | Optional | — | B10 · Last eligibility finding | Outcome of the latest qualification check. |
| L-B10 | `promoted_at` | Instant | Optional | — | B10 · Promoted at | When the waiter obtained a seat. |
| L-B10 | `event_registration_id` | Identifier | Mandatory | FK-B10-1 | RB17 | Waiting entry references Registration through RB17. |
| L-B10 | `left_at` | Instant | Optional | — | Supporting logical fact | Recorded left at for waitlist entry. |
| L-B11 | `ticket_id` | Identifier | Mandatory | PK | B11 · Ticket reference | Identifies this ticket across its history. |
| L-B11 | `issued_at` | Instant | Mandatory | — | B11 · Issued at | When the credential was made available. |
| L-B11 | `invalidated_at` | Instant | Optional | — | B11 · Invalidated at | When it lost authorization before use. |
| L-B11 | `redeemed_at` | Instant | Optional | — | B11 · Redeemed at | When the admission right was consumed. |
| L-B11 | `event_registration_id` | Identifier | Mandatory | FK-B11-1 | RB19 | Ticket references Registration through RB19. |
| L-B11 | `credential_reference` | OpaqueReference | Mandatory | AK | Supporting logical fact | Recorded credential reference for ticket. |
| L-B12 | `attendance_record_id` | Identifier | Mandatory | PK | B12 · Attendance record reference | Identifies this attendance record across its history. |
| L-B12 | `observed_at` | Instant | Mandatory | — | B12 · Observed at | When presence was first recorded. |
| L-B12 | `method` | Code · B12.method | Mandatory | — | B12 · Method | QR or manual |
| L-B12 | `manual_reason` | Text | Optional | — | B12 · Manual reason | Why the fallback was needed. |
| L-B12 | `original_finding` | Code · B12.original_finding | Mandatory | — | B12 · Original finding | Observation before any amendment. |
| L-B12 | `event_registration_id` | Identifier | Mandatory | FK-B12-1 · AK | RB20 | Attendance record references Registration through RB20. |
| L-B12 | `redeemed_ticket_id` | Identifier | Optional | FK-B12-2 · unique when present | RB21 | Attendance record references Ticket through RB21. |
| L-B12 | `observer_actor_id` | Identifier | Mandatory | FK-B12-3 | RB22 | Attendance record observed by Historical actor through RB22. |
| L-B13 | `attendance_correction_id` | Identifier | Mandatory | PK | B13 · Attendance correction reference | Identifies this attendance correction across its history. |
| L-B13 | `recorded_at` | Instant | Mandatory | — | B13 · Recorded at | When the correction was accepted. |
| L-B13 | `revised_finding` | Code · B13.revised_finding | Mandatory | — | B13 · Revised finding | Replacement attendance determination. |
| L-B13 | `reason` | Text | Mandatory | — | B13 · Reason | Justification for changing the observation. |
| L-B13 | `attendance_record_id` | Identifier | Mandatory | FK-B13-1 | RB23 | Attendance correction references Attendance record through RB23. |
| L-B13 | `correcting_actor_id` | Identifier | Mandatory | FK-B13-2 | RB24 | Attendance correction corrected by Historical actor through RB24. |
| L-B14 | `event_feedback_id` | Identifier | Mandatory | PK | B14 · Event feedback reference | Identifies this event feedback across its history. |
| L-B14 | `submitted_at` | Instant | Optional | — | B14 · Submitted at | Restricted time only if justified after correlation review. |
| L-B14 | `rating` | Ordinal | Optional | — | B14 · Rating | Evaluation on an agreed scale. |
| L-B14 | `recommendation` | Boolean | Optional | — | B14 · Recommendation | Whether the participant recommends the activity. |
| L-B14 | `comment` | Text | Optional | — | B14 · Comment | Optional written response. |
| L-B14 | `event_id` | Identifier | Mandatory | FK-B14-1 | RB28 | Event feedback evaluates event Event through RB28. |
| L-B15 | `event_certificate_id` | Identifier | Mandatory | PK | B15 · Event certificate reference | Identifies this event certificate across its history. |
| L-B15 | `issued_at` | Instant | Mandatory | — | B15 · Issued at | When proof was produced. |
| L-B15 | `issue_standing` | Code · B15.issue_standing | Mandatory | — | B15 · Issue standing | Whether the issued proof remains recognized. |
| L-B15 | `revoked_at` | Instant | Optional | — | B15 · Revoked at | When proof was withdrawn if authorized. |
| L-B15 | `issue_basis` | Text | Mandatory | — | B15 · Issue basis | Authority and supporting finding at issue or replacement. |
| L-B15 | `attendance_record_id` | Identifier | Mandatory | FK-B15-1 | RB26 | Event certificate references Attendance record through RB26. |
| L-B15 | `rendition_asset_id` | Identifier | Optional | FK-B15-2 | RB27 | Event certificate represented by Media asset through RB27. |
| L-B15 | `replaced_certificate_id` | Identifier | Optional | FK-B15-3 | RB31 | Event certificate replaces proof Event certificate through RB31. |
| L-B16 | `feedback_eligibility_use_id` | Identifier | Mandatory | PK | B16 · Feedback eligibility use reference | Identifies one feedback eligibility use. |
| L-B16 | `eligibility_finding` | Code · B16.eligibility_finding | Mandatory | — | B16 · Eligibility finding | Confirmed attendance checked for this single use. |
| L-B16 | `attendance_record_id` | Identifier | Mandatory | FK-B16-1 · AK | RB25 | Feedback eligibility use references Attendance record through RB25. |
| L-B17 | `event_publication_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-B17 | `event_schedule_id` | Identifier | Mandatory | FK-B17-1 | Supporting logical fact | Recorded event schedule id for event publication. |
| L-B17 | `admission_policy_id` | Identifier | Mandatory | FK-B17-2 | Supporting logical fact | Recorded admission policy id for event publication. |
| L-B17 | `publisher_actor_id` | Identifier | Mandatory | FK-B17-3 | Supporting logical fact | Recorded publisher actor id for event publication. |
| L-B17 | `released_at` | Instant | Mandatory | — | Supporting logical fact | Recorded released at for event publication. |
| L-B17 | `superseded_at` | Instant | Optional | — | Supporting logical fact | Recorded superseded at for event publication. |
| L-B18 | `event_publication_id` | Identifier | Mandatory | PK · FK-B18-1 | Supporting logical fact | Recorded event publication id for event publication wording. |
| L-B18 | `event_translation_id` | Identifier | Mandatory | PK · FK-B18-2 | Supporting logical fact | Recorded event translation id for event publication wording. |
| L-B19 | `certificate_status_event_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-B19 | `event_certificate_id` | Identifier | Mandatory | FK-B19-1 | Supporting logical fact | Recorded event certificate id for certificate status event. |
| L-B19 | `attendance_correction_id` | Identifier | Optional | FK-B19-2 | Supporting logical fact | Recorded attendance correction id for certificate status event. |
| L-B19 | `decider_actor_id` | Identifier | Mandatory | FK-B19-3 | Supporting logical fact | Recorded decider actor id for certificate status event. |
| L-B19 | `occurred_at` | Instant | Mandatory | — | Supporting logical fact | Recorded occurred at for certificate status event. |
| L-B19 | `outcome` | Code · B19.outcome | Mandatory | — | Supporting logical fact | Recorded outcome for certificate status event. |
| L-B19 | `reason` | Evidence | Mandatory | — | Supporting logical fact | Recorded reason for certificate status event. |
| L-C01 | `announcement_id` | Identifier | Mandatory | PK | C01 · Announcement reference | Identifies this announcement across its history. |
| L-C01 | `created_at` | Instant | Mandatory | — | C01 · Created at | When the communication was first drafted. |
| L-C01 | `editorial_title` | Text | Mandatory | — | C01 · Editorial title | Editorial name distinguishing this item. |
| L-C02 | `announcement_edition_id` | Identifier | Mandatory | PK | C02 · Announcement edition reference | Identifies this announcement edition across its history. |
| L-C02 | `release_stage` | Code · C02.release_stage | Mandatory | — | C02 · Release stage | Draft, scheduled, published or archived status. |
| L-C02 | `scheduled_for` | Instant | Optional | — | C02 · Scheduled for | Intended publication instant. |
| L-C02 | `published_at` | Instant | Optional | — | C02 · Published at | Actual release and audience evaluation time. |
| L-C02 | `archived_at` | Instant | Optional | — | C02 · Archived at | End of active presentation. |
| L-C02 | `pinned` | Boolean | Mandatory | — | C02 · Pinned | Whether to give the release prominence. |
| L-C02 | `announcement_id` | Identifier | Mandatory | FK-C02-1 | RC01 | Announcement edition references Announcement through RC01. |
| L-C02 | `published_by_actor_id` | Identifier | Optional | FK-C02-2 | RC08 | Announcement edition released by Historical actor through RC08. |
| L-C03 | `announcement_translation_id` | Identifier | Mandatory | PK | C03 · Announcement translation reference | Identifies this announcement translation across its history. |
| L-C03 | `subject` | Text | Mandatory | — | C03 · Subject | Localized announcement headline. |
| L-C03 | `message` | Text | Mandatory | — | C03 · Message | Wording delivered to the eligible reader. |
| L-C03 | `announcement_edition_id` | Identifier | Mandatory | FK-C03-1 · AK | RC02 | Announcement translation references Announcement edition through RC02. |
| L-C03 | `language_code` | LanguageCode | Mandatory | AK | RC03 | Announcement translation uses language Language through RC03. |
| L-C04 | `audience_criterion_id` | Identifier | Mandatory | PK | C04 · Audience selection reference | Identifies this audience selection across its history. |
| L-C04 | `audience_kind` | Code · C04.audience_kind | Mandatory | — | C04 · Audience kind | Public, verified students, active members, selected roles or event participants |
| L-C04 | `announcement_edition_id` | Identifier | Mandatory | FK-C04-1 · AK | RC04 | Audience selection references Announcement edition through RC04. |
| L-C04 | `criterion_order` | Ordinal | Mandatory | AK | Supporting logical fact | Recorded criterion order for audience criterion. |
| L-C05 | `recipient_snapshot_id` | Identifier | Mandatory | PK | C05 · Recipient snapshot reference | Identifies this recipient snapshot across its history. |
| L-C05 | `captured_at` | Instant | Mandatory | — | C05 · Captured at | When inclusion was established. |
| L-C05 | `selection_basis` | Text | Mandatory | — | C05 · Selection basis | Why this person matched the released audience. |
| L-C05 | `announcement_edition_id` | Identifier | Mandatory | FK-C05-1 · AK | RC09 | Recipient snapshot references Announcement edition through RC09. |
| L-C05 | `person_id` | Identifier | Mandatory | FK-C05-2 · AK | RC10 | Recipient snapshot identifies Person through RC10. |
| L-C06 | `announcement_read_id` | Identifier | Mandatory | PK | C06 · Announcement reading reference | Identifies this announcement reading across its history. |
| L-C06 | `read` | Boolean | Mandatory | — | C06 · Read | Reader’s individual acknowledgment state. |
| L-C06 | `changed_at` | Instant | Mandatory | — | C06 · Changed at | Last change of that reading state. |
| L-C06 | `announcement_edition_id` | Identifier | Mandatory | FK-C06-1 · AK | RC14 | Announcement reading tracks edition Announcement edition through RC14. |
| L-C06 | `person_id` | Identifier | Mandatory | FK-C06-2 · AK | RC15 | Announcement reading read by Person through RC15. |
| L-C07 | `notification_id` | Identifier | Mandatory | PK | C07 · Notification reference | Identifies this notification across its history. |
| L-C07 | `created_at` | Instant | Mandatory | — | C07 · Created at | When the personal notice arose. |
| L-C07 | `outcome_description` | Text | Mandatory | — | C07 · Outcome description | Minimal account of the committed occurrence. |
| L-C07 | `read` | Boolean | Mandatory | — | C07 · Read | Recipient’s inbox reading state. |
| L-C07 | `read_changed_at` | Instant | Optional | — | C07 · Read changed at | When acknowledgment last changed. |
| L-C07 | `recipient_snapshot_id` | Identifier | Optional | FK-C07-1 | RC16 | Notification announces to Recipient snapshot through RC16. |
| L-C07 | `person_id` | Identifier | Mandatory | FK-C07-2 · AK | RC17 | Notification addresses Person through RC17. |
| L-C07 | `template_edition_id` | Identifier | Mandatory | FK-C07-3 · AK | RC18 | Notification uses template Notification template through RC18. |
| L-C07 | `reminder_occurrence_id` | Identifier | Optional | FK-C07-4 · unique when present | RC25 | Notification references Scheduled reminder through RC25. |
| L-C07 | `language_code` | LanguageCode | Mandatory | — | RC26 | Notification written in Language through RC26. |
| L-C07 | `verification_decision_id` | Identifier | Optional | FK-C07-5 | RC27 | Notification reports verification Verification decision through RC27. |
| L-C07 | `membership_decision_id` | Identifier | Optional | FK-C07-6 | RC28 | Notification reports membership Membership decision through RC28. |
| L-C07 | `payment_verification_id` | Identifier | Optional | FK-C07-7 | RC29 | Notification reports payment Payment verification through RC29. |
| L-C07 | `waiver_decision_id` | Identifier | Optional | FK-C07-8 | RC30 | Notification reports waiver Waiver decision through RC30. |
| L-C07 | `event_registration_id` | Identifier | Optional | FK-C07-9 | RC31 | Notification reports booking Registration through RC31. |
| L-C07 | `seat_reservation_id` | Identifier | Optional | FK-C07-10 | RC32 | Notification reports expiry Seat reservation through RC32. |
| L-C07 | `waitlist_entry_id` | Identifier | Optional | FK-C07-11 | RC33 | Notification reports promotion Waiting entry through RC33. |
| L-C07 | `refund_review_id` | Identifier | Optional | FK-C07-12 | RC34 | Notification reports review Refund review through RC34. |
| L-C07 | `outcome_occurrence` | OpaqueReference | Mandatory | AK | Supporting logical fact | Stable occurrence marker scoped to the committed source outcome. Reuse the marker on retry. Treat it as opaque and authorize the typed source independently. |
| L-C08 | `notification_preference_id` | Identifier | Mandatory | PK | C08 · Notification preference reference | Identifies this notification preference across its history. |
| L-C08 | `channel` | Code · C08.channel | Mandatory | — | C08 · Channel | Email or in-app |
| L-C08 | `optional_delivery_enabled` | Boolean | Mandatory | — | C08 · Optional delivery enabled | Whether the optional route may be used. |
| L-C08 | `changed_at` | Instant | Mandatory | — | C08 · Changed at | When this choice was made. |
| L-C08 | `person_id` | Identifier | Mandatory | FK-C08-1 | RC19 | Notification preference chosen by Person through RC19. |
| L-C08 | `template_edition_id` | Identifier | Mandatory | FK-C08-2 | RC20 | Notification preference governs Notification template through RC20. |
| L-C09 | `notification_template_edition_id` | Identifier | Mandatory | PK | C09 · Notification template reference | Identifies this notification template across its history. |
| L-C09 | `purpose` | Text | Mandatory | AK | C09 · Purpose | Business reason for the notice. |
| L-C09 | `essential` | Boolean | Mandatory | — | C09 · Essential | Whether ordinary opt-out is forbidden. |
| L-C09 | `effective_from` | Instant | Mandatory | AK | C09 · Effective from | Start of this classification and wording. |
| L-C09 | `wording_guidance` | Text | Mandatory | — | C09 · Wording guidance | Approved message pattern without recipient data. |
| L-C10 | `notification_delivery_id` | Identifier | Mandatory | PK | C10 · Notification delivery reference | Identifies this notification delivery across its history. |
| L-C10 | `channel` | Code · C10.channel | Mandatory | AK | C10 · Channel | In-app or email |
| L-C10 | `delivery_outcome` | Code · C10.delivery_outcome | Mandatory | — | C10 · Delivery outcome | Current known distribution result. |
| L-C10 | `submitted_at` | Instant | Optional | — | C10 · Submitted at | When dispatch was attempted. |
| L-C10 | `outcome_time` | Instant | Optional | — | C10 · Outcome time | When the result became known. |
| L-C10 | `notification_id` | Identifier | Mandatory | FK-C10-1 · AK | RC21 | Notification delivery references Notification through RC21. |
| L-C11 | `reminder_rule_id` | Identifier | Mandatory | PK | C11 · Reminder rule reference | Identifies this reminder rule across its history. |
| L-C11 | `advance_interval` | Duration | Mandatory | — | C11 · Advance interval | How long before the event to remind participants. |
| L-C11 | `enabled` | Boolean | Mandatory | — | C11 · Enabled | Whether the offset currently applies. |
| L-C11 | `event_schedule_id` | Identifier | Mandatory | FK-C11-1 | RC22 | Reminder rule references Event schedule through RC22. |
| L-C12 | `reminder_occurrence_id` | Identifier | Mandatory | PK | C12 · Scheduled reminder reference | Identifies this scheduled reminder across its history. |
| L-C12 | `reminder_standing` | Code · C12.reminder_standing | Mandatory | — | C12 · Reminder standing | Whether the intended occurrence is still relevant. |
| L-C12 | `reminder_rule_id` | Identifier | Mandatory | FK-C12-1 · AK | RC23 | Scheduled reminder references Reminder rule through RC23. |
| L-C12 | `event_registration_id` | Identifier | Mandatory | FK-C12-2 · AK | RC24 | Scheduled reminder reminds Registration through RC24. |
| L-C13 | `contact_conversation_id` | Identifier | Mandatory | PK | C13 · Contact conversation reference | Identifies this contact conversation across its history. |
| L-C13 | `opened_at` | Instant | Mandatory | — | C13 · Opened at | When the inquiry arrived. |
| L-C13 | `subject` | Text | Mandatory | — | C13 · Subject | Inquiry topic. |
| L-C13 | `contact_name` | Text | Mandatory | — | C13 · Contact name | Name supplied by the sender. |
| L-C13 | `reply_address` | Text | Mandatory | — | C13 · Reply address | Where a response may be sent. |
| L-C13 | `handling_stage` | Code · C13.handling_stage | Mandatory | — | C13 · Handling stage | Shared staff handling outcome. |
| L-C13 | `consent_indication` | Boolean | Optional | — | C13 · Consent indication | Any assent recorded on submission. |
| L-C14 | `correspondence_item_id` | Identifier | Mandatory | PK | C14 · Correspondence item reference | Identifies this correspondence item across its history. |
| L-C14 | `direction` | Code · C14.direction | Mandatory | — | C14 · Direction | Incoming or outgoing |
| L-C14 | `message` | Text | Mandatory | — | C14 · Message | Actual submitted or sent wording. |
| L-C14 | `recorded_at` | Instant | Mandatory | — | C14 · Recorded at | When this interaction was recorded. |
| L-C14 | `delivery_finding` | Code · C14.delivery_finding | Optional | — | C14 · Delivery finding | Known result of a reply attempt. |
| L-C14 | `external_correspondent` | Text | Optional | — | C14 · External correspondent | External participant if needed for this exchange. |
| L-C14 | `message_order` | Ordinal | Mandatory | AK | C14 · Message order | Stable position within its own conversation. |
| L-C14 | `conversation_id` | Identifier | Mandatory | FK-C14-1 · AK | RC35 | Correspondence item references Contact conversation through RC35. |
| L-C14 | `handler_actor_id` | Identifier | Optional | FK-C14-2 | RC36 | Correspondence item handled by Historical actor through RC36. |
| L-C15 | `staff_read_progress_id` | Identifier | Mandatory | PK | C15 · Staff reading progress reference | Identifies one staff reading progress. |
| L-C15 | `updated_at` | Instant | Mandatory | — | C15 · Updated at | Time progress was recorded. |
| L-C15 | `conversation_id` | Identifier | Mandatory | FK-C15-1 · AK | RC37 | Staff reading progress tracks conversation Contact conversation through RC37. |
| L-C15 | `reader_person_id` | Identifier | Mandatory | FK-C15-2 · AK | RC38 | Staff reading progress belongs to reader Person through RC38. |
| L-C15 | `last_read_item_id` | Identifier | Mandatory | FK-C15-3 | RC39 | Staff reading progress last read item Correspondence item through RC39. |
| L-C16 | `correspondence_attempt_id` | Identifier | Mandatory | PK | C16 · Correspondence attempt reference | Identifies one correspondence attempt. |
| L-C16 | `attempt_time` | Instant | Mandatory | — | C16 · Attempt time | Time of sending or assessing an inbound reply. |
| L-C16 | `direction` | Code · C16.direction | Mandatory | — | C16 · Direction | Inbound matching or outbound dispatch. |
| L-C16 | `correlation_evidence` | Text | Optional | — | C16 · Correlation evidence | Trusted thread and provider evidence or unresolved match details. |
| L-C16 | `outcome` | Code · C16.outcome | Mandatory | — | C16 · Outcome | Failure, uncertainty, successful delivery or matching result. |
| L-C16 | `correspondence_item_id` | Identifier | Optional | FK-C16-1 | RC40 | Correspondence attempt concerns message Correspondence item through RC40. |
| L-C16 | `staff_actor_id` | Identifier | Optional | FK-C16-2 | RC41 | Correspondence attempt assessed by Historical actor through RC41. |
| L-C16 | `provider_namespace` | Code · C16.provider_namespace | Optional | — | Supporting logical fact | Recorded provider namespace for correspondence attempt. |
| L-C16 | `external_message_ref` | OpaqueReference | Optional | — | Supporting logical fact | Recorded external message ref for correspondence attempt. |
| L-C17 | `announcement_schedule_approval_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-C17 | `announcement_edition_id` | Identifier | Mandatory | FK-C17-1 · AK | Supporting logical fact | Recorded announcement edition id for announcement schedule approval. |
| L-C17 | `approver_actor_id` | Identifier | Mandatory | FK-C17-2 | Supporting logical fact | Recorded approver actor id for announcement schedule approval. |
| L-C17 | `approved_at` | Instant | Mandatory | AK | Supporting logical fact | Recorded approved at for announcement schedule approval. |
| L-C17 | `invalidated_at` | Instant | Optional | — | Supporting logical fact | Recorded invalidated at for announcement schedule approval. |
| L-C17 | `scheduled_for` | Instant | Mandatory | — | Supporting logical fact | Recorded scheduled for for announcement schedule approval. |
| L-D01 | `content_item_id` | Identifier | Mandatory | PK | D01 · Content item reference | Identifies this content item across its history. |
| L-D01 | `content_kind` | Code · D01.content_kind | Mandatory | — | D01 · Content kind | Article or news, predefined section, gallery album or partner profile |
| L-D01 | `created_at` | Instant | Mandatory | — | D01 · Created at | When this editorial identity was introduced. |
| L-D01 | `section_purpose` | Text | Optional | — | D01 · Section purpose | For fixed sections such as mission, objectives, FAQ or contact |
| L-D01 | `event_id` | Identifier | Optional | FK-D01-1 | RD12 | Content item illustrates event Event through RD12. |
| L-D01 | `partner_id` | Identifier | Optional | FK-D01-2 | RD17 | Content item presents Partner through RD17. |
| L-D02 | `content_locale_id` | Identifier | Mandatory | PK | D02 · Content translation reference | Identifies this content translation across its history. |
| L-D02 | `first_prepared_at` | Instant | Mandatory | — | D02 · First prepared at | When editing began in this language. |
| L-D02 | `content_item_id` | Identifier | Mandatory | FK-D02-1 · AK | RD01 | Content translation references Content item through RD01. |
| L-D02 | `language_code` | LanguageCode | Mandatory | AK | RD02 | Content translation uses language Language through RD02. |
| L-D03 | `content_revision_id` | Identifier | Mandatory | PK | D03 · Content revision reference | Identifies this content revision across its history. |
| L-D03 | `recorded_at` | Instant | Mandatory | — | D03 · Recorded at | When the editorial change was preserved. |
| L-D03 | `change_summary` | Text | Optional | — | D03 · Change summary | What the editor changed. |
| L-D03 | `restoration_note` | Text | Optional | — | D03 · Restoration note | Why older wording was restored. |
| L-D03 | `localized_version_id` | Identifier | Mandatory | AK | D04 · Localized version reference | Identifies this localized version across its history. |
| L-D03 | `title` | Text | Mandatory | — | D04 · Title | Localized title at this change. |
| L-D03 | `body` | Text | Optional | — | D04 · Body | Full approved or draft text. |
| L-D03 | `summary` | Text | Optional | — | D04 · Summary | Short presentation for cards or listings. |
| L-D03 | `display_caption` | Text | Optional | — | D04 · Display caption | Localized secondary description. |
| L-D03 | `content_locale_id` | Identifier | Mandatory | FK-D03-1 | RD05 | Content revision belongs to track Content translation through RD05. |
| L-D03 | `restored_from_revision_id` | Identifier | Optional | FK-D03-2 | RD06 | Content revision restores from Content revision through RD06. |
| L-D03 | `editor_actor_id` | Identifier | Mandatory | FK-D03-3 | RD07 | Content revision edited by Historical actor through RD07. |
| L-D05 | `content_release_id` | Identifier | Mandatory | PK | D05 · Content release reference | Identifies this content release across its history. |
| L-D05 | `stage` | Code · D05.stage | Mandatory | — | D05 · Stage | Draft, scheduled, published or archived status. |
| L-D05 | `scheduled_for` | Instant | Optional | — | D05 · Scheduled for | Intended time of release. |
| L-D05 | `published_at` | Instant | Optional | — | D05 · Published at | When readers could first access this edition. |
| L-D05 | `archived_at` | Instant | Optional | — | D05 · Archived at | End of ordinary visibility. |
| L-D05 | `featured` | Boolean | Mandatory | — | D05 · Featured | Whether to promote in featured content. |
| L-D05 | `visibility` | Code · D05.visibility | Mandatory | — | D05 · Visibility | Public or restricted, subject to all underlying access rules |
| L-D05 | `content_item_id` | Identifier | Mandatory | FK-D05-1 | RD08 | Content release references Content item through RD08. |
| L-D05 | `publisher_actor_id` | Identifier | Optional | FK-D05-2 | RD10 | Content release published by Historical actor through RD10. |
| L-D06 | `album_placement_id` | Identifier | Mandatory | PK | D06 · Album placement reference | Identifies this album placement across its history. |
| L-D06 | `display_order` | Ordinal | Mandatory | AK | D06 · Display order | Sequence within the album edition. |
| L-D06 | `is_cover` | Boolean | Mandatory | — | D06 · Is cover | Whether selected to represent the album. |
| L-D06 | `caption` | Text | Optional | — | D06 · Caption | Contextual label for this use. |
| L-D06 | `content_release_id` | Identifier | Mandatory | FK-D06-1 · AK | RD13 | Album placement references Content release through RD13. |
| L-D06 | `media_asset_id` | Identifier | Mandatory | FK-D06-2 | RD14 | Album placement uses photo Media asset through RD14. |
| L-D07 | `media_asset_id` | Identifier | Mandatory | PK | D07 · Media asset reference | Identifies this media asset across its history. |
| L-D07 | `purpose` | Text | Mandatory | — | D07 · Purpose | Reason for accepting the file. |
| L-D07 | `media_kind` | Code · D07.media_kind | Mandatory | — | D07 · Media kind | Verified content family. |
| L-D07 | `measured_size` | Count | Mandatory | — | D07 · Measured size | Actual extent of the object. |
| L-D07 | `classification` | Code · D07.classification | Mandatory | — | D07 · Classification | Public candidate, restricted or private |
| L-D07 | `clearance` | Code · D07.clearance | Mandatory | — | D07 · Clearance | Validation and scan outcome. |
| L-D07 | `approval_standing` | Code · D07.approval_standing | Mandatory | — | D07 · Approval standing | Business approval for the intended use. |
| L-D07 | `submitted_at` | Instant | Mandatory | — | D07 · Submitted at | When the object was offered. |
| L-D07 | `withdrawn_at` | Instant | Optional | — | D07 · Withdrawn at | When new delivery was stopped. |
| L-D07 | `soft_deleted_at` | Instant | Optional | — | D07 · Soft deleted at | When retired from ordinary use. |
| L-D07 | `purged_at` | Instant | Optional | — | D07 · Purged at | When controlled permanent cleanup succeeded. |
| L-D07 | `source_asset_id` | Identifier | Optional | FK-D07-1 | RD16 | Media asset derived from Media asset through RD16. |
| L-D07 | `supplier_actor_id` | Identifier | Optional | FK-D07-2 | RD20 | Media asset supplied by Historical actor through RD20. |
| L-D07 | `object_version_ref` | ExternalObject | Optional | — | Supporting logical fact | Recorded object version ref for media asset. |
| L-D08 | `media_subject_id` | Identifier | Mandatory | PK | D08 · Media subject reference | Identifies this media subject across its history. |
| L-D08 | `protected_designation` | Text | Mandatory | — | D08 · Protected designation | Minimum necessary means of distinguishing this subject. |
| L-D08 | `representation_basis` | Text | Optional | — | D08 · Representation basis | Evidence of authority to act for the subject. |
| L-D08 | `person_id` | Identifier | Optional | FK-D08-1 · unique when present | RD21 | Media subject links identity Person through RD21. |
| L-D09 | `depiction_id` | Identifier | Mandatory | PK | D09 · Depiction reference | Identifies this depiction across its history. |
| L-D09 | `identified_at` | Instant | Mandatory | — | D09 · Identified at | When the subject association was established. |
| L-D09 | `identification_basis` | Text | Mandatory | — | D09 · Identification basis | Justified non-biometric basis for this association. |
| L-D09 | `media_subject_id` | Identifier | Mandatory | FK-D09-1 · AK | RD22 | Depiction depicts Media subject through RD22. |
| L-D09 | `media_asset_id` | Identifier | Mandatory | FK-D09-2 · AK | RD23 | Depiction appears in Media asset through RD23. |
| L-D10 | `consent_grant_id` | Identifier | Mandatory | PK | D10 · Consent grant reference | Identifies this consent grant across its history. |
| L-D10 | `granted_at` | Instant | Mandatory | — | D10 · Granted at | When the individual permission began. |
| L-D10 | `evidence_description` | Text | Mandatory | — | D10 · Evidence description | Recorded proof of what was agreed. |
| L-D10 | `authorized_purpose` | Text | Mandatory | — | D10 · Authorized purpose | Use authorized by the person or representative. |
| L-D10 | `publication_scope` | Text | Optional | — | D10 · Publication scope | Boundaries of use beyond named assets. |
| L-D10 | `valid_until` | Instant | Optional | — | D10 · Valid until | End of validity if expressly agreed. |
| L-D10 | `media_subject_id` | Identifier | Mandatory | FK-D10-1 | RD24 | Consent grant consented for Media subject through RD24. |
| L-D11 | `consent_withdrawal_id` | Identifier | Mandatory | PK | D11 · Consent withdrawal reference | Identifies this consent withdrawal across its history. |
| L-D11 | `withdrawn_at` | Instant | Mandatory | — | D11 · Withdrawn at | When withdrawal was recorded. |
| L-D11 | `affected_scope` | Text | Mandatory | — | D11 · Affected scope | Uses affected by withdrawal. |
| L-D11 | `evidence_description` | Text | Mandatory | — | D11 · Evidence description | Basis and authority for this change. |
| L-D11 | `consent_grant_id` | Identifier | Mandatory | FK-D11-1 | RD27 | Consent withdrawal references Consent grant through RD27. |
| L-D12 | `publication_review_id` | Identifier | Mandatory | PK | D12 · Publication review reference | Identifies this publication review across its history. |
| L-D12 | `opened_at` | Instant | Mandatory | — | D12 · Opened at | When the review began. |
| L-D12 | `affected_use` | Text | Mandatory | — | D12 · Affected use | Specific context in which the asset was used. |
| L-D12 | `disposition` | Code · D12.disposition | Mandatory | — | D12 · Disposition | Decision on removal or authorized treatment. |
| L-D12 | `action_time` | Instant | Optional | — | D12 · Action time | When disposition was applied. |
| L-D12 | `residual_exposure` | Text | Optional | — | D12 · Residual exposure | Known outstanding copies or access limitations. |
| L-D12 | `consent_withdrawal_id` | Identifier | Optional | FK-D12-1 | RD29 | Publication review references Consent withdrawal through RD29. |
| L-D12 | `reviewed_asset_id` | Identifier | Mandatory | FK-D12-2 | RD30 | Publication review reviews asset Media asset through RD30. |
| L-D12 | `content_release_id` | Identifier | Optional | FK-D12-3 | RD31 | Publication review examines release Content release through RD31. |
| L-D12 | `replacement_asset_id` | Identifier | Optional | FK-D12-4 | RD32 | Publication review permits replacement Media asset through RD32. |
| L-D12 | `reviewer_actor_id` | Identifier | Optional | FK-D12-5 | RD33 | Publication review resolved by Historical actor through RD33. |
| L-D12 | `privacy_request_id` | Identifier | Optional | FK-D12-6 | RD34 | Publication review handles request Privacy request through RD34. |
| L-D13 | `partner_id` | Identifier | Mandatory | PK | D13 · Partner reference | Identifies this partner across its history. |
| L-D13 | `recognized_name` | Text | Mandatory | — | D13 · Recognized name | Partner name recognized by the club. |
| L-D13 | `relationship_description` | Text | Optional | — | D13 · Relationship description | Approved nature of the collaboration. |
| L-D13 | `partner_standing` | Code · D13.partner_standing | Mandatory | — | D13 · Partner standing | Whether the collaboration remains current. |
| L-D14 | `sponsorship_id` | Identifier | Mandatory | PK | D14 · Sponsorship reference | Identifies this sponsorship across its history. |
| L-D14 | `contribution_description` | Text | Mandatory | — | D14 · Contribution description | Terms of support without duplicating posted money. |
| L-D14 | `starts_on` | Date | Optional | — | D14 · Starts on | Beginning of the arrangement. |
| L-D14 | `ends_on` | Date | Optional | — | D14 · Ends on | Agreed end if bounded. |
| L-D14 | `partner_id` | Identifier | Mandatory | FK-D14-1 | RD18 | Sponsorship references Partner through RD18. |
| L-D15 | `album_access_grant_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-D15 | `content_release_id` | Identifier | Mandatory | FK-D15-1 · AK | Supporting logical fact | Recorded content release id for album access grant. |
| L-D15 | `person_id` | Identifier | Mandatory | FK-D15-2 · AK | Supporting logical fact | Recorded person id for album access grant. |
| L-D15 | `issuer_actor_id` | Identifier | Mandatory | FK-D15-3 | Supporting logical fact | Recorded issuer actor id for album access grant. |
| L-D15 | `starts_at` | Instant | Mandatory | AK | Supporting logical fact | Recorded starts at for album access grant. |
| L-D15 | `ends_at` | Instant | Optional | — | Supporting logical fact | Recorded ends at for album access grant. |
| L-D15 | `revoked_at` | Instant | Optional | — | Supporting logical fact | Recorded revoked at for album access grant. |
| L-D15 | `authority_evidence` | Evidence | Mandatory | — | Supporting logical fact | Recorded authority evidence for album access grant. |
| L-D16 | `release_schedule_approval_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-D16 | `content_release_id` | Identifier | Mandatory | FK-D16-1 · AK | Supporting logical fact | Recorded content release id for release schedule approval. |
| L-D16 | `approver_actor_id` | Identifier | Mandatory | FK-D16-2 | Supporting logical fact | Recorded approver actor id for release schedule approval. |
| L-D16 | `approved_at` | Instant | Mandatory | AK | Supporting logical fact | Recorded approved at for release schedule approval. |
| L-D16 | `invalidated_at` | Instant | Optional | — | Supporting logical fact | Recorded invalidated at for release schedule approval. |
| L-D16 | `scheduled_for` | Instant | Mandatory | — | Supporting logical fact | Recorded scheduled for for release schedule approval. |
| L-E01 | `financial_obligation_id` | Identifier | Mandatory | PK | E01 · Financial obligation reference | Identifies this financial obligation across its history. |
| L-E01 | `assessed_amount` | Money | Mandatory | — | E01 · Assessed amount | Charge frozen at assessment. |
| L-E01 | `assessed_at` | Instant | Mandatory | — | E01 · Assessed at | When the debt was established. |
| L-E01 | `annual_membership_id` | Identifier | Optional | FK-E01-1 · unique when present | RE01 | Financial obligation assesses dues Annual membership through RE01. |
| L-E01 | `event_registration_id` | Identifier | Optional | FK-E01-2 · unique when present | RE02 | Financial obligation charges booking Registration through RE02. |
| L-E01 | `annual_fee_edition_id` | Identifier | Optional | FK-E01-3 | RE04 | Financial obligation applies fee Annual fee edition through RE04. |
| L-E02 | `annual_fee_edition_id` | Identifier | Mandatory | PK | E02 · Annual fee edition reference | Identifies this annual fee edition across its history. |
| L-E02 | `dues_amount` | Money | Mandatory | — | E02 · Dues amount | Rate used for new yearly assessments. |
| L-E02 | `effective_from` | Instant | Mandatory | AK | E02 · Effective from | Start of applicability of this fee. |
| L-E02 | `effective_until` | Instant | Optional | — | E02 · Effective until | End of applicability for new assessments. |
| L-E02 | `academic_year_id` | Identifier | Mandatory | FK-E02-1 · AK | RE03 | Annual fee edition prices year Academic year through RE03. |
| L-E03 | `payment_receipt_id` | Identifier | Mandatory | PK | E03 · Receipt identity | Identifies this payment receipt across its history. |
| L-E03 | `received_amount` | Money | Mandatory | — | E03 · Received amount | Actual money taken in. |
| L-E03 | `received_at` | Instant | Mandatory | — | E03 · Received at | When the student paid. |
| L-E03 | `method` | Code · E03.method | Mandatory | — | E03 · Method | Cash, bank transfer or other recorded manual method |
| L-E03 | `receipt_reference` | Text | Mandatory | — | E03 · Receipt reference | External or manual evidence designation where supplied. |
| L-E03 | `recording_time` | Instant | Mandatory | — | E03 · Recording time | When the club recorded the receipt. |
| L-E03 | `payer_person_id` | Identifier | Mandatory | FK-E03-1 | RE05 | Payment receipt received from Person through RE05. |
| L-E03 | `recorder_actor_id` | Identifier | Mandatory | FK-E03-2 | RE06 | Payment receipt recorded by Historical actor through RE06. |
| L-E04 | `payment_allocation_id` | Identifier | Mandatory | PK | E04 · Payment allocation reference | Identifies this payment allocation across its history. |
| L-E04 | `allocated_amount` | Money | Mandatory | — | E04 · Allocated amount | Individual portion applied from the receipt. |
| L-E04 | `assigned_at` | Instant | Mandatory | — | E04 · Assigned at | When that portion was attributed. |
| L-E04 | `allocation_standing` | Code · E04.allocation_standing | Mandatory | — | E04 · Allocation standing | Current application or compensating status for the original share. |
| L-E04 | `correction_reason` | Text | Optional | — | E04 · Correction reason | Basis for an authorized adjustment. |
| L-E04 | `payment_receipt_id` | Identifier | Mandatory | FK-E04-1 | RE07 | Payment allocation references Payment receipt through RE07. |
| L-E04 | `obligation_id` | Identifier | Mandatory | FK-E04-2 | RE08 | Payment allocation applied to Financial obligation through RE08. |
| L-E04 | `adjusted_allocation_id` | Identifier | Optional | FK-E04-3 | RE09 | Payment allocation adjusts portion Payment allocation through RE09. |
| L-E04 | `attributed_actor_id` | Identifier | Mandatory | FK-E04-4 | RE10 | Payment allocation attributed by Historical actor through RE10. |
| L-E04 | `adjustment_kind` | Code · E04.adjustment_kind | Mandatory | — | Supporting logical fact | Recorded adjustment kind for payment allocation. |
| L-E05 | `payment_verification_id` | Identifier | Mandatory | PK | E05 · Payment verification reference | Identifies this payment verification across its history. |
| L-E05 | `checked_at` | Instant | Mandatory | — | E05 · Checked at | When the treasurer assessed the receipt. |
| L-E05 | `finding` | Code · E05.finding | Mandatory | — | E05 · Finding | Whether the examined funds and portions were verified. |
| L-E05 | `evidence_assessment` | Text | Mandatory | — | E05 · Evidence assessment | Check of amount, method and supporting material. |
| L-E05 | `discrepancy_reason` | Text | Optional | — | E05 · Discrepancy reason | Explanation for a mismatch. |
| L-E05 | `payment_receipt_id` | Identifier | Mandatory | FK-E05-1 | RE11 | Payment verification checks receipt Payment receipt through RE11. |
| L-E05 | `verifier_actor_id` | Identifier | Mandatory | FK-E05-2 | RE13 | Payment verification checked by Historical actor through RE13. |
| L-E06 | `waiver_proposal_id` | Identifier | Mandatory | PK | E06 · Waiver proposal reference | Identifies this waiver proposal across its history. |
| L-E06 | `proposed_relief` | Money | Mandatory | — | E06 · Proposed relief | Noncash relief requested against the remaining charge. |
| L-E06 | `justification` | Text | Mandatory | — | E06 · Justification | Treasurer’s reason for relief. |
| L-E06 | `proposed_at` | Instant | Mandatory | — | E06 · Proposed at | When the treasurer submitted it. |
| L-E06 | `obligation_id` | Identifier | Mandatory | FK-E06-1 | RE14 | Waiver proposal seeks relief Financial obligation through RE14. |
| L-E06 | `proposer_actor_id` | Identifier | Mandatory | FK-E06-2 | RE15 | Waiver proposal proposed by Historical actor through RE15. |
| L-E07 | `waiver_decision_id` | Identifier | Mandatory | PK | E07 · Waiver decision reference | Identifies this waiver decision across its history. |
| L-E07 | `decision` | Code · E07.decision | Mandatory | — | E07 · Decision | Approve or reject |
| L-E07 | `decision_time` | Instant | Mandatory | — | E07 · Decision time | When the president ruled. |
| L-E07 | `reason` | Text | Optional | — | E07 · Reason | Explanation of approval or refusal. |
| L-E07 | `waiver_proposal_id` | Identifier | Mandatory | FK-E07-1 · AK | RE16 | Waiver decision references Waiver proposal through RE16. |
| L-E07 | `decision_actor_id` | Identifier | Mandatory | FK-E07-2 | RE17 | Waiver decision decided by Historical actor through RE17. |
| L-E08 | `refund_review_id` | Identifier | Mandatory | PK | E08 · Refund review reference | Identifies this refund review across its history. |
| L-E08 | `opened_at` | Instant | Mandatory | — | E08 · Opened at | When the case was created. |
| L-E08 | `review_basis` | Text | Mandatory | — | E08 · Review basis | Event or approved ground requiring review. |
| L-E08 | `review_standing` | Code · E08.review_standing | Mandatory | — | E08 · Review standing | Current progress of adjudication. |
| L-E08 | `amount_under_review` | Money | Mandatory | — | E08 · Amount under review | Amount documented at case opening. Later reconciled portions retain their own amounts and times. |
| L-E08 | `review_due` | Instant | Optional | — | E08 · Review due | Configured deadline for review. |
| L-E08 | `decision_due` | Instant | Optional | — | E08 · Decision due | Current due time for the outstanding decision stage. |
| L-E08 | `pause_review_date` | Date | Optional | — | E08 · Pause review date | When to recheck a documented missing-evidence pause. |
| L-E08 | `obligation_id` | Identifier | Mandatory | FK-E08-1 | RE18 | Refund review reviews debt Financial obligation through RE18. |
| L-E08 | `expired_reservation_id` | Identifier | Optional | FK-E08-2 · unique when present | RE19 | Refund review reviews expiry Seat reservation through RE19. |
| L-E08 | `review_cause` | Code · E08.review_cause | Mandatory | — | Supporting logical fact | Applicable expiry, club cancellation, timely participant cancellation or late-payment condition. |
| L-E09 | `refund_reviewed_portion_id` | Identifier | Mandatory | PK | E09 · Reviewed portion reference | Identifies this reviewed portion across its history. |
| L-E09 | `reviewed_amount` | Money | Mandatory | — | E09 · Reviewed amount | Money from this original allocation considered in the case. |
| L-E09 | `review_finding` | Code · E09.review_finding | Optional | — | E09 · Review finding | Determination about the refundable portion. |
| L-E09 | `refund_review_id` | Identifier | Mandatory | FK-E09-1 · AK | RE20 | Reviewed portion references Refund review through RE20. |
| L-E09 | `original_allocation_id` | Identifier | Mandatory | FK-E09-2 · AK | RE21 | Reviewed portion traces allocation Payment allocation through RE21. |
| L-E10 | `refund_decision_id` | Identifier | Mandatory | PK | E10 · Refund decision reference | Identifies this refund decision across its history. |
| L-E10 | `decided_at` | Instant | Mandatory | — | E10 · Decided at | When the responsible authority ruled. |
| L-E10 | `decision` | Code · E10.decision | Mandatory | — | E10 · Decision | Authorize or decline |
| L-E10 | `authorized_amount` | Money | Optional | — | E10 · Authorized amount | Total permitted under this particular affirmative decision. |
| L-E10 | `reason` | Text | Mandatory | — | E10 · Reason | Basis for approval or refusal. |
| L-E10 | `payout_due` | Instant | Optional | — | E10 · Payout due | Applicable due instant for an authorized return. |
| L-E10 | `refund_review_id` | Identifier | Mandatory | FK-E10-1 | RE22 | Refund decision references Refund review through RE22. |
| L-E10 | `authorizer_actor_id` | Identifier | Mandatory | FK-E10-2 | RE23 | Refund decision authorized actor Historical actor through RE23. |
| L-E11 | `refund_execution_id` | Identifier | Mandatory | PK | E11 · Refund execution reference | Identifies this refund execution across its history. |
| L-E11 | `returned_amount` | Money | Mandatory | — | E11 · Returned amount | Money actually given back. |
| L-E11 | `returned_at` | Instant | Mandatory | — | E11 · Returned at | When the return occurred. |
| L-E11 | `payout_evidence` | Text | Mandatory | — | E11 · Payout evidence | Evidence of the completed disbursement. |
| L-E11 | `return_method` | Code · E11.return_method | Mandatory | — | E11 · Return method | Approved means of returning money. |
| L-E11 | `refund_decision_id` | Identifier | Mandatory | FK-E11-1 | RE24 | Refund execution references Refund decision through RE24. |
| L-E11 | `executor_actor_id` | Identifier | Mandatory | FK-E11-2 | RE26 | Refund execution executed by Historical actor through RE26. |
| L-E12 | `financial_movement_id` | Identifier | Mandatory | PK | E12 · Financial transaction reference | Identifies this financial transaction across its history. |
| L-E12 | `direction` | Code · E12.direction | Mandatory | — | E12 · Direction | Income or expense with adjustment nature identified separately |
| L-E12 | `nature` | Code · E12.nature | Mandatory | — | E12 · Nature | Original, refund, reversal or replacement |
| L-E12 | `amount` | Money | Mandatory | — | E12 · Amount | Magnitude of the proposed effect. |
| L-E12 | `description` | Text | Mandatory | — | E12 · Description | Business reason for the movement. |
| L-E12 | `effective_date` | Date | Mandatory | — | E12 · Effective date | Intended financial date. |
| L-E12 | `review_standing` | Code · E12.review_standing | Mandatory | — | E12 · Review standing | Current progress toward independent approval. |
| L-E12 | `receipt_source_id` | Identifier | Optional | FK-E12-1 | RE27 | Financial transaction recognizes receipt Payment receipt through RE27. |
| L-E12 | `refund_execution_source_id` | Identifier | Optional | FK-E12-2 | RE28 | Financial transaction recognizes return Refund execution through RE28. |
| L-E12 | `originator_actor_id` | Identifier | Mandatory | FK-E12-3 | RE29 | Financial transaction originated by Historical actor through RE29. |
| L-E12 | `financial_category_id` | Identifier | Optional | FK-E12-4 | RE30 | Financial transaction categorized as Financial category through RE30. |
| L-E12 | `submitted_at` | Instant | Optional | — | Supporting logical fact | Recorded submitted at for financial movement. |
| L-E12 | `submission_version` | Ordinal | Mandatory | — | Supporting logical fact | Version of the proposed terms examined by an approver. Once submitted, any changed proposal requires a distinct immutable movement occurrence. |
| L-E13 | `financial_category_id` | Identifier | Mandatory | PK | E13 · Financial category reference | Identifies this financial category across its history. |
| L-E13 | `classification_label` | Text | Mandatory | — | E13 · Classification label | Name for financial analysis and allocation. |
| L-E13 | `income_proof_required` | Boolean | Mandatory | — | E13 · Income proof required | Whether income in scope requires proof. |
| L-E13 | `active_from` | Date | Optional | — | E13 · Active from | Beginning of permitted use. |
| L-E13 | `retired_on` | Date | Optional | — | E13 · Retired on | End of availability for new movements. |
| L-E14 | `supporting_document_id` | Identifier | Mandatory | PK | E14 · Supporting document reference | Identifies this supporting document across its history. |
| L-E14 | `evidence_purpose` | Text | Mandatory | — | E14 · Evidence purpose | What the proof substantiates. |
| L-E14 | `attached_at` | Instant | Mandatory | — | E14 · Attached at | When this version was offered for review. |
| L-E14 | `evidence_standing` | Code · E14.evidence_standing | Mandatory | — | E14 · Evidence standing | Whether proof is currently applicable to these terms. |
| L-E14 | `financial_movement_id` | Identifier | Optional | FK-E14-1 | RE31 | Supporting document references Financial transaction through RE31. |
| L-E14 | `payment_receipt_id` | Identifier | Optional | FK-E14-2 | RE32 | Supporting document references Payment receipt through RE32. |
| L-E14 | `media_asset_id` | Identifier | Mandatory | FK-E14-3 | RE33 | Supporting document uses evidence Media asset through RE33. |
| L-E15 | `posting_decision_id` | Identifier | Mandatory | PK | E15 · Posting decision reference | Identifies this posting decision across its history. |
| L-E15 | `decision` | Code · E15.decision | Mandatory | — | E15 · Decision | Approve or reject |
| L-E15 | `decided_at` | Instant | Mandatory | — | E15 · Decided at | When the independent president ruled. |
| L-E15 | `basis` | Text | Mandatory | — | E15 · Basis | Reason for the posting decision. |
| L-E15 | `discrepancy_disposition` | Code · E15.discrepancy_disposition | Optional | — | E15 · Discrepancy disposition | Progress of any controlled discrepancy review. |
| L-E15 | `financial_movement_id` | Identifier | Mandatory | FK-E15-1 | RE35 | Posting decision references Financial transaction through RE35. |
| L-E15 | `approver_actor_id` | Identifier | Mandatory | FK-E15-2 | RE36 | Posting decision ruled by Historical actor through RE36. |
| L-E16 | `ledger_posting_id` | Identifier | Mandatory | PK | E16 · Ledger posting reference | Identifies this ledger posting across its history. |
| L-E16 | `posted_at` | Instant | Mandatory | — | E16 · Posted at | When recognition became official. |
| L-E16 | `accounting_date` | Date | Mandatory | — | E16 · Accounting date | Local posting date used for recognition, distinct from the economic date. |
| L-E16 | `posting_decision_id` | Identifier | Mandatory | FK-E16-1 · AK | RE37 | Ledger posting references Posting decision through RE37. |
| L-E17 | `financial_correction_id` | Identifier | Mandatory | PK | E17 · Financial correction reference | Identifies this financial correction across its history. |
| L-E17 | `opened_at` | Instant | Mandatory | — | E17 · Opened at | When the correction was proposed. |
| L-E17 | `reason` | Text | Mandatory | — | E17 · Reason | Reason the original needs compensation. |
| L-E17 | `correction_stage` | Code · E17.correction_stage | Mandatory | — | E17 · Correction stage | Progress of reversal and replacement. |
| L-E17 | `original_posting_id` | Identifier | Mandatory | FK-E17-1 | RE38 | Financial correction references Ledger posting through RE38. |
| L-E17 | `reversal_movement_id` | Identifier | Optional | FK-E17-2 · unique when present | RE39 | Financial correction requests reversal Financial transaction through RE39. |
| L-E17 | `replacement_movement_id` | Identifier | Optional | FK-E17-3 · unique when present | RE40 | Financial correction requests replacement Financial transaction through RE40. |
| L-E17 | `opened_by_actor_id` | Identifier | Mandatory | FK-E17-4 | RE41 | Financial correction opened by Historical actor through RE41. |
| L-E18 | `annual_budget_id` | Identifier | Mandatory | PK | E18 · Annual budget reference | Identifies this annual budget across its history. |
| L-E18 | `period_designation` | Text | Mandatory | — | E18 · Period designation | Name of the overall financial year. |
| L-E18 | `period_start` | Date | Mandatory | — | E18 · Period start | Beginning of the planning horizon. |
| L-E18 | `period_end` | Date | Mandatory | — | E18 · Period end | End of the planning horizon. |
| L-E18 | `plan_standing` | Code · E18.plan_standing | Mandatory | — | E18 · Plan standing | Whether the plan is approved and applicable. |
| L-E19 | `category_allocation_id` | Identifier | Mandatory | PK | E19 · Category allocation reference | Identifies this category allocation across its history. |
| L-E19 | `allocation_purpose` | Text | Mandatory | — | E19 · Allocation purpose | What this share of the annual envelope funds. |
| L-E19 | `annual_budget_id` | Identifier | Mandatory | FK-E19-1 · AK | RE42 | Category allocation references Annual budget through RE42. |
| L-E19 | `financial_category_id` | Identifier | Mandatory | FK-E19-2 · AK | RE43 | Category allocation names category Financial category through RE43. |
| L-E20 | `event_allocation_id` | Identifier | Mandatory | PK | E20 · Event allocation reference | Identifies this event allocation across its history. |
| L-E20 | `purpose` | Text | Mandatory | — | E20 · Purpose | Event expenditure covered by this subdivision. |
| L-E20 | `category_allocation_id` | Identifier | Mandatory | FK-E20-1 | RE44 | Event allocation references Category allocation through RE44. |
| L-E20 | `event_id` | Identifier | Mandatory | FK-E20-2 | RE45 | Event allocation funds event Event through RE45. |
| L-E21 | `budget_revision_id` | Identifier | Mandatory | PK | E21 · Budget revision reference | Identifies this budget revision across its history. |
| L-E21 | `allocated_limit` | Money | Mandatory | — | E21 · Allocated limit | Total limit in this edition, not an increment. |
| L-E21 | `effective_at` | Instant | Mandatory | — | E21 · Effective at | When this limit became applicable. |
| L-E21 | `reason` | Text | Mandatory | — | E21 · Reason | Why the limit was established or changed. |
| L-E21 | `annual_budget_id` | Identifier | Optional | FK-E21-1 | RE50 | Budget revision revises plan Annual budget through RE50. |
| L-E21 | `category_allocation_id` | Identifier | Optional | FK-E21-2 | RE51 | Budget revision revises category Category allocation through RE51. |
| L-E21 | `event_allocation_id` | Identifier | Optional | FK-E21-3 | RE52 | Budget revision revises event Event allocation through RE52. |
| L-E21 | `recorder_actor_id` | Identifier | Mandatory | FK-E21-4 | RE53 | Budget revision recorded by Historical actor through RE53. |
| L-E22 | `financial_commitment_id` | Identifier | Mandatory | PK | E22 · Financial commitment reference | Identifies this financial commitment across its history. |
| L-E22 | `committed_amount` | Money | Mandatory | — | E22 · Committed amount | Amount of the cost set aside. |
| L-E22 | `reserved_at` | Instant | Mandatory | — | E22 · Reserved at | When availability first reflects this portion. |
| L-E22 | `released_at` | Instant | Optional | — | E22 · Released at | When it stopped reserving funds. |
| L-E22 | `disposition` | Code · E22.disposition | Mandatory | — | E22 · Disposition | Whether outstanding, released or converted. |
| L-E22 | `expense_distribution_id` | Identifier | Mandatory | FK-E22-1 | RE49 | Financial commitment reserves share Expense distribution through RE49. |
| L-E23 | `expense_distribution_id` | Identifier | Mandatory | PK | E23 · Expense distribution reference | Identifies this expense distribution across its history. |
| L-E23 | `applied_amount` | Money | Mandatory | — | E23 · Applied amount | Part of the expense attributed to this budget path. |
| L-E23 | `attributed_at` | Instant | Mandatory | — | E23 · Attributed at | When the distribution was determined. |
| L-E23 | `distribution_basis` | Text | Mandatory | — | E23 · Distribution basis | Reviewed split including order, calculation and disposition of rounding differences. |
| L-E23 | `movement_id` | Identifier | Mandatory | FK-E23-1 · AK | RE46 | Expense distribution distributes expense Financial transaction through RE46. |
| L-E23 | `category_allocation_id` | Identifier | Mandatory | FK-E23-2 | RE47 | Expense distribution draws on category Category allocation through RE47. |
| L-E23 | `event_allocation_id` | Identifier | Optional | FK-E23-3 | RE48 | Expense distribution draws on event Event allocation through RE48. |
| L-E23 | `share_order` | Ordinal | Mandatory | AK | Supporting logical fact | Recorded share order for expense distribution. |
| L-E24 | `overrun_request_id` | Identifier | Mandatory | PK | E24 · Overrun request reference | Identifies this overrun request across its history. |
| L-E24 | `requested_excess` | Money | Mandatory | — | E24 · Requested excess | Specific amount beyond the applicable limit. |
| L-E24 | `submitted_at` | Instant | Mandatory | — | E24 · Submitted at | When exception authority was requested. |
| L-E24 | `justification` | Text | Mandatory | — | E24 · Justification | Business grounds for excess spending. |
| L-E24 | `budget_revision_id` | Identifier | Mandatory | FK-E24-1 | RE54 | Overrun request exceeds limit Budget revision through RE54. |
| L-E24 | `financial_movement_id` | Identifier | Mandatory | FK-E24-2 | RE55 | Overrun request covers expenditure Financial transaction through RE55. |
| L-E24 | `requester_actor_id` | Identifier | Mandatory | FK-E24-3 | RE56 | Overrun request requested by Historical actor through RE56. |
| L-E25 | `overrun_decision_id` | Identifier | Mandatory | PK | E25 · Overrun decision reference | Identifies this overrun decision across its history. |
| L-E25 | `finding` | Code · E25.finding | Mandatory | — | E25 · Finding | Approve or reject |
| L-E25 | `decided_at` | Instant | Mandatory | — | E25 · Decided at | When exception authority was determined. |
| L-E25 | `decision_basis` | Text | Mandatory | — | E25 · Decision basis | Reason for permitting or declining excess. |
| L-E25 | `overrun_request_id` | Identifier | Mandatory | FK-E25-1 · AK | RE57 | Overrun decision references Overrun request through RE57. |
| L-E25 | `approver_actor_id` | Identifier | Mandatory | FK-E25-2 | RE58 | Overrun decision approved actor Historical actor through RE58. |
| L-E26 | `financial_statement_id` | Identifier | Mandatory | PK | E26 · Financial report reference | Identifies this financial report across its history. |
| L-E26 | `period_kind` | Code · E26.period_kind | Mandatory | — | E26 · Period kind | Monthly or annual |
| L-E26 | `from_date` | Date | Mandatory | — | E26 · From date | Beginning of the period under review. |
| L-E26 | `through_date` | Date | Mandatory | — | E26 · Through date | Last included local date. The next local period start is exclusive. |
| L-E26 | `as_of` | Instant | Mandatory | — | E26 · As of | Recognition cutoff for this statement. |
| L-E26 | `report_scope` | Text | Mandatory | — | E26 · Report scope | Approved filters and authorized detail. |
| L-E26 | `issued_at` | Instant | Mandatory | — | Supporting logical fact | Recorded issued at for financial statement. |
| L-E26 | `recognition_period_start` | Instant | Mandatory | — | Supporting logical fact | Recorded recognition period start for financial statement. |
| L-E26 | `next_recognition_period_start` | Instant | Mandatory | — | Supporting logical fact | Recorded next recognition period start for financial statement. |
| L-E27 | `report_export_id` | Identifier | Mandatory | PK | E27 · Report export reference | Identifies this report export across its history. |
| L-E27 | `requested_at` | Instant | Mandatory | — | E27 · Requested at | When the authorized export was requested. |
| L-E27 | `format` | Code · E27.format | Mandatory | — | E27 · Format | PDF or Excel |
| L-E27 | `outcome` | Code · E27.outcome | Mandatory | — | E27 · Outcome | Progress or result of the rendition request. |
| L-E27 | `produced_at` | Instant | Optional | — | E27 · Produced at | When the finished rendition became available. |
| L-E27 | `financial_statement_id` | Identifier | Mandatory | FK-E27-1 | RE60 | Report export references Financial report through RE60. |
| L-E27 | `requester_actor_id` | Identifier | Mandatory | FK-E27-2 | RE61 | Report export requested by Historical actor through RE61. |
| L-E27 | `artifact_asset_id` | Identifier | Optional | FK-E27-3 | RE62 | Report export delivers artifact Media asset through RE62. |
| L-E28 | `receipt_reconciliation_id` | Identifier | Mandatory | PK | E28 · Receipt reconciliation reference | Identifies one receipt reconciliation. |
| L-E28 | `reviewed_amount` | Money | Mandatory | — | E28 · Reviewed amount | Portion of the actual receipt under reconciliation. |
| L-E28 | `fund_status` | Code · E28.fund_status | Mandatory | — | E28 · Fund status | Available, reserved for review, allocated or returned at this review. |
| L-E28 | `reviewed_at` | Instant | Mandatory | — | E28 · Reviewed at | Time of treasury reconciliation. |
| L-E28 | `instructions` | Text | Optional | — | E28 · Instructions | Documented direction for redistribution. |
| L-E28 | `authorization_evidence` | Text | Optional | — | E28 · Authorization evidence | Independent outcome, time and materiality basis. |
| L-E28 | `payment_receipt_id` | Identifier | Mandatory | FK-E28-1 | RE64 | Receipt reconciliation reconciles receipt Payment receipt through RE64. |
| L-E28 | `reconciler_actor_id` | Identifier | Mandatory | FK-E28-2 | RE66 | Receipt reconciliation reconciled by Historical actor through RE66. |
| L-E28 | `redistribution_authorizer_id` | Identifier | Optional | FK-E28-3 | RE67 | Receipt reconciliation redistribution authorized by Historical actor through RE67. |
| L-E29 | `receipt_fund_hold_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-E29 | `reconciliation_id` | Identifier | Mandatory | FK-E29-1 | Supporting logical fact | Recorded reconciliation id for receipt fund hold. |
| L-E29 | `payment_allocation_id` | Identifier | Optional | FK-E29-2 | Supporting logical fact | Recorded payment allocation id for receipt fund hold. |
| L-E29 | `refund_review_id` | Identifier | Optional | FK-E29-3 | Supporting logical fact | Recorded refund review id for receipt fund hold. |
| L-E29 | `amount` | Money | Mandatory | — | Supporting logical fact | Recorded amount for receipt fund hold. |
| L-E29 | `held_at` | Instant | Mandatory | — | Supporting logical fact | Recorded held at for receipt fund hold. |
| L-E29 | `released_at` | Instant | Optional | — | Supporting logical fact | Recorded released at for receipt fund hold. |
| L-E29 | `release_reason` | Text | Optional | — | Supporting logical fact | Recorded release reason for receipt fund hold. |
| L-E30 | `ledger_posting_id` | Identifier | Mandatory | PK · FK-E30-1 | Supporting logical fact | Recorded ledger posting id for posting budget use. |
| L-E30 | `expense_distribution_id` | Identifier | Mandatory | PK · FK-E30-2 | Supporting logical fact | Recorded expense distribution id for posting budget use. |
| L-E30 | `recognized_amount` | SignedMoney | Mandatory | — | Supporting logical fact | Recorded recognized amount for posting budget use. |
| L-E31 | `refund_review_origin_id` | Identifier | Mandatory | PK | Supporting logical fact | Stable record identifier. |
| L-E31 | `refund_review_id` | Identifier | Mandatory | FK-E31-1 · AK | Supporting logical fact | Recorded refund review id for refund review origin. |
| L-E31 | `cancelled_event_id` | Identifier | Optional | FK-E31-2 | Supporting logical fact | Recorded cancelled event id for refund review origin. |
| L-E31 | `cancelled_registration_id` | Identifier | Optional | FK-E31-3 | Supporting logical fact | Recorded cancelled registration id for refund review origin. |
| L-E31 | `late_receipt_id` | Identifier | Optional | FK-E31-4 | Supporting logical fact | Recorded late receipt id for refund review origin. |
| L-E31 | `recorded_at` | Instant | Mandatory | — | Supporting logical fact | Recorded recorded at for refund review origin. |
| L-I01 | `intent_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational intent id. |
| L-I01 | `producer_module` | Code · I01.producer_module | Mandatory | AK | Supporting logical fact | Operational producer module. |
| L-I01 | `event_kind` | Code · I01.event_kind | Mandatory | AK | Supporting logical fact | Operational event kind. |
| L-I01 | `effect_ref` | OpaqueReference | Mandatory | AK | Supporting logical fact | Operational effect ref. |
| L-I01 | `occurred_at` | Instant | Mandatory | — | Supporting logical fact | Operational occurred at. |
| L-I01 | `state` | Code · I01.state | Mandatory | — | Supporting logical fact | Operational state. |
| L-I01 | `protected_payload` | Evidence | Optional | — | Supporting logical fact | Operational protected payload. |
| L-I02 | `job_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational job id. |
| L-I02 | `intent_id` | Identifier | Mandatory | FK-I02-1 · AK | Supporting logical fact | Operational intent id. |
| L-I02 | `work_kind` | Code · I02.work_kind | Mandatory | AK | Supporting logical fact | Operational work kind. |
| L-I02 | `eligible_at` | Instant | Mandatory | — | Supporting logical fact | Operational eligible at. |
| L-I02 | `state` | Code · I02.state | Mandatory | — | Supporting logical fact | Operational state. |
| L-I02 | `attempt_limit` | Ordinal | Mandatory | — | Supporting logical fact | Operational attempt limit. |
| L-I03 | `attempt_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational attempt id. |
| L-I03 | `job_id` | Identifier | Mandatory | FK-I03-1 · AK | Supporting logical fact | Operational job id. |
| L-I03 | `attempt_number` | Ordinal | Mandatory | AK | Supporting logical fact | Operational attempt number. |
| L-I03 | `started_at` | Instant | Mandatory | — | Supporting logical fact | Operational started at. |
| L-I03 | `outcome` | Code · I03.outcome | Mandatory | — | Supporting logical fact | Operational outcome. |
| L-I03 | `finished_at` | Instant | Optional | — | Supporting logical fact | Operational finished at. |
| L-I03 | `redacted_error` | Text | Optional | — | Supporting logical fact | Operational redacted error. |
| L-I04 | `receipt_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational receipt id. |
| L-I04 | `delivery_id` | Identifier | Mandatory | FK-I04-1 · AK | Supporting logical fact | Operational delivery id. |
| L-I04 | `dispatch_key` | OpaqueReference | Mandatory | AK | Supporting logical fact | Operational dispatch key. |
| L-I04 | `outcome` | Code · I04.outcome | Mandatory | — | Supporting logical fact | Operational outcome. |
| L-I04 | `provider_reference` | OpaqueReference | Optional | — | Supporting logical fact | Operational provider reference. |
| L-I05 | `record_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational record id. |
| L-I05 | `operation_scope` | Code · I05.operation_scope | Mandatory | AK | Supporting logical fact | Operational operation scope. |
| L-I05 | `requester_scope` | OpaqueReference | Mandatory | AK | Supporting logical fact | Operational requester scope. |
| L-I05 | `request_key` | OpaqueReference | Mandatory | AK | Supporting logical fact | Operational request key. |
| L-I05 | `input_fingerprint` | OpaqueReference | Mandatory | — | Supporting logical fact | Operational input fingerprint. |
| L-I05 | `outcome_ref` | OpaqueReference | Optional | — | Supporting logical fact | Operational outcome ref. |
| L-I05 | `expires_at` | Instant | Mandatory | — | Supporting logical fact | Operational expires at. |
| L-I06 | `lease_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational lease id. |
| L-I06 | `job_id` | Identifier | Mandatory | FK-I06-1 · AK | Supporting logical fact | Operational job id. |
| L-I06 | `lease_generation` | Ordinal | Mandatory | AK | Supporting logical fact | Operational lease generation. |
| L-I06 | `worker_ref` | OpaqueReference | Mandatory | — | Supporting logical fact | Operational worker ref. |
| L-I06 | `acquired_at` | Instant | Mandatory | — | Supporting logical fact | Operational acquired at. |
| L-I06 | `expires_at` | Instant | Mandatory | — | Supporting logical fact | Operational expires at. |
| L-I06 | `released_at` | Instant | Optional | — | Supporting logical fact | Operational released at. |
| L-I07 | `inventory_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational inventory id. |
| L-I07 | `media_asset_id` | Identifier | Mandatory | FK-I07-1 | Supporting logical fact | Operational media asset id. |
| L-I07 | `provider_namespace` | Code · I07.provider_namespace | Mandatory | AK | Supporting logical fact | Operational provider namespace. |
| L-I07 | `object_version` | ExternalObject | Mandatory | AK | Supporting logical fact | Operational object version. |
| L-I07 | `checksum` | OpaqueReference | Optional | — | Supporting logical fact | Operational checksum. |
| L-I07 | `scan_outcome` | Code · I07.scan_outcome | Mandatory | — | Supporting logical fact | Operational scan outcome. |
| L-I07 | `observed_at` | Instant | Mandatory | — | Supporting logical fact | Operational observed at. |
| L-I08 | `export_job_link_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational export job link id. |
| L-I08 | `report_export_id` | Identifier | Mandatory | FK-I08-1 · AK | Supporting logical fact | Operational report export id. |
| L-I08 | `job_id` | Identifier | Mandatory | FK-I08-2 · AK | Supporting logical fact | Operational job id. |
| L-I09 | `record_id` | Identifier | Mandatory | PK | Supporting logical fact | Operational record id. |
| L-I09 | `operation_kind` | Code · I09.operation_kind | Mandatory | — | Supporting logical fact | Operational operation kind. |
| L-I09 | `observed_at` | Instant | Mandatory | — | Supporting logical fact | Operational observed at. |
| L-I09 | `outcome` | Code · I09.outcome | Mandatory | — | Supporting logical fact | Operational outcome. |
| L-I09 | `safe_context` | Evidence | Optional | — | Supporting logical fact | Operational safe context. |
| L-I09 | `review_at` | Instant | Optional | — | Supporting logical fact | Operational review at. |
| L-RA09 | `verification_request_id` | Identifier | Mandatory | PK · FK-RA09-1 | RA09 | Participant A05 in RA09. |
| L-RA09 | `academic_identifier_assignment_id` | Identifier | Mandatory | PK · FK-RA09-2 | RA09 | Participant A04 in RA09. |
| L-RA24 | `role_designation` | Code | Mandatory | PK · FK-RA24-1 | RA24 | Participant A13 in RA24. |
| L-RA24 | `permission_designation` | Code | Mandatory | PK · FK-RA24-2 | RA24 | Participant A14 in RA24. |
| L-RA24 | `effective_from` | Instant | Mandatory | PK | Supporting logical fact | Start of the applicable permission edition. |
| L-RA24 | `effective_until` | Instant | Optional | — | Supporting logical fact | Exclusive end of the permission edition. |
| L-RA35 | `academic_program_edition_id` | Identifier | Mandatory | PK · FK-RA35-1 | RA35 | Participant A07 in RA35. |
| L-RA35 | `language_code` | LanguageCode | Mandatory | PK | RA35 | Participant S05 in RA35. |
| L-RA35 | `translated_program_label` | Text | Mandatory | — | RA35 · Translated program label | Approved wording for this program edition and language. |
| L-RC05 | `audience_criterion_id` | Identifier | Mandatory | PK · FK-RC05-1 | RC05 | Participant C04 in RC05. |
| L-RC05 | `role_id` | Code | Mandatory | PK · FK-RC05-2 | RC05 | Participant A13 in RC05. |
| L-RC06 | `audience_criterion_id` | Identifier | Mandatory | PK · FK-RC06-1 | RC06 | Participant C04 in RC06. |
| L-RC06 | `event_id` | Identifier | Mandatory | PK · FK-RC06-2 | RC06 | Participant B01 in RC06. |
| L-RC07 | `announcement_edition_id` | Identifier | Mandatory | PK · FK-RC07-1 | RC07 | Participant C02 in RC07. |
| L-RC07 | `media_asset_id` | Identifier | Mandatory | PK · FK-RC07-2 | RC07 | Participant D07 in RC07. |
| L-RC11 | `recipient_snapshot_id` | Identifier | Mandatory | PK · FK-RC11-1 | RC11 | Participant C05 in RC11. |
| L-RC11 | `audience_criterion_id` | Identifier | Mandatory | PK · FK-RC11-2 | RC11 | Participant C04 in RC11. |
| L-RC12 | `recipient_snapshot_id` | Identifier | Mandatory | PK · FK-RC12-1 | RC12 | Participant C05 in RC12. |
| L-RC12 | `role_grant_id` | Identifier | Mandatory | PK · FK-RC12-2 | RC12 | Participant A15 in RC12. |
| L-RC12 | `audience_criterion_id` | Identifier | Mandatory | PK · FK-RC12-3 | RC12 | Specific original criterion matched by this evidence. |
| L-RC13 | `recipient_snapshot_id` | Identifier | Mandatory | PK · FK-RC13-1 | RC13 | Participant C05 in RC13. |
| L-RC13 | `event_registration_id` | Identifier | Mandatory | PK · FK-RC13-2 | RC13 | Participant B08 in RC13. |
| L-RC13 | `audience_criterion_id` | Identifier | Mandatory | PK · FK-RC13-3 | RC13 | Specific original criterion matched by this evidence. |
| L-RD09 | `content_release_id` | Identifier | Mandatory | PK · FK-RD09-1 | RD09 | Participant D05 in RD09. |
| L-RD09 | `content_revision_id` | Identifier | Mandatory | PK · FK-RD09-2 | RD09 | Participant D04 in RD09. |
| L-RD11 | `content_release_id` | Identifier | Mandatory | PK · FK-RD11-1 | RD11 | Participant D05 in RD11. |
| L-RD11 | `content_item_id` | Identifier | Mandatory | PK · FK-RD11-2 | RD11 | Participant D01 in RD11. |
| L-RD15 | `content_release_id` | Identifier | Mandatory | PK · FK-RD15-1 | RD15 | Participant D05 in RD15. |
| L-RD15 | `media_asset_id` | Identifier | Mandatory | PK · FK-RD15-2 | RD15 | Participant D07 in RD15. |
| L-RD19 | `sponsorship_id` | Identifier | Mandatory | PK · FK-RD19-1 | RD19 | Participant D14 in RD19. |
| L-RD19 | `financial_movement_id` | Identifier | Mandatory | PK · FK-RD19-2 | RD19 | Participant E12 in RD19. |
| L-RD25 | `consent_grant_id` | Identifier | Mandatory | PK · FK-RD25-1 | RD25 | Participant D10 in RD25. |
| L-RD25 | `media_asset_id` | Identifier | Mandatory | PK · FK-RD25-2 | RD25 | Participant D07 in RD25. |
| L-RD26 | `consent_grant_id` | Identifier | Mandatory | PK · FK-RD26-1 | RD26 | Participant D10 in RD26. |
| L-RD26 | `content_release_id` | Identifier | Mandatory | PK · FK-RD26-2 | RD26 | Participant D05 in RD26. |
| L-RD28 | `consent_grant_id` | Identifier | Mandatory | PK · FK-RD28-1 | RD28 | Participant D10 in RD28. |
| L-RD28 | `media_asset_id` | Identifier | Mandatory | PK · FK-RD28-2 | RD28 | Participant D07 in RD28. |
| L-RE12 | `payment_verification_id` | Identifier | Mandatory | PK · FK-RE12-1 | RE12 | Participant E05 in RE12. |
| L-RE12 | `payment_allocation_id` | Identifier | Mandatory | PK · FK-RE12-2 | RE12 | Participant E04 in RE12. |
| L-RE25 | `refund_execution_id` | Identifier | Mandatory | PK · FK-RE25-1 | RE25 | Participant E11 in RE25. |
| L-RE25 | `reviewed_portion_id` | Identifier | Mandatory | PK · FK-RE25-2 | RE25 | Participant E09 in RE25. |
| L-RE25 | `returned_share` | Money | Mandatory | — | RE25 · Returned share | Part of this execution applied to this reviewed portion |
| L-RE34 | `payment_verification_id` | Identifier | Mandatory | PK · FK-RE34-1 | RE34 | Participant E05 in RE34. |
| L-RE34 | `supporting_document_id` | Identifier | Mandatory | PK · FK-RE34-2 | RE34 | Participant E14 in RE34. |
| L-RE59 | `financial_statement_id` | Identifier | Mandatory | PK · FK-RE59-1 | RE59 | Participant E26 in RE59. |
| L-RE59 | `ledger_posting_id` | Identifier | Mandatory | PK · FK-RE59-2 | RE59 | Participant E16 in RE59. |
| L-RE63 | `financial_statement_id` | Identifier | Mandatory | PK · FK-RE63-1 | RE63 | Participant E26 in RE63. |
| L-RE63 | `content_release_id` | Identifier | Mandatory | PK · FK-RE63-2 | RE63 | Participant D05 in RE63. |
| L-RE65 | `receipt_reconciliation_id` | Identifier | Mandatory | PK · FK-RE65-1 | RE65 | Participant E28 in RE65. |
| L-RE65 | `payment_allocation_id` | Identifier | Mandatory | PK · FK-RE65-2 | RE65 | Participant E04 in RE65. |
| L-RE68 | `expense_distribution_id` | Identifier | Mandatory | PK · FK-RE68-1 | RE68 | Participant E23 in RE68. |
| L-RE68 | `budget_revision_id` | Identifier | Mandatory | PK · FK-RE68-2 | RE68 | Participant E21 in RE68. |
| L-RE69 | `refund_decision_id` | Identifier | Mandatory | PK · FK-RE69-1 | RE69 | Participant E10 in RE69. |
| L-RE69 | `reviewed_portion_id` | Identifier | Mandatory | PK · FK-RE69-2 | RE69 | Participant E09 in RE69. |
| L-RE69 | `authorized_share` | Money | Mandatory | — | RE69 · Authorized share | Part of the decision authorized against a reviewed portion. |
| L-RS05 | `privacy_request_id` | Identifier | Mandatory | PK · FK-RS05-1 | RS05 | Participant S03 in RS05. |
| L-RS05 | `media_asset_id` | Identifier | Mandatory | PK · FK-RS05-2 | RS05 | Participant D07 in RS05. |
| L-RS08 | `privacy_disposition_id` | Identifier | Mandatory | PK · FK-RS08-1 | RS08 | Participant S04 in RS08. |
| L-RS08 | `ledger_posting_id` | Identifier | Mandatory | PK · FK-RS08-2 | RS08 | Participant E16 in RS08. |
| L-RS09 | `privacy_disposition_id` | Identifier | Mandatory | PK · FK-RS09-1 | RS09 | Participant S04 in RS09. |
| L-RS09 | `presidential_mandate_id` | Identifier | Mandatory | PK · FK-RS09-2 | RS09 | Participant A16 in RS09. |
| L-RS10 | `privacy_disposition_id` | Identifier | Mandatory | PK · FK-RS10-1 | RS10 | Participant S04 in RS10. |
| L-RS10 | `audit_event_id` | Identifier | Mandatory | PK · FK-RS10-2 | RS10 | Participant S02 in RS10. |
| L-S01 | `historical_actor_id` | Identifier | Mandatory | PK | S01 · Historical actor reference | Identifies this historical actor across its history. |
| L-S01 | `actor_kind` | Code · S01.actor_kind | Mandatory | — | S01 · Actor kind | Person or authorized service |
| L-S01 | `authority_description` | Text | Mandatory | — | S01 · Authority description | Minimal context for historical attribution without live login credentials. |
| L-S01 | `person_id` | Identifier | Optional | FK-S01-1 · unique when present | RS01 | Historical actor attributes person Person through RS01. |
| L-S02 | `audit_event_id` | Identifier | Mandatory | PK | S02 · Audit event reference | Identifies this audit event across its history. |
| L-S02 | `occurred_at` | Instant | Mandatory | — | S02 · Occurred at | When the observed operation occurred. |
| L-S02 | `action` | Text | Mandatory | — | S02 · Action | Business operation attempted. |
| L-S02 | `result` | Code · S02.result | Mandatory | — | S02 · Result | Observed success, denial or failure. |
| L-S02 | `reason` | Text | Optional | — | S02 · Reason | Permitted explanation of outcome. |
| L-S02 | `subject_description` | Text | Mandatory | — | S02 · Subject description | Minimal historical description of affected fact or attempt |
| L-S02 | `authority_exercised` | Text | Optional | — | S02 · Authority exercised | Effective authority or purpose relied on. |
| L-S02 | `historical_actor_id` | Identifier | Optional | FK-S02-1 | RS02 | Audit event records actor Historical actor through RS02. |
| L-S02 | `succession_request_id` | Identifier | Optional | FK-S02-2 | RA36 | Audit event references Succession request through RA36. |
| L-S02 | `refund_review_id` | Identifier | Optional | FK-S02-3 | RE70 | Audit event references Refund review through RE70. |
| L-S02 | `case_checkpoint` | Code · S02.case_checkpoint | Optional | — | Supporting logical fact | Recorded case checkpoint for audit event. |
| L-S03 | `privacy_request_id` | Identifier | Mandatory | PK | S03 · Privacy request reference | Identifies this privacy request across its history. |
| L-S03 | `request_kind` | Code · S03.request_kind | Mandatory | — | S03 · Request kind | Account deletion or media removal within V1 |
| L-S03 | `received_at` | Instant | Mandatory | — | S03 · Received at | When the request arrived. |
| L-S03 | `requested_scope` | Text | Mandatory | — | S03 · Requested scope | Data or access rights affected. |
| L-S03 | `authority_evidence` | Text | Optional | — | S03 · Authority evidence | Evidence of requester authority before disposition. |
| L-S03 | `case_standing` | Code · S03.case_standing | Mandatory | — | S03 · Case standing | Progress toward verified resolution. |
| L-S03 | `closed_at` | Instant | Optional | — | S03 · Closed at | When all required dispositions were recorded. |
| L-S03 | `account_identity_id` | Identifier | Optional | FK-S03-1 | RS03 | Privacy request concerns account Account identity through RS03. |
| L-S03 | `media_subject_id` | Identifier | Optional | FK-S03-2 | RS04 | Privacy request represents subject Media subject through RS04. |
| L-S04 | `privacy_disposition_id` | Identifier | Mandatory | PK | S04 · Privacy disposition reference | Identifies this privacy disposition across its history. |
| L-S04 | `information_class` | Text | Mandatory | — | S04 · Information class | Category of information under review. |
| L-S04 | `decision_basis` | Text | Mandatory | — | S04 · Decision basis | Justification for removal, restriction or retention. |
| L-S04 | `action` | Code · S04.action | Mandatory | — | S04 · Action | Selected treatment of this category. |
| L-S04 | `decided_at` | Instant | Mandatory | — | S04 · Decided at | When the authorized determination occurred. |
| L-S04 | `applied_at` | Instant | Optional | — | S04 · Applied at | When that treatment took effect. |
| L-S04 | `review_due` | Date | Optional | — | S04 · Review due | Next required review where applicable. |
| L-S04 | `affected_scope` | Text | Mandatory | — | S04 · Affected scope | Protected record or copy scope subject to this disposition. |
| L-S04 | `trigger_time` | Instant | Mandatory | — | S04 · Trigger time | When the applicable purpose-specific condition occurred. |
| L-S04 | `completion_evidence` | Text | Optional | — | S04 · Completion evidence | Proof of actions and copy treatment. |
| L-S04 | `privacy_request_id` | Identifier | Optional | FK-S04-1 | RS06 | Privacy disposition references Privacy request through RS06. |
| L-S04 | `decider_actor_id` | Identifier | Mandatory | FK-S04-2 | RS07 | Privacy disposition decided by Historical actor through RS07. |
| L-S04 | `retention_policy_edition_id` | Identifier | Mandatory | FK-S04-3 | RS11 | Privacy disposition applies schedule Retention policy edition through RS11. |
| L-S06 | `retention_policy_edition_id` | Identifier | Mandatory | PK | S06 · Retention policy edition reference | Identifies one retention policy edition. |
| L-S06 | `policy_version` | Text | Mandatory | AK | S06 · Policy version | Applicable approved schedule edition. |
| L-S06 | `purpose` | Text | Mandatory | AK | S06 · Purpose | Documented justification for the processing purpose. |
| L-S06 | `information_class` | Code · S06.information_class | Mandatory | AK | S06 · Information class | Category governed by this edition. |
| L-S06 | `trigger` | Text | Mandatory | — | S06 · Trigger | Event that starts the approved schedule. |
| L-S06 | `duration_or_end_condition` | Text | Mandatory | — | S06 · Duration or end condition | Approved interval or event ending necessary retention. |
| L-S06 | `authority_evidence` | Text | Mandatory | — | S06 · Authority evidence | Evidence and approved basis for applying the rule. |
| L-S06 | `disposition_rule` | Text | Mandatory | — | S06 · Disposition rule | Authorized action when due, including applicable copies. |
| L-S06 | `confirmed_at` | Instant | Optional | — | Supporting logical fact | Recorded confirmed at for retention policy edition. |
| L-S07 | `retention_hold_id` | Identifier | Mandatory | PK | S07 · Retention hold reference | Identifies one retention hold. |
| L-S07 | `grounds` | Text | Mandatory | — | S07 · Grounds | Documented reason and scope of this hold. |
| L-S07 | `effective_from` | Instant | Mandatory | — | S07 · Effective from | Start of the exception. |
| L-S07 | `review_due` | Date | Mandatory | — | S07 · Review due | Required reassessment date. |
| L-S07 | `released_at` | Instant | Optional | — | S07 · Released at | Recorded release of this hold. |
| L-S07 | `privacy_disposition_id` | Identifier | Mandatory | FK-S07-1 | RS12 | Retention hold defers disposition Privacy disposition through RS12. |
| L-S07 | `authorizer_actor_id` | Identifier | Mandatory | FK-S07-2 | RS13 | Retention hold hold authorized by Historical actor through RS13. |
