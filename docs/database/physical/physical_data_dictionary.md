# Physical data dictionary

The [Task 006B amendment](006b_approved_amendments.md) specifies the approved new columns and E12 source.

Attribute-level type, presence, default and key information is generated from the [canonical catalog](table_catalog.md). Read the [type and validation plan](storage_types.md) for exact domains. Optional foreign-key operands remain subject to their stated scope.

| Table | Attribute | PostgreSQL type | Presence | Default | Key role | Meaning and sensitivity |
| --- | --- | --- | --- | --- | --- | --- |
| ldc_identity.person | person_id | uuid | NOT NULL | None | PK | Identifies this person across its history. · Personal |
| ldc_identity.person | preferred_name | text | Nullable | None | — | Name used on authorized profile views. · Personal |
| ldc_identity.person | biography | text | Nullable | None | — | Optional self-description. · Personal |
| ldc_identity.person | profile_contact | text | Nullable | None | — | Contact information supplied for permitted club use. · Personal |
| ldc_identity.person | preferred_language_code | text | Nullable | None | — | Person prefers Language through RA10. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.account_identity | account_identity_id | uuid | NOT NULL | None | PK | Identifies this account identity across its history. · Restricted |
| ldc_identity.account_identity | institutional_email | text | Nullable | None | — | Required during enrollment and live access, verified exact estin.dz domain · Restricted |
| ldc_identity.account_identity | mailbox_confirmed_at | timestamptz | Nullable | None | — | When institutional ownership was confirmed. · Restricted |
| ldc_identity.account_identity | access_standing | text | NOT NULL | None | — | Whether ordinary use is permitted. · Restricted |
| ldc_identity.account_identity | revoked_at | timestamptz | Nullable | None | — | When further use was withdrawn. · Restricted |
| ldc_identity.account_identity | person_id | uuid | Nullable | None | fk_a02_1 | Account identity references Person through RA01. · Role-restricted · personally or security-sensitive |
| ldc_identity.account_identity | provider_namespace | text | Nullable | None | Conditional unique member | Recorded provider namespace for account identity. · Role-restricted · personally or security-sensitive |
| ldc_identity.account_identity | external_subject | text | Nullable | None | Conditional unique member | Recorded external subject for account identity. · Role-restricted · personally or security-sensitive |
| ldc_identity.student_identity | student_identity_id | uuid | NOT NULL | None | PK | Identifies this student identity across its history. · Personal |
| ldc_identity.student_identity | declared_study_level_id | uuid | Nullable | None | fk_a03_1 | Latest separately reported study level where supplied. The reviewed evidence lives on each request. · Personal |
| ldc_identity.student_identity | person_id | uuid | NOT NULL | None | fk_a03_2, AK member | Student identity references Person through RA02. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.academic_identifier_assignment | academic_identifier_assignment_id | uuid | NOT NULL | None | PK | Identifies this academic identifier assignment across its history. · Restricted |
| ldc_identity.academic_identifier_assignment | academic_number | text | NOT NULL | None | — | Original student number as submitted to ESTIN verification. · Restricted |
| ldc_identity.academic_identifier_assignment | valid_from | timestamptz | NOT NULL | None | — | Beginning of the recognized assignment. · Restricted |
| ldc_identity.academic_identifier_assignment | valid_until | timestamptz | Nullable | None | — | End of use by this person. · Restricted |
| ldc_identity.academic_identifier_assignment | verification_evidence | text | NOT NULL | None | — | Basis on which the number was accepted. · Restricted |
| ldc_identity.academic_identifier_assignment | authorized_at | timestamptz | NOT NULL | None | — | When the authorized change was recorded. · Restricted |
| ldc_identity.academic_identifier_assignment | comparison_value | text | NOT NULL | None | — | Result under approved equivalence rules, preserving the submitted academic number. · Restricted |
| ldc_identity.academic_identifier_assignment | identifier_rule_edition_id | uuid | NOT NULL | None | fk_a04_1 | Institutional validation and comparison policy used for this assignment. · Restricted |
| ldc_identity.academic_identifier_assignment | student_identity_id | uuid | NOT NULL | None | fk_a04_2 | Academic identifier assignment references Student identity through RA03. · Role-restricted · personally or security-sensitive |
| ldc_identity.academic_identifier_assignment | authorized_actor_id | uuid | NOT NULL | None | fk_a04_3 | Academic identifier assignment authorized by Historical actor through RA04. · Role-restricted · personally or security-sensitive |
| ldc_identity.verification_request | verification_request_id | uuid | NOT NULL | None | PK | Identifies this verification request across its history. · Restricted |
| ldc_identity.verification_request | submitted_at | timestamptz | NOT NULL | None | — | When the student asked for review. · Restricted |
| ldc_identity.verification_request | evidence_description | text | NOT NULL | None | — | Submitted proof and its protected provenance under the reviewed policy. · Restricted |
| ldc_identity.verification_request | review_progress | text | NOT NULL | None | — | Whether the request still awaits review. · Restricted |
| ldc_identity.verification_request | verification_purpose | text | NOT NULL | None | — | Distinct basis of the pending review, including identifier change. · Restricted |
| ldc_identity.verification_request | submitted_identifier | text | NOT NULL | None | — | Unaltered claim, including leading zeros and any ambiguous spelling. · Restricted |
| ldc_identity.verification_request | review_policy_edition_id | uuid | NOT NULL | None | fk_a05_1 | Verification requirements used for this attempt. · Restricted |
| ldc_identity.verification_request | withdrawn_at | timestamptz | Nullable | None | — | Withdrawal closing this attempt. · Restricted |
| ldc_identity.verification_request | student_identity_id | uuid | NOT NULL | None | fk_a05_2 | Verification request references Student identity through RA05. · Role-restricted · personally or security-sensitive |
| ldc_identity.verification_request | program_edition_id | uuid | Nullable | None | fk_a05_3 | Verification request declares Academic program through RA08. · Role-restricted · personally or security-sensitive |
| ldc_identity.verification_request | study_level_edition_id | uuid | Nullable | None | fk_a05_4 | Verification request declares level Study level through RA32. · Role-restricted · personally or security-sensitive |
| ldc_identity.verification_decision | verification_decision_id | uuid | NOT NULL | None | PK | Identifies this verification decision across its history. · Restricted |
| ldc_identity.verification_decision | finding | text | NOT NULL | None | — | Board finding on the identity claim. · Restricted |
| ldc_identity.verification_decision | decided_at | timestamptz | NOT NULL | None | — | When the board reached its finding. · Restricted |
| ldc_identity.verification_decision | finding_basis | text | NOT NULL | None | — | Justification supporting the outcome. · Restricted |
| ldc_identity.verification_decision | verification_request_id | uuid | NOT NULL | None | fk_a06_1, AK member | Verification decision references Verification request through RA06. · Role-restricted · personally or security-sensitive |
| ldc_identity.verification_decision | reviewer_actor_id | uuid | NOT NULL | None | fk_a06_2 | Verification decision decided by Historical actor through RA07. · Role-restricted · personally or security-sensitive |
| ldc_identity.academic_program_edition | academic_program_edition_id | uuid | NOT NULL | None | PK | Identifies this academic program across its history. · Internal |
| ldc_identity.academic_program_edition | program_label | text | NOT NULL | None | — | Official program designation for the dated code. · Internal |
| ldc_identity.academic_program_edition | effective_from | date | Nullable | None | Conditional unique member | First applicable calendar day. · Internal |
| ldc_identity.academic_program_edition | retired_on | date | Nullable | None | — | End of availability for new claims. · Internal |
| ldc_identity.academic_program_edition | program_code | text | NOT NULL | None | Conditional unique member | ESTIN code for the applicable dated program edition. · Internal |
| ldc_identity.academic_year | academic_year_id | uuid | NOT NULL | None | PK | Identifies this academic year across its history. · Internal |
| ldc_identity.academic_year | year_designation | text | NOT NULL | None | AK member | Human designation of the target year. · Internal |
| ldc_identity.academic_year | starts_on | date | NOT NULL | None | — | Beginning of the academic period. · Internal |
| ldc_identity.academic_year | ends_on | date | NOT NULL | None | — | End of that period. · Internal |
| ldc_identity.academic_year | applications_open | timestamptz | Nullable | None | — | Inclusive start of regular intake. · Internal |
| ldc_identity.academic_year | applications_close | timestamptz | Nullable | None | — | Exclusive end of regular intake. · Internal |
| ldc_identity.academic_year | late_opening | timestamptz | Nullable | None | — | First instant of the configured late window. · Internal |
| ldc_identity.academic_year | late_closing | timestamptz | Nullable | None | — | End of the late submission interval. · Internal |
| ldc_identity.academic_year | late_criteria | text | Nullable | None | — | Conditions applied to late applications. · Internal |
| ldc_identity.membership_identity | membership_identity_id | uuid | NOT NULL | None | PK | Stable local membership identity. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_identity | permanent_ldc_number | text | NOT NULL | None | AK member | Identifies this club membership identity across its history. · Personal |
| ldc_identity.membership_identity | first_admitted_at | timestamptz | NOT NULL | None | — | When permanent affiliation first arose. · Personal |
| ldc_identity.membership_identity | student_identity_id | uuid | NOT NULL | None | fk_a09_1, AK member | Club membership identity references Student identity through RA11. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_request | membership_request_id | uuid | NOT NULL | None | PK | Identifies this membership request across its history. · Personal |
| ldc_identity.membership_request | request_kind | text | NOT NULL | None | — | Initial application or renewal · Personal |
| ldc_identity.membership_request | submitted_at | timestamptz | NOT NULL | None | — | When the applicant lodged this attempt. · Personal |
| ldc_identity.membership_request | academic_statement | text | Nullable | None | — | Submitted academic evidence and exact wording examined for this attempt. · Personal |
| ldc_identity.membership_request | terms_reviewed | text | Nullable | None | — | Membership terms presented for this attempt. · Personal |
| ldc_identity.membership_request | terms_accepted_at | timestamptz | Nullable | None | — | When the applicant accepted the applicable version. · Personal |
| ldc_identity.membership_request | review_stage | text | NOT NULL | None | — | Progress toward a board disposition. · Personal |
| ldc_identity.membership_request | review_policy_edition_id | uuid | NOT NULL | None | fk_a10_1 | Terms and intake policy applicable at submission. · Personal |
| ldc_identity.membership_request | late_basis | text | Nullable | None | — | Evidence qualifying this attempt for the late window. · Personal |
| ldc_identity.membership_request | withdrawn_at | timestamptz | Nullable | None | — | End of a withdrawn application. · Personal |
| ldc_identity.membership_request | student_identity_id | uuid | NOT NULL | None | fk_a10_2 | Membership request references Student identity through RA12. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_request | academic_year_id | uuid | NOT NULL | None | fk_a10_3 | Membership request targets Academic year through RA13. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_request | renewing_membership_id | uuid | Nullable | None | fk_a10_4 | Membership request renews Club membership identity through RA19. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_request | program_edition_id | uuid | NOT NULL | None | fk_a10_5 | Membership request submits program Academic program through RA33. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_request | study_level_edition_id | uuid | NOT NULL | None | fk_a10_6 | Membership request submits level Study level through RA34. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.membership_decision | membership_decision_id | uuid | NOT NULL | None | PK | Identifies this membership decision across its history. · Restricted |
| ldc_identity.membership_decision | outcome | text | NOT NULL | None | — | Approval or rejection · Restricted |
| ldc_identity.membership_decision | decision_time | timestamptz | NOT NULL | None | — | When approval or refusal became effective. · Restricted |
| ldc_identity.membership_decision | review_reason | text | NOT NULL | None | — | Authorized rationale for approval or refusal. · Restricted |
| ldc_identity.membership_decision | membership_request_id | uuid | NOT NULL | None | fk_a11_1, AK member | Membership decision references Membership request through RA14. · Role-restricted · personally or security-sensitive |
| ldc_identity.membership_decision | reviewer_actor_id | uuid | NOT NULL | None | fk_a11_2 | Membership decision reviewed by Historical actor through RA15. · Role-restricted · personally or security-sensitive |
| ldc_identity.annual_membership | annual_membership_id | uuid | NOT NULL | None | PK | Identifies this annual membership across its history. · Personal |
| ldc_identity.annual_membership | effective_from | date | NOT NULL | None | — | First effective day of the approved term. · Personal |
| ldc_identity.annual_membership | effective_until | date | NOT NULL | None | — | End of entitlement for this term. · Personal |
| ldc_identity.annual_membership | membership_decision_id | uuid | NOT NULL | None | fk_a12_1, AK member | Annual membership references Membership decision through RA16. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.annual_membership | membership_identity_id | uuid | NOT NULL | None | fk_a12_2 | Annual membership references Club membership identity through RA17. · Personally sensitive · authenticated student or authorized staff |
| ldc_identity.role | role_designation | text | NOT NULL | None | PK | Identifies this role across its history. · Internal |
| ldc_identity.role | role_name | text | NOT NULL | None | — | Human title of the responsibility. · Internal |
| ldc_identity.role | responsibility | text | NOT NULL | None | — | Duties delegated through this role. · Internal |
| ldc_identity.role | privileged | boolean | NOT NULL | None | — | Whether privileged-account assurance applies. · Internal |
| ldc_identity.permission | permission_designation | text | NOT NULL | None | PK | Identifies this permission across its history. · Internal |
| ldc_identity.permission | capability_name | text | NOT NULL | None | — | Business name of the capability. · Internal |
| ldc_identity.permission | permitted_operation | text | NOT NULL | None | — | Action the capability permits. · Internal |
| ldc_identity.permission | resource_scope | text | NOT NULL | None | — | Class of records or situations covered. · Internal |
| ldc_identity.role_grant | role_grant_id | uuid | NOT NULL | None | PK | Identifies this role assignment across its history. · Restricted |
| ldc_identity.role_grant | starts_at | timestamptz | NOT NULL | None | — | Start of delegated authority. · Restricted |
| ldc_identity.role_grant | ends_at | timestamptz | Nullable | None | — | Scheduled or actual loss of authority. · Restricted |
| ldc_identity.role_grant | granted_at | timestamptz | NOT NULL | None | — | When the grant decision was made. · Restricted |
| ldc_identity.role_grant | revocation_reason | text | Nullable | None | — | Why the grant was ended early. · Restricted |
| ldc_identity.role_grant | person_id | uuid | NOT NULL | None | fk_a15_1 | Role assignment references Person through RA22. · Role-restricted · personally or security-sensitive |
| ldc_identity.role_grant | role_id | text | NOT NULL | None | fk_a15_2 | Role assignment confers Role through RA23. · Role-restricted · personally or security-sensitive |
| ldc_identity.role_grant | grantor_actor_id | uuid | NOT NULL | None | fk_a15_3 | Role assignment issued by Historical actor through RA25. · Role-restricted · personally or security-sensitive |
| ldc_identity.role_grant | revoked_at | timestamptz | Nullable | None | — | Recorded revoked at for role grant. · Role-restricted · personally or security-sensitive |
| ldc_identity.presidential_mandate | presidential_mandate_id | uuid | NOT NULL | None | PK | Identifies this leadership mandate across its history. · Restricted |
| ldc_identity.presidential_mandate | term_start | timestamptz | NOT NULL | None | — | Planned beginning of the presidency. · Restricted |
| ldc_identity.presidential_mandate | term_end | timestamptz | NOT NULL | None | — | Planned limit of the presidency. · Restricted |
| ldc_identity.presidential_mandate | mandate_standing | text | NOT NULL | None | — | Whether scheduled, effective or ended. · Restricted |
| ldc_identity.presidential_mandate | actual_end | timestamptz | Nullable | None | — | Observed cessation if different from plan. · Restricted |
| ldc_identity.presidential_mandate | role_grant_id | uuid | NOT NULL | None | fk_a16_1, AK member | Leadership mandate references Role assignment through RA26. · Role-restricted · personally or security-sensitive |
| ldc_identity.presidential_mandate | installed_by_request_id | uuid | Nullable | None | fk_a16_2, Conditional unique member | Leadership mandate references Succession request through RA31. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_request | succession_request_id | uuid | NOT NULL | None | PK | Identifies this succession request across its history. · Restricted |
| ldc_identity.succession_request | proposed_at | timestamptz | NOT NULL | None | — | When the incumbent made the offer. · Restricted |
| ldc_identity.succession_request | proposed_start | timestamptz | NOT NULL | None | — | Requested handover instant. · Restricted |
| ldc_identity.succession_request | proposed_end | timestamptz | NOT NULL | None | — | Requested end of the next mandate. · Restricted |
| ldc_identity.succession_request | proposal_outcome | text | NOT NULL | None | — | Progress or disposition of this offer. · Restricted |
| ldc_identity.succession_request | offer_expires | timestamptz | Nullable | None | — | Last point for responding if policy defines one. · Restricted |
| ldc_identity.succession_request | outgoing_mandate_id | uuid | NOT NULL | None | fk_a17_1 | Succession request references Leadership mandate through RA27. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_request | nominee_membership_id | uuid | NOT NULL | None | fk_a17_2 | Succession request nominates Club membership identity through RA28. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_request | outcome_at | timestamptz | Nullable | None | — | Recorded outcome at for succession request. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_request | closure_evidence | text | Nullable | None | — | Recorded closure evidence for succession request. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_response | succession_response_id | uuid | NOT NULL | None | PK | Identifies this succession response across its history. · Restricted |
| ldc_identity.succession_response | response | text | NOT NULL | None | — | Acceptance or refusal · Restricted |
| ldc_identity.succession_response | responded_at | timestamptz | NOT NULL | None | — | When the candidate communicated the decision. · Restricted |
| ldc_identity.succession_response | assurance_finding | text | NOT NULL | None | — | Evidence of sufficient assurance without secret material. · Restricted |
| ldc_identity.succession_response | succession_request_id | uuid | NOT NULL | None | fk_a18_1, AK member | Succession response references Succession request through RA29. · Role-restricted · personally or security-sensitive |
| ldc_identity.succession_response | responder_actor_id | uuid | NOT NULL | None | fk_a18_2 | Succession response given by Historical actor through RA30. · Role-restricted · personally or security-sensitive |
| ldc_identity.club_configuration_edition | club_configuration_edition_id | uuid | NOT NULL | None | PK | Identifies this club configuration edition across its history. · Internal |
| ldc_identity.club_configuration_edition | club_name | text | NOT NULL | None | — | Authorized name of the single club. · Internal |
| ldc_identity.club_configuration_edition | effective_from | timestamptz | NOT NULL | None | — | Beginning of this settings edition. · Internal |
| ldc_identity.club_configuration_edition | effective_until | timestamptz | Nullable | None | — | When this edition was superseded. · Internal |
| ldc_identity.club_configuration_edition | calendar_policy | text | Nullable | None | — | Approved interpretation of club calendar settings. · Internal |
| ldc_identity.club_configuration_edition | issuer_actor_id | uuid | NOT NULL | None | fk_a19_1 | Club configuration edition issued by Historical actor through RA21. · Role-restricted with approved public projection where applicable |
| ldc_identity.calendar_interval | calendar_interval_id | uuid | NOT NULL | None | PK | Identifies this calendar interval across its history. · Internal |
| ldc_identity.calendar_interval | interval_kind | text | NOT NULL | None | — | Purpose of this period such as term or closure. · Internal |
| ldc_identity.calendar_interval | label | text | NOT NULL | None | — | Name displayed in the club calendar. · Internal |
| ldc_identity.calendar_interval | start_date | date | NOT NULL | None | — | First affected calendar day. · Internal |
| ldc_identity.calendar_interval | end_date | date | NOT NULL | None | — | End of the calendar period. · Internal |
| ldc_identity.calendar_interval | academic_year_id | uuid | NOT NULL | None | fk_a20_1 | Calendar interval references Academic year through RA20. · Role-restricted with approved public projection where applicable |
| ldc_identity.study_level_edition | study_level_edition_id | uuid | NOT NULL | None | PK | Identifies one study level. · Internal |
| ldc_identity.study_level_edition | level_code | text | NOT NULL | None | AK member | Institution-approved study level. · Internal |
| ldc_identity.study_level_edition | level_label | text | NOT NULL | None | — | Approved description for this level. · Internal |
| ldc_identity.study_level_edition | effective_from | date | NOT NULL | None | AK member | Start of availability. · Internal |
| ldc_identity.study_level_edition | retired_on | date | Nullable | None | — | End of availability for new claims. · Internal |
| ldc_identity.identifier_rule_edition | identifier_rule_edition_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_identity.identifier_rule_edition | rule_code | text | NOT NULL | None | AK member | Recorded rule code for identifier rule edition. · Role-restricted |
| ldc_identity.identifier_rule_edition | edition | text | NOT NULL | None | AK member | Recorded edition for identifier rule edition. · Role-restricted |
| ldc_identity.identifier_rule_edition | confirmed_at | timestamptz | Nullable | None | — | Recorded confirmed at for identifier rule edition. · Role-restricted |
| ldc_identity.identifier_rule_edition | approved_specification | text | NOT NULL | None | — | Recorded approved specification for identifier rule edition. · Role-restricted |
| ldc_identity.identifier_rule_edition | active_from | timestamptz | NOT NULL | None | — | Recorded active from for identifier rule edition. · Role-restricted |
| ldc_identity.identifier_rule_edition | active_until | timestamptz | Nullable | None | — | Recorded active until for identifier rule edition. · Role-restricted |
| ldc_identity.review_policy_edition | review_policy_edition_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_identity.review_policy_edition | purpose | text | NOT NULL | None | AK member | Recorded purpose for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | edition | text | NOT NULL | None | AK member | Recorded edition for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | evidence_rules | text | NOT NULL | None | — | Recorded evidence rules for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | terms_version | text | Nullable | None | — | Recorded terms version for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | terms_text | text | Nullable | None | — | Recorded terms text for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | authority_evidence | text | NOT NULL | None | — | Recorded authority evidence for review policy edition. · Role-restricted |
| ldc_identity.review_policy_edition | confirmed_at | timestamptz | Nullable | None | — | Recorded confirmed at for review policy edition. · Role-restricted |
| ldc_identity.mandate_authority_event | mandate_authority_event_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_identity.mandate_authority_event | mandate_id | uuid | Nullable | None | fk_a24_1 | Recorded mandate id for mandate authority event. · Role-restricted |
| ldc_identity.mandate_authority_event | succession_request_id | uuid | Nullable | None | fk_a24_2 | Recorded succession request id for mandate authority event. · Role-restricted |
| ldc_identity.mandate_authority_event | audit_event_id | uuid | NOT NULL | None | fk_a24_3, AK member | Recorded audit event id for mandate authority event. · Role-restricted |
| ldc_identity.mandate_authority_event | action | text | NOT NULL | None | — | Recorded action for mandate authority event. · Role-restricted |
| ldc_identity.mandate_authority_event | approver_actor_id | uuid | Nullable | None | fk_a24_4 | Recorded approver actor id for mandate authority event. · Role-restricted |
| ldc_identity.mandate_authority_event | authority_evidence | text | Nullable | None | — | Recorded authority evidence for mandate authority event. · Role-restricted |
| ldc_event.event | event_id | uuid | NOT NULL | None | PK | Identifies this event across its history. · Internal |
| ldc_event.event | publication_standing | text | NOT NULL | None | — | Release or withdrawal of public presentation. · Internal |
| ldc_event.event | published_at | timestamptz | Nullable | None | — | When the event was released. · Internal |
| ldc_event.event | cancelled_at | timestamptz | Nullable | None | — | When the activity was called off. · Internal |
| ldc_event.event | cancellation_reason | text | Nullable | None | — | Grounds for cancellation. · Internal |
| ldc_event.event | cancellation_terms_applied | text | Nullable | None | — | Edition or terms governing an event closure. · Internal |
| ldc_event.event | event_category_id | uuid | Nullable | None | fk_b01_1 | Event classified as Event category through RB01. · Role-restricted with approved public projection where applicable |
| ldc_event.event | cover_asset_id | uuid | Nullable | None | fk_b01_2 | Event illustrated by Media asset through RB08. · Role-restricted with approved public projection where applicable |
| ldc_event.event | publisher_actor_id | uuid | Nullable | None | fk_b01_3 | Event published by Historical actor through RB09. · Role-restricted with approved public projection where applicable |
| ldc_event.event | cancellation_actor_id | uuid | Nullable | None | fk_b01_4 | Event cancelled by Historical actor through RB29. · Role-restricted with approved public projection where applicable |
| ldc_event.event_category | event_category_id | uuid | NOT NULL | None | PK | Identifies this event category across its history. · Internal |
| ldc_event.event_category | category_label | text | NOT NULL | None | — | Discovery label used in the event catalog. · Internal |
| ldc_event.event_category | retired_on | date | Nullable | None | — | End of availability for new events. · Internal |
| ldc_event.event_translation | event_translation_id | uuid | NOT NULL | None | PK | Identifies this event translation across its history. · Internal |
| ldc_event.event_translation | title | text | NOT NULL | None | — | Event name in this language. · Internal |
| ldc_event.event_translation | description | text | Nullable | None | — | Localized detail for attendees. · Internal |
| ldc_event.event_translation | presentation_standing | text | NOT NULL | None | — | Whether this wording is eligible for display. · Internal |
| ldc_event.event_translation | event_id | uuid | NOT NULL | None | fk_b03_1, AK member | Event translation references Event through RB02. · Role-restricted with approved public projection where applicable |
| ldc_event.event_translation | language_code | text | NOT NULL | None | AK member | Event translation localized in Language through RB03. · Role-restricted with approved public projection where applicable |
| ldc_event.event_translation | wording_version | bigint | NOT NULL | None | AK member | Positive immutable edition number within the event and language. · Role-restricted with approved public projection where applicable |
| ldc_event.event_schedule | event_schedule_id | uuid | NOT NULL | None | PK | Identifies this event schedule across its history. · Internal |
| ldc_event.event_schedule | effective_from | timestamptz | NOT NULL | None | AK member | When this version became applicable. · Internal |
| ldc_event.event_schedule | start | timestamptz | NOT NULL | None | — | Planned start of the activity. · Internal |
| ldc_event.event_schedule | finish | timestamptz | NOT NULL | None | — | Planned end of the activity. · Internal |
| ldc_event.event_schedule | location | text | NOT NULL | None | — | Venue or gathering point. · Internal |
| ldc_event.event_schedule | registration_opens | timestamptz | Nullable | None | — | First admission request time. · Internal |
| ldc_event.event_schedule | registration_closes | timestamptz | NOT NULL | None | — | Booking cutoff. · Internal |
| ldc_event.event_schedule | cancellation_cutoff | timestamptz | NOT NULL | None | — | Boundary before which the participant may cancel. · Internal |
| ldc_event.event_schedule | payment_deadline_rule | text | Nullable | None | — | How to determine a paid hold’s due instant. · Internal |
| ldc_event.event_schedule | latest_admissible_payment | timestamptz | Nullable | None | — | Absolute cap for a paid promotion. · Internal |
| ldc_event.event_schedule | promotion_window | bigint | Nullable | None | — | Payment interval offered on promotion. · Internal |
| ldc_event.event_schedule | event_id | uuid | NOT NULL | None | fk_b04_1, AK member | Event schedule references Event through RB04. · Role-restricted with approved public projection where applicable |
| ldc_event.itinerary_item | itinerary_item_id | uuid | NOT NULL | None | PK | Identifies this itinerary item across its history. · Internal |
| ldc_event.itinerary_item | position | bigint | NOT NULL | None | AK member | Order among planned stops. · Internal |
| ldc_event.itinerary_item | stage_description | text | NOT NULL | None | — | What takes place at this stage. · Internal |
| ldc_event.itinerary_item | meeting_place | text | Nullable | None | — | Where participants meet. · Internal |
| ldc_event.itinerary_item | planned_time | timestamptz | Nullable | None | — | Planned occurrence of this stop. · Internal |
| ldc_event.itinerary_item | event_schedule_id | uuid | NOT NULL | None | fk_b05_1, AK member | Itinerary item references Event schedule through RB05. · Role-restricted with approved public projection where applicable |
| ldc_event.admission_policy | admission_policy_id | uuid | NOT NULL | None | PK | Identifies this admission policy across its history. · Internal |
| ldc_event.admission_policy | effective_from | timestamptz | NOT NULL | None | AK member | Start of applicability of these terms. · Internal |
| ldc_event.admission_policy | eligibility | text | NOT NULL | None | — | Verified student, active member or active member with satisfied dues · Internal |
| ldc_event.admission_policy | capacity_mode | text | NOT NULL | None | — | Finite or unlimited · Internal |
| ldc_event.admission_policy | seat_limit | bigint | Nullable | None | — | Positive for finite capacity only · Internal |
| ldc_event.admission_policy | waiting_enabled | boolean | NOT NULL | None | — | Whether eligible students may queue when full. · Internal |
| ldc_event.admission_policy | price | numeric, validated domain | NOT NULL | None | — | Zero for free events · Internal |
| ldc_event.admission_policy | certificate_enabled | boolean | NOT NULL | None | — | Whether confirmed attendees may obtain proof. · Internal |
| ldc_event.admission_policy | cancellation_terms | text | Nullable | None | — | Published conditions and approved deductions governing the offer. · Internal |
| ldc_event.admission_policy | reentry_permitted | boolean | NOT NULL | None | — | Whether a former claimant may rejoin an open queue. · Internal |
| ldc_event.admission_policy | event_id | uuid | NOT NULL | None | fk_b06_1, AK member | Admission policy references Event through RB06. · Role-restricted with approved public projection where applicable |
| ldc_event.event_requirement | event_requirement_id | uuid | NOT NULL | None | PK | Identifies this event requirement across its history. · Internal |
| ldc_event.event_requirement | instruction | text | NOT NULL | None | — | What a participant is asked to observe or provide. · Internal |
| ldc_event.event_requirement | requirement_kind | text | NOT NULL | None | — | Nature of the instruction or condition. · Internal |
| ldc_event.event_requirement | admission_policy_id | uuid | NOT NULL | None | fk_b07_1 | Event requirement references Admission policy through RB07. · Role-restricted with approved public projection where applicable |
| ldc_event.event_registration | event_registration_id | uuid | NOT NULL | None | PK | Identifies this registration across its history. · Personal |
| ldc_event.event_registration | requested_at | timestamptz | NOT NULL | None | — | When the individual applied for a place. · Personal |
| ldc_event.event_registration | registration_standing | text | NOT NULL | None | — | Current outcome of this participation attempt. · Personal |
| ldc_event.event_registration | eligibility_finding | text | NOT NULL | None | — | Result of checking the required admission facts. · Personal |
| ldc_event.event_registration | confirmed_at | timestamptz | Nullable | None | — | When the participant gained confirmation. · Personal |
| ldc_event.event_registration | cancelled_at | timestamptz | Nullable | None | — | When the booking ended by cancellation. · Personal |
| ldc_event.event_registration | cancellation_basis | text | Nullable | None | — | Authority or cause for that cancellation. · Personal |
| ldc_event.event_registration | event_id | uuid | NOT NULL | None | fk_b08_1 | Registration requests place Event through RB11. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_registration | admission_policy_id | uuid | NOT NULL | None | fk_b08_2 | Registration evaluated under Admission policy through RB12. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_registration | event_schedule_id | uuid | NOT NULL | None | fk_b08_3 | Registration uses schedule Event schedule through RB13. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_registration | student_identity_id | uuid | NOT NULL | None | fk_b08_4 | Registration qualifies through Student identity through RB14. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_registration | annual_membership_id | uuid | Nullable | None | fk_b08_5 | Registration relies on Annual membership through RB15. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_registration | cancellation_actor_id | uuid | Nullable | None | fk_b08_6 | Registration withdrawn by Historical actor through RB30. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.seat_reservation | seat_reservation_id | uuid | NOT NULL | None | PK | Identifies this seat reservation across its history. · Personal |
| ldc_event.seat_reservation | allocated_at | timestamptz | NOT NULL | None | — | When capacity was first consumed. · Personal |
| ldc_event.seat_reservation | quoted_amount | numeric, validated domain | NOT NULL | None | — | Agreed amount when the place was offered. · Personal |
| ldc_event.seat_reservation | payment_due | timestamptz | Nullable | None | — | Exclusive cutoff for this specific paid hold. · Personal |
| ldc_event.seat_reservation | released_at | timestamptz | Nullable | None | — | When the claim stopped consuming capacity. · Personal |
| ldc_event.seat_reservation | release_basis | text | Nullable | None | — | Why the place was freed. · Personal |
| ldc_event.seat_reservation | event_registration_id | uuid | NOT NULL | None | fk_b09_1, AK member | Seat reservation references Registration through RB16. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.seat_reservation | promoted_waitlist_entry_id | uuid | Nullable | None | fk_b09_2, Conditional unique member | Seat reservation references Waiting entry through RB18. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.waitlist_entry | waitlist_entry_id | uuid | NOT NULL | None | PK | Identifies this waiting entry across its history. · Personal |
| ldc_event.waitlist_entry | joined_at | timestamptz | NOT NULL | None | — | When the student entered the queue. · Personal |
| ldc_event.waitlist_entry | arrival_order | bigint | NOT NULL | None | — | Durable relative priority at admission. · Personal |
| ldc_event.waitlist_entry | queue_standing | text | NOT NULL | None | — | Whether still waiting, promoted or withdrawn. · Personal |
| ldc_event.waitlist_entry | last_eligibility_finding | text | Nullable | None | — | Outcome of the latest qualification check. · Personal |
| ldc_event.waitlist_entry | promoted_at | timestamptz | Nullable | None | — | When the waiter obtained a seat. · Personal |
| ldc_event.waitlist_entry | event_registration_id | uuid | NOT NULL | None | fk_b10_1 | Waiting entry references Registration through RB17. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.waitlist_entry | left_at | timestamptz | Nullable | None | — | Recorded left at for waitlist entry. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.ticket | ticket_id | uuid | NOT NULL | None | PK | Identifies this ticket across its history. · Restricted |
| ldc_event.ticket | issued_at | timestamptz | NOT NULL | None | — | When the credential was made available. · Restricted |
| ldc_event.ticket | invalidated_at | timestamptz | Nullable | None | — | When it lost authorization before use. · Restricted |
| ldc_event.ticket | redeemed_at | timestamptz | Nullable | None | — | When the admission right was consumed. · Restricted |
| ldc_event.ticket | event_registration_id | uuid | NOT NULL | None | fk_b11_1 | Ticket references Registration through RB19. · Role-restricted · personally or security-sensitive |
| ldc_event.ticket | credential_reference | text | NOT NULL | None | AK member | Recorded credential reference for ticket. · Role-restricted · personally or security-sensitive |
| ldc_event.attendance_record | attendance_record_id | uuid | NOT NULL | None | PK | Identifies this attendance record across its history. · Personal |
| ldc_event.attendance_record | observed_at | timestamptz | NOT NULL | None | — | When presence was first recorded. · Personal |
| ldc_event.attendance_record | method | text | NOT NULL | None | — | QR or manual · Personal |
| ldc_event.attendance_record | manual_reason | text | Nullable | None | — | Why the fallback was needed. · Personal |
| ldc_event.attendance_record | original_finding | text | NOT NULL | None | — | Observation before any amendment. · Personal |
| ldc_event.attendance_record | event_registration_id | uuid | NOT NULL | None | fk_b12_1, AK member | Attendance record references Registration through RB20. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.attendance_record | redeemed_ticket_id | uuid | Nullable | None | fk_b12_2, Conditional unique member | Attendance record references Ticket through RB21. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.attendance_record | observer_actor_id | uuid | NOT NULL | None | fk_b12_3 | Attendance record observed by Historical actor through RB22. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.attendance_correction | attendance_correction_id | uuid | NOT NULL | None | PK | Identifies this attendance correction across its history. · Restricted |
| ldc_event.attendance_correction | recorded_at | timestamptz | NOT NULL | None | — | When the correction was accepted. · Restricted |
| ldc_event.attendance_correction | revised_finding | text | NOT NULL | None | — | Replacement attendance determination. · Restricted |
| ldc_event.attendance_correction | reason | text | NOT NULL | None | — | Justification for changing the observation. · Restricted |
| ldc_event.attendance_correction | attendance_record_id | uuid | NOT NULL | None | fk_b13_1 | Attendance correction references Attendance record through RB23. · Role-restricted · personally or security-sensitive |
| ldc_event.attendance_correction | correcting_actor_id | uuid | NOT NULL | None | fk_b13_2 | Attendance correction corrected by Historical actor through RB24. · Role-restricted · personally or security-sensitive |
| ldc_event.event_feedback | event_feedback_id | uuid | NOT NULL | None | PK | Identifies this event feedback across its history. · Personal |
| ldc_event.event_feedback | submitted_at | timestamptz | Nullable | None | — | Restricted time only if justified after correlation review. · Personal |
| ldc_event.event_feedback | rating | bigint | Nullable | None | — | Evaluation on an agreed scale. · Personal |
| ldc_event.event_feedback | recommendation | boolean | Nullable | None | — | Whether the participant recommends the activity. · Personal |
| ldc_event.event_feedback | comment | text | Nullable | None | — | Optional written response. · Personal |
| ldc_event.event_feedback | event_id | uuid | NOT NULL | None | fk_b14_1 | Event feedback evaluates event Event through RB28. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_certificate | event_certificate_id | uuid | NOT NULL | None | PK | Identifies this event certificate across its history. · Personal |
| ldc_event.event_certificate | issued_at | timestamptz | NOT NULL | None | — | When proof was produced. · Personal |
| ldc_event.event_certificate | issue_standing | text | NOT NULL | None | — | Whether the issued proof remains recognized. · Personal |
| ldc_event.event_certificate | revoked_at | timestamptz | Nullable | None | — | When proof was withdrawn if authorized. · Personal |
| ldc_event.event_certificate | issue_basis | text | NOT NULL | None | — | Authority and supporting finding at issue or replacement. · Personal |
| ldc_event.event_certificate | attendance_record_id | uuid | NOT NULL | None | fk_b15_1 | Event certificate references Attendance record through RB26. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_certificate | rendition_asset_id | uuid | Nullable | None | fk_b15_2 | Event certificate represented by Media asset through RB27. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.event_certificate | replaced_certificate_id | uuid | Nullable | None | fk_b15_3 | Event certificate replaces proof Event certificate through RB31. · Personally sensitive · authenticated student or authorized staff |
| ldc_event.feedback_eligibility_use | feedback_eligibility_use_id | uuid | NOT NULL | None | PK | Identifies one feedback eligibility use. · Restricted |
| ldc_event.feedback_eligibility_use | eligibility_finding | text | NOT NULL | None | — | Confirmed attendance checked for this single use. · Restricted |
| ldc_event.feedback_eligibility_use | attendance_record_id | uuid | NOT NULL | None | fk_b16_1, AK member | Feedback eligibility use references Attendance record through RB25. · Role-restricted · personally or security-sensitive |
| ldc_event.event_publication | event_publication_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_event.event_publication | event_schedule_id | uuid | NOT NULL | None | fk_b17_1 | Recorded event schedule id for event publication. · Role-restricted |
| ldc_event.event_publication | admission_policy_id | uuid | NOT NULL | None | fk_b17_2 | Recorded admission policy id for event publication. · Role-restricted |
| ldc_event.event_publication | publisher_actor_id | uuid | NOT NULL | None | fk_b17_3 | Recorded publisher actor id for event publication. · Role-restricted |
| ldc_event.event_publication | released_at | timestamptz | NOT NULL | None | — | Recorded released at for event publication. · Role-restricted |
| ldc_event.event_publication | superseded_at | timestamptz | Nullable | None | — | Recorded superseded at for event publication. · Role-restricted |
| ldc_event.event_publication_wording | event_publication_id | uuid | NOT NULL | None | PK, fk_b18_1 | Recorded event publication id for event publication wording. · Role-restricted |
| ldc_event.event_publication_wording | event_translation_id | uuid | NOT NULL | None | PK, fk_b18_2 | Recorded event translation id for event publication wording. · Role-restricted |
| ldc_event.certificate_status_event | certificate_status_event_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_event.certificate_status_event | event_certificate_id | uuid | NOT NULL | None | fk_b19_1 | Recorded event certificate id for certificate status event. · Role-restricted |
| ldc_event.certificate_status_event | attendance_correction_id | uuid | Nullable | None | fk_b19_2 | Recorded attendance correction id for certificate status event. · Role-restricted |
| ldc_event.certificate_status_event | decider_actor_id | uuid | NOT NULL | None | fk_b19_3 | Recorded decider actor id for certificate status event. · Role-restricted |
| ldc_event.certificate_status_event | occurred_at | timestamptz | NOT NULL | None | — | Recorded occurred at for certificate status event. · Role-restricted |
| ldc_event.certificate_status_event | outcome | text | NOT NULL | None | — | Recorded outcome for certificate status event. · Role-restricted |
| ldc_event.certificate_status_event | reason | text | NOT NULL | None | — | Recorded reason for certificate status event. · Role-restricted |
| ldc_comms.announcement | announcement_id | uuid | NOT NULL | None | PK | Identifies this announcement across its history. · Internal |
| ldc_comms.announcement | created_at | timestamptz | NOT NULL | None | — | When the communication was first drafted. · Internal |
| ldc_comms.announcement | editorial_title | text | NOT NULL | None | — | Editorial name distinguishing this item. · Internal |
| ldc_comms.announcement_edition | announcement_edition_id | uuid | NOT NULL | None | PK | Identifies this announcement edition across its history. · Internal |
| ldc_comms.announcement_edition | release_stage | text | NOT NULL | None | — | Draft, scheduled, published or archived status. · Internal |
| ldc_comms.announcement_edition | scheduled_for | timestamptz | Nullable | None | — | Intended publication instant. · Internal |
| ldc_comms.announcement_edition | published_at | timestamptz | Nullable | None | — | Actual release and audience evaluation time. · Internal |
| ldc_comms.announcement_edition | archived_at | timestamptz | Nullable | None | — | End of active presentation. · Internal |
| ldc_comms.announcement_edition | pinned | boolean | NOT NULL | None | — | Whether to give the release prominence. · Internal |
| ldc_comms.announcement_edition | announcement_id | uuid | NOT NULL | None | fk_c02_1 | Announcement edition references Announcement through RC01. · Role-restricted with approved public projection where applicable |
| ldc_comms.announcement_edition | published_by_actor_id | uuid | Nullable | None | fk_c02_2 | Announcement edition released by Historical actor through RC08. · Role-restricted with approved public projection where applicable |
| ldc_comms.announcement_translation | announcement_translation_id | uuid | NOT NULL | None | PK | Identifies this announcement translation across its history. · Internal |
| ldc_comms.announcement_translation | subject | text | NOT NULL | None | — | Localized announcement headline. · Internal |
| ldc_comms.announcement_translation | message | text | NOT NULL | None | — | Wording delivered to the eligible reader. · Internal |
| ldc_comms.announcement_translation | announcement_edition_id | uuid | NOT NULL | None | fk_c03_1, AK member | Announcement translation references Announcement edition through RC02. · Role-restricted with approved public projection where applicable |
| ldc_comms.announcement_translation | language_code | text | NOT NULL | None | AK member | Announcement translation uses language Language through RC03. · Role-restricted with approved public projection where applicable |
| ldc_comms.audience_criterion | audience_criterion_id | uuid | NOT NULL | None | PK | Identifies this audience selection across its history. · Internal |
| ldc_comms.audience_criterion | audience_kind | text | NOT NULL | None | — | Public, verified students, active members, selected roles or event participants · Internal |
| ldc_comms.audience_criterion | announcement_edition_id | uuid | NOT NULL | None | fk_c04_1, AK member | Audience selection references Announcement edition through RC04. · Role-restricted with approved public projection where applicable |
| ldc_comms.audience_criterion | criterion_order | bigint | NOT NULL | None | AK member | Recorded criterion order for audience criterion. · Role-restricted with approved public projection where applicable |
| ldc_comms.recipient_snapshot | recipient_snapshot_id | uuid | NOT NULL | None | PK | Identifies this recipient snapshot across its history. · Personal |
| ldc_comms.recipient_snapshot | captured_at | timestamptz | NOT NULL | None | — | When inclusion was established. · Personal |
| ldc_comms.recipient_snapshot | selection_basis | text | NOT NULL | None | — | Why this person matched the released audience. · Personal |
| ldc_comms.recipient_snapshot | announcement_edition_id | uuid | NOT NULL | None | fk_c05_1, AK member | Recipient snapshot references Announcement edition through RC09. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.recipient_snapshot | person_id | uuid | NOT NULL | None | fk_c05_2, AK member | Recipient snapshot identifies Person through RC10. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.announcement_read | announcement_read_id | uuid | NOT NULL | None | PK | Identifies this announcement reading across its history. · Personal |
| ldc_comms.announcement_read | read | boolean | NOT NULL | None | — | Reader’s individual acknowledgment state. · Personal |
| ldc_comms.announcement_read | changed_at | timestamptz | NOT NULL | None | — | Last change of that reading state. · Personal |
| ldc_comms.announcement_read | announcement_edition_id | uuid | NOT NULL | None | fk_c06_1, AK member | Announcement reading tracks edition Announcement edition through RC14. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.announcement_read | person_id | uuid | NOT NULL | None | fk_c06_2, AK member | Announcement reading read by Person through RC15. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | notification_id | uuid | NOT NULL | None | PK | Identifies this notification across its history. · Personal |
| ldc_comms.notification | created_at | timestamptz | NOT NULL | None | — | When the personal notice arose. · Personal |
| ldc_comms.notification | outcome_description | text | NOT NULL | None | — | Minimal account of the committed occurrence. · Personal |
| ldc_comms.notification | read | boolean | NOT NULL | None | — | Recipient’s inbox reading state. · Personal |
| ldc_comms.notification | read_changed_at | timestamptz | Nullable | None | — | When acknowledgment last changed. · Personal |
| ldc_comms.notification | recipient_snapshot_id | uuid | Nullable | None | fk_c07_1 | Notification announces to Recipient snapshot through RC16. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | person_id | uuid | NOT NULL | None | fk_c07_2, AK member | Notification addresses Person through RC17. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | template_edition_id | uuid | NOT NULL | None | fk_c07_3, AK member | Notification uses template Notification template through RC18. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | reminder_occurrence_id | uuid | Nullable | None | fk_c07_4, Conditional unique member | Notification references Scheduled reminder through RC25. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | language_code | text | NOT NULL | None | — | Notification written in Language through RC26. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | verification_decision_id | uuid | Nullable | None | fk_c07_5 | Notification reports verification Verification decision through RC27. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | membership_decision_id | uuid | Nullable | None | fk_c07_6 | Notification reports membership Membership decision through RC28. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | payment_verification_id | uuid | Nullable | None | fk_c07_7 | Notification reports payment Payment verification through RC29. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | waiver_decision_id | uuid | Nullable | None | fk_c07_8 | Notification reports waiver Waiver decision through RC30. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | event_registration_id | uuid | Nullable | None | fk_c07_9 | Notification reports booking Registration through RC31. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | seat_reservation_id | uuid | Nullable | None | fk_c07_10 | Notification reports expiry Seat reservation through RC32. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | waitlist_entry_id | uuid | Nullable | None | fk_c07_11 | Notification reports promotion Waiting entry through RC33. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | refund_review_id | uuid | Nullable | None | fk_c07_12 | Notification reports review Refund review through RC34. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification | outcome_occurrence | text | NOT NULL | None | AK member | Stable occurrence marker scoped to the committed source outcome. Reuse the marker on retry. Treat it as opaque and authorize the typed source independently. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification_preference | notification_preference_id | uuid | NOT NULL | None | PK | Identifies this notification preference across its history. · Personal |
| ldc_comms.notification_preference | channel | text | NOT NULL | None | — | Email or in-app · Personal |
| ldc_comms.notification_preference | optional_delivery_enabled | boolean | NOT NULL | None | — | Whether the optional route may be used. · Personal |
| ldc_comms.notification_preference | changed_at | timestamptz | NOT NULL | None | — | When this choice was made. · Personal |
| ldc_comms.notification_preference | person_id | uuid | NOT NULL | None | fk_c08_1 | Notification preference chosen by Person through RC19. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification_preference | template_edition_id | uuid | NOT NULL | None | fk_c08_2 | Notification preference governs Notification template through RC20. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.notification_template_edition | notification_template_edition_id | uuid | NOT NULL | None | PK | Identifies this notification template across its history. · Internal |
| ldc_comms.notification_template_edition | purpose | text | NOT NULL | None | AK member | Business reason for the notice. · Internal |
| ldc_comms.notification_template_edition | essential | boolean | NOT NULL | None | — | Whether ordinary opt-out is forbidden. · Internal |
| ldc_comms.notification_template_edition | effective_from | timestamptz | NOT NULL | None | AK member | Start of this classification and wording. · Internal |
| ldc_comms.notification_template_edition | wording_guidance | text | NOT NULL | None | — | Approved message pattern without recipient data. · Internal |
| ldc_comms.notification_delivery | notification_delivery_id | uuid | NOT NULL | None | PK | Identifies this notification delivery across its history. · Personal |
| ldc_comms.notification_delivery | channel | text | NOT NULL | None | AK member | In-app or email · Personal |
| ldc_comms.notification_delivery | delivery_outcome | text | NOT NULL | None | — | Current known distribution result. · Personal |
| ldc_comms.notification_delivery | submitted_at | timestamptz | Nullable | None | — | When dispatch was attempted. · Personal |
| ldc_comms.notification_delivery | outcome_time | timestamptz | Nullable | None | — | When the result became known. · Personal |
| ldc_comms.notification_delivery | notification_id | uuid | NOT NULL | None | fk_c10_1, AK member | Notification delivery references Notification through RC21. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.reminder_rule | reminder_rule_id | uuid | NOT NULL | None | PK | Identifies this reminder rule across its history. · Internal |
| ldc_comms.reminder_rule | advance_interval | bigint | NOT NULL | None | — | How long before the event to remind participants. · Internal |
| ldc_comms.reminder_rule | enabled | boolean | NOT NULL | None | — | Whether the offset currently applies. · Internal |
| ldc_comms.reminder_rule | event_schedule_id | uuid | NOT NULL | None | fk_c11_1 | Reminder rule references Event schedule through RC22. · Role-restricted with approved public projection where applicable |
| ldc_comms.reminder_occurrence | reminder_occurrence_id | uuid | NOT NULL | None | PK | Identifies this scheduled reminder across its history. · Personal |
| ldc_comms.reminder_occurrence | reminder_standing | text | NOT NULL | None | — | Whether the intended occurrence is still relevant. · Personal |
| ldc_comms.reminder_occurrence | reminder_rule_id | uuid | NOT NULL | None | fk_c12_1, AK member | Scheduled reminder references Reminder rule through RC23. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.reminder_occurrence | event_registration_id | uuid | NOT NULL | None | fk_c12_2, AK member | Scheduled reminder reminds Registration through RC24. · Personally sensitive · authenticated student or authorized staff |
| ldc_comms.contact_conversation | contact_conversation_id | uuid | NOT NULL | None | PK | Identifies this contact conversation across its history. · Restricted |
| ldc_comms.contact_conversation | opened_at | timestamptz | NOT NULL | None | — | When the inquiry arrived. · Restricted |
| ldc_comms.contact_conversation | subject | text | NOT NULL | None | — | Inquiry topic. · Restricted |
| ldc_comms.contact_conversation | contact_name | text | NOT NULL | None | — | Name supplied by the sender. · Restricted |
| ldc_comms.contact_conversation | reply_address | text | NOT NULL | None | — | Where a response may be sent. · Restricted |
| ldc_comms.contact_conversation | handling_stage | text | NOT NULL | None | — | Shared staff handling outcome. · Restricted |
| ldc_comms.contact_conversation | consent_indication | boolean | Nullable | None | — | Any assent recorded on submission. · Restricted |
| ldc_comms.correspondence_item | correspondence_item_id | uuid | NOT NULL | None | PK | Identifies this correspondence item across its history. · Restricted |
| ldc_comms.correspondence_item | direction | text | NOT NULL | None | — | Incoming or outgoing · Restricted |
| ldc_comms.correspondence_item | message | text | NOT NULL | None | — | Actual submitted or sent wording. · Restricted |
| ldc_comms.correspondence_item | recorded_at | timestamptz | NOT NULL | None | — | When this interaction was recorded. · Restricted |
| ldc_comms.correspondence_item | delivery_finding | text | Nullable | None | — | Known result of a reply attempt. · Restricted |
| ldc_comms.correspondence_item | external_correspondent | text | Nullable | None | — | External participant if needed for this exchange. · Restricted |
| ldc_comms.correspondence_item | message_order | bigint | NOT NULL | None | AK member | Stable position within its own conversation. · Restricted |
| ldc_comms.correspondence_item | conversation_id | uuid | NOT NULL | None | fk_c14_1, AK member | Correspondence item references Contact conversation through RC35. · Role-restricted · personally or security-sensitive |
| ldc_comms.correspondence_item | handler_actor_id | uuid | Nullable | None | fk_c14_2 | Correspondence item handled by Historical actor through RC36. · Role-restricted · personally or security-sensitive |
| ldc_comms.staff_read_progress | staff_read_progress_id | uuid | NOT NULL | None | PK | Identifies one staff reading progress. · Restricted |
| ldc_comms.staff_read_progress | updated_at | timestamptz | NOT NULL | None | — | Time progress was recorded. · Restricted |
| ldc_comms.staff_read_progress | conversation_id | uuid | NOT NULL | None | fk_c15_1, AK member | Staff reading progress tracks conversation Contact conversation through RC37. · Role-restricted · personally or security-sensitive |
| ldc_comms.staff_read_progress | reader_person_id | uuid | NOT NULL | None | fk_c15_2, AK member | Staff reading progress belongs to reader Person through RC38. · Role-restricted · personally or security-sensitive |
| ldc_comms.staff_read_progress | last_read_item_id | uuid | NOT NULL | None | fk_c15_3 | Staff reading progress last read item Correspondence item through RC39. · Role-restricted · personally or security-sensitive |
| ldc_comms.correspondence_attempt | correspondence_attempt_id | uuid | NOT NULL | None | PK | Identifies one correspondence attempt. · Restricted |
| ldc_comms.correspondence_attempt | attempt_time | timestamptz | NOT NULL | None | — | Time of sending or assessing an inbound reply. · Restricted |
| ldc_comms.correspondence_attempt | direction | text | NOT NULL | None | — | Inbound matching or outbound dispatch. · Restricted |
| ldc_comms.correspondence_attempt | correlation_evidence | text | Nullable | None | — | Trusted thread and provider evidence or unresolved match details. · Restricted |
| ldc_comms.correspondence_attempt | outcome | text | NOT NULL | None | — | Failure, uncertainty, successful delivery or matching result. · Restricted |
| ldc_comms.correspondence_attempt | correspondence_item_id | uuid | Nullable | None | fk_c16_1 | Correspondence attempt concerns message Correspondence item through RC40. · Role-restricted · personally or security-sensitive |
| ldc_comms.correspondence_attempt | staff_actor_id | uuid | Nullable | None | fk_c16_2 | Correspondence attempt assessed by Historical actor through RC41. · Role-restricted · personally or security-sensitive |
| ldc_comms.correspondence_attempt | provider_namespace | text | Nullable | None | — | Recorded provider namespace for correspondence attempt. · Role-restricted · personally or security-sensitive |
| ldc_comms.correspondence_attempt | external_message_ref | text | Nullable | None | — | Recorded external message ref for correspondence attempt. · Role-restricted · personally or security-sensitive |
| ldc_comms.announcement_schedule_approval | announcement_schedule_approval_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_comms.announcement_schedule_approval | announcement_edition_id | uuid | NOT NULL | None | fk_c17_1, AK member | Recorded announcement edition id for announcement schedule approval. · Role-restricted |
| ldc_comms.announcement_schedule_approval | approver_actor_id | uuid | NOT NULL | None | fk_c17_2 | Recorded approver actor id for announcement schedule approval. · Role-restricted |
| ldc_comms.announcement_schedule_approval | approved_at | timestamptz | NOT NULL | None | AK member | Recorded approved at for announcement schedule approval. · Role-restricted |
| ldc_comms.announcement_schedule_approval | invalidated_at | timestamptz | Nullable | None | — | Recorded invalidated at for announcement schedule approval. · Role-restricted |
| ldc_comms.announcement_schedule_approval | scheduled_for | timestamptz | NOT NULL | None | — | Recorded scheduled for for announcement schedule approval. · Role-restricted |
| ldc_content.content_item | content_item_id | uuid | NOT NULL | None | PK | Identifies this content item across its history. · Internal |
| ldc_content.content_item | content_kind | text | NOT NULL | None | — | Article or news, predefined section, gallery album or partner profile · Internal |
| ldc_content.content_item | created_at | timestamptz | NOT NULL | None | — | When this editorial identity was introduced. · Internal |
| ldc_content.content_item | section_purpose | text | Nullable | None | — | For fixed sections such as mission, objectives, FAQ or contact · Internal |
| ldc_content.content_item | event_id | uuid | Nullable | None | fk_d01_1 | Content item illustrates event Event through RD12. · Role-restricted with approved public projection where applicable |
| ldc_content.content_item | partner_id | uuid | Nullable | None | fk_d01_2 | Content item presents Partner through RD17. · Role-restricted with approved public projection where applicable |
| ldc_content.content_locale | content_locale_id | uuid | NOT NULL | None | PK | Identifies this content translation across its history. · Internal |
| ldc_content.content_locale | first_prepared_at | timestamptz | NOT NULL | None | — | When editing began in this language. · Internal |
| ldc_content.content_locale | content_item_id | uuid | NOT NULL | None | fk_d02_1, AK member | Content translation references Content item through RD01. · Role-restricted with approved public projection where applicable |
| ldc_content.content_locale | language_code | text | NOT NULL | None | AK member | Content translation uses language Language through RD02. · Role-restricted with approved public projection where applicable |
| ldc_content.content_revision | content_revision_id | uuid | NOT NULL | None | PK | Identifies this content revision across its history. · Internal |
| ldc_content.content_revision | recorded_at | timestamptz | NOT NULL | None | — | When the editorial change was preserved. · Internal |
| ldc_content.content_revision | change_summary | text | Nullable | None | — | What the editor changed. · Internal |
| ldc_content.content_revision | restoration_note | text | Nullable | None | — | Why older wording was restored. · Internal |
| ldc_content.content_revision | localized_version_id | uuid | NOT NULL | None | AK member | Identifies this localized version across its history. · Internal |
| ldc_content.content_revision | title | text | NOT NULL | None | — | Localized title at this change. · Internal |
| ldc_content.content_revision | body | text | Nullable | None | — | Full approved or draft text. · Internal |
| ldc_content.content_revision | summary | text | Nullable | None | — | Short presentation for cards or listings. · Internal |
| ldc_content.content_revision | display_caption | text | Nullable | None | — | Localized secondary description. · Internal |
| ldc_content.content_revision | content_locale_id | uuid | NOT NULL | None | fk_d03_1 | Content revision belongs to track Content translation through RD05. · Role-restricted with approved public projection where applicable |
| ldc_content.content_revision | restored_from_revision_id | uuid | Nullable | None | fk_d03_2 | Content revision restores from Content revision through RD06. · Role-restricted with approved public projection where applicable |
| ldc_content.content_revision | editor_actor_id | uuid | NOT NULL | None | fk_d03_3 | Content revision edited by Historical actor through RD07. · Role-restricted with approved public projection where applicable |
| ldc_content.content_release | content_release_id | uuid | NOT NULL | None | PK | Identifies this content release across its history. · Internal |
| ldc_content.content_release | stage | text | NOT NULL | None | — | Draft, scheduled, published or archived status. · Internal |
| ldc_content.content_release | scheduled_for | timestamptz | Nullable | None | — | Intended time of release. · Internal |
| ldc_content.content_release | published_at | timestamptz | Nullable | None | — | When readers could first access this edition. · Internal |
| ldc_content.content_release | archived_at | timestamptz | Nullable | None | — | End of ordinary visibility. · Internal |
| ldc_content.content_release | featured | boolean | NOT NULL | None | — | Whether to promote in featured content. · Internal |
| ldc_content.content_release | visibility | text | NOT NULL | None | — | Public or restricted, subject to all underlying access rules · Internal |
| ldc_content.content_release | content_item_id | uuid | NOT NULL | None | fk_d05_1 | Content release references Content item through RD08. · Role-restricted with approved public projection where applicable |
| ldc_content.content_release | publisher_actor_id | uuid | Nullable | None | fk_d05_2 | Content release published by Historical actor through RD10. · Role-restricted with approved public projection where applicable |
| ldc_content.album_placement | album_placement_id | uuid | NOT NULL | None | PK | Identifies this album placement across its history. · Internal |
| ldc_content.album_placement | display_order | bigint | NOT NULL | None | AK member | Sequence within the album edition. · Internal |
| ldc_content.album_placement | is_cover | boolean | NOT NULL | None | — | Whether selected to represent the album. · Internal |
| ldc_content.album_placement | caption | text | Nullable | None | — | Contextual label for this use. · Internal |
| ldc_content.album_placement | content_release_id | uuid | NOT NULL | None | fk_d06_1, AK member | Album placement references Content release through RD13. · Role-restricted with approved public projection where applicable |
| ldc_content.album_placement | media_asset_id | uuid | NOT NULL | None | fk_d06_2 | Album placement uses photo Media asset through RD14. · Role-restricted with approved public projection where applicable |
| ldc_content.media_asset | media_asset_id | uuid | NOT NULL | None | PK | Identifies this media asset across its history. · Restricted |
| ldc_content.media_asset | purpose | text | NOT NULL | None | — | Reason for accepting the file. · Restricted |
| ldc_content.media_asset | media_kind | text | NOT NULL | None | — | Verified content family. · Restricted |
| ldc_content.media_asset | measured_size | bigint | NOT NULL | None | — | Actual extent of the object. · Restricted |
| ldc_content.media_asset | classification | text | NOT NULL | None | — | Public candidate, restricted or private · Restricted |
| ldc_content.media_asset | clearance | text | NOT NULL | None | — | Validation and scan outcome. · Restricted |
| ldc_content.media_asset | approval_standing | text | NOT NULL | None | — | Business approval for the intended use. · Restricted |
| ldc_content.media_asset | submitted_at | timestamptz | NOT NULL | None | — | When the object was offered. · Restricted |
| ldc_content.media_asset | withdrawn_at | timestamptz | Nullable | None | — | When new delivery was stopped. · Restricted |
| ldc_content.media_asset | soft_deleted_at | timestamptz | Nullable | None | — | When retired from ordinary use. · Restricted |
| ldc_content.media_asset | purged_at | timestamptz | Nullable | None | — | When controlled permanent cleanup succeeded. · Restricted |
| ldc_content.media_asset | source_asset_id | uuid | Nullable | None | fk_d07_1 | Media asset derived from Media asset through RD16. · Role-restricted · personally or security-sensitive |
| ldc_content.media_asset | supplier_actor_id | uuid | Nullable | None | fk_d07_2 | Media asset supplied by Historical actor through RD20. · Role-restricted · personally or security-sensitive |
| ldc_content.media_asset | object_version_ref | text | Nullable | None | — | Recorded object version ref for media asset. · Role-restricted · personally or security-sensitive |
| ldc_content.media_subject | media_subject_id | uuid | NOT NULL | None | PK | Identifies this media subject across its history. · Restricted |
| ldc_content.media_subject | protected_designation | text | NOT NULL | None | — | Minimum necessary means of distinguishing this subject. · Restricted |
| ldc_content.media_subject | representation_basis | text | Nullable | None | — | Evidence of authority to act for the subject. · Restricted |
| ldc_content.media_subject | person_id | uuid | Nullable | None | fk_d08_1, Conditional unique member | Media subject links identity Person through RD21. · Role-restricted · personally or security-sensitive |
| ldc_content.depiction | depiction_id | uuid | NOT NULL | None | PK | Identifies this depiction across its history. · Restricted |
| ldc_content.depiction | identified_at | timestamptz | NOT NULL | None | — | When the subject association was established. · Restricted |
| ldc_content.depiction | identification_basis | text | NOT NULL | None | — | Justified non-biometric basis for this association. · Restricted |
| ldc_content.depiction | media_subject_id | uuid | NOT NULL | None | fk_d09_1, AK member | Depiction depicts Media subject through RD22. · Role-restricted · personally or security-sensitive |
| ldc_content.depiction | media_asset_id | uuid | NOT NULL | None | fk_d09_2, AK member | Depiction appears in Media asset through RD23. · Role-restricted · personally or security-sensitive |
| ldc_content.consent_grant | consent_grant_id | uuid | NOT NULL | None | PK | Identifies this consent grant across its history. · Restricted |
| ldc_content.consent_grant | granted_at | timestamptz | NOT NULL | None | — | When the individual permission began. · Restricted |
| ldc_content.consent_grant | evidence_description | text | NOT NULL | None | — | Recorded proof of what was agreed. · Restricted |
| ldc_content.consent_grant | authorized_purpose | text | NOT NULL | None | — | Use authorized by the person or representative. · Restricted |
| ldc_content.consent_grant | publication_scope | text | Nullable | None | — | Boundaries of use beyond named assets. · Restricted |
| ldc_content.consent_grant | valid_until | timestamptz | Nullable | None | — | End of validity if expressly agreed. · Restricted |
| ldc_content.consent_grant | media_subject_id | uuid | NOT NULL | None | fk_d10_1 | Consent grant consented for Media subject through RD24. · Role-restricted · personally or security-sensitive |
| ldc_content.consent_withdrawal | consent_withdrawal_id | uuid | NOT NULL | None | PK | Identifies this consent withdrawal across its history. · Restricted |
| ldc_content.consent_withdrawal | withdrawn_at | timestamptz | NOT NULL | None | — | When withdrawal was recorded. · Restricted |
| ldc_content.consent_withdrawal | affected_scope | text | NOT NULL | None | — | Uses affected by withdrawal. · Restricted |
| ldc_content.consent_withdrawal | evidence_description | text | NOT NULL | None | — | Basis and authority for this change. · Restricted |
| ldc_content.consent_withdrawal | consent_grant_id | uuid | NOT NULL | None | fk_d11_1 | Consent withdrawal references Consent grant through RD27. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | publication_review_id | uuid | NOT NULL | None | PK | Identifies this publication review across its history. · Restricted |
| ldc_content.publication_review | opened_at | timestamptz | NOT NULL | None | — | When the review began. · Restricted |
| ldc_content.publication_review | affected_use | text | NOT NULL | None | — | Specific context in which the asset was used. · Restricted |
| ldc_content.publication_review | disposition | text | NOT NULL | None | — | Decision on removal or authorized treatment. · Restricted |
| ldc_content.publication_review | action_time | timestamptz | Nullable | None | — | When disposition was applied. · Restricted |
| ldc_content.publication_review | residual_exposure | text | Nullable | None | — | Known outstanding copies or access limitations. · Restricted |
| ldc_content.publication_review | consent_withdrawal_id | uuid | Nullable | None | fk_d12_1 | Publication review references Consent withdrawal through RD29. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | reviewed_asset_id | uuid | NOT NULL | None | fk_d12_2 | Publication review reviews asset Media asset through RD30. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | content_release_id | uuid | Nullable | None | fk_d12_3 | Publication review examines release Content release through RD31. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | replacement_asset_id | uuid | Nullable | None | fk_d12_4 | Publication review permits replacement Media asset through RD32. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | reviewer_actor_id | uuid | Nullable | None | fk_d12_5 | Publication review resolved by Historical actor through RD33. · Role-restricted · personally or security-sensitive |
| ldc_content.publication_review | privacy_request_id | uuid | Nullable | None | fk_d12_6 | Publication review handles request Privacy request through RD34. · Role-restricted · personally or security-sensitive |
| ldc_content.partner | partner_id | uuid | NOT NULL | None | PK | Identifies this partner across its history. · Internal |
| ldc_content.partner | recognized_name | text | NOT NULL | None | — | Partner name recognized by the club. · Internal |
| ldc_content.partner | relationship_description | text | Nullable | None | — | Approved nature of the collaboration. · Internal |
| ldc_content.partner | partner_standing | text | NOT NULL | None | — | Whether the collaboration remains current. · Internal |
| ldc_content.sponsorship | sponsorship_id | uuid | NOT NULL | None | PK | Identifies this sponsorship across its history. · Restricted |
| ldc_content.sponsorship | contribution_description | text | NOT NULL | None | — | Terms of support without duplicating posted money. · Restricted |
| ldc_content.sponsorship | starts_on | date | Nullable | None | — | Beginning of the arrangement. · Restricted |
| ldc_content.sponsorship | ends_on | date | Nullable | None | — | Agreed end if bounded. · Restricted |
| ldc_content.sponsorship | partner_id | uuid | NOT NULL | None | fk_d14_1 | Sponsorship references Partner through RD18. · Role-restricted · personally or security-sensitive |
| ldc_content.album_access_grant | album_access_grant_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_content.album_access_grant | content_release_id | uuid | NOT NULL | None | fk_d15_1, AK member | Recorded content release id for album access grant. · Role-restricted |
| ldc_content.album_access_grant | person_id | uuid | NOT NULL | None | fk_d15_2, AK member | Recorded person id for album access grant. · Role-restricted |
| ldc_content.album_access_grant | issuer_actor_id | uuid | NOT NULL | None | fk_d15_3 | Recorded issuer actor id for album access grant. · Role-restricted |
| ldc_content.album_access_grant | starts_at | timestamptz | NOT NULL | None | AK member | Recorded starts at for album access grant. · Role-restricted |
| ldc_content.album_access_grant | ends_at | timestamptz | Nullable | None | — | Recorded ends at for album access grant. · Role-restricted |
| ldc_content.album_access_grant | revoked_at | timestamptz | Nullable | None | — | Recorded revoked at for album access grant. · Role-restricted |
| ldc_content.album_access_grant | authority_evidence | text | NOT NULL | None | — | Recorded authority evidence for album access grant. · Role-restricted |
| ldc_content.release_schedule_approval | release_schedule_approval_id | uuid | NOT NULL | None | PK | Stable record identifier. · Role-restricted |
| ldc_content.release_schedule_approval | content_release_id | uuid | NOT NULL | None | fk_d16_1, AK member | Recorded content release id for release schedule approval. · Role-restricted |
| ldc_content.release_schedule_approval | approver_actor_id | uuid | NOT NULL | None | fk_d16_2 | Recorded approver actor id for release schedule approval. · Role-restricted |
| ldc_content.release_schedule_approval | approved_at | timestamptz | NOT NULL | None | AK member | Recorded approved at for release schedule approval. · Role-restricted |
| ldc_content.release_schedule_approval | invalidated_at | timestamptz | Nullable | None | — | Recorded invalidated at for release schedule approval. · Role-restricted |
| ldc_content.release_schedule_approval | scheduled_for | timestamptz | NOT NULL | None | — | Recorded scheduled for for release schedule approval. · Role-restricted |
| ldc_finance.financial_obligation | financial_obligation_id | uuid | NOT NULL | None | PK | Identifies this financial obligation across its history. · Financial |
| ldc_finance.financial_obligation | assessed_amount | numeric, validated domain | NOT NULL | None | — | Charge frozen at assessment. · Financial |
| ldc_finance.financial_obligation | assessed_at | timestamptz | NOT NULL | None | — | When the debt was established. · Financial |
| ldc_finance.financial_obligation | annual_membership_id | uuid | Nullable | None | fk_e01_1, Conditional unique member | Financial obligation assesses dues Annual membership through RE01. · Financially sensitive · role-restricted |
| ldc_finance.financial_obligation | event_registration_id | uuid | Nullable | None | fk_e01_2, Conditional unique member | Financial obligation charges booking Registration through RE02. · Financially sensitive · role-restricted |
| ldc_finance.financial_obligation | annual_fee_edition_id | uuid | Nullable | None | fk_e01_3 | Financial obligation applies fee Annual fee edition through RE04. · Financially sensitive · role-restricted |
| ldc_finance.annual_fee_edition | annual_fee_edition_id | uuid | NOT NULL | None | PK | Identifies this annual fee edition across its history. · Financial |
| ldc_finance.annual_fee_edition | dues_amount | numeric, validated domain | NOT NULL | None | — | Rate used for new yearly assessments. · Financial |
| ldc_finance.annual_fee_edition | effective_from | timestamptz | NOT NULL | None | AK member | Start of applicability of this fee. · Financial |
| ldc_finance.annual_fee_edition | effective_until | timestamptz | Nullable | None | — | End of applicability for new assessments. · Financial |
| ldc_finance.annual_fee_edition | academic_year_id | uuid | NOT NULL | None | fk_e02_1, AK member | Annual fee edition prices year Academic year through RE03. · Financially sensitive · role-restricted |
| ldc_finance.payment_receipt | payment_receipt_id | uuid | NOT NULL | None | PK | Identifies this payment receipt across its history. · Financial |
| ldc_finance.payment_receipt | received_amount | numeric, validated domain | NOT NULL | None | — | Actual money taken in. · Financial |
| ldc_finance.payment_receipt | received_at | timestamptz | NOT NULL | None | — | When the student paid. · Financial |
| ldc_finance.payment_receipt | method | text | NOT NULL | None | — | Cash, bank transfer or other recorded manual method · Financial |
| ldc_finance.payment_receipt | receipt_reference | text | NOT NULL | None | — | External or manual evidence designation where supplied. · Financial |
| ldc_finance.payment_receipt | recording_time | timestamptz | NOT NULL | None | — | When the club recorded the receipt. · Financial |
| ldc_finance.payment_receipt | payer_person_id | uuid | NOT NULL | None | fk_e03_1 | Payment receipt received from Person through RE05. · Financially sensitive · role-restricted |
| ldc_finance.payment_receipt | recorder_actor_id | uuid | NOT NULL | None | fk_e03_2 | Payment receipt recorded by Historical actor through RE06. · Financially sensitive · role-restricted |
| ldc_finance.payment_allocation | payment_allocation_id | uuid | NOT NULL | None | PK | Identifies this payment allocation across its history. · Financial |
| ldc_finance.payment_allocation | allocated_amount | numeric, validated domain | NOT NULL | None | — | Individual portion applied from the receipt. · Financial |
| ldc_finance.payment_allocation | assigned_at | timestamptz | NOT NULL | None | — | When that portion was attributed. · Financial |
| ldc_finance.payment_allocation | allocation_standing | text | NOT NULL | None | — | Current application or compensating status for the original share. · Financial |
| ldc_finance.payment_allocation | correction_reason | text | Nullable | None | — | Basis for an authorized adjustment. · Financial |
| ldc_finance.payment_allocation | payment_receipt_id | uuid | NOT NULL | None | fk_e04_1 | Payment allocation references Payment receipt through RE07. · Financially sensitive · role-restricted |
| ldc_finance.payment_allocation | obligation_id | uuid | NOT NULL | None | fk_e04_2 | Payment allocation applied to Financial obligation through RE08. · Financially sensitive · role-restricted |
| ldc_finance.payment_allocation | adjusted_allocation_id | uuid | Nullable | None | fk_e04_3 | Payment allocation adjusts portion Payment allocation through RE09. · Financially sensitive · role-restricted |
| ldc_finance.payment_allocation | attributed_actor_id | uuid | NOT NULL | None | fk_e04_4 | Payment allocation attributed by Historical actor through RE10. · Financially sensitive · role-restricted |
| ldc_finance.payment_allocation | adjustment_kind | text | NOT NULL | None | — | Recorded adjustment kind for payment allocation. · Financially sensitive · role-restricted |
| ldc_finance.payment_verification | payment_verification_id | uuid | NOT NULL | None | PK | Identifies this payment verification across its history. · Financial |
| ldc_finance.payment_verification | checked_at | timestamptz | NOT NULL | None | — | When the treasurer assessed the receipt. · Financial |
| ldc_finance.payment_verification | finding | text | NOT NULL | None | — | Whether the examined funds and portions were verified. · Financial |
| ldc_finance.payment_verification | evidence_assessment | text | NOT NULL | None | — | Check of amount, method and supporting material. · Financial |
| ldc_finance.payment_verification | discrepancy_reason | text | Nullable | None | — | Explanation for a mismatch. · Financial |
| ldc_finance.payment_verification | payment_receipt_id | uuid | NOT NULL | None | fk_e05_1 | Payment verification checks receipt Payment receipt through RE11. · Financially sensitive · role-restricted |
| ldc_finance.payment_verification | verifier_actor_id | uuid | NOT NULL | None | fk_e05_2 | Payment verification checked by Historical actor through RE13. · Financially sensitive · role-restricted |
| ldc_finance.waiver_proposal | waiver_proposal_id | uuid | NOT NULL | None | PK | Identifies this waiver proposal across its history. · Financial |
| ldc_finance.waiver_proposal | proposed_relief | numeric, validated domain | NOT NULL | None | — | Noncash relief requested against the remaining charge. · Financial |
| ldc_finance.waiver_proposal | justification | text | NOT NULL | None | — | Treasurer’s reason for relief. · Financial |
| ldc_finance.waiver_proposal | proposed_at | timestamptz | NOT NULL | None | — | When the treasurer submitted it. · Financial |
| ldc_finance.waiver_proposal | obligation_id | uuid | NOT NULL | None | fk_e06_1 | Waiver proposal seeks relief Financial obligation through RE14. · Financially sensitive · role-restricted |
| ldc_finance.waiver_proposal | proposer_actor_id | uuid | NOT NULL | None | fk_e06_2 | Waiver proposal proposed by Historical actor through RE15. · Financially sensitive · role-restricted |
| ldc_finance.waiver_decision | waiver_decision_id | uuid | NOT NULL | None | PK | Identifies this waiver decision across its history. · Financial |
| ldc_finance.waiver_decision | decision | text | NOT NULL | None | — | Approve or reject · Financial |
| ldc_finance.waiver_decision | decision_time | timestamptz | NOT NULL | None | — | When the president ruled. · Financial |
| ldc_finance.waiver_decision | reason | text | Nullable | None | — | Explanation of approval or refusal. · Financial |
| ldc_finance.waiver_decision | waiver_proposal_id | uuid | NOT NULL | None | fk_e07_1, AK member | Waiver decision references Waiver proposal through RE16. · Financially sensitive · role-restricted |
| ldc_finance.waiver_decision | decision_actor_id | uuid | NOT NULL | None | fk_e07_2 | Waiver decision decided by Historical actor through RE17. · Financially sensitive · role-restricted |
| ldc_finance.refund_review | refund_review_id | uuid | NOT NULL | None | PK | Identifies this refund review across its history. · Financial |
| ldc_finance.refund_review | opened_at | timestamptz | NOT NULL | None | — | When the case was created. · Financial |
| ldc_finance.refund_review | review_basis | text | NOT NULL | None | — | Event or approved ground requiring review. · Financial |
| ldc_finance.refund_review | review_standing | text | NOT NULL | None | — | Current progress of adjudication. · Financial |
| ldc_finance.refund_review | amount_under_review | numeric, validated domain | NOT NULL | None | — | Amount documented at case opening. Later reconciled portions retain their own amounts and times. · Financial |
| ldc_finance.refund_review | review_due | timestamptz | Nullable | None | — | Configured deadline for review. · Financial |
| ldc_finance.refund_review | decision_due | timestamptz | Nullable | None | — | Current due time for the outstanding decision stage. · Financial |
| ldc_finance.refund_review | pause_review_date | date | Nullable | None | — | When to recheck a documented missing-evidence pause. · Financial |
| ldc_finance.refund_review | obligation_id | uuid | NOT NULL | None | fk_e08_1 | Refund review reviews debt Financial obligation through RE18. · Financially sensitive · role-restricted |
| ldc_finance.refund_review | expired_reservation_id | uuid | Nullable | None | fk_e08_2, Conditional unique member | Refund review reviews expiry Seat reservation through RE19. · Financially sensitive · role-restricted |
| ldc_finance.refund_review | review_cause | text | NOT NULL | None | — | Applicable expiry, club cancellation, timely participant cancellation or late-payment condition. · Financially sensitive · role-restricted |
| ldc_finance.refund_reviewed_portion | refund_reviewed_portion_id | uuid | NOT NULL | None | PK | Identifies this reviewed portion across its history. · Financial |
| ldc_finance.refund_reviewed_portion | reviewed_amount | numeric, validated domain | NOT NULL | None | — | Money from this original allocation considered in the case. · Financial |
| ldc_finance.refund_reviewed_portion | review_finding | text | Nullable | None | — | Determination about the refundable portion. · Financial |
| ldc_finance.refund_reviewed_portion | refund_review_id | uuid | NOT NULL | None | fk_e09_1, AK member | Reviewed portion references Refund review through RE20. · Financially sensitive · role-restricted |
| ldc_finance.refund_reviewed_portion | original_allocation_id | uuid | NOT NULL | None | fk_e09_2, AK member | Reviewed portion traces allocation Payment allocation through RE21. · Financially sensitive · role-restricted |
| ldc_finance.refund_decision | refund_decision_id | uuid | NOT NULL | None | PK | Identifies this refund decision across its history. · Financial |
| ldc_finance.refund_decision | decided_at | timestamptz | NOT NULL | None | — | When the responsible authority ruled. · Financial |
| ldc_finance.refund_decision | decision | text | NOT NULL | None | — | Authorize or decline · Financial |
| ldc_finance.refund_decision | authorized_amount | numeric, validated domain | Nullable | None | — | Total permitted under this particular affirmative decision. · Financial |
| ldc_finance.refund_decision | reason | text | NOT NULL | None | — | Basis for approval or refusal. · Financial |
| ldc_finance.refund_decision | payout_due | timestamptz | Nullable | None | — | Applicable due instant for an authorized return. · Financial |
| ldc_finance.refund_decision | refund_review_id | uuid | NOT NULL | None | fk_e10_1 | Refund decision references Refund review through RE22. · Financially sensitive · role-restricted |
| ldc_finance.refund_decision | authorizer_actor_id | uuid | NOT NULL | None | fk_e10_2 | Refund decision authorized actor Historical actor through RE23. · Financially sensitive · role-restricted |
| ldc_finance.refund_execution | refund_execution_id | uuid | NOT NULL | None | PK | Identifies this refund execution across its history. · Financial |
| ldc_finance.refund_execution | returned_amount | numeric, validated domain | NOT NULL | None | — | Money actually given back. · Financial |
| ldc_finance.refund_execution | returned_at | timestamptz | NOT NULL | None | — | When the return occurred. · Financial |
| ldc_finance.refund_execution | payout_evidence | text | NOT NULL | None | — | Evidence of the completed disbursement. · Financial |
| ldc_finance.refund_execution | return_method | text | NOT NULL | None | — | Approved means of returning money. · Financial |
| ldc_finance.refund_execution | refund_decision_id | uuid | NOT NULL | None | fk_e11_1 | Refund execution references Refund decision through RE24. · Financially sensitive · role-restricted |
| ldc_finance.refund_execution | executor_actor_id | uuid | NOT NULL | None | fk_e11_2 | Refund execution executed by Historical actor through RE26. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | financial_movement_id | uuid | NOT NULL | None | PK | Identifies this financial transaction across its history. · Financial |
| ldc_finance.financial_movement | direction | text | NOT NULL | None | — | Income or expense with adjustment nature identified separately · Financial |
| ldc_finance.financial_movement | nature | text | NOT NULL | None | — | Original, refund, reversal or replacement · Financial |
| ldc_finance.financial_movement | amount | numeric, validated domain | NOT NULL | None | — | Magnitude of the proposed effect. · Financial |
| ldc_finance.financial_movement | description | text | NOT NULL | None | — | Business reason for the movement. · Financial |
| ldc_finance.financial_movement | effective_date | date | NOT NULL | None | — | Intended financial date. · Financial |
| ldc_finance.financial_movement | review_standing | text | NOT NULL | None | — | Current progress toward independent approval. · Financial |
| ldc_finance.financial_movement | receipt_source_id | uuid | Nullable | None | fk_e12_1 | Financial transaction recognizes receipt Payment receipt through RE27. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | refund_execution_source_id | uuid | Nullable | None | fk_e12_2 | Financial transaction recognizes return Refund execution through RE28. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | originator_actor_id | uuid | NOT NULL | None | fk_e12_3 | Financial transaction originated by Historical actor through RE29. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | financial_category_id | uuid | Nullable | None | fk_e12_4 | Financial transaction categorized as Financial category through RE30. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | submitted_at | timestamptz | Nullable | None | — | Recorded submitted at for financial movement. · Financially sensitive · role-restricted |
| ldc_finance.financial_movement | submission_version | bigint | NOT NULL | None | — | Version of the proposed terms examined by an approver. Once submitted, any changed proposal requires a distinct immutable movement occurrence. · Financially sensitive · role-restricted |
| ldc_finance.financial_category | financial_category_id | uuid | NOT NULL | None | PK | Identifies this financial category across its history. · Financial |
| ldc_finance.financial_category | classification_label | text | NOT NULL | None | — | Name for financial analysis and allocation. · Financial |
| ldc_finance.financial_category | income_proof_required | boolean | NOT NULL | None | — | Whether income in scope requires proof. · Financial |
| ldc_finance.financial_category | active_from | date | Nullable | None | — | Beginning of permitted use. · Financial |
| ldc_finance.financial_category | retired_on | date | Nullable | None | — | End of availability for new movements. · Financial |
| ldc_finance.supporting_document | supporting_document_id | uuid | NOT NULL | None | PK | Identifies this supporting document across its history. · Financial |
| ldc_finance.supporting_document | evidence_purpose | text | NOT NULL | None | — | What the proof substantiates. · Financial |
| ldc_finance.supporting_document | attached_at | timestamptz | NOT NULL | None | — | When this version was offered for review. · Financial |
| ldc_finance.supporting_document | evidence_standing | text | NOT NULL | None | — | Whether proof is currently applicable to these terms. · Financial |
| ldc_finance.supporting_document | financial_movement_id | uuid | Nullable | None | fk_e14_1 | Supporting document references Financial transaction through RE31. · Financially sensitive · role-restricted |
| ldc_finance.supporting_document | payment_receipt_id | uuid | Nullable | None | fk_e14_2 | Supporting document references Payment receipt through RE32. · Financially sensitive · role-restricted |
| ldc_finance.supporting_document | media_asset_id | uuid | NOT NULL | None | fk_e14_3 | Supporting document uses evidence Media asset through RE33. · Financially sensitive · role-restricted |
| ldc_finance.posting_decision | posting_decision_id | uuid | NOT NULL | None | PK | Identifies this posting decision across its history. · Financial |
| ldc_finance.posting_decision | decision | text | NOT NULL | None | — | Approve or reject · Financial |
| ldc_finance.posting_decision | decided_at | timestamptz | NOT NULL | None | — | When the independent president ruled. · Financial |
| ldc_finance.posting_decision | basis | text | NOT NULL | None | — | Reason for the posting decision. · Financial |
| ldc_finance.posting_decision | discrepancy_disposition | text | Nullable | None | — | Progress of any controlled discrepancy review. · Financial |
| ldc_finance.posting_decision | financial_movement_id | uuid | NOT NULL | None | fk_e15_1 | Posting decision references Financial transaction through RE35. · Financially sensitive · role-restricted |
| ldc_finance.posting_decision | approver_actor_id | uuid | NOT NULL | None | fk_e15_2 | Posting decision ruled by Historical actor through RE36. · Financially sensitive · role-restricted |
| ldc_finance.ledger_posting | ledger_posting_id | uuid | NOT NULL | None | PK | Identifies this ledger posting across its history. · Financial |
| ldc_finance.ledger_posting | posted_at | timestamptz | NOT NULL | None | — | When recognition became official. · Financial |
| ldc_finance.ledger_posting | accounting_date | date | NOT NULL | None | — | Local posting date used for recognition, distinct from the economic date. · Financial |
| ldc_finance.ledger_posting | posting_decision_id | uuid | NOT NULL | None | fk_e16_1, AK member | Ledger posting references Posting decision through RE37. · Financially sensitive · role-restricted |
| ldc_finance.financial_correction | financial_correction_id | uuid | NOT NULL | None | PK | Identifies this financial correction across its history. · Financial |
| ldc_finance.financial_correction | opened_at | timestamptz | NOT NULL | None | — | When the correction was proposed. · Financial |
| ldc_finance.financial_correction | reason | text | NOT NULL | None | — | Reason the original needs compensation. · Financial |
| ldc_finance.financial_correction | correction_stage | text | NOT NULL | None | — | Progress of reversal and replacement. · Financial |
| ldc_finance.financial_correction | original_posting_id | uuid | NOT NULL | None | fk_e17_1 | Financial correction references Ledger posting through RE38. · Financially sensitive · role-restricted |
| ldc_finance.financial_correction | reversal_movement_id | uuid | Nullable | None | fk_e17_2, Conditional unique member | Financial correction requests reversal Financial transaction through RE39. · Financially sensitive · role-restricted |
| ldc_finance.financial_correction | replacement_movement_id | uuid | Nullable | None | fk_e17_3, Conditional unique member | Financial correction requests replacement Financial transaction through RE40. · Financially sensitive · role-restricted |
| ldc_finance.financial_correction | opened_by_actor_id | uuid | NOT NULL | None | fk_e17_4 | Financial correction opened by Historical actor through RE41. · Financially sensitive · role-restricted |
| ldc_finance.annual_budget | annual_budget_id | uuid | NOT NULL | None | PK | Identifies this annual budget across its history. · Financial |
| ldc_finance.annual_budget | period_designation | text | NOT NULL | None | — | Name of the overall financial year. · Financial |
| ldc_finance.annual_budget | period_start | date | NOT NULL | None | — | Beginning of the planning horizon. · Financial |
| ldc_finance.annual_budget | period_end | date | NOT NULL | None | — | End of the planning horizon. · Financial |
| ldc_finance.annual_budget | plan_standing | text | NOT NULL | None | — | Whether the plan is approved and applicable. · Financial |
| ldc_finance.category_allocation | category_allocation_id | uuid | NOT NULL | None | PK | Identifies this category allocation across its history. · Financial |
| ldc_finance.category_allocation | allocation_purpose | text | NOT NULL | None | — | What this share of the annual envelope funds. · Financial |
| ldc_finance.category_allocation | annual_budget_id | uuid | NOT NULL | None | fk_e19_1, AK member | Category allocation references Annual budget through RE42. · Financially sensitive · role-restricted |
| ldc_finance.category_allocation | financial_category_id | uuid | NOT NULL | None | fk_e19_2, AK member | Category allocation names category Financial category through RE43. · Financially sensitive · role-restricted |
| ldc_finance.event_allocation | event_allocation_id | uuid | NOT NULL | None | PK | Identifies this event allocation across its history. · Financial |
| ldc_finance.event_allocation | purpose | text | NOT NULL | None | — | Event expenditure covered by this subdivision. · Financial |
| ldc_finance.event_allocation | category_allocation_id | uuid | NOT NULL | None | fk_e20_1 | Event allocation references Category allocation through RE44. · Financially sensitive · role-restricted |
| ldc_finance.event_allocation | event_id | uuid | NOT NULL | None | fk_e20_2 | Event allocation funds event Event through RE45. · Financially sensitive · role-restricted |
| ldc_finance.budget_revision | budget_revision_id | uuid | NOT NULL | None | PK | Identifies this budget revision across its history. · Financial |
| ldc_finance.budget_revision | allocated_limit | numeric, validated domain | NOT NULL | None | — | Total limit in this edition, not an increment. · Financial |
| ldc_finance.budget_revision | effective_at | timestamptz | NOT NULL | None | — | When this limit became applicable. · Financial |
| ldc_finance.budget_revision | reason | text | NOT NULL | None | — | Why the limit was established or changed. · Financial |
| ldc_finance.budget_revision | annual_budget_id | uuid | Nullable | None | fk_e21_1 | Budget revision revises plan Annual budget through RE50. · Financially sensitive · role-restricted |
| ldc_finance.budget_revision | category_allocation_id | uuid | Nullable | None | fk_e21_2 | Budget revision revises category Category allocation through RE51. · Financially sensitive · role-restricted |
| ldc_finance.budget_revision | event_allocation_id | uuid | Nullable | None | fk_e21_3 | Budget revision revises event Event allocation through RE52. · Financially sensitive · role-restricted |
| ldc_finance.budget_revision | recorder_actor_id | uuid | NOT NULL | None | fk_e21_4 | Budget revision recorded by Historical actor through RE53. · Financially sensitive · role-restricted |
| ldc_finance.financial_commitment | financial_commitment_id | uuid | NOT NULL | None | PK | Identifies this financial commitment across its history. · Financial |
| ldc_finance.financial_commitment | committed_amount | numeric, validated domain | NOT NULL | None | — | Amount of the cost set aside. · Financial |
| ldc_finance.financial_commitment | reserved_at | timestamptz | NOT NULL | None | — | When availability first reflects this portion. · Financial |
| ldc_finance.financial_commitment | released_at | timestamptz | Nullable | None | — | When it stopped reserving funds. · Financial |
| ldc_finance.financial_commitment | disposition | text | NOT NULL | None | — | Whether outstanding, released or converted. · Financial |
| ldc_finance.financial_commitment | expense_distribution_id | uuid | NOT NULL | None | fk_e22_1 | Financial commitment reserves share Expense distribution through RE49. · Financially sensitive · role-restricted |
| ldc_finance.expense_distribution | expense_distribution_id | uuid | NOT NULL | None | PK | Identifies this expense distribution across its history. · Financial |
| ldc_finance.expense_distribution | applied_amount | numeric, validated domain | NOT NULL | None | — | Part of the expense attributed to this budget path. · Financial |
| ldc_finance.expense_distribution | attributed_at | timestamptz | NOT NULL | None | — | When the distribution was determined. · Financial |
| ldc_finance.expense_distribution | distribution_basis | text | NOT NULL | None | — | Reviewed split including order, calculation and disposition of rounding differences. · Financial |
| ldc_finance.expense_distribution | movement_id | uuid | NOT NULL | None | fk_e23_1, AK member | Expense distribution distributes expense Financial transaction through RE46. · Financially sensitive · role-restricted |
| ldc_finance.expense_distribution | category_allocation_id | uuid | NOT NULL | None | fk_e23_2 | Expense distribution draws on category Category allocation through RE47. · Financially sensitive · role-restricted |
| ldc_finance.expense_distribution | event_allocation_id | uuid | Nullable | None | fk_e23_3 | Expense distribution draws on event Event allocation through RE48. · Financially sensitive · role-restricted |
| ldc_finance.expense_distribution | share_order | bigint | NOT NULL | None | AK member | Recorded share order for expense distribution. · Financially sensitive · role-restricted |
| ldc_finance.overrun_request | overrun_request_id | uuid | NOT NULL | None | PK | Identifies this overrun request across its history. · Financial |
| ldc_finance.overrun_request | requested_excess | numeric, validated domain | NOT NULL | None | — | Specific amount beyond the applicable limit. · Financial |
| ldc_finance.overrun_request | submitted_at | timestamptz | NOT NULL | None | — | When exception authority was requested. · Financial |
| ldc_finance.overrun_request | justification | text | NOT NULL | None | — | Business grounds for excess spending. · Financial |
| ldc_finance.overrun_request | budget_revision_id | uuid | NOT NULL | None | fk_e24_1 | Overrun request exceeds limit Budget revision through RE54. · Financially sensitive · role-restricted |
| ldc_finance.overrun_request | financial_movement_id | uuid | NOT NULL | None | fk_e24_2 | Overrun request covers expenditure Financial transaction through RE55. · Financially sensitive · role-restricted |
| ldc_finance.overrun_request | requester_actor_id | uuid | NOT NULL | None | fk_e24_3 | Overrun request requested by Historical actor through RE56. · Financially sensitive · role-restricted |
| ldc_finance.overrun_decision | overrun_decision_id | uuid | NOT NULL | None | PK | Identifies this overrun decision across its history. · Financial |
| ldc_finance.overrun_decision | finding | text | NOT NULL | None | — | Approve or reject · Financial |
| ldc_finance.overrun_decision | decided_at | timestamptz | NOT NULL | None | — | When exception authority was determined. · Financial |
| ldc_finance.overrun_decision | decision_basis | text | NOT NULL | None | — | Reason for permitting or declining excess. · Financial |
| ldc_finance.overrun_decision | overrun_request_id | uuid | NOT NULL | None | fk_e25_1, AK member | Overrun decision references Overrun request through RE57. · Financially sensitive · role-restricted |
| ldc_finance.overrun_decision | approver_actor_id | uuid | NOT NULL | None | fk_e25_2 | Overrun decision approved actor Historical actor through RE58. · Financially sensitive · role-restricted |
| ldc_finance.financial_statement | financial_statement_id | uuid | NOT NULL | None | PK | Identifies this financial report across its history. · Financial |
| ldc_finance.financial_statement | period_kind | text | NOT NULL | None | — | Monthly or annual · Financial |
| ldc_finance.financial_statement | from_date | date | NOT NULL | None | — | Beginning of the period under review. · Financial |
| ldc_finance.financial_statement | through_date | date | NOT NULL | None | — | Last included local date. The next local period start is exclusive. · Financial |
| ldc_finance.financial_statement | as_of | timestamptz | NOT NULL | None | — | Recognition cutoff for this statement. · Financial |
| ldc_finance.financial_statement | report_scope | text | NOT NULL | None | — | Approved filters and authorized detail. · Financial |
| ldc_finance.financial_statement | issued_at | timestamptz | NOT NULL | None | — | Recorded issued at for financial statement. · Financially sensitive · role-restricted |
| ldc_finance.financial_statement | recognition_period_start | timestamptz | NOT NULL | None | — | Recorded recognition period start for financial statement. · Financially sensitive · role-restricted |
| ldc_finance.financial_statement | next_recognition_period_start | timestamptz | NOT NULL | None | — | Recorded next recognition period start for financial statement. · Financially sensitive · role-restricted |
| ldc_finance.report_export | report_export_id | uuid | NOT NULL | None | PK | Identifies this report export across its history. · Financial |
| ldc_finance.report_export | requested_at | timestamptz | NOT NULL | None | — | When the authorized export was requested. · Financial |
| ldc_finance.report_export | format | text | NOT NULL | None | — | PDF or Excel · Financial |
| ldc_finance.report_export | outcome | text | NOT NULL | None | — | Progress or result of the rendition request. · Financial |
| ldc_finance.report_export | produced_at | timestamptz | Nullable | None | — | When the finished rendition became available. · Financial |
| ldc_finance.report_export | financial_statement_id | uuid | NOT NULL | None | fk_e27_1 | Report export references Financial report through RE60. · Financially sensitive · role-restricted |
| ldc_finance.report_export | requester_actor_id | uuid | NOT NULL | None | fk_e27_2 | Report export requested by Historical actor through RE61. · Financially sensitive · role-restricted |
| ldc_finance.report_export | artifact_asset_id | uuid | Nullable | None | fk_e27_3 | Report export delivers artifact Media asset through RE62. · Financially sensitive · role-restricted |
| ldc_finance.receipt_reconciliation | receipt_reconciliation_id | uuid | NOT NULL | None | PK | Identifies one receipt reconciliation. · Financial |
| ldc_finance.receipt_reconciliation | reviewed_amount | numeric, validated domain | NOT NULL | None | — | Portion of the actual receipt under reconciliation. · Financial |
| ldc_finance.receipt_reconciliation | fund_status | text | NOT NULL | None | — | Available, reserved for review, allocated or returned at this review. · Financial |
| ldc_finance.receipt_reconciliation | reviewed_at | timestamptz | NOT NULL | None | — | Time of treasury reconciliation. · Financial |
| ldc_finance.receipt_reconciliation | instructions | text | Nullable | None | — | Documented direction for redistribution. · Financial |
| ldc_finance.receipt_reconciliation | authorization_evidence | text | Nullable | None | — | Independent outcome, time and materiality basis. · Financial |
| ldc_finance.receipt_reconciliation | payment_receipt_id | uuid | NOT NULL | None | fk_e28_1 | Receipt reconciliation reconciles receipt Payment receipt through RE64. · Financially sensitive · role-restricted |
| ldc_finance.receipt_reconciliation | reconciler_actor_id | uuid | NOT NULL | None | fk_e28_2 | Receipt reconciliation reconciled by Historical actor through RE66. · Financially sensitive · role-restricted |
| ldc_finance.receipt_reconciliation | redistribution_authorizer_id | uuid | Nullable | None | fk_e28_3 | Receipt reconciliation redistribution authorized by Historical actor through RE67. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | receipt_fund_hold_id | uuid | NOT NULL | None | PK | Stable record identifier. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | reconciliation_id | uuid | NOT NULL | None | fk_e29_1 | Recorded reconciliation id for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | payment_allocation_id | uuid | Nullable | None | fk_e29_2 | Recorded payment allocation id for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | refund_review_id | uuid | Nullable | None | fk_e29_3 | Recorded refund review id for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | amount | numeric, validated domain | NOT NULL | None | — | Recorded amount for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | held_at | timestamptz | NOT NULL | None | — | Recorded held at for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | released_at | timestamptz | Nullable | None | — | Recorded released at for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.receipt_fund_hold | release_reason | text | Nullable | None | — | Recorded release reason for receipt fund hold. · Financially sensitive · role-restricted |
| ldc_finance.posting_budget_use | ledger_posting_id | uuid | NOT NULL | None | PK, fk_e30_1 | Recorded ledger posting id for posting budget use. · Financially sensitive · role-restricted |
| ldc_finance.posting_budget_use | expense_distribution_id | uuid | NOT NULL | None | PK, fk_e30_2 | Recorded expense distribution id for posting budget use. · Financially sensitive · role-restricted |
| ldc_finance.posting_budget_use | recognized_amount | numeric, validated domain | NOT NULL | None | — | Recorded recognized amount for posting budget use. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | refund_review_origin_id | uuid | NOT NULL | None | PK | Stable record identifier. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | refund_review_id | uuid | NOT NULL | None | fk_e31_1, AK member | Recorded refund review id for refund review origin. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | cancelled_event_id | uuid | Nullable | None | fk_e31_2 | Recorded cancelled event id for refund review origin. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | cancelled_registration_id | uuid | Nullable | None | fk_e31_3 | Recorded cancelled registration id for refund review origin. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | late_receipt_id | uuid | Nullable | None | fk_e31_4 | Recorded late receipt id for refund review origin. · Financially sensitive · role-restricted |
| ldc_finance.refund_review_origin | recorded_at | timestamptz | NOT NULL | None | — | Recorded recorded at for refund review origin. · Financially sensitive · role-restricted |
| ldc_ops.transactional_outbox | intent_id | uuid | NOT NULL | None | PK | Operational intent id. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | producer_module | text | NOT NULL | None | AK member | Operational producer module. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | event_kind | text | NOT NULL | None | AK member | Operational event kind. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | effect_ref | text | NOT NULL | None | AK member | Operational effect ref. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | occurred_at | timestamptz | NOT NULL | None | — | Operational occurred at. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | state | text | NOT NULL | None | — | Operational state. · Infrastructure-only · security-sensitive |
| ldc_ops.transactional_outbox | protected_payload | text | Nullable | None | — | Operational protected payload. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | job_id | uuid | NOT NULL | None | PK | Operational job id. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | intent_id | uuid | NOT NULL | None | fk_i02_1, AK member | Operational intent id. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | work_kind | text | NOT NULL | None | AK member | Operational work kind. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | eligible_at | timestamptz | NOT NULL | None | — | Operational eligible at. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | state | text | NOT NULL | None | — | Operational state. · Infrastructure-only · security-sensitive |
| ldc_ops.background_job | attempt_limit | bigint | NOT NULL | None | — | Operational attempt limit. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | attempt_id | uuid | NOT NULL | None | PK | Operational attempt id. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | job_id | uuid | NOT NULL | None | fk_i03_1, AK member | Operational job id. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | attempt_number | bigint | NOT NULL | None | AK member | Operational attempt number. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | started_at | timestamptz | NOT NULL | None | — | Operational started at. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | outcome | text | NOT NULL | None | — | Operational outcome. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | finished_at | timestamptz | Nullable | None | — | Operational finished at. · Infrastructure-only · security-sensitive |
| ldc_ops.job_attempt | redacted_error | text | Nullable | None | — | Operational redacted error. · Infrastructure-only · security-sensitive |
| ldc_ops.delivery_deduplication | receipt_id | uuid | NOT NULL | None | PK | Operational receipt id. · Infrastructure-only · security-sensitive |
| ldc_ops.delivery_deduplication | delivery_id | uuid | NOT NULL | None | fk_i04_1, AK member | Operational delivery id. · Infrastructure-only · security-sensitive |
| ldc_ops.delivery_deduplication | dispatch_key | text | NOT NULL | None | AK member | Operational dispatch key. · Infrastructure-only · security-sensitive |
| ldc_ops.delivery_deduplication | outcome | text | NOT NULL | None | — | Operational outcome. · Infrastructure-only · security-sensitive |
| ldc_ops.delivery_deduplication | provider_reference | text | Nullable | None | — | Operational provider reference. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | record_id | uuid | NOT NULL | None | PK | Operational record id. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | operation_scope | text | NOT NULL | None | AK member | Operational operation scope. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | requester_scope | text | NOT NULL | None | AK member | Operational requester scope. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | request_key | text | NOT NULL | None | AK member | Operational request key. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | input_fingerprint | text | NOT NULL | None | — | Operational input fingerprint. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | outcome_ref | text | Nullable | None | — | Operational outcome ref. · Infrastructure-only · security-sensitive |
| ldc_ops.idempotency_record | expires_at | timestamptz | NOT NULL | None | — | Operational expires at. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | lease_id | uuid | NOT NULL | None | PK | Operational lease id. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | job_id | uuid | NOT NULL | None | fk_i06_1, AK member | Operational job id. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | lease_generation | bigint | NOT NULL | None | AK member | Operational lease generation. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | worker_ref | text | NOT NULL | None | — | Operational worker ref. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | acquired_at | timestamptz | NOT NULL | None | — | Operational acquired at. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | expires_at | timestamptz | NOT NULL | None | — | Operational expires at. · Infrastructure-only · security-sensitive |
| ldc_ops.worker_lease | released_at | timestamptz | Nullable | None | — | Operational released at. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | inventory_id | uuid | NOT NULL | None | PK | Operational inventory id. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | media_asset_id | uuid | NOT NULL | None | fk_i07_1 | Operational media asset id. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | provider_namespace | text | NOT NULL | None | AK member | Operational provider namespace. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | object_version | text | NOT NULL | None | AK member | Operational object version. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | checksum | text | Nullable | None | — | Operational checksum. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | scan_outcome | text | NOT NULL | None | — | Operational scan outcome. · Infrastructure-only · security-sensitive |
| ldc_ops.object_inventory | observed_at | timestamptz | NOT NULL | None | — | Operational observed at. · Infrastructure-only · security-sensitive |
| ldc_ops.export_job_link | export_job_link_id | uuid | NOT NULL | None | PK | Operational export job link id. · Infrastructure-only · security-sensitive |
| ldc_ops.export_job_link | report_export_id | uuid | NOT NULL | None | fk_i08_1, AK member | Operational report export id. · Infrastructure-only · security-sensitive |
| ldc_ops.export_job_link | job_id | uuid | NOT NULL | None | fk_i08_2, AK member | Operational job id. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | record_id | uuid | NOT NULL | None | PK | Operational record id. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | operation_kind | text | NOT NULL | None | — | Operational operation kind. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | observed_at | timestamptz | NOT NULL | None | — | Operational observed at. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | outcome | text | NOT NULL | None | — | Operational outcome. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | safe_context | text | Nullable | None | — | Operational safe context. · Infrastructure-only · security-sensitive |
| ldc_ops.security_operation_record | review_at | timestamptz | Nullable | None | — | Operational review at. · Infrastructure-only · security-sensitive |
| ldc_identity.verification_assignment | verification_request_id | uuid | NOT NULL | None | PK, fk_ra09_1 | Participant A05 in RA09. · Role-restricted |
| ldc_identity.verification_assignment | academic_identifier_assignment_id | uuid | NOT NULL | None | PK, fk_ra09_2 | Participant A04 in RA09. · Role-restricted |
| ldc_identity.role_permission | role_designation | text | NOT NULL | None | PK, fk_ra24_1 | Participant A13 in RA24. · Role-restricted |
| ldc_identity.role_permission | permission_designation | text | NOT NULL | None | PK, fk_ra24_2 | Participant A14 in RA24. · Role-restricted |
| ldc_identity.role_permission | effective_from | timestamptz | NOT NULL | None | PK | Start of the applicable permission edition. · Role-restricted |
| ldc_identity.role_permission | effective_until | timestamptz | Nullable | None | — | Exclusive end of the permission edition. · Role-restricted |
| ldc_identity.program_edition_label | academic_program_edition_id | uuid | NOT NULL | None | PK, fk_ra35_1 | Participant A07 in RA35. · Role-restricted |
| ldc_identity.program_edition_label | language_code | text | NOT NULL | None | PK | Participant S05 in RA35. · Role-restricted |
| ldc_identity.program_edition_label | translated_program_label | text | NOT NULL | None | — | Approved wording for this program edition and language. · Internal |
| ldc_comms.audience_role | audience_criterion_id | uuid | NOT NULL | None | PK, fk_rc05_1 | Participant C04 in RC05. · Role-restricted |
| ldc_comms.audience_role | role_id | text | NOT NULL | None | PK, fk_rc05_2 | Participant A13 in RC05. · Role-restricted |
| ldc_comms.audience_event | audience_criterion_id | uuid | NOT NULL | None | PK, fk_rc06_1 | Participant C04 in RC06. · Role-restricted |
| ldc_comms.audience_event | event_id | uuid | NOT NULL | None | PK, fk_rc06_2 | Participant B01 in RC06. · Role-restricted |
| ldc_comms.announcement_attachment | announcement_edition_id | uuid | NOT NULL | None | PK, fk_rc07_1 | Participant C02 in RC07. · Role-restricted |
| ldc_comms.announcement_attachment | media_asset_id | uuid | NOT NULL | None | PK, fk_rc07_2 | Participant D07 in RC07. · Role-restricted |
| ldc_comms.recipient_match | recipient_snapshot_id | uuid | NOT NULL | None | PK, fk_rc11_1 | Participant C05 in RC11. · Role-restricted |
| ldc_comms.recipient_match | audience_criterion_id | uuid | NOT NULL | None | PK, fk_rc11_2 | Participant C04 in RC11. · Role-restricted |
| ldc_comms.recipient_role_match | recipient_snapshot_id | uuid | NOT NULL | None | PK, fk_rc12_1, fk_rc12_4 | Participant C05 in RC12. · Role-restricted |
| ldc_comms.recipient_role_match | role_grant_id | uuid | NOT NULL | None | PK, fk_rc12_2 | Participant A15 in RC12. · Role-restricted |
| ldc_comms.recipient_role_match | audience_criterion_id | uuid | NOT NULL | None | PK, fk_rc12_3, fk_rc12_4 | Specific original criterion matched by this evidence. · Role-restricted |
| ldc_comms.recipient_event_match | recipient_snapshot_id | uuid | NOT NULL | None | PK, fk_rc13_1, fk_rc13_4 | Participant C05 in RC13. · Role-restricted |
| ldc_comms.recipient_event_match | event_registration_id | uuid | NOT NULL | None | PK, fk_rc13_2 | Participant B08 in RC13. · Role-restricted |
| ldc_comms.recipient_event_match | audience_criterion_id | uuid | NOT NULL | None | PK, fk_rc13_3, fk_rc13_4 | Specific original criterion matched by this evidence. · Role-restricted |
| ldc_content.release_wording | content_release_id | uuid | NOT NULL | None | PK, fk_rd09_1 | Participant D05 in RD09. · Role-restricted |
| ldc_content.release_wording | content_revision_id | uuid | NOT NULL | None | PK, fk_rd09_2 | Participant D04 in RD09. · Role-restricted |
| ldc_content.release_related_article | content_release_id | uuid | NOT NULL | None | PK, fk_rd11_1 | Participant D05 in RD11. · Role-restricted |
| ldc_content.release_related_article | content_item_id | uuid | NOT NULL | None | PK, fk_rd11_2 | Participant D01 in RD11. · Role-restricted |
| ldc_content.release_embed | content_release_id | uuid | NOT NULL | None | PK, fk_rd15_1 | Participant D05 in RD15. · Role-restricted |
| ldc_content.release_embed | media_asset_id | uuid | NOT NULL | None | PK, fk_rd15_2 | Participant D07 in RD15. · Role-restricted |
| ldc_content.sponsorship_movement | sponsorship_id | uuid | NOT NULL | None | PK, fk_rd19_1 | Participant D14 in RD19. · Role-restricted |
| ldc_content.sponsorship_movement | financial_movement_id | uuid | NOT NULL | None | PK, fk_rd19_2 | Participant E12 in RD19. · Role-restricted |
| ldc_content.consent_asset_scope | consent_grant_id | uuid | NOT NULL | None | PK, fk_rd25_1 | Participant D10 in RD25. · Role-restricted |
| ldc_content.consent_asset_scope | media_asset_id | uuid | NOT NULL | None | PK, fk_rd25_2 | Participant D07 in RD25. · Role-restricted |
| ldc_content.consent_release_scope | consent_grant_id | uuid | NOT NULL | None | PK, fk_rd26_1 | Participant D10 in RD26. · Role-restricted |
| ldc_content.consent_release_scope | content_release_id | uuid | NOT NULL | None | PK, fk_rd26_2 | Participant D05 in RD26. · Role-restricted |
| ldc_content.consent_evidence | consent_grant_id | uuid | NOT NULL | None | PK, fk_rd28_1 | Participant D10 in RD28. · Role-restricted |
| ldc_content.consent_evidence | media_asset_id | uuid | NOT NULL | None | PK, fk_rd28_2 | Participant D07 in RD28. · Role-restricted |
| ldc_finance.verification_allocation | payment_verification_id | uuid | NOT NULL | None | PK, fk_re12_1 | Participant E05 in RE12. · Financially sensitive · role-restricted |
| ldc_finance.verification_allocation | payment_allocation_id | uuid | NOT NULL | None | PK, fk_re12_2 | Participant E04 in RE12. · Financially sensitive · role-restricted |
| ldc_finance.refund_execution_share | refund_execution_id | uuid | NOT NULL | None | PK, fk_re25_1 | Participant E11 in RE25. · Financially sensitive · role-restricted |
| ldc_finance.refund_execution_share | reviewed_portion_id | uuid | NOT NULL | None | PK, fk_re25_2 | Participant E09 in RE25. · Financially sensitive · role-restricted |
| ldc_finance.refund_execution_share | returned_share | numeric, validated domain | NOT NULL | None | — | Part of this execution applied to this reviewed portion · Financial |
| ldc_finance.verification_document | payment_verification_id | uuid | NOT NULL | None | PK, fk_re34_1 | Participant E05 in RE34. · Financially sensitive · role-restricted |
| ldc_finance.verification_document | supporting_document_id | uuid | NOT NULL | None | PK, fk_re34_2 | Participant E14 in RE34. · Financially sensitive · role-restricted |
| ldc_finance.statement_posting | financial_statement_id | uuid | NOT NULL | None | PK, fk_re59_1 | Participant E26 in RE59. · Financially sensitive · role-restricted |
| ldc_finance.statement_posting | ledger_posting_id | uuid | NOT NULL | None | PK, fk_re59_2 | Participant E16 in RE59. · Financially sensitive · role-restricted |
| ldc_finance.statement_public_summary | financial_statement_id | uuid | NOT NULL | None | PK, fk_re63_1 | Participant E26 in RE63. · Financially sensitive · role-restricted |
| ldc_finance.statement_public_summary | content_release_id | uuid | NOT NULL | None | PK, fk_re63_2 | Participant D05 in RE63. · Financially sensitive · role-restricted |
| ldc_finance.reconciliation_allocation | receipt_reconciliation_id | uuid | NOT NULL | None | PK, fk_re65_1 | Participant E28 in RE65. · Financially sensitive · role-restricted |
| ldc_finance.reconciliation_allocation | payment_allocation_id | uuid | NOT NULL | None | PK, fk_re65_2 | Participant E04 in RE65. · Financially sensitive · role-restricted |
| ldc_finance.distribution_budget_revision | expense_distribution_id | uuid | NOT NULL | None | PK, fk_re68_1 | Participant E23 in RE68. · Financially sensitive · role-restricted |
| ldc_finance.distribution_budget_revision | budget_revision_id | uuid | NOT NULL | None | PK, fk_re68_2 | Participant E21 in RE68. · Financially sensitive · role-restricted |
| ldc_finance.refund_authorized_share | refund_decision_id | uuid | NOT NULL | None | PK, fk_re69_1 | Participant E10 in RE69. · Financially sensitive · role-restricted |
| ldc_finance.refund_authorized_share | reviewed_portion_id | uuid | NOT NULL | None | PK, fk_re69_2 | Participant E09 in RE69. · Financially sensitive · role-restricted |
| ldc_finance.refund_authorized_share | authorized_share | numeric, validated domain | NOT NULL | None | — | Part of the decision authorized against a reviewed portion. · Financial |
| ldc_shared.privacy_request_asset | privacy_request_id | uuid | NOT NULL | None | PK, fk_rs05_1 | Participant S03 in RS05. · Role-restricted |
| ldc_shared.privacy_request_asset | media_asset_id | uuid | NOT NULL | None | PK, fk_rs05_2 | Participant D07 in RS05. · Role-restricted |
| ldc_shared.disposition_posting | privacy_disposition_id | uuid | NOT NULL | None | PK, fk_rs08_1 | Participant S04 in RS08. · Role-restricted |
| ldc_shared.disposition_posting | ledger_posting_id | uuid | NOT NULL | None | PK, fk_rs08_2 | Participant E16 in RS08. · Role-restricted |
| ldc_shared.disposition_mandate | privacy_disposition_id | uuid | NOT NULL | None | PK, fk_rs09_1 | Participant S04 in RS09. · Role-restricted |
| ldc_shared.disposition_mandate | presidential_mandate_id | uuid | NOT NULL | None | PK, fk_rs09_2 | Participant A16 in RS09. · Role-restricted |
| ldc_shared.disposition_audit | privacy_disposition_id | uuid | NOT NULL | None | PK, fk_rs10_1 | Participant S04 in RS10. · Role-restricted |
| ldc_shared.disposition_audit | audit_event_id | uuid | NOT NULL | None | PK, fk_rs10_2 | Participant S02 in RS10. · Role-restricted |
| ldc_shared.historical_actor | historical_actor_id | uuid | NOT NULL | None | PK | Identifies this historical actor across its history. · Restricted |
| ldc_shared.historical_actor | actor_kind | text | NOT NULL | None | — | Person or authorized service · Restricted |
| ldc_shared.historical_actor | authority_description | text | NOT NULL | None | — | Minimal context for historical attribution without live login credentials. · Restricted |
| ldc_shared.historical_actor | person_id | uuid | Nullable | None | fk_s01_1, Conditional unique member | Historical actor attributes person Person through RS01. · Role-restricted · personally or security-sensitive |
| ldc_shared.audit_event | audit_event_id | uuid | NOT NULL | None | PK | Identifies this audit event across its history. · Restricted |
| ldc_shared.audit_event | occurred_at | timestamptz | NOT NULL | None | — | When the observed operation occurred. · Restricted |
| ldc_shared.audit_event | action | text | NOT NULL | None | — | Business operation attempted. · Restricted |
| ldc_shared.audit_event | result | text | NOT NULL | None | — | Observed success, denial or failure. · Restricted |
| ldc_shared.audit_event | reason | text | Nullable | None | — | Permitted explanation of outcome. · Restricted |
| ldc_shared.audit_event | subject_description | text | NOT NULL | None | — | Minimal historical description of affected fact or attempt · Restricted |
| ldc_shared.audit_event | authority_exercised | text | Nullable | None | — | Effective authority or purpose relied on. · Restricted |
| ldc_shared.audit_event | historical_actor_id | uuid | Nullable | None | fk_s02_1 | Audit event records actor Historical actor through RS02. · Role-restricted · personally or security-sensitive |
| ldc_shared.audit_event | succession_request_id | uuid | Nullable | None | fk_s02_2 | Audit event references Succession request through RA36. · Role-restricted · personally or security-sensitive |
| ldc_shared.audit_event | refund_review_id | uuid | Nullable | None | fk_s02_3 | Audit event references Refund review through RE70. · Role-restricted · personally or security-sensitive |
| ldc_shared.audit_event | case_checkpoint | text | Nullable | None | — | Recorded case checkpoint for audit event. · Role-restricted · personally or security-sensitive |
| ldc_shared.privacy_request | privacy_request_id | uuid | NOT NULL | None | PK | Identifies this privacy request across its history. · Restricted |
| ldc_shared.privacy_request | request_kind | text | NOT NULL | None | — | Account deletion or media removal within V1 · Restricted |
| ldc_shared.privacy_request | received_at | timestamptz | NOT NULL | None | — | When the request arrived. · Restricted |
| ldc_shared.privacy_request | requested_scope | text | NOT NULL | None | — | Data or access rights affected. · Restricted |
| ldc_shared.privacy_request | authority_evidence | text | Nullable | None | — | Evidence of requester authority before disposition. · Restricted |
| ldc_shared.privacy_request | case_standing | text | NOT NULL | None | — | Progress toward verified resolution. · Restricted |
| ldc_shared.privacy_request | closed_at | timestamptz | Nullable | None | — | When all required dispositions were recorded. · Restricted |
| ldc_shared.privacy_request | account_identity_id | uuid | Nullable | None | fk_s03_1 | Privacy request concerns account Account identity through RS03. · Role-restricted · personally or security-sensitive |
| ldc_shared.privacy_request | media_subject_id | uuid | Nullable | None | fk_s03_2 | Privacy request represents subject Media subject through RS04. · Role-restricted · personally or security-sensitive |
| ldc_shared.privacy_disposition | privacy_disposition_id | uuid | NOT NULL | None | PK | Identifies this privacy disposition across its history. · Restricted |
| ldc_shared.privacy_disposition | information_class | text | NOT NULL | None | — | Category of information under review. · Restricted |
| ldc_shared.privacy_disposition | decision_basis | text | NOT NULL | None | — | Justification for removal, restriction or retention. · Restricted |
| ldc_shared.privacy_disposition | action | text | NOT NULL | None | — | Selected treatment of this category. · Restricted |
| ldc_shared.privacy_disposition | decided_at | timestamptz | NOT NULL | None | — | When the authorized determination occurred. · Restricted |
| ldc_shared.privacy_disposition | applied_at | timestamptz | Nullable | None | — | When that treatment took effect. · Restricted |
| ldc_shared.privacy_disposition | review_due | date | Nullable | None | — | Next required review where applicable. · Restricted |
| ldc_shared.privacy_disposition | affected_scope | text | NOT NULL | None | — | Protected record or copy scope subject to this disposition. · Restricted |
| ldc_shared.privacy_disposition | trigger_time | timestamptz | NOT NULL | None | — | When the applicable purpose-specific condition occurred. · Restricted |
| ldc_shared.privacy_disposition | completion_evidence | text | Nullable | None | — | Proof of actions and copy treatment. · Restricted |
| ldc_shared.privacy_disposition | privacy_request_id | uuid | Nullable | None | fk_s04_1 | Privacy disposition references Privacy request through RS06. · Role-restricted · personally or security-sensitive |
| ldc_shared.privacy_disposition | decider_actor_id | uuid | NOT NULL | None | fk_s04_2 | Privacy disposition decided by Historical actor through RS07. · Role-restricted · personally or security-sensitive |
| ldc_shared.privacy_disposition | retention_policy_edition_id | uuid | NOT NULL | None | fk_s04_3 | Privacy disposition applies schedule Retention policy edition through RS11. · Role-restricted · personally or security-sensitive |
| ldc_shared.retention_policy_edition | retention_policy_edition_id | uuid | NOT NULL | None | PK | Identifies one retention policy edition. · Restricted |
| ldc_shared.retention_policy_edition | policy_version | text | NOT NULL | None | AK member | Applicable approved schedule edition. · Restricted |
| ldc_shared.retention_policy_edition | purpose | text | NOT NULL | None | AK member | Documented justification for the processing purpose. · Restricted |
| ldc_shared.retention_policy_edition | information_class | text | NOT NULL | None | AK member | Category governed by this edition. · Restricted |
| ldc_shared.retention_policy_edition | trigger | text | NOT NULL | None | — | Event that starts the approved schedule. · Restricted |
| ldc_shared.retention_policy_edition | duration_or_end_condition | text | NOT NULL | None | — | Approved interval or event ending necessary retention. · Restricted |
| ldc_shared.retention_policy_edition | authority_evidence | text | NOT NULL | None | — | Evidence and approved basis for applying the rule. · Restricted |
| ldc_shared.retention_policy_edition | disposition_rule | text | NOT NULL | None | — | Authorized action when due, including applicable copies. · Restricted |
| ldc_shared.retention_policy_edition | confirmed_at | timestamptz | Nullable | None | — | Recorded confirmed at for retention policy edition. · Role-restricted · personally or security-sensitive |
| ldc_shared.retention_hold | retention_hold_id | uuid | NOT NULL | None | PK | Identifies one retention hold. · Restricted |
| ldc_shared.retention_hold | grounds | text | NOT NULL | None | — | Documented reason and scope of this hold. · Restricted |
| ldc_shared.retention_hold | effective_from | timestamptz | NOT NULL | None | — | Start of the exception. · Restricted |
| ldc_shared.retention_hold | review_due | date | NOT NULL | None | — | Required reassessment date. · Restricted |
| ldc_shared.retention_hold | released_at | timestamptz | Nullable | None | — | Recorded release of this hold. · Restricted |
| ldc_shared.retention_hold | privacy_disposition_id | uuid | NOT NULL | None | fk_s07_1 | Retention hold defers disposition Privacy disposition through RS12. · Role-restricted · personally or security-sensitive |
| ldc_shared.retention_hold | authorizer_actor_id | uuid | NOT NULL | None | fk_s07_2 | Retention hold hold authorized by Historical actor through RS13. · Role-restricted · personally or security-sensitive |
