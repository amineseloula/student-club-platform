# Canonical logical relation catalog

The [Task 006B approved amendment](006b_approved_amendments.md) is canonical for L-D17, L-E32–L-E34 and the new L-E12 source.

Every relation has one authoritative module. Presence describes the state of a valid row. Conditional minima and temporal or aggregate rules apply at their business transition. Business rows reflect the approved scope and lossless supporting evidence. The separately labeled infrastructure rows are candidates. Record identifiers denote stable occurrences. The [dictionary](logical_data_dictionary.md) indexes all attributes. The [integrity catalog](integrity_constraints.md) controls keys and other invariants.

## A · Identity and governance

### L-A01

**`person`** · A · Business

Individual recognized by the club across roles and years

| Property | Definition |
| --- | --- |
| Conceptual sources | A01 · RA10 |
| Primary key | `person_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A01, NN-A01, DM-A01, LC-A01, LC-S01, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | May precede access and survive only as a minimized historical identity. Review all links on deletion. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-002 |
| Provisional constraints | LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `person_id` | Identifier | Mandatory | Identifies this person across its history. |
| `preferred_name` | Text | Optional | Name used on authorized profile views. |
| `biography` | Text | Optional | Optional self-description. |
| `profile_contact` | Text | Optional | Contact information supplied for permitted club use. |
| `preferred_language_code` | LanguageCode | Optional | Person prefers Language through RA10. |

### L-A02

**`account_identity`** · A · Business

Local recognition of an institutional authentication subject

| Property | Definition |
| --- | --- |
| Conceptual sources | A02 · RA01 |
| Primary key | `account_identity_id` |
| Alternate candidate keys | — |
| Uniqueness when present | provider_namespace + external_subject |
| Foreign keys | FK-A02-1 `person_id` → `person` (`person_id`) optional |
| Integrity | PK-A02, UK-A02-1, FK-A02-1, NN-A02, DM-A02, LC-A01, LC-S01, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Pending through verified or restricted to revoked. Detach unnecessary provider links under approved disposal. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-GOV-006, FR-ID-001, FR-ID-002, FR-ID-004, FR-ID-006, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `account_identity_id` | Identifier | Mandatory | Identifies this account identity across its history. |
| `institutional_email` | Text | Optional | Required during enrollment and live access, verified exact estin.dz domain |
| `mailbox_confirmed_at` | Instant | Optional | When institutional ownership was confirmed. |
| `access_standing` | Code | Mandatory | Whether ordinary use is permitted. |
| `revoked_at` | Instant | Optional | When further use was withdrawn. |
| `person_id` | Identifier | Optional | Account identity references Person through RA01. |
| `provider_namespace` | Code | Optional | Recorded provider namespace for account identity. |
| `external_subject` | ExternalAuth | Optional | Recorded external subject for account identity. |

### L-A03

**`student_identity`** · A · Business

Academic identity of a person presenting ESTIN credentials

| Property | Definition |
| --- | --- |
| Conceptual sources | A03 · RA02 |
| Primary key | `student_identity_id` |
| Alternate candidate keys | person_id |
| Uniqueness when present | — |
| Foreign keys | FK-A03-1 `declared_study_level_id` → `study_level_edition` (`study_level_edition_id`) optional<br>FK-A03-2 `person_id` → `person` (`person_id`) |
| Integrity | PK-A03, AK-A03-1, FK-A03-1, FK-A03-2, NN-A03, DM-A03, LC-A01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep verification history separately from applications. Review before relying on changed evidence. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | `verified_student` |
| Related requirements | FR-EVT-003, FR-GOV-006, FR-ID-001, FR-ID-003, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `student_identity_id` | Identifier | Mandatory | Identifies this student identity across its history. |
| `declared_study_level_id` | Identifier | Optional | Latest separately reported study level where supplied. The reviewed evidence lives on each request. |
| `person_id` | Identifier | Mandatory | Student identity references Person through RA02. |

### L-A04

**`academic_identifier_assignment`** · A · Business

Period in which an academic identifier is attributable to a student

| Property | Definition |
| --- | --- |
| Conceptual sources | A04 · RA03, RA04 |
| Primary key | `academic_identifier_assignment_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A04-1 `identifier_rule_edition_id` → `identifier_rule_edition` (`identifier_rule_edition_id`)<br>FK-A04-2 `student_identity_id` → `student_identity` (`student_identity_id`)<br>FK-A04-3 `authorized_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A04, FK-A04-1, FK-A04-2, FK-A04-3, NN-A04, DM-A04, LC-A02, LC-S01, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep original text, comparison edition, equivalence evidence and periods. No reassignment of rights. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-EVT-003, FR-GOV-007, FR-ID-001, FR-ID-003, FR-ID-008, FR-ID-009, FR-SHR-007 |
| Provisional constraints | LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `academic_identifier_assignment_id` | Identifier | Mandatory | Identifies this academic identifier assignment across its history. |
| `academic_number` | Text | Mandatory | Original student number as submitted to ESTIN verification. |
| `valid_from` | Instant | Mandatory | Beginning of the recognized assignment. |
| `valid_until` | Instant | Optional | End of use by this person. |
| `verification_evidence` | Text | Mandatory | Basis on which the number was accepted. |
| `authorized_at` | Instant | Mandatory | When the authorized change was recorded. |
| `comparison_value` | Text | Mandatory | Result under approved equivalence rules, preserving the submitted academic number. |
| `identifier_rule_edition_id` | Identifier | Mandatory | Institutional validation and comparison policy used for this assignment. |
| `student_identity_id` | Identifier | Mandatory | Academic identifier assignment references Student identity through RA03. |
| `authorized_actor_id` | Identifier | Mandatory | Academic identifier assignment authorized by Historical actor through RA04. |

### L-A05

**`verification_request`** · A · Business

Student request for a board identity review

| Property | Definition |
| --- | --- |
| Conceptual sources | A05 · RA05, RA08, RA32 |
| Primary key | `verification_request_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A05-1 `review_policy_edition_id` → `review_policy_edition` (`review_policy_edition_id`)<br>FK-A05-2 `student_identity_id` → `student_identity` (`student_identity_id`)<br>FK-A05-3 `program_edition_id` → `academic_program_edition` (`academic_program_edition_id`) optional<br>FK-A05-4 `study_level_edition_id` → `study_level_edition` (`study_level_edition_id`) optional |
| Integrity | PK-A05, FK-A05-1, FK-A05-2, FK-A05-3, FK-A05-4, NN-A05, DM-A05, LC-A02, LC-A03, LC-A04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Scope pending verification by person and purpose. Preserve withdrawals, evidence and allowed resubmissions. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-EVT-003, FR-GOV-001, FR-ID-003, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `verification_request_id` | Identifier | Mandatory | Identifies this verification request across its history. |
| `submitted_at` | Instant | Mandatory | When the student asked for review. |
| `evidence_description` | Text | Mandatory | Submitted proof and its protected provenance under the reviewed policy. |
| `review_progress` | Code | Mandatory | Whether the request still awaits review. |
| `verification_purpose` | Code | Mandatory | Distinct basis of the pending review, including identifier change. |
| `submitted_identifier` | Text | Mandatory | Unaltered claim, including leading zeros and any ambiguous spelling. |
| `review_policy_edition_id` | Identifier | Mandatory | Verification requirements used for this attempt. |
| `withdrawn_at` | Instant | Optional | Withdrawal closing this attempt. |
| `student_identity_id` | Identifier | Mandatory | Verification request references Student identity through RA05. |
| `program_edition_id` | Identifier | Optional | Verification request declares Academic program through RA08. |
| `study_level_edition_id` | Identifier | Optional | Verification request declares level Study level through RA32. |

### L-A06

**`verification_decision`** · A · Business

Board finding on a particular student request

| Property | Definition |
| --- | --- |
| Conceptual sources | A06 · RA06, RA07 |
| Primary key | `verification_decision_id` |
| Alternate candidate keys | verification_request_id |
| Uniqueness when present | — |
| Foreign keys | FK-A06-1 `verification_request_id` → `verification_request` (`verification_request_id`)<br>FK-A06-2 `reviewer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A06, AK-A06-1, FK-A06-1, FK-A06-2, NN-A06, DM-A06, LC-A03, LC-A04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain outcomes independently. Subsequent changes cannot rewrite the original finding. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-GOV-007, FR-ID-003, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `verification_decision_id` | Identifier | Mandatory | Identifies this verification decision across its history. |
| `finding` | Code | Mandatory | Board finding on the identity claim. |
| `decided_at` | Instant | Mandatory | When the board reached its finding. |
| `finding_basis` | Text | Mandatory | Justification supporting the outcome. |
| `verification_request_id` | Identifier | Mandatory | Verification decision references Verification request through RA06. |
| `reviewer_actor_id` | Identifier | Mandatory | Verification decision decided by Historical actor through RA07. |

### L-A07

**`academic_program_edition`** · A · Business

Institutionally recognized field of study

| Property | Definition |
| --- | --- |
| Conceptual sources | A07 · — |
| Primary key | `academic_program_edition_id` |
| Alternate candidate keys | — |
| Uniqueness when present | program_code + effective_from |
| Foreign keys | — |
| Integrity | PK-A07, UK-A07-1, NN-A07, DM-A07, LC-A03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve historical labels for reviewed claims. Values await ESTIN confirmation. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-GOV-001, FR-ID-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `academic_program_edition_id` | Identifier | Mandatory | Identifies this academic program across its history. |
| `program_label` | Text | Mandatory | Official program designation for the dated code. |
| `effective_from` | Date | Optional | First applicable calendar day. |
| `retired_on` | Date | Optional | End of availability for new claims. |
| `program_code` | Text | Mandatory | ESTIN code for the applicable dated program edition. |

### L-A08

**`academic_year`** · A · Business

Club year for admission, renewal and dues

| Property | Definition |
| --- | --- |
| Conceptual sources | A08 · — |
| Primary key | `academic_year_id` |
| Alternate candidate keys | year_designation |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A08, AK-A08-1, NN-A08, DM-A08, LC-A05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain approved year boundaries and regular and late windows, inclusive at opening and exclusive at closing. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-FIN-001, FR-GOV-003, FR-GOV-004 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `academic_year_id` | Identifier | Mandatory | Identifies this academic year across its history. |
| `year_designation` | Code | Mandatory | Human designation of the target year. |
| `starts_on` | Date | Mandatory | Beginning of the academic period. |
| `ends_on` | Date | Mandatory | End of that period. |
| `applications_open` | Instant | Optional | Inclusive start of regular intake. |
| `applications_close` | Instant | Optional | Exclusive end of regular intake. |
| `late_opening` | Instant | Optional | First instant of the configured late window. |
| `late_closing` | Instant | Optional | End of the late submission interval. |
| `late_criteria` | Text | Optional | Conditions applied to late applications. |

### L-A09

**`membership_identity`** · A · Business

Permanent LDC identity of an admitted student

| Property | Definition |
| --- | --- |
| Conceptual sources | A09 · RA11 |
| Primary key | `membership_identity_id` |
| Alternate candidate keys | permanent_ldc_number<br>student_identity_id |
| Uniqueness when present | — |
| Foreign keys | FK-A09-1 `student_identity_id` → `student_identity` (`student_identity_id`) |
| Integrity | PK-A09, AK-A09-1, AK-A09-2, FK-A09-1, NN-A09, DM-A09, LC-A04, LC-A05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Issue on first admission, reuse on renewal. Protect historical links during detachment. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-EVT-003, FR-GOV-002, FR-GOV-003, FR-ID-003, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `membership_identity_id` | Identifier | Mandatory | Stable local membership identity. |
| `permanent_ldc_number` | OpaqueReference | Mandatory | Identifies this club membership identity across its history. |
| `first_admitted_at` | Instant | Mandatory | When permanent affiliation first arose. |
| `student_identity_id` | Identifier | Mandatory | Club membership identity references Student identity through RA11. |

### L-A10

**`membership_request`** · A · Business

One application or renewal attempt for a target year

| Property | Definition |
| --- | --- |
| Conceptual sources | A10 · RA12, RA13, RA19, RA33, RA34 |
| Primary key | `membership_request_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A10-1 `review_policy_edition_id` → `review_policy_edition` (`review_policy_edition_id`)<br>FK-A10-2 `student_identity_id` → `student_identity` (`student_identity_id`)<br>FK-A10-3 `academic_year_id` → `academic_year` (`academic_year_id`)<br>FK-A10-4 `renewing_membership_id` → `membership_identity` (`membership_identity_id`) optional<br>FK-A10-5 `program_edition_id` → `academic_program_edition` (`academic_program_edition_id`)<br>FK-A10-6 `study_level_edition_id` → `study_level_edition` (`study_level_edition_id`) |
| Integrity | PK-A10, FK-A10-1, FK-A10-2, FK-A10-3, FK-A10-4, FK-A10-5, FK-A10-6, NN-A10, DM-A10, LC-A03, LC-A04, LC-A05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve statement, evidence, applicable terms, policy and target year across refusals and withdrawals. One pending attempt per person, purpose and year. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-EVT-003, FR-FIN-001, FR-GOV-001, FR-GOV-002, FR-GOV-003, FR-GOV-004, FR-ID-003, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `membership_request_id` | Identifier | Mandatory | Identifies this membership request across its history. |
| `request_kind` | Code | Mandatory | Initial application or renewal |
| `submitted_at` | Instant | Mandatory | When the applicant lodged this attempt. |
| `academic_statement` | Text | Optional | Submitted academic evidence and exact wording examined for this attempt. |
| `terms_reviewed` | Text | Optional | Membership terms presented for this attempt. |
| `terms_accepted_at` | Instant | Optional | When the applicant accepted the applicable version. |
| `review_stage` | Code | Mandatory | Progress toward a board disposition. |
| `review_policy_edition_id` | Identifier | Mandatory | Terms and intake policy applicable at submission. |
| `late_basis` | Text | Optional | Evidence qualifying this attempt for the late window. |
| `withdrawn_at` | Instant | Optional | End of a withdrawn application. |
| `student_identity_id` | Identifier | Mandatory | Membership request references Student identity through RA12. |
| `academic_year_id` | Identifier | Mandatory | Membership request targets Academic year through RA13. |
| `renewing_membership_id` | Identifier | Optional | Membership request renews Club membership identity through RA19. |
| `program_edition_id` | Identifier | Mandatory | Membership request submits program Academic program through RA33. |
| `study_level_edition_id` | Identifier | Mandatory | Membership request submits level Study level through RA34. |

### L-A11

**`membership_decision`** · A · Business

Board disposition of a submitted application or renewal

| Property | Definition |
| --- | --- |
| Conceptual sources | A11 · RA14, RA15 |
| Primary key | `membership_decision_id` |
| Alternate candidate keys | membership_request_id |
| Uniqueness when present | — |
| Foreign keys | FK-A11-1 `membership_request_id` → `membership_request` (`membership_request_id`)<br>FK-A11-2 `reviewer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A11, AK-A11-1, FK-A11-1, FK-A11-2, NN-A11, DM-A11, LC-A04, LC-A05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | One winning decision per attempt. Retain rejected history without disabling access. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-GOV-001, FR-GOV-002, FR-GOV-003, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `membership_decision_id` | Identifier | Mandatory | Identifies this membership decision across its history. |
| `outcome` | Code | Mandatory | Approval or rejection |
| `decision_time` | Instant | Mandatory | When approval or refusal became effective. |
| `review_reason` | Text | Mandatory | Authorized rationale for approval or refusal. |
| `membership_request_id` | Identifier | Mandatory | Membership decision references Membership request through RA14. |
| `reviewer_actor_id` | Identifier | Mandatory | Membership decision reviewed by Historical actor through RA15. |

### L-A12

**`annual_membership`** · A · Business

Approved membership for one club identity and academic year

| Property | Definition |
| --- | --- |
| Conceptual sources | A12 · RA16, RA17, RA18 |
| Primary key | `annual_membership_id` |
| Alternate candidate keys | membership_decision_id |
| Uniqueness when present | — |
| Foreign keys | FK-A12-1 `membership_decision_id` → `membership_decision` (`membership_decision_id`)<br>FK-A12-2 `membership_identity_id` → `membership_identity` (`membership_identity_id`) |
| Integrity | PK-A12, AK-A12-1, FK-A12-1, FK-A12-2, NN-A12, DM-A12, LC-A04, LC-A05, LC-E01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | After a gap retain the same club number. Begin only at the later of year start and approval. Pending requests confer no rights. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | `standing` |
| Related requirements | FR-FIN-001, FR-GOV-002, FR-GOV-003, FR-GOV-004, FR-GOV-005, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `annual_membership_id` | Identifier | Mandatory | Identifies this annual membership across its history. |
| `effective_from` | Date | Mandatory | First effective day of the approved term. |
| `effective_until` | Date | Mandatory | End of entitlement for this term. |
| `membership_decision_id` | Identifier | Mandatory | Annual membership references Membership decision through RA16. |
| `membership_identity_id` | Identifier | Mandatory | Annual membership references Club membership identity through RA17. |

### L-A13

**`role`** · A · Business

Named responsibility carrying capabilities

| Property | Definition |
| --- | --- |
| Conceptual sources | A13 · — |
| Primary key | `role_designation` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A13, NN-A13, DM-A13, LC-A06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retire definitions without losing historical interpretation. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-GOV-006 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `role_designation` | Code | Mandatory | Identifies this role across its history. |
| `role_name` | Text | Mandatory | Human title of the responsibility. |
| `responsibility` | Text | Mandatory | Duties delegated through this role. |
| `privileged` | Boolean | Mandatory | Whether privileged-account assurance applies. |

### L-A14

**`permission`** · A · Business

Defined capability on a class of operations

| Property | Definition |
| --- | --- |
| Conceptual sources | A14 · — |
| Primary key | `permission_designation` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A14, NN-A14, DM-A14, LC-A06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve the meaning of capabilities used in past decisions. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-GOV-006, FR-SHR-004 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `permission_designation` | Code | Mandatory | Identifies this permission across its history. |
| `capability_name` | Text | Mandatory | Business name of the capability. |
| `permitted_operation` | Text | Mandatory | Action the capability permits. |
| `resource_scope` | Text | Mandatory | Class of records or situations covered. |

### L-A15

**`role_grant`** · A · Business

Dated grant of a role to a person

| Property | Definition |
| --- | --- |
| Conceptual sources | A15 · RA22, RA23, RA25 |
| Primary key | `role_grant_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A15-1 `person_id` → `person` (`person_id`)<br>FK-A15-2 `role_id` → `role` (`role_designation`)<br>FK-A15-3 `grantor_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A15, FK-A15-1, FK-A15-2, FK-A15-3, NN-A15, DM-A15, LC-A06, LC-A07, LC-C02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain issuer and each grant interval including revocation. Presidency follows controlled mandates only. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | `effective_now` |
| Related requirements | FR-COM-002, FR-GOV-006, FR-GOV-007, FR-GOV-009, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `role_grant_id` | Identifier | Mandatory | Identifies this role assignment across its history. |
| `starts_at` | Instant | Mandatory | Start of delegated authority. |
| `ends_at` | Instant | Optional | Scheduled or actual loss of authority. |
| `granted_at` | Instant | Mandatory | When the grant decision was made. |
| `revocation_reason` | Text | Optional | Why the grant was ended early. |
| `person_id` | Identifier | Mandatory | Role assignment references Person through RA22. |
| `role_id` | Code | Mandatory | Role assignment confers Role through RA23. |
| `grantor_actor_id` | Identifier | Mandatory | Role assignment issued by Historical actor through RA25. |
| `revoked_at` | Instant | Optional | Recorded revoked at for role grant. |

### L-A16

**`presidential_mandate`** · A · Business

A configured presidential term for the single club

| Property | Definition |
| --- | --- |
| Conceptual sources | A16 · RA26, RA31 |
| Primary key | `presidential_mandate_id` |
| Alternate candidate keys | role_grant_id |
| Uniqueness when present | installed_by_request_id |
| Foreign keys | FK-A16-1 `role_grant_id` → `role_grant` (`role_grant_id`)<br>FK-A16-2 `installed_by_request_id` → `succession_request` (`succession_request_id`) optional |
| Integrity | PK-A16, AK-A16-1, UK-A16-1, FK-A16-1, FK-A16-2, NN-A16, DM-A16, LC-A06, LC-A07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep terms and actual ends. Suspend authority on lost eligibility. A vacancy confers no authority. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-004, FR-GOV-006, FR-GOV-007, FR-GOV-008, FR-GOV-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `presidential_mandate_id` | Identifier | Mandatory | Identifies this leadership mandate across its history. |
| `term_start` | Instant | Mandatory | Planned beginning of the presidency. |
| `term_end` | Instant | Mandatory | Planned limit of the presidency. |
| `mandate_standing` | Code | Mandatory | Whether scheduled, effective or ended. |
| `actual_end` | Instant | Optional | Observed cessation if different from plan. |
| `role_grant_id` | Identifier | Mandatory | Leadership mandate references Role assignment through RA26. |
| `installed_by_request_id` | Identifier | Optional | Leadership mandate references Succession request through RA31. |

### L-A17

**`succession_request`** · A · Business

An incumbent’s proposal naming an eligible successor and proposed dates

| Property | Definition |
| --- | --- |
| Conceptual sources | A17 · RA27, RA28 |
| Primary key | `succession_request_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A17-1 `outgoing_mandate_id` → `presidential_mandate` (`presidential_mandate_id`)<br>FK-A17-2 `nominee_membership_id` → `membership_identity` (`membership_identity_id`) |
| Integrity | PK-A17, FK-A17-1, FK-A17-2, NN-A17, DM-A17, LC-A07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve checkpoints and failure evidence. Decline, expiry, failed MFA or lost eligibility closes the offer without installing a successor. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-004, FR-GOV-002, FR-GOV-003, FR-GOV-008, FR-GOV-009, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `succession_request_id` | Identifier | Mandatory | Identifies this succession request across its history. |
| `proposed_at` | Instant | Mandatory | When the incumbent made the offer. |
| `proposed_start` | Instant | Mandatory | Requested handover instant. |
| `proposed_end` | Instant | Mandatory | Requested end of the next mandate. |
| `proposal_outcome` | Code | Mandatory | Progress or disposition of this offer. |
| `offer_expires` | Instant | Optional | Last point for responding if policy defines one. |
| `outgoing_mandate_id` | Identifier | Mandatory | Succession request references Leadership mandate through RA27. |
| `nominee_membership_id` | Identifier | Mandatory | Succession request nominates Club membership identity through RA28. |
| `outcome_at` | Instant | Optional | Recorded outcome at for succession request. |
| `closure_evidence` | Evidence | Optional | Recorded closure evidence for succession request. |

### L-A18

**`succession_response`** · A · Business

Explicit candidate response to a succession proposal

| Property | Definition |
| --- | --- |
| Conceptual sources | A18 · RA29, RA30 |
| Primary key | `succession_response_id` |
| Alternate candidate keys | succession_request_id |
| Uniqueness when present | — |
| Foreign keys | FK-A18-1 `succession_request_id` → `succession_request` (`succession_request_id`)<br>FK-A18-2 `responder_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A18, AK-A18-1, FK-A18-1, FK-A18-2, NN-A18, DM-A18, LC-A07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve time, decision and assurance finding even if transfer does not complete. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-GOV-007, FR-GOV-009, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `succession_response_id` | Identifier | Mandatory | Identifies this succession response across its history. |
| `response` | Code | Mandatory | Acceptance or refusal |
| `responded_at` | Instant | Mandatory | When the candidate communicated the decision. |
| `assurance_finding` | Code | Mandatory | Evidence of sufficient assurance without secret material. |
| `succession_request_id` | Identifier | Mandatory | Succession response references Succession request through RA29. |
| `responder_actor_id` | Identifier | Mandatory | Succession response given by Historical actor through RA30. |

### L-A19

**`club_configuration_edition`** · A · Business

Effective approved settings for the single club

| Property | Definition |
| --- | --- |
| Conceptual sources | A19 · RA21 |
| Primary key | `club_configuration_edition_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A19-1 `issuer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-A19, FK-A19-1, NN-A19, DM-A19 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain superseded editions with actor and period. Public wording belongs to D. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-GOV-004, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `club_configuration_edition_id` | Identifier | Mandatory | Identifies this club configuration edition across its history. |
| `club_name` | Text | Mandatory | Authorized name of the single club. |
| `effective_from` | Instant | Mandatory | Beginning of this settings edition. |
| `effective_until` | Instant | Optional | When this edition was superseded. |
| `calendar_policy` | Text | Optional | Approved interpretation of club calendar settings. |
| `issuer_actor_id` | Identifier | Mandatory | Club configuration edition issued by Historical actor through RA21. |

### L-A20

**`calendar_interval`** · A · Business

Named academic term or closure within the annual calendar

| Property | Definition |
| --- | --- |
| Conceptual sources | A20 · RA20 |
| Primary key | `calendar_interval_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-A20-1 `academic_year_id` → `academic_year` (`academic_year_id`) |
| Integrity | PK-A20, FK-A20-1, NN-A20, DM-A20 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain prior effective intervals. Impact on existing bookings remains open. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-EVT-001, FR-FIN-001, FR-GOV-003, FR-GOV-004 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `calendar_interval_id` | Identifier | Mandatory | Identifies this calendar interval across its history. |
| `interval_kind` | Code | Mandatory | Purpose of this period such as term or closure. |
| `label` | Text | Mandatory | Name displayed in the club calendar. |
| `start_date` | Date | Mandatory | First affected calendar day. |
| `end_date` | Date | Mandatory | End of the calendar period. |
| `academic_year_id` | Identifier | Mandatory | Calendar interval references Academic year through RA20. |

### L-A21

**`study_level_edition`** · A · Business

One approved academic level for a period

| Property | Definition |
| --- | --- |
| Conceptual sources | A21 · — |
| Primary key | `study_level_edition_id` |
| Alternate candidate keys | level_code + effective_from |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A21, AK-A21-1, NN-A21, DM-A21, LC-A03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retire values without changing the level seen on earlier attempts. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-GOV-001, FR-ID-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `study_level_edition_id` | Identifier | Mandatory | Identifies one study level. |
| `level_code` | Text | Mandatory | Institution-approved study level. |
| `level_label` | Text | Mandatory | Approved description for this level. |
| `effective_from` | Date | Mandatory | Start of availability. |
| `retired_on` | Date | Optional | End of availability for new claims. |

### L-A22

**`identifier_rule_edition`** · A · Business

Version approved comparison grammar and cross-edition equivalences

| Property | Definition |
| --- | --- |
| Conceptual sources | A04, A05 · — |
| Primary key | `identifier_rule_edition_id` |
| Alternate candidate keys | rule_code + edition |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A22, AK-A22-1, NN-A22, DM-A22, LC-A02, LC-S02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-ID-001, FR-ID-003, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `identifier_rule_edition_id` | Identifier | Mandatory | Stable record identifier. |
| `rule_code` | Code | Mandatory | Recorded rule code for identifier rule edition. |
| `edition` | Code | Mandatory | Recorded edition for identifier rule edition. |
| `confirmed_at` | Instant | Optional | Recorded confirmed at for identifier rule edition. |
| `approved_specification` | Evidence | Mandatory | Recorded approved specification for identifier rule edition. |
| `active_from` | Instant | Mandatory | Recorded active from for identifier rule edition. |
| `active_until` | Instant | Optional | Recorded active until for identifier rule edition. |

### L-A23

**`review_policy_edition`** · A · Business

Pin and configure exact institutional requirements and acceptance wording

| Property | Definition |
| --- | --- |
| Conceptual sources | A05, A10 · — |
| Primary key | `review_policy_edition_id` |
| Alternate candidate keys | purpose + edition |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-A23, AK-A23-1, NN-A23, DM-A23, LC-A03, LC-S02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-GOV-001, FR-GOV-002, FR-GOV-003, FR-ID-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `review_policy_edition_id` | Identifier | Mandatory | Stable record identifier. |
| `purpose` | Code | Mandatory | Recorded purpose for review policy edition. |
| `edition` | Code | Mandatory | Recorded edition for review policy edition. |
| `evidence_rules` | Evidence | Mandatory | Recorded evidence rules for review policy edition. |
| `terms_version` | Text | Optional | Recorded terms version for review policy edition. |
| `terms_text` | Text | Optional | Recorded terms text for review policy edition. |
| `authority_evidence` | Evidence | Mandatory | Recorded authority evidence for review policy edition. |
| `confirmed_at` | Instant | Optional | Recorded confirmed at for review policy edition. |

### L-A24

**`mandate_authority_event`** · A · Business

Preserve eligibility loss, suspension, adjudication and recovery outcomes

| Property | Definition |
| --- | --- |
| Conceptual sources | A16, A17, S02 · — |
| Primary key | `mandate_authority_event_id` |
| Alternate candidate keys | audit_event_id |
| Uniqueness when present | — |
| Foreign keys | FK-A24-1 `mandate_id` → `presidential_mandate` (`presidential_mandate_id`) optional<br>FK-A24-2 `succession_request_id` → `succession_request` (`succession_request_id`) optional<br>FK-A24-3 `audit_event_id` → `audit_event` (`audit_event_id`)<br>FK-A24-4 `approver_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-A24, AK-A24-1, FK-A24-1, FK-A24-2, FK-A24-3, FK-A24-4, NN-A24, DM-A24, LC-A07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-004, FR-GOV-007, FR-GOV-008, FR-GOV-009, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `mandate_authority_event_id` | Identifier | Mandatory | Stable record identifier. |
| `mandate_id` | Identifier | Optional | Recorded mandate id for mandate authority event. |
| `succession_request_id` | Identifier | Optional | Recorded succession request id for mandate authority event. |
| `audit_event_id` | Identifier | Mandatory | Recorded audit event id for mandate authority event. |
| `action` | Code | Mandatory | Recorded action for mandate authority event. |
| `approver_actor_id` | Identifier | Optional | Recorded approver actor id for mandate authority event. |
| `authority_evidence` | Evidence | Optional | Recorded authority evidence for mandate authority event. |

### L-RA09

**`verification_assignment`** · A · Business

Preserve verification request substantiates academic identifier assignment.

| Property | Definition |
| --- | --- |
| Conceptual sources | A05, A04 · RA09 |
| Primary key | `verification_request_id` + `academic_identifier_assignment_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RA09-1 `verification_request_id` → `verification_request` (`verification_request_id`)<br>FK-RA09-2 `academic_identifier_assignment_id` → `academic_identifier_assignment` (`academic_identifier_assignment_id`) |
| Integrity | PK-RA09, FK-RA09-1, FK-RA09-2, NN-RA09, DM-RA09 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Trace assignments to the evidence actually examined, including changes. Apply the confirmed requirements for the purpose and policy edition. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-ID-001, FR-ID-003, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `verification_request_id` | Identifier | Mandatory | Participant A05 in RA09. |
| `academic_identifier_assignment_id` | Identifier | Mandatory | Participant A04 in RA09. |

### L-RA24

**`role_permission`** · A · Business

Preserve role authorizes permission.

| Property | Definition |
| --- | --- |
| Conceptual sources | A13, A14 · RA24 |
| Primary key | `role_designation` + `permission_designation` + `effective_from` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RA24-1 `role_designation` → `role` (`role_designation`)<br>FK-RA24-2 `permission_designation` → `permission` (`permission_designation`) |
| Integrity | PK-RA24, FK-RA24-1, FK-RA24-2, NN-RA24, DM-RA24, LC-A06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | One role can confer several capabilities and roles can share them. Retain the applicable version through audit history. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-GOV-006, FR-SHR-004 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `role_designation` | Code | Mandatory | Participant A13 in RA24. |
| `permission_designation` | Code | Mandatory | Participant A14 in RA24. |
| `effective_from` | Instant | Mandatory | Start of the applicable permission edition. |
| `effective_until` | Instant | Optional | Exclusive end of the permission edition. |

### L-RA35

**`program_edition_label`** · A · Business

Preserve academic program names program in language.

| Property | Definition |
| --- | --- |
| Conceptual sources | A07, S05 · RA35 |
| Primary key | `academic_program_edition_id` + `language_code` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RA35-1 `academic_program_edition_id` → `academic_program_edition` (`academic_program_edition_id`) |
| Integrity | PK-RA35, FK-RA35-1, NN-RA35, DM-RA35, LC-A03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep the approved translated label per program edition and language. Do not require publication in every language. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-GOV-001, FR-ID-003, FR-SHR-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `academic_program_edition_id` | Identifier | Mandatory | Participant A07 in RA35. |
| `language_code` | LanguageCode | Mandatory | Participant S05 in RA35. |
| `translated_program_label` | Text | Mandatory | Approved wording for this program edition and language. |

## B · Events and reservations

### L-B01

**`event`** · B · Business

One club activity from planning to closure

| Property | Definition |
| --- | --- |
| Conceptual sources | B01 · RB01, RB08, RB09, RB29 |
| Primary key | `event_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B01-1 `event_category_id` → `event_category` (`event_category_id`) optional<br>FK-B01-2 `cover_asset_id` → `media_asset` (`media_asset_id`) optional<br>FK-B01-3 `publisher_actor_id` → `historical_actor` (`historical_actor_id`) optional<br>FK-B01-4 `cancellation_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-B01, FK-B01-1, FK-B01-2, FK-B01-3, FK-B01-4, NN-B01, DM-B01, LC-B01, LC-B02, LC-B04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | A copy starts independently in draft. Retain cancellation and publication evidence. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | `registration_availability` |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-EVT-001, FR-EVT-002, FR-EVT-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_id` | Identifier | Mandatory | Identifies this event across its history. |
| `publication_standing` | Code | Mandatory | Release or withdrawal of public presentation. |
| `published_at` | Instant | Optional | When the event was released. |
| `cancelled_at` | Instant | Optional | When the activity was called off. |
| `cancellation_reason` | Text | Optional | Grounds for cancellation. |
| `cancellation_terms_applied` | Text | Optional | Edition or terms governing an event closure. |
| `event_category_id` | Identifier | Optional | Event classified as Event category through RB01. |
| `cover_asset_id` | Identifier | Optional | Event illustrated by Media asset through RB08. |
| `publisher_actor_id` | Identifier | Optional | Event published by Historical actor through RB09. |
| `cancellation_actor_id` | Identifier | Optional | Event cancelled by Historical actor through RB29. |

### L-B02

**`event_category`** · B · Business

Classification for discovering activities

| Property | Definition |
| --- | --- |
| Conceptual sources | B02 · — |
| Primary key | `event_category_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-B02, NN-B02, DM-B02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain past use when a label is retired. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-EVT-001 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_category_id` | Identifier | Mandatory | Identifies this event category across its history. |
| `category_label` | Text | Mandatory | Discovery label used in the event catalog. |
| `retired_on` | Date | Optional | End of availability for new events. |

### L-B03

**`event_translation`** · B · Business

Event presentation in one language

| Property | Definition |
| --- | --- |
| Conceptual sources | B03 · RB02, RB03 |
| Primary key | `event_translation_id` |
| Alternate candidate keys | event_id + language_code + wording_version |
| Uniqueness when present | — |
| Foreign keys | FK-B03-1 `event_id` → `event` (`event_id`) |
| Integrity | PK-B03, AK-B03-1, FK-B03-1, NN-B03, DM-B03, LC-B01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep the wording applicable to a published offer. Never expose an unpublished variant. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-EVT-001, FR-EVT-002, FR-EVT-009, FR-SHR-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_translation_id` | Identifier | Mandatory | Identifies this event translation across its history. |
| `title` | Text | Mandatory | Event name in this language. |
| `description` | Text | Optional | Localized detail for attendees. |
| `presentation_standing` | Code | Mandatory | Whether this wording is eligible for display. |
| `event_id` | Identifier | Mandatory | Event translation references Event through RB02. |
| `language_code` | LanguageCode | Mandatory | Event translation localized in Language through RB03. |
| `wording_version` | Ordinal | Mandatory | Positive immutable edition number within the event and language. |

### L-B04

**`event_schedule`** · B · Business

One dated plan for activity times and booking cutoffs

| Property | Definition |
| --- | --- |
| Conceptual sources | B04 · RB04 |
| Primary key | `event_schedule_id` |
| Alternate candidate keys | event_id + effective_from |
| Uniqueness when present | — |
| Foreign keys | FK-B04-1 `event_id` → `event` (`event_id`) |
| Integrity | PK-B04, AK-B04-1, FK-B04-1, NN-B04, DM-B04, LC-B01, LC-B03, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve versions used by reservations, reminders and cancellation decisions. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-007, FR-EVT-001, FR-EVT-002, FR-EVT-006, FR-EVT-007, FR-EVT-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_schedule_id` | Identifier | Mandatory | Identifies this event schedule across its history. |
| `effective_from` | Instant | Mandatory | When this version became applicable. |
| `start` | Instant | Mandatory | Planned start of the activity. |
| `finish` | Instant | Mandatory | Planned end of the activity. |
| `location` | Text | Mandatory | Venue or gathering point. |
| `registration_opens` | Instant | Optional | First admission request time. |
| `registration_closes` | Instant | Mandatory | Booking cutoff. |
| `cancellation_cutoff` | Instant | Mandatory | Boundary before which the participant may cancel. |
| `payment_deadline_rule` | Text | Optional | How to determine a paid hold’s due instant. |
| `latest_admissible_payment` | Instant | Optional | Absolute cap for a paid promotion. |
| `promotion_window` | Duration | Optional | Payment interval offered on promotion. |
| `event_id` | Identifier | Mandatory | Event schedule references Event through RB04. |

### L-B05

**`itinerary_item`** · B · Business

One ordered stage of an event plan

| Property | Definition |
| --- | --- |
| Conceptual sources | B05 · RB05 |
| Primary key | `itinerary_item_id` |
| Alternate candidate keys | event_schedule_id + position |
| Uniqueness when present | — |
| Foreign keys | FK-B05-1 `event_schedule_id` → `event_schedule` (`event_schedule_id`) |
| Integrity | PK-B05, AK-B05-1, FK-B05-1, NN-B05, DM-B05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain original ordering for a superseded plan. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-007, FR-EVT-001, FR-EVT-006, FR-EVT-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `itinerary_item_id` | Identifier | Mandatory | Identifies this itinerary item across its history. |
| `position` | Ordinal | Mandatory | Order among planned stops. |
| `stage_description` | Text | Mandatory | What takes place at this stage. |
| `meeting_place` | Text | Optional | Where participants meet. |
| `planned_time` | Instant | Optional | Planned occurrence of this stop. |
| `event_schedule_id` | Identifier | Mandatory | Itinerary item references Event schedule through RB05. |

### L-B06

**`admission_policy`** · B · Business

Effective terms controlling an event offer

| Property | Definition |
| --- | --- |
| Conceptual sources | B06 · RB06 |
| Primary key | `admission_policy_id` |
| Alternate candidate keys | event_id + effective_from |
| Uniqueness when present | — |
| Foreign keys | FK-B06-1 `event_id` → `event` (`event_id`) |
| Integrity | PK-B06, AK-B06-1, FK-B06-1, NN-B06, DM-B06, LC-B01, LC-B02, LC-B04, LC-E08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep applicable editions. Changes cannot silently rewrite accepted quotes or remove occupied seats. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | `remaining_seats` |
| Related requirements | FR-EVT-001, FR-EVT-002, FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-009, FR-EVT-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `admission_policy_id` | Identifier | Mandatory | Identifies this admission policy across its history. |
| `effective_from` | Instant | Mandatory | Start of applicability of these terms. |
| `eligibility` | Code | Mandatory | Verified student, active member or active member with satisfied dues |
| `capacity_mode` | Code | Mandatory | Finite or unlimited |
| `seat_limit` | Ordinal | Optional | Positive for finite capacity only |
| `waiting_enabled` | Boolean | Mandatory | Whether eligible students may queue when full. |
| `price` | Money | Mandatory | Zero for free events |
| `certificate_enabled` | Boolean | Mandatory | Whether confirmed attendees may obtain proof. |
| `cancellation_terms` | Text | Optional | Published conditions and approved deductions governing the offer. |
| `reentry_permitted` | Boolean | Mandatory | Whether a former claimant may rejoin an open queue. |
| `event_id` | Identifier | Mandatory | Admission policy references Event through RB06. |

### L-B07

**`event_requirement`** · B · Business

An individual participation instruction or prerequisite

| Property | Definition |
| --- | --- |
| Conceptual sources | B07 · RB07 |
| Primary key | `event_requirement_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B07-1 `admission_policy_id` → `admission_policy` (`admission_policy_id`) |
| Integrity | PK-B07, FK-B07-1, NN-B07, DM-B07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve the requirements presented with each offer. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-EVT-001, FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_requirement_id` | Identifier | Mandatory | Identifies this event requirement across its history. |
| `instruction` | Text | Mandatory | What a participant is asked to observe or provide. |
| `requirement_kind` | Code | Mandatory | Nature of the instruction or condition. |
| `admission_policy_id` | Identifier | Mandatory | Event requirement references Admission policy through RB07. |

### L-B08

**`event_registration`** · B · Business

An individual student’s attempt to secure one event place

| Property | Definition |
| --- | --- |
| Conceptual sources | B08 · RB10, RB11, RB12, RB13, RB14, RB15, RB30 |
| Primary key | `event_registration_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B08-1 `event_id` → `event` (`event_id`)<br>FK-B08-2 `admission_policy_id` → `admission_policy` (`admission_policy_id`)<br>FK-B08-3 `event_schedule_id` → `event_schedule` (`event_schedule_id`)<br>FK-B08-4 `student_identity_id` → `student_identity` (`student_identity_id`)<br>FK-B08-5 `annual_membership_id` → `annual_membership` (`annual_membership_id`) optional<br>FK-B08-6 `cancellation_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-B08, FK-B08-1, FK-B08-2, FK-B08-3, FK-B08-4, FK-B08-5, FK-B08-6, NN-B08, DM-B08, LC-B01, LC-B02, LC-B03, LC-B04, LC-B05, LC-C02, LC-C04, LC-E01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve attempts and decisions. Never count queued, expired or cancelled attempts as active seats. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-COM-007, FR-EVT-001, FR-EVT-002, FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-EVT-013, FR-FIN-001, FR-GOV-002, FR-GOV-003, FR-GOV-005, FR-GOV-006, FR-GOV-007, FR-ID-001, FR-ID-003, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_registration_id` | Identifier | Mandatory | Identifies this registration across its history. |
| `requested_at` | Instant | Mandatory | When the individual applied for a place. |
| `registration_standing` | Code | Mandatory | Current outcome of this participation attempt. |
| `eligibility_finding` | Code | Mandatory | Result of checking the required admission facts. |
| `confirmed_at` | Instant | Optional | When the participant gained confirmation. |
| `cancelled_at` | Instant | Optional | When the booking ended by cancellation. |
| `cancellation_basis` | Text | Optional | Authority or cause for that cancellation. |
| `event_id` | Identifier | Mandatory | Registration requests place Event through RB11. |
| `admission_policy_id` | Identifier | Mandatory | Registration evaluated under Admission policy through RB12. |
| `event_schedule_id` | Identifier | Mandatory | Registration uses schedule Event schedule through RB13. |
| `student_identity_id` | Identifier | Mandatory | Registration qualifies through Student identity through RB14. |
| `annual_membership_id` | Identifier | Optional | Registration relies on Annual membership through RB15. |
| `cancellation_actor_id` | Identifier | Optional | Registration withdrawn by Historical actor through RB30. |

### L-B09

**`seat_reservation`** · B · Business

Capacity claimed for an admitted or temporarily held registration

| Property | Definition |
| --- | --- |
| Conceptual sources | B09 · RB16, RB18 |
| Primary key | `seat_reservation_id` |
| Alternate candidate keys | event_registration_id |
| Uniqueness when present | promoted_waitlist_entry_id |
| Foreign keys | FK-B09-1 `event_registration_id` → `event_registration` (`event_registration_id`)<br>FK-B09-2 `promoted_waitlist_entry_id` → `waitlist_entry` (`waitlist_entry_id`) optional |
| Integrity | PK-B09, AK-B09-1, UK-B09-1, FK-B09-1, FK-B09-2, NN-B09, DM-B09, LC-B02, LC-B03, LC-B04, LC-E01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep the quote, deadline and release basis. Completion at the deadline expires the claim. A promoted paid hold needs a positive capped interval. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | `consumes_capacity` |
| Related requirements | FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `seat_reservation_id` | Identifier | Mandatory | Identifies this seat reservation across its history. |
| `allocated_at` | Instant | Mandatory | When capacity was first consumed. |
| `quoted_amount` | Money | Mandatory | Agreed amount when the place was offered. |
| `payment_due` | Instant | Optional | Exclusive cutoff for this specific paid hold. |
| `released_at` | Instant | Optional | When the claim stopped consuming capacity. |
| `release_basis` | Code | Optional | Why the place was freed. |
| `event_registration_id` | Identifier | Mandatory | Seat reservation references Registration through RB16. |
| `promoted_waitlist_entry_id` | Identifier | Optional | Seat reservation references Waiting entry through RB18. |

### L-B10

**`waitlist_entry`** · B · Business

A dated place in the event’s queue

| Property | Definition |
| --- | --- |
| Conceptual sources | B10 · RB17 |
| Primary key | `waitlist_entry_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B10-1 `event_registration_id` → `event_registration` (`event_registration_id`) |
| Integrity | PK-B10, FK-B10-1, NN-B10, DM-B10, LC-B02, LC-B03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep stable order across skips. Permitted reentry goes to the tail. Stop promotion on whole-event cancellation. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `waitlist_entry_id` | Identifier | Mandatory | Identifies this waiting entry across its history. |
| `joined_at` | Instant | Mandatory | When the student entered the queue. |
| `arrival_order` | Ordinal | Mandatory | Durable relative priority at admission. |
| `queue_standing` | Code | Mandatory | Whether still waiting, promoted or withdrawn. |
| `last_eligibility_finding` | Code | Optional | Outcome of the latest qualification check. |
| `promoted_at` | Instant | Optional | When the waiter obtained a seat. |
| `event_registration_id` | Identifier | Mandatory | Waiting entry references Registration through RB17. |
| `left_at` | Instant | Optional | Recorded left at for waitlist entry. |

### L-B11

**`ticket`** · B · Business

A unique event admission entitlement for a confirmation

| Property | Definition |
| --- | --- |
| Conceptual sources | B11 · RB19 |
| Primary key | `ticket_id` |
| Alternate candidate keys | credential_reference |
| Uniqueness when present | — |
| Foreign keys | FK-B11-1 `event_registration_id` → `event_registration` (`event_registration_id`) |
| Integrity | PK-B11, AK-B11-1, FK-B11-1, NN-B11, DM-B11, LC-B04, LC-B05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep issue and invalidation history. At most one valid ticket per registration and no reuse after admission. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | `validity` |
| Related requirements | FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-EVT-011 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `ticket_id` | Identifier | Mandatory | Identifies this ticket across its history. |
| `issued_at` | Instant | Mandatory | When the credential was made available. |
| `invalidated_at` | Instant | Optional | When it lost authorization before use. |
| `redeemed_at` | Instant | Optional | When the admission right was consumed. |
| `event_registration_id` | Identifier | Mandatory | Ticket references Registration through RB19. |
| `credential_reference` | OpaqueReference | Mandatory | Recorded credential reference for ticket. |

### L-B12

**`attendance_record`** · B · Business

Original observation of attendance for a registration

| Property | Definition |
| --- | --- |
| Conceptual sources | B12 · RB20, RB21, RB22 |
| Primary key | `attendance_record_id` |
| Alternate candidate keys | event_registration_id |
| Uniqueness when present | redeemed_ticket_id |
| Foreign keys | FK-B12-1 `event_registration_id` → `event_registration` (`event_registration_id`)<br>FK-B12-2 `redeemed_ticket_id` → `ticket` (`ticket_id`) optional<br>FK-B12-3 `observer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-B12, AK-B12-1, UK-B12-1, FK-B12-1, FK-B12-2, FK-B12-3, NN-B12, DM-B12, LC-B05, LC-B06, LC-B07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve original operator, time and method. Corrections never create another admission. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | `current_attendance` |
| Related requirements | FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-EVT-011, FR-EVT-012, FR-EVT-013, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `attendance_record_id` | Identifier | Mandatory | Identifies this attendance record across its history. |
| `observed_at` | Instant | Mandatory | When presence was first recorded. |
| `method` | Code | Mandatory | QR or manual |
| `manual_reason` | Text | Optional | Why the fallback was needed. |
| `original_finding` | Code | Mandatory | Observation before any amendment. |
| `event_registration_id` | Identifier | Mandatory | Attendance record references Registration through RB20. |
| `redeemed_ticket_id` | Identifier | Optional | Attendance record references Ticket through RB21. |
| `observer_actor_id` | Identifier | Mandatory | Attendance record observed by Historical actor through RB22. |

### L-B13

**`attendance_correction`** · B · Business

A reasoned subsequent change to the attendance finding

| Property | Definition |
| --- | --- |
| Conceptual sources | B13 · RB23, RB24 |
| Primary key | `attendance_correction_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B13-1 `attendance_record_id` → `attendance_record` (`attendance_record_id`)<br>FK-B13-2 `correcting_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-B13, FK-B13-1, FK-B13-2, NN-B13, DM-B13, LC-B05, LC-B06, LC-B07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain each authorized amendment and the unmodified original. Authority remains open. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-EVT-011, FR-EVT-012, FR-EVT-013, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `attendance_correction_id` | Identifier | Mandatory | Identifies this attendance correction across its history. |
| `recorded_at` | Instant | Mandatory | When the correction was accepted. |
| `revised_finding` | Code | Mandatory | Replacement attendance determination. |
| `reason` | Text | Mandatory | Justification for changing the observation. |
| `attendance_record_id` | Identifier | Mandatory | Attendance correction references Attendance record through RB23. |
| `correcting_actor_id` | Identifier | Mandatory | Attendance correction corrected by Historical actor through RB24. |

### L-B14

**`event_feedback`** · B · Business

Optional evaluation by a confirmed attendee

| Property | Definition |
| --- | --- |
| Conceptual sources | B14 · RB28 |
| Primary key | `event_feedback_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B14-1 `event_id` → `event` (`event_id`) |
| Integrity | PK-B14, FK-B14-1, NN-B14, DM-B14, LC-B06, LC-B08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Prefer detached content without a persistent author link. Limit correlation via text and time. Editing and justified retention remain subject to Q21. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-EVT-001, FR-EVT-002, FR-EVT-009, FR-EVT-012 |
| Provisional constraints | LC-B08 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_feedback_id` | Identifier | Mandatory | Identifies this event feedback across its history. |
| `submitted_at` | Instant | Optional | Restricted time only if justified after correlation review. |
| `rating` | Ordinal | Optional | Evaluation on an agreed scale. |
| `recommendation` | Boolean | Optional | Whether the participant recommends the activity. |
| `comment` | Text | Optional | Optional written response. |
| `event_id` | Identifier | Mandatory | Event feedback evaluates event Event through RB28. |

### L-B15

**`event_certificate`** · B · Business

Issued evidence of attendance at a certificate-enabled event

| Property | Definition |
| --- | --- |
| Conceptual sources | B15 · RB26, RB27, RB31 |
| Primary key | `event_certificate_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B15-1 `attendance_record_id` → `attendance_record` (`attendance_record_id`)<br>FK-B15-2 `rendition_asset_id` → `media_asset` (`media_asset_id`) optional<br>FK-B15-3 `replaced_certificate_id` → `event_certificate` (`event_certificate_id`) optional |
| Integrity | PK-B15, FK-B15-1, FK-B15-2, FK-B15-3, NN-B15, DM-B15, LC-B07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain issue, suspension, revocation and replacement evidence. Permit only one effective proof per attendance. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-EVT-011, FR-EVT-012, FR-EVT-013, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_certificate_id` | Identifier | Mandatory | Identifies this event certificate across its history. |
| `issued_at` | Instant | Mandatory | When proof was produced. |
| `issue_standing` | Code | Mandatory | Whether the issued proof remains recognized. |
| `revoked_at` | Instant | Optional | When proof was withdrawn if authorized. |
| `issue_basis` | Text | Mandatory | Authority and supporting finding at issue or replacement. |
| `attendance_record_id` | Identifier | Mandatory | Event certificate references Attendance record through RB26. |
| `rendition_asset_id` | Identifier | Optional | Event certificate represented by Media asset through RB27. |
| `replaced_certificate_id` | Identifier | Optional | Event certificate replaces proof Event certificate through RB31. |

### L-B16

**`feedback_eligibility_use`** · B · Business

Consumption of the one feedback opportunity for an attendance

| Property | Definition |
| --- | --- |
| Conceptual sources | B16 · RB25 |
| Primary key | `feedback_eligibility_use_id` |
| Alternate candidate keys | attendance_record_id |
| Uniqueness when present | — |
| Foreign keys | FK-B16-1 `attendance_record_id` → `attendance_record` (`attendance_record_id`) |
| Integrity | PK-B16, AK-B16-1, FK-B16-1, NN-B16, DM-B16, LC-B06, LC-B08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Uniqueness records consumption even during a later attendance dispute. No author or response reference may cross into feedback content. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-EVT-011, FR-EVT-012, FR-EVT-013 |
| Provisional constraints | LC-B08 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `feedback_eligibility_use_id` | Identifier | Mandatory | Identifies one feedback eligibility use. |
| `eligibility_finding` | Code | Mandatory | Confirmed attendance checked for this single use. |
| `attendance_record_id` | Identifier | Mandatory | Feedback eligibility use references Attendance record through RB25. |

### L-B17

**`event_publication`** · B · Business

Pin released schedule, terms and wording. Resolve the event through the schedule and require the policy to match.

| Property | Definition |
| --- | --- |
| Conceptual sources | B01, B03, B04, B06 · — |
| Primary key | `event_publication_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B17-1 `event_schedule_id` → `event_schedule` (`event_schedule_id`)<br>FK-B17-2 `admission_policy_id` → `admission_policy` (`admission_policy_id`)<br>FK-B17-3 `publisher_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-B17, FK-B17-1, FK-B17-2, FK-B17-3, NN-B17, DM-B17, LC-B01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-COM-007, FR-EVT-001, FR-EVT-002, FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-006, FR-EVT-007, FR-EVT-009, FR-EVT-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_publication_id` | Identifier | Mandatory | Stable record identifier. |
| `event_schedule_id` | Identifier | Mandatory | Recorded event schedule id for event publication. |
| `admission_policy_id` | Identifier | Mandatory | Recorded admission policy id for event publication. |
| `publisher_actor_id` | Identifier | Mandatory | Recorded publisher actor id for event publication. |
| `released_at` | Instant | Mandatory | Recorded released at for event publication. |
| `superseded_at` | Instant | Optional | Recorded superseded at for event publication. |

### L-B18

**`event_publication_wording`** · B · Business

Reproduce exact published text for each released language

| Property | Definition |
| --- | --- |
| Conceptual sources | B01, B03 · — |
| Primary key | `event_publication_id` + `event_translation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B18-1 `event_publication_id` → `event_publication` (`event_publication_id`)<br>FK-B18-2 `event_translation_id` → `event_translation` (`event_translation_id`) |
| Integrity | PK-B18, FK-B18-1, FK-B18-2, NN-B18, DM-B18, LC-B01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_publication_id` | Identifier | Mandatory | Recorded event publication id for event publication wording. |
| `event_translation_id` | Identifier | Mandatory | Recorded event translation id for event publication wording. |

### L-B19

**`certificate_status_event`** · B · Business

Preserve repeated suspension, clearance or revocation decisions

| Property | Definition |
| --- | --- |
| Conceptual sources | B15, B13 · — |
| Primary key | `certificate_status_event_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-B19-1 `event_certificate_id` → `event_certificate` (`event_certificate_id`)<br>FK-B19-2 `attendance_correction_id` → `attendance_correction` (`attendance_correction_id`) optional<br>FK-B19-3 `decider_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-B19, FK-B19-1, FK-B19-2, FK-B19-3, NN-B19, DM-B19, LC-B07, LC-B08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-011, FR-EVT-013 |
| Provisional constraints | LC-B08 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `certificate_status_event_id` | Identifier | Mandatory | Stable record identifier. |
| `event_certificate_id` | Identifier | Mandatory | Recorded event certificate id for certificate status event. |
| `attendance_correction_id` | Identifier | Optional | Recorded attendance correction id for certificate status event. |
| `decider_actor_id` | Identifier | Mandatory | Recorded decider actor id for certificate status event. |
| `occurred_at` | Instant | Mandatory | Recorded occurred at for certificate status event. |
| `outcome` | Code | Mandatory | Recorded outcome for certificate status event. |
| `reason` | Evidence | Mandatory | Recorded reason for certificate status event. |

## C · Communication

### L-C01

**`announcement`** · C · Business

A communication with its own editorial identity

| Property | Definition |
| --- | --- |
| Conceptual sources | C01 · — |
| Primary key | `announcement_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-C01, NN-C01, DM-C01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Copies begin as drafts without carrying audience snapshots or read history. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-001, FR-COM-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_id` | Identifier | Mandatory | Identifies this announcement across its history. |
| `created_at` | Instant | Mandatory | When the communication was first drafted. |
| `editorial_title` | Text | Mandatory | Editorial name distinguishing this item. |

### L-C02

**`announcement_edition`** · C · Business

One version offered for immediate or scheduled publication

| Property | Definition |
| --- | --- |
| Conceptual sources | C02 · RC01, RC08 |
| Primary key | `announcement_edition_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-C02-1 `announcement_id` → `announcement` (`announcement_id`)<br>FK-C02-2 `published_by_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-C02, FK-C02-1, FK-C02-2, NN-C02, DM-C02, LC-C01, LC-C02, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Pin publication to a version. Keep archived and superseded editions distinct. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-001, FR-COM-002, FR-COM-003, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_edition_id` | Identifier | Mandatory | Identifies this announcement edition across its history. |
| `release_stage` | Code | Mandatory | Draft, scheduled, published or archived status. |
| `scheduled_for` | Instant | Optional | Intended publication instant. |
| `published_at` | Instant | Optional | Actual release and audience evaluation time. |
| `archived_at` | Instant | Optional | End of active presentation. |
| `pinned` | Boolean | Mandatory | Whether to give the release prominence. |
| `announcement_id` | Identifier | Mandatory | Announcement edition references Announcement through RC01. |
| `published_by_actor_id` | Identifier | Optional | Announcement edition released by Historical actor through RC08. |

### L-C03

**`announcement_translation`** · C · Business

Localized wording of an announcement edition

| Property | Definition |
| --- | --- |
| Conceptual sources | C03 · RC02, RC03 |
| Primary key | `announcement_translation_id` |
| Alternate candidate keys | announcement_edition_id + language_code |
| Uniqueness when present | — |
| Foreign keys | FK-C03-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`) |
| Integrity | PK-C03, AK-C03-1, FK-C03-1, NN-C03, DM-C03, LC-C01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve the published variant. Use authorized fallback only. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-COM-001, FR-COM-002, FR-COM-003, FR-SHR-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_translation_id` | Identifier | Mandatory | Identifies this announcement translation across its history. |
| `subject` | Text | Mandatory | Localized announcement headline. |
| `message` | Text | Mandatory | Wording delivered to the eligible reader. |
| `announcement_edition_id` | Identifier | Mandatory | Announcement translation references Announcement edition through RC02. |
| `language_code` | LanguageCode | Mandatory | Announcement translation uses language Language through RC03. |

### L-C04

**`audience_criterion`** · C · Business

Target criterion for one edition

| Property | Definition |
| --- | --- |
| Conceptual sources | C04 · RC04 |
| Primary key | `audience_criterion_id` |
| Alternate candidate keys | announcement_edition_id + criterion_order |
| Uniqueness when present | — |
| Foreign keys | FK-C04-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`) |
| Integrity | PK-C04, AK-C04-1, FK-C04-1, NN-C04, DM-C04, LC-C02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Combine valid criteria by union. Preserve all original matches for each identified recipient. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-001, FR-COM-002, FR-COM-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `audience_criterion_id` | Identifier | Mandatory | Identifies this audience selection across its history. |
| `audience_kind` | Code | Mandatory | Public, verified students, active members, selected roles or event participants |
| `announcement_edition_id` | Identifier | Mandatory | Audience selection references Announcement edition through RC04. |
| `criterion_order` | Ordinal | Mandatory | Recorded criterion order for audience criterion. |

### L-C05

**`recipient_snapshot`** · C · Business

One identified recipient selected for an edition at publication

| Property | Definition |
| --- | --- |
| Conceptual sources | C05 · RC09, RC10 |
| Primary key | `recipient_snapshot_id` |
| Alternate candidate keys | announcement_edition_id + person_id |
| Uniqueness when present | — |
| Foreign keys | FK-C05-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`)<br>FK-C05-2 `person_id` → `person` (`person_id`) |
| Integrity | PK-C05, AK-C05-1, FK-C05-1, FK-C05-2, NN-C05, DM-C05, LC-C02, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Freeze at actual publication. Restricted access requires a current match to an original ground. Requalification is possible. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-COM-001, FR-COM-002, FR-COM-003, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `recipient_snapshot_id` | Identifier | Mandatory | Identifies this recipient snapshot across its history. |
| `captured_at` | Instant | Mandatory | When inclusion was established. |
| `selection_basis` | Text | Mandatory | Why this person matched the released audience. |
| `announcement_edition_id` | Identifier | Mandatory | Recipient snapshot references Announcement edition through RC09. |
| `person_id` | Identifier | Mandatory | Recipient snapshot identifies Person through RC10. |

### L-C06

**`announcement_read`** · C · Business

Personal reading status for one accessible release

| Property | Definition |
| --- | --- |
| Conceptual sources | C06 · RC14, RC15 |
| Primary key | `announcement_read_id` |
| Alternate candidate keys | announcement_edition_id + person_id |
| Uniqueness when present | — |
| Foreign keys | FK-C06-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`)<br>FK-C06-2 `person_id` → `person` (`person_id`) |
| Integrity | PK-C06, AK-C06-1, FK-C06-1, FK-C06-2, NN-C06, DM-C06, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep changes scoped to the reader and edition. Anonymous viewing requires no account. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-COM-001, FR-COM-002, FR-COM-003, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_read_id` | Identifier | Mandatory | Identifies this announcement reading across its history. |
| `read` | Boolean | Mandatory | Reader’s individual acknowledgment state. |
| `changed_at` | Instant | Mandatory | Last change of that reading state. |
| `announcement_edition_id` | Identifier | Mandatory | Announcement reading tracks edition Announcement edition through RC14. |
| `person_id` | Identifier | Mandatory | Announcement reading read by Person through RC15. |

### L-C07

**`notification`** · C · Business

An individual notice about a committed outcome

| Property | Definition |
| --- | --- |
| Conceptual sources | C07 · RC16, RC17, RC18, RC25, RC26, RC27, RC28, RC29, RC30, RC31, RC32, RC33, RC34 |
| Primary key | `notification_id` |
| Alternate candidate keys | person_id + template_edition_id + outcome_occurrence |
| Uniqueness when present | reminder_occurrence_id |
| Foreign keys | FK-C07-1 `recipient_snapshot_id` → `recipient_snapshot` (`recipient_snapshot_id`) optional<br>FK-C07-2 `person_id` → `person` (`person_id`)<br>FK-C07-3 `template_edition_id` → `notification_template_edition` (`notification_template_edition_id`)<br>FK-C07-4 `reminder_occurrence_id` → `reminder_occurrence` (`reminder_occurrence_id`) optional<br>FK-C07-5 `verification_decision_id` → `verification_decision` (`verification_decision_id`) optional<br>FK-C07-6 `membership_decision_id` → `membership_decision` (`membership_decision_id`) optional<br>FK-C07-7 `payment_verification_id` → `payment_verification` (`payment_verification_id`) optional<br>FK-C07-8 `waiver_decision_id` → `waiver_decision` (`waiver_decision_id`) optional<br>FK-C07-9 `event_registration_id` → `event_registration` (`event_registration_id`) optional<br>FK-C07-10 `seat_reservation_id` → `seat_reservation` (`seat_reservation_id`) optional<br>FK-C07-11 `waitlist_entry_id` → `waitlist_entry` (`waitlist_entry_id`) optional<br>FK-C07-12 `refund_review_id` → `refund_review` (`refund_review_id`) optional |
| Integrity | PK-C07, AK-C07-1, UK-C07-1, FK-C07-1, FK-C07-2, FK-C07-3, FK-C07-4, FK-C07-5, FK-C07-6, FK-C07-7, FK-C07-8, FK-C07-9, FK-C07-10, FK-C07-11, FK-C07-12, NN-C07, DM-C07, LC-C01, LC-C03, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep occurrence and presentation history. Never replay the source action through a notice. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-COM-002, FR-COM-003, FR-COM-004, FR-COM-005, FR-COM-006, FR-COM-007, FR-EVT-003, FR-EVT-004, FR-EVT-005, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-FIN-003, FR-FIN-006, FR-FIN-010, FR-FIN-011, FR-FIN-018, FR-GOV-002, FR-GOV-003, FR-GOV-006, FR-ID-001, FR-ID-003, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `notification_id` | Identifier | Mandatory | Identifies this notification across its history. |
| `created_at` | Instant | Mandatory | When the personal notice arose. |
| `outcome_description` | Text | Mandatory | Minimal account of the committed occurrence. |
| `read` | Boolean | Mandatory | Recipient’s inbox reading state. |
| `read_changed_at` | Instant | Optional | When acknowledgment last changed. |
| `recipient_snapshot_id` | Identifier | Optional | Notification announces to Recipient snapshot through RC16. |
| `person_id` | Identifier | Mandatory | Notification addresses Person through RC17. |
| `template_edition_id` | Identifier | Mandatory | Notification uses template Notification template through RC18. |
| `reminder_occurrence_id` | Identifier | Optional | Notification references Scheduled reminder through RC25. |
| `language_code` | LanguageCode | Mandatory | Notification written in Language through RC26. |
| `verification_decision_id` | Identifier | Optional | Notification reports verification Verification decision through RC27. |
| `membership_decision_id` | Identifier | Optional | Notification reports membership Membership decision through RC28. |
| `payment_verification_id` | Identifier | Optional | Notification reports payment Payment verification through RC29. |
| `waiver_decision_id` | Identifier | Optional | Notification reports waiver Waiver decision through RC30. |
| `event_registration_id` | Identifier | Optional | Notification reports booking Registration through RC31. |
| `seat_reservation_id` | Identifier | Optional | Notification reports expiry Seat reservation through RC32. |
| `waitlist_entry_id` | Identifier | Optional | Notification reports promotion Waiting entry through RC33. |
| `refund_review_id` | Identifier | Optional | Notification reports review Refund review through RC34. |
| `outcome_occurrence` | OpaqueReference | Mandatory | Stable occurrence marker scoped to the committed source outcome. Reuse the marker on retry. Treat it as opaque and authorize the typed source independently. |

### L-C08

**`notification_preference`** · C · Business

A person’s channel choice for an optional notice class

| Property | Definition |
| --- | --- |
| Conceptual sources | C08 · RC19, RC20 |
| Primary key | `notification_preference_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-C08-1 `person_id` → `person` (`person_id`)<br>FK-C08-2 `template_edition_id` → `notification_template_edition` (`notification_template_edition_id`) |
| Integrity | PK-C08, FK-C08-1, FK-C08-2, NN-C08, DM-C08, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Recheck at dispatch. A preference change cannot alter past delivery outcomes. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-COM-004, FR-COM-006, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `notification_preference_id` | Identifier | Mandatory | Identifies this notification preference across its history. |
| `channel` | Code | Mandatory | Email or in-app |
| `optional_delivery_enabled` | Boolean | Mandatory | Whether the optional route may be used. |
| `changed_at` | Instant | Mandatory | When this choice was made. |
| `person_id` | Identifier | Mandatory | Notification preference chosen by Person through RC19. |
| `template_edition_id` | Identifier | Mandatory | Notification preference governs Notification template through RC20. |

### L-C09

**`notification_template_edition`** · C · Business

Versioned communication purpose and wording

| Property | Definition |
| --- | --- |
| Conceptual sources | C09 · — |
| Primary key | `notification_template_edition_id` |
| Alternate candidate keys | purpose + effective_from |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-C09, AK-C09-1, NN-C09, DM-C09, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain the version used. Essential account and registration notices remain protected. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-004, FR-COM-006 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `notification_template_edition_id` | Identifier | Mandatory | Identifies this notification template across its history. |
| `purpose` | Text | Mandatory | Business reason for the notice. |
| `essential` | Boolean | Mandatory | Whether ordinary opt-out is forbidden. |
| `effective_from` | Instant | Mandatory | Start of this classification and wording. |
| `wording_guidance` | Text | Mandatory | Approved message pattern without recipient data. |

### L-C10

**`notification_delivery`** · C · Business

Business outcome for one notice and channel

| Property | Definition |
| --- | --- |
| Conceptual sources | C10 · RC21 |
| Primary key | `notification_delivery_id` |
| Alternate candidate keys | notification_id + channel |
| Uniqueness when present | — |
| Foreign keys | FK-C10-1 `notification_id` → `notification` (`notification_id`) |
| Integrity | PK-C10, AK-C10-1, FK-C10-1, NN-C10, DM-C10, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Track the logical dispatch and uncertain or failed outcomes. Technical attempts are separate. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | — |
| Related requirements | FR-COM-004, FR-COM-005, FR-COM-006 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `notification_delivery_id` | Identifier | Mandatory | Identifies this notification delivery across its history. |
| `channel` | Code | Mandatory | In-app or email |
| `delivery_outcome` | Code | Mandatory | Current known distribution result. |
| `submitted_at` | Instant | Optional | When dispatch was attempted. |
| `outcome_time` | Instant | Optional | When the result became known. |
| `notification_id` | Identifier | Mandatory | Notification delivery references Notification through RC21. |

### L-C11

**`reminder_rule`** · C · Business

An offset chosen for a scheduled event

| Property | Definition |
| --- | --- |
| Conceptual sources | C11 · RC22 |
| Primary key | `reminder_rule_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-C11-1 `event_schedule_id` → `event_schedule` (`event_schedule_id`) |
| Integrity | PK-C11, FK-C11-1, NN-C11, DM-C11, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep applicable rule when schedules change. Default offsets are 24 hours and 1 hour. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-COM-007, FR-EVT-001, FR-EVT-006, FR-EVT-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `reminder_rule_id` | Identifier | Mandatory | Identifies this reminder rule across its history. |
| `advance_interval` | Duration | Mandatory | How long before the event to remind participants. |
| `enabled` | Boolean | Mandatory | Whether the offset currently applies. |
| `event_schedule_id` | Identifier | Mandatory | Reminder rule references Event schedule through RC22. |

### L-C12

**`reminder_occurrence`** · C · Business

One intended reminder for a participant under a rule

| Property | Definition |
| --- | --- |
| Conceptual sources | C12 · RC23, RC24 |
| Primary key | `reminder_occurrence_id` |
| Alternate candidate keys | reminder_rule_id + event_registration_id |
| Uniqueness when present | — |
| Foreign keys | FK-C12-1 `reminder_rule_id` → `reminder_rule` (`reminder_rule_id`)<br>FK-C12-2 `event_registration_id` → `event_registration` (`event_registration_id`) |
| Integrity | PK-C12, AK-C12-1, FK-C12-1, FK-C12-2, NN-C12, DM-C12, LC-B04, LC-C04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Suppress or supersede on cancellation or rescheduling. Preserve issued results. |
| Sensitivity | Personally sensitive · authenticated student or authorized staff |
| Derived attributes | `due_at` |
| Related requirements | FR-COM-006, FR-COM-007, FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `reminder_occurrence_id` | Identifier | Mandatory | Identifies this scheduled reminder across its history. |
| `reminder_standing` | Code | Mandatory | Whether the intended occurrence is still relevant. |
| `reminder_rule_id` | Identifier | Mandatory | Scheduled reminder references Reminder rule through RC23. |
| `event_registration_id` | Identifier | Mandatory | Scheduled reminder reminds Registration through RC24. |

### L-C13

**`contact_conversation`** · C · Business

A public inquiry and its staff handling history

| Property | Definition |
| --- | --- |
| Conceptual sources | C13 · — |
| Primary key | `contact_conversation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-C13, NN-C13, DM-C13, LC-C05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Maintain shared handling independently of each staff reader’s progress. Require trusted references or authorized review. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-COM-008, FR-COM-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `contact_conversation_id` | Identifier | Mandatory | Identifies this contact conversation across its history. |
| `opened_at` | Instant | Mandatory | When the inquiry arrived. |
| `subject` | Text | Mandatory | Inquiry topic. |
| `contact_name` | Text | Mandatory | Name supplied by the sender. |
| `reply_address` | Text | Mandatory | Where a response may be sent. |
| `handling_stage` | Code | Mandatory | Shared staff handling outcome. |
| `consent_indication` | Boolean | Optional | Any assent recorded on submission. |

### L-C14

**`correspondence_item`** · C · Business

One inbound, outbound or follow-up message

| Property | Definition |
| --- | --- |
| Conceptual sources | C14 · RC35, RC36 |
| Primary key | `correspondence_item_id` |
| Alternate candidate keys | conversation_id + message_order |
| Uniqueness when present | — |
| Foreign keys | FK-C14-1 `conversation_id` → `contact_conversation` (`contact_conversation_id`)<br>FK-C14-2 `handler_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-C14, AK-C14-1, FK-C14-1, FK-C14-2, NN-C14, DM-C14, LC-C05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain ordered original and replies with outcomes. First item is the public submission. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-COM-008, FR-COM-009, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `correspondence_item_id` | Identifier | Mandatory | Identifies this correspondence item across its history. |
| `direction` | Code | Mandatory | Incoming or outgoing |
| `message` | Text | Mandatory | Actual submitted or sent wording. |
| `recorded_at` | Instant | Mandatory | When this interaction was recorded. |
| `delivery_finding` | Code | Optional | Known result of a reply attempt. |
| `external_correspondent` | Text | Optional | External participant if needed for this exchange. |
| `message_order` | Ordinal | Mandatory | Stable position within its own conversation. |
| `conversation_id` | Identifier | Mandatory | Correspondence item references Contact conversation through RC35. |
| `handler_actor_id` | Identifier | Optional | Correspondence item handled by Historical actor through RC36. |

### L-C15

**`staff_read_progress`** · C · Business

One authorized reader’s position in one contact thread

| Property | Definition |
| --- | --- |
| Conceptual sources | C15 · RC37, RC38, RC39 |
| Primary key | `staff_read_progress_id` |
| Alternate candidate keys | conversation_id + reader_person_id |
| Uniqueness when present | — |
| Foreign keys | FK-C15-1 `conversation_id` → `contact_conversation` (`contact_conversation_id`)<br>FK-C15-2 `reader_person_id` → `person` (`person_id`)<br>FK-C15-3 `last_read_item_id` → `correspondence_item` (`correspondence_item_id`) |
| Integrity | PK-C15, AK-C15-1, FK-C15-1, FK-C15-2, FK-C15-3, NN-C15, DM-C15, LC-C05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Absence means no recorded progress. Recheck staff rights for every access and keep the position in its own thread. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-COM-008, FR-COM-009, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `staff_read_progress_id` | Identifier | Mandatory | Identifies one staff reading progress. |
| `updated_at` | Instant | Mandatory | Time progress was recorded. |
| `conversation_id` | Identifier | Mandatory | Staff reading progress tracks conversation Contact conversation through RC37. |
| `reader_person_id` | Identifier | Mandatory | Staff reading progress belongs to reader Person through RC38. |
| `last_read_item_id` | Identifier | Mandatory | Staff reading progress last read item Correspondence item through RC39. |

### L-C16

**`correspondence_attempt`** · C · Business

One outbound attempt or incoming matching assessment

| Property | Definition |
| --- | --- |
| Conceptual sources | C16 · RC40, RC41 |
| Primary key | `correspondence_attempt_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-C16-1 `correspondence_item_id` → `correspondence_item` (`correspondence_item_id`) optional<br>FK-C16-2 `staff_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-C16, FK-C16-1, FK-C16-2, NN-C16, DM-C16, LC-C05, LC-S02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep each retry and decision. Unmatched inbound evidence remains restricted until an authorized match or disposition. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-COM-008, FR-COM-009, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `correspondence_attempt_id` | Identifier | Mandatory | Identifies one correspondence attempt. |
| `attempt_time` | Instant | Mandatory | Time of sending or assessing an inbound reply. |
| `direction` | Code | Mandatory | Inbound matching or outbound dispatch. |
| `correlation_evidence` | Text | Optional | Trusted thread and provider evidence or unresolved match details. |
| `outcome` | Code | Mandatory | Failure, uncertainty, successful delivery or matching result. |
| `correspondence_item_id` | Identifier | Optional | Correspondence attempt concerns message Correspondence item through RC40. |
| `staff_actor_id` | Identifier | Optional | Correspondence attempt assessed by Historical actor through RC41. |
| `provider_namespace` | Code | Optional | Recorded provider namespace for correspondence attempt. |
| `external_message_ref` | OpaqueReference | Optional | Recorded external message ref for correspondence attempt. |

### L-C17

**`announcement_schedule_approval`** · C · Business

Bind scheduling authority to an immutable edition and its audience

| Property | Definition |
| --- | --- |
| Conceptual sources | C02, C03 · — |
| Primary key | `announcement_schedule_approval_id` |
| Alternate candidate keys | announcement_edition_id + approved_at |
| Uniqueness when present | — |
| Foreign keys | FK-C17-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`)<br>FK-C17-2 `approver_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-C17, AK-C17-1, FK-C17-1, FK-C17-2, NN-C17, DM-C17, LC-C01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-003, FR-COM-001, FR-COM-002, FR-COM-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_schedule_approval_id` | Identifier | Mandatory | Stable record identifier. |
| `announcement_edition_id` | Identifier | Mandatory | Recorded announcement edition id for announcement schedule approval. |
| `approver_actor_id` | Identifier | Mandatory | Recorded approver actor id for announcement schedule approval. |
| `approved_at` | Instant | Mandatory | Recorded approved at for announcement schedule approval. |
| `invalidated_at` | Instant | Optional | Recorded invalidated at for announcement schedule approval. |
| `scheduled_for` | Instant | Mandatory | Recorded scheduled for for announcement schedule approval. |

### L-RC05

**`audience_role`** · C · Business

Preserve audience selection selects role role.

| Property | Definition |
| --- | --- |
| Conceptual sources | C04, A13 · RC05 |
| Primary key | `audience_criterion_id` + `role_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC05-1 `audience_criterion_id` → `audience_criterion` (`audience_criterion_id`)<br>FK-RC05-2 `role_id` → `role` (`role_designation`) |
| Integrity | PK-RC05, FK-RC05-1, FK-RC05-2, NN-RC05, DM-RC05, LC-C02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | A role criterion names one or more roles. Resolve dated assignments at release, never grant roles from selection. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-GOV-006 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `audience_criterion_id` | Identifier | Mandatory | Participant C04 in RC05. |
| `role_id` | Code | Mandatory | Participant A13 in RC05. |

### L-RC06

**`audience_event`** · C · Business

Preserve audience selection selects event event.

| Property | Definition |
| --- | --- |
| Conceptual sources | C04, B01 · RC06 |
| Primary key | `audience_criterion_id` + `event_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC06-1 `audience_criterion_id` → `audience_criterion` (`audience_criterion_id`)<br>FK-RC06-2 `event_id` → `event` (`event_id`) |
| Integrity | PK-RC06, FK-RC06-1, FK-RC06-2, NN-RC06, DM-RC06, LC-C02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | An event criterion selects confirmed participants only. Exclude waiting, temporary and cancelled attempts. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-EVT-001, FR-EVT-002, FR-EVT-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `audience_criterion_id` | Identifier | Mandatory | Participant C04 in RC06. |
| `event_id` | Identifier | Mandatory | Participant B01 in RC06. |

### L-RC07

**`announcement_attachment`** · C · Business

Preserve announcement edition attaches media asset.

| Property | Definition |
| --- | --- |
| Conceptual sources | C02, D07 · RC07 |
| Primary key | `announcement_edition_id` + `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC07-1 `announcement_edition_id` → `announcement_edition` (`announcement_edition_id`)<br>FK-RC07-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-RC07, FK-RC07-1, FK-RC07-2, NN-RC07, DM-RC07, LC-C01, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Use approved images or PDFs only. Reauthorize against the parent and asset on every restricted request. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-COM-001, FR-COM-002, FR-COM-003, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `announcement_edition_id` | Identifier | Mandatory | Participant C02 in RC07. |
| `media_asset_id` | Identifier | Mandatory | Participant D07 in RC07. |

### L-RC11

**`recipient_match`** · C · Business

Preserve recipient snapshot matched via audience selection.

| Property | Definition |
| --- | --- |
| Conceptual sources | C05, C04 · RC11 |
| Primary key | `recipient_snapshot_id` + `audience_criterion_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC11-1 `recipient_snapshot_id` → `recipient_snapshot` (`recipient_snapshot_id`)<br>FK-RC11-2 `audience_criterion_id` → `audience_criterion` (`audience_criterion_id`) |
| Integrity | PK-RC11, FK-RC11-1, FK-RC11-2, NN-RC11, DM-RC11, LC-C02, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve every matching criterion on that edition. Restricted reads require original inclusion and current qualification under at least one original match. Requalification is allowed. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-COM-003 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `recipient_snapshot_id` | Identifier | Mandatory | Participant C05 in RC11. |
| `audience_criterion_id` | Identifier | Mandatory | Participant C04 in RC11. |

### L-RC12

**`recipient_role_match`** · C · Business

Preserve recipient snapshot matched grant role assignment.

| Property | Definition |
| --- | --- |
| Conceptual sources | C05, A15 · RC12 |
| Primary key | `recipient_snapshot_id` + `role_grant_id` + `audience_criterion_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC12-1 `recipient_snapshot_id` → `recipient_snapshot` (`recipient_snapshot_id`)<br>FK-RC12-2 `role_grant_id` → `role_grant` (`role_grant_id`)<br>FK-RC12-3 `audience_criterion_id` → `audience_criterion` (`audience_criterion_id`)<br>FK-RC12-4 `recipient_snapshot_id + audience_criterion_id` → `recipient_match` (`recipient_snapshot_id`, `audience_criterion_id`) |
| Integrity | PK-RC12, FK-RC12-1, FK-RC12-2, FK-RC12-3, FK-RC12-4, NN-RC12, DM-RC12, LC-C02, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | For role-based selection cite qualifying dated grants, with multiple matches deduplicated. These are evidence only. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-COM-003, FR-GOV-006, FR-GOV-007, FR-GOV-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `recipient_snapshot_id` | Identifier | Mandatory | Participant C05 in RC12. |
| `role_grant_id` | Identifier | Mandatory | Participant A15 in RC12. |
| `audience_criterion_id` | Identifier | Mandatory | Specific original criterion matched by this evidence. |

### L-RC13

**`recipient_event_match`** · C · Business

Preserve recipient snapshot matched participation registration.

| Property | Definition |
| --- | --- |
| Conceptual sources | C05, B08 · RC13 |
| Primary key | `recipient_snapshot_id` + `event_registration_id` + `audience_criterion_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RC13-1 `recipient_snapshot_id` → `recipient_snapshot` (`recipient_snapshot_id`)<br>FK-RC13-2 `event_registration_id` → `event_registration` (`event_registration_id`)<br>FK-RC13-3 `audience_criterion_id` → `audience_criterion` (`audience_criterion_id`)<br>FK-RC13-4 `recipient_snapshot_id + audience_criterion_id` → `recipient_match` (`recipient_snapshot_id`, `audience_criterion_id`) |
| Integrity | PK-RC13, FK-RC13-1, FK-RC13-2, FK-RC13-3, FK-RC13-4, NN-RC13, DM-RC13, LC-C02, LC-C03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Participant matches cite confirmed registrations in selected events at release. Preserve past evidence independently of current authorization. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-COM-002, FR-COM-003, FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `recipient_snapshot_id` | Identifier | Mandatory | Participant C05 in RC13. |
| `event_registration_id` | Identifier | Mandatory | Participant B08 in RC13. |
| `audience_criterion_id` | Identifier | Mandatory | Specific original criterion matched by this evidence. |

## D · CMS and media

### L-D01

**`content_item`** · D · Business

Persistent identity of an article, fixed section, album or partner presentation

| Property | Definition |
| --- | --- |
| Conceptual sources | D01 · RD12, RD17 |
| Primary key | `content_item_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D01-1 `event_id` → `event` (`event_id`) optional<br>FK-D01-2 `partner_id` → `partner` (`partner_id`) optional |
| Integrity | PK-D01, FK-D01-1, FK-D01-2, NN-D01, DM-D01, LC-D01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | One disjoint kind per item. Archive without losing published history. Leadership reads A instead of creating another office. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-004, FR-CMS-005, FR-CMS-007, FR-EVT-001, FR-EVT-002, FR-EVT-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_item_id` | Identifier | Mandatory | Identifies this content item across its history. |
| `content_kind` | Code | Mandatory | Article or news, predefined section, gallery album or partner profile |
| `created_at` | Instant | Mandatory | When this editorial identity was introduced. |
| `section_purpose` | Text | Optional | For fixed sections such as mission, objectives, FAQ or contact |
| `event_id` | Identifier | Optional | Content item illustrates event Event through RD12. |
| `partner_id` | Identifier | Optional | Content item presents Partner through RD17. |

### L-D02

**`content_locale`** · D · Business

One language track of an editorial item

| Property | Definition |
| --- | --- |
| Conceptual sources | D02 · RD01, RD02 |
| Primary key | `content_locale_id` |
| Alternate candidate keys | content_item_id + language_code |
| Uniqueness when present | — |
| Foreign keys | FK-D02-1 `content_item_id` → `content_item` (`content_item_id`) |
| Integrity | PK-D02, AK-D02-1, FK-D02-1, NN-D02, DM-D02, LC-D01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep each locale through multiple edits. No requirement that all three exist. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-004, FR-CMS-005, FR-CMS-007, FR-SHR-002 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_locale_id` | Identifier | Mandatory | Identifies this content translation across its history. |
| `first_prepared_at` | Instant | Mandatory | When editing began in this language. |
| `content_item_id` | Identifier | Mandatory | Content translation references Content item through RD01. |
| `language_code` | LanguageCode | Mandatory | Content translation uses language Language through RD02. |

### L-D03

**`content_revision`** · D · Business

Preserved editorial change affecting localized content

| Property | Definition |
| --- | --- |
| Conceptual sources | D03, D04 · RD03, RD04, RD05, RD06, RD07 |
| Primary key | `content_revision_id` |
| Alternate candidate keys | localized_version_id |
| Uniqueness when present | — |
| Foreign keys | FK-D03-1 `content_locale_id` → `content_revision` (`content_revision_id`)<br>FK-D03-2 `restored_from_revision_id` → `content_revision` (`content_revision_id`) optional<br>FK-D03-3 `editor_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-D03, AK-D03-1, FK-D03-1, FK-D03-2, FK-D03-3, NN-D03, DM-D03, LC-D01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | One locale change per revision. Restoration creates a new revision with provenance. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-004, FR-CMS-005, FR-CMS-007, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_revision_id` | Identifier | Mandatory | Identifies this content revision across its history. |
| `recorded_at` | Instant | Mandatory | When the editorial change was preserved. |
| `change_summary` | Text | Optional | What the editor changed. |
| `restoration_note` | Text | Optional | Why older wording was restored. |
| `localized_version_id` | Identifier | Mandatory | Identifies this localized version across its history. |
| `title` | Text | Mandatory | Localized title at this change. |
| `body` | Text | Optional | Full approved or draft text. |
| `summary` | Text | Optional | Short presentation for cards or listings. |
| `display_caption` | Text | Optional | Localized secondary description. |
| `content_locale_id` | Identifier | Mandatory | Content revision belongs to track Content translation through RD05. |
| `restored_from_revision_id` | Identifier | Optional | Content revision restores from Content revision through RD06. |
| `editor_actor_id` | Identifier | Mandatory | Content revision edited by Historical actor through RD07. |

### L-D05

**`content_release`** · D · Business

Publication choice of specific approved wording and presentation

| Property | Definition |
| --- | --- |
| Conceptual sources | D05 · RD08, RD10 |
| Primary key | `content_release_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D05-1 `content_item_id` → `content_item` (`content_item_id`)<br>FK-D05-2 `publisher_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-D05, FK-D05-1, FK-D05-2, NN-D05, DM-D05, LC-C01, LC-D01, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain exact selected versions after replacement. Publishing one permitted language suffices. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-004, FR-CMS-005, FR-CMS-007, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_release_id` | Identifier | Mandatory | Identifies this content release across its history. |
| `stage` | Code | Mandatory | Draft, scheduled, published or archived status. |
| `scheduled_for` | Instant | Optional | Intended time of release. |
| `published_at` | Instant | Optional | When readers could first access this edition. |
| `archived_at` | Instant | Optional | End of ordinary visibility. |
| `featured` | Boolean | Mandatory | Whether to promote in featured content. |
| `visibility` | Code | Mandatory | Public or restricted, subject to all underlying access rules |
| `content_item_id` | Identifier | Mandatory | Content release references Content item through RD08. |
| `publisher_actor_id` | Identifier | Optional | Content release published by Historical actor through RD10. |

### L-D06

**`album_placement`** · D · Business

Use of a photo within a particular gallery edition

| Property | Definition |
| --- | --- |
| Conceptual sources | D06 · RD13, RD14 |
| Primary key | `album_placement_id` |
| Alternate candidate keys | content_release_id + display_order |
| Uniqueness when present | — |
| Foreign keys | FK-D06-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-D06-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-D06, AK-D06-1, FK-D06-1, FK-D06-2, NN-D06, DM-D06, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retire an affected placement without losing other lawful uses. A cover must belong to the release. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `album_placement_id` | Identifier | Mandatory | Identifies this album placement across its history. |
| `display_order` | Ordinal | Mandatory | Sequence within the album edition. |
| `is_cover` | Boolean | Mandatory | Whether selected to represent the album. |
| `caption` | Text | Optional | Contextual label for this use. |
| `content_release_id` | Identifier | Mandatory | Album placement references Content release through RD13. |
| `media_asset_id` | Identifier | Mandatory | Album placement uses photo Media asset through RD14. |

### L-D07

**`media_asset`** · D · Business

One reusable, identifiable version of a media or document object

| Property | Definition |
| --- | --- |
| Conceptual sources | D07 · RD16, RD20 |
| Primary key | `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D07-1 `source_asset_id` → `media_asset` (`media_asset_id`) optional<br>FK-D07-2 `supplier_actor_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-D07, FK-D07-1, FK-D07-2, NN-D07, DM-D07, LC-D02, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Quarantine before use. Retain lineage, soft deletion, holds and authorized cleanup evidence. Bytes are external. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-009 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `media_asset_id` | Identifier | Mandatory | Identifies this media asset across its history. |
| `purpose` | Text | Mandatory | Reason for accepting the file. |
| `media_kind` | Code | Mandatory | Verified content family. |
| `measured_size` | Count | Mandatory | Actual extent of the object. |
| `classification` | Code | Mandatory | Public candidate, restricted or private |
| `clearance` | Code | Mandatory | Validation and scan outcome. |
| `approval_standing` | Code | Mandatory | Business approval for the intended use. |
| `submitted_at` | Instant | Mandatory | When the object was offered. |
| `withdrawn_at` | Instant | Optional | When new delivery was stopped. |
| `soft_deleted_at` | Instant | Optional | When retired from ordinary use. |
| `purged_at` | Instant | Optional | When controlled permanent cleanup succeeded. |
| `source_asset_id` | Identifier | Optional | Media asset derived from Media asset through RD16. |
| `supplier_actor_id` | Identifier | Optional | Media asset supplied by Historical actor through RD20. |
| `object_version_ref` | ExternalObject | Optional | Recorded object version ref for media asset. |

### L-D08

**`media_subject`** · D · Business

An identifiable or appropriately represented person concerned by media

| Property | Definition |
| --- | --- |
| Conceptual sources | D08 · RD21 |
| Primary key | `media_subject_id` |
| Alternate candidate keys | — |
| Uniqueness when present | person_id |
| Foreign keys | FK-D08-1 `person_id` → `person` (`person_id`) optional |
| Integrity | PK-D08, UK-D08-1, FK-D08-1, NN-D08, DM-D08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Use the minimum protected designation. Restrict linkage and review when a person withdraws or leaves. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-008, FR-GOV-006, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `media_subject_id` | Identifier | Mandatory | Identifies this media subject across its history. |
| `protected_designation` | Text | Mandatory | Minimum necessary means of distinguishing this subject. |
| `representation_basis` | Text | Optional | Evidence of authority to act for the subject. |
| `person_id` | Identifier | Optional | Media subject links identity Person through RD21. |

### L-D09

**`depiction`** · D · Business

One subject’s appearance in one asset

| Property | Definition |
| --- | --- |
| Conceptual sources | D09 · RD22, RD23 |
| Primary key | `depiction_id` |
| Alternate candidate keys | media_asset_id + media_subject_id |
| Uniqueness when present | — |
| Foreign keys | FK-D09-1 `media_subject_id` → `media_subject` (`media_subject_id`)<br>FK-D09-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-D09, AK-D09-1, FK-D09-1, FK-D09-2, NN-D09, DM-D09, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve necessary evidence through withdrawal. Never infer consent from album visibility. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-ID-008, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `depiction_id` | Identifier | Mandatory | Identifies this depiction across its history. |
| `identified_at` | Instant | Mandatory | When the subject association was established. |
| `identification_basis` | Text | Mandatory | Justified non-biometric basis for this association. |
| `media_subject_id` | Identifier | Mandatory | Depiction depicts Media subject through RD22. |
| `media_asset_id` | Identifier | Mandatory | Depiction appears in Media asset through RD23. |

### L-D10

**`consent_grant`** · D · Business

Individual evidence of permission for defined media uses

| Property | Definition |
| --- | --- |
| Conceptual sources | D10 · RD24 |
| Primary key | `consent_grant_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D10-1 `media_subject_id` → `media_subject` (`media_subject_id`) |
| Integrity | PK-D10, FK-D10-1, NN-D10, DM-D10, LC-D02, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep grant terms, supporting evidence and dated changes under justified retention. Scope can cover several assets or uses. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-008, FR-ID-008 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `consent_grant_id` | Identifier | Mandatory | Identifies this consent grant across its history. |
| `granted_at` | Instant | Mandatory | When the individual permission began. |
| `evidence_description` | Text | Mandatory | Recorded proof of what was agreed. |
| `authorized_purpose` | Text | Mandatory | Use authorized by the person or representative. |
| `publication_scope` | Text | Optional | Boundaries of use beyond named assets. |
| `valid_until` | Instant | Optional | End of validity if expressly agreed. |
| `media_subject_id` | Identifier | Mandatory | Consent grant consented for Media subject through RD24. |

### L-D11

**`consent_withdrawal`** · D · Business

A dated withdrawal of some or all consented use

| Property | Definition |
| --- | --- |
| Conceptual sources | D11 · RD27 |
| Primary key | `consent_withdrawal_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D11-1 `consent_grant_id` → `consent_grant` (`consent_grant_id`) |
| Integrity | PK-D11, FK-D11-1, NN-D11, DM-D11, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve original grant and affected scope. Other subjects’ records remain independent. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-008 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `consent_withdrawal_id` | Identifier | Mandatory | Identifies this consent withdrawal across its history. |
| `withdrawn_at` | Instant | Mandatory | When withdrawal was recorded. |
| `affected_scope` | Text | Mandatory | Uses affected by withdrawal. |
| `evidence_description` | Text | Mandatory | Basis and authority for this change. |
| `consent_grant_id` | Identifier | Mandatory | Consent withdrawal references Consent grant through RD27. |

### L-D12

**`publication_review`** · D · Business

Assessment of a media use after withdrawal or a removal request

| Property | Definition |
| --- | --- |
| Conceptual sources | D12 · RD29, RD30, RD31, RD32, RD33, RD34 |
| Primary key | `publication_review_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D12-1 `consent_withdrawal_id` → `consent_withdrawal` (`consent_withdrawal_id`) optional<br>FK-D12-2 `reviewed_asset_id` → `media_asset` (`media_asset_id`)<br>FK-D12-3 `content_release_id` → `content_release` (`content_release_id`) optional<br>FK-D12-4 `replacement_asset_id` → `media_asset` (`media_asset_id`) optional<br>FK-D12-5 `reviewer_actor_id` → `historical_actor` (`historical_actor_id`) optional<br>FK-D12-6 `privacy_request_id` → `privacy_request` (`privacy_request_id`) optional |
| Integrity | PK-D12, FK-D12-1, FK-D12-2, FK-D12-3, FK-D12-4, FK-D12-5, FK-D12-6, NN-D12, DM-D12, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain reviewed references, authority and disposition, including derivative and cache exposure. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `publication_review_id` | Identifier | Mandatory | Identifies this publication review across its history. |
| `opened_at` | Instant | Mandatory | When the review began. |
| `affected_use` | Text | Mandatory | Specific context in which the asset was used. |
| `disposition` | Code | Mandatory | Decision on removal or authorized treatment. |
| `action_time` | Instant | Optional | When disposition was applied. |
| `residual_exposure` | Text | Optional | Known outstanding copies or access limitations. |
| `consent_withdrawal_id` | Identifier | Optional | Publication review references Consent withdrawal through RD29. |
| `reviewed_asset_id` | Identifier | Mandatory | Publication review reviews asset Media asset through RD30. |
| `content_release_id` | Identifier | Optional | Publication review examines release Content release through RD31. |
| `replacement_asset_id` | Identifier | Optional | Publication review permits replacement Media asset through RD32. |
| `reviewer_actor_id` | Identifier | Optional | Publication review resolved by Historical actor through RD33. |
| `privacy_request_id` | Identifier | Optional | Publication review handles request Privacy request through RD34. |

### L-D13

**`partner`** · D · Business

Organization or individual acknowledged by the club

| Property | Definition |
| --- | --- |
| Conceptual sources | D13 · — |
| Primary key | `partner_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-D13, NN-D13, DM-D13 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve authorized sponsorship history independently of publication. |
| Sensitivity | Role-restricted with approved public projection where applicable |
| Derived attributes | — |
| Related requirements | FR-CMS-005 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `partner_id` | Identifier | Mandatory | Identifies this partner across its history. |
| `recognized_name` | Text | Mandatory | Partner name recognized by the club. |
| `relationship_description` | Text | Optional | Approved nature of the collaboration. |
| `partner_standing` | Code | Mandatory | Whether the collaboration remains current. |

### L-D14

**`sponsorship`** · D · Business

A specific contribution arrangement with a partner

| Property | Definition |
| --- | --- |
| Conceptual sources | D14 · RD18 |
| Primary key | `sponsorship_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-D14-1 `partner_id` → `partner` (`partner_id`) |
| Integrity | PK-D14, FK-D14-1, NN-D14, DM-D14 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep terms through their effective period. Public presentation excludes private finance. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-005, FR-FIN-008 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `sponsorship_id` | Identifier | Mandatory | Identifies this sponsorship across its history. |
| `contribution_description` | Text | Mandatory | Terms of support without duplicating posted money. |
| `starts_on` | Date | Optional | Beginning of the arrangement. |
| `ends_on` | Date | Optional | Agreed end if bounded. |
| `partner_id` | Identifier | Mandatory | Sponsorship references Partner through RD18. |

### L-D15

**`album_access_grant`** · D · Business

Evidence of explicit, current permission to a restricted album release

| Property | Definition |
| --- | --- |
| Conceptual sources | D05 · — |
| Primary key | `album_access_grant_id` |
| Alternate candidate keys | content_release_id + person_id + starts_at |
| Uniqueness when present | — |
| Foreign keys | FK-D15-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-D15-2 `person_id` → `person` (`person_id`)<br>FK-D15-3 `issuer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-D15, AK-D15-1, FK-D15-1, FK-D15-2, FK-D15-3, NN-D15, DM-D15, LC-D02, LC-S02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `album_access_grant_id` | Identifier | Mandatory | Stable record identifier. |
| `content_release_id` | Identifier | Mandatory | Recorded content release id for album access grant. |
| `person_id` | Identifier | Mandatory | Recorded person id for album access grant. |
| `issuer_actor_id` | Identifier | Mandatory | Recorded issuer actor id for album access grant. |
| `starts_at` | Instant | Mandatory | Recorded starts at for album access grant. |
| `ends_at` | Instant | Optional | Recorded ends at for album access grant. |
| `revoked_at` | Instant | Optional | Recorded revoked at for album access grant. |
| `authority_evidence` | Evidence | Mandatory | Recorded authority evidence for album access grant. |

### L-D16

**`release_schedule_approval`** · D · Business

Bind approval and execution to an immutable release selection

| Property | Definition |
| --- | --- |
| Conceptual sources | D05, D03 · — |
| Primary key | `release_schedule_approval_id` |
| Alternate candidate keys | content_release_id + approved_at |
| Uniqueness when present | — |
| Foreign keys | FK-D16-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-D16-2 `approver_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-D16, AK-D16-1, FK-D16-1, FK-D16-2, NN-D16, DM-D16, LC-C01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `release_schedule_approval_id` | Identifier | Mandatory | Stable record identifier. |
| `content_release_id` | Identifier | Mandatory | Recorded content release id for release schedule approval. |
| `approver_actor_id` | Identifier | Mandatory | Recorded approver actor id for release schedule approval. |
| `approved_at` | Instant | Mandatory | Recorded approved at for release schedule approval. |
| `invalidated_at` | Instant | Optional | Recorded invalidated at for release schedule approval. |
| `scheduled_for` | Instant | Mandatory | Recorded scheduled for for release schedule approval. |

### L-RD09

**`release_wording`** · D · Business

Preserve content release selects wording localized version.

| Property | Definition |
| --- | --- |
| Conceptual sources | D05, D04 · RD09 |
| Primary key | `content_release_id` + `content_revision_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD09-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-RD09-2 `content_revision_id` → `content_revision` (`content_revision_id`) |
| Integrity | PK-RD09, FK-RD09-1, FK-RD09-2, NN-RD09, DM-RD09, LC-D01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Pin approved same-item versions, at most one per language and at least one at publication. Replacing a scheduled selection invalidates obsolete work and requires renewed approval. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_release_id` | Identifier | Mandatory | Participant D05 in RD09. |
| `content_revision_id` | Identifier | Mandatory | Participant D04 in RD09. |

### L-RD11

**`release_related_article`** · D · Business

Preserve content release relates article content item.

| Property | Definition |
| --- | --- |
| Conceptual sources | D05, D01 · RD11 |
| Primary key | `content_release_id` + `content_item_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD11-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-RD11-2 `content_item_id` → `content_item` (`content_item_id`) |
| Integrity | PK-RD11, FK-RD11-1, FK-RD11-2, NN-RD11, DM-RD11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Only article releases can select other articles. No self-link. Show authorized published targets only. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-004, FR-CMS-005, FR-CMS-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_release_id` | Identifier | Mandatory | Participant D05 in RD11. |
| `content_item_id` | Identifier | Mandatory | Participant D01 in RD11. |

### L-RD15

**`release_embed`** · D · Business

Preserve content release embeds media asset.

| Property | Definition |
| --- | --- |
| Conceptual sources | D05, D07 · RD15 |
| Primary key | `content_release_id` + `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD15-1 `content_release_id` → `content_release` (`content_release_id`)<br>FK-RD15-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-RD15, FK-RD15-1, FK-RD15-2, NN-RD15, DM-RD15 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Non-gallery uses include covers and logos. Check eligibility on each use. Never widen private purpose. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-005, FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `content_release_id` | Identifier | Mandatory | Participant D05 in RD15. |
| `media_asset_id` | Identifier | Mandatory | Participant D07 in RD15. |

### L-RD19

**`sponsorship_movement`** · D · Business

Preserve sponsorship acknowledges support financial transaction.

| Property | Definition |
| --- | --- |
| Conceptual sources | D14, E12 · RD19 |
| Primary key | `sponsorship_id` + `financial_movement_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD19-1 `sponsorship_id` → `sponsorship` (`sponsorship_id`)<br>FK-RD19-2 `financial_movement_id` → `financial_movement` (`financial_movement_id`) |
| Integrity | PK-RD19, FK-RD19-1, FK-RD19-2, NN-RD19, DM-RD19 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Only authorized links to existing financial effects. Optional in both directions. Grouping of associations remains provisional. No posting from a CMS action. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-005, FR-FIN-005, FR-FIN-007, FR-FIN-008, FR-FIN-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `sponsorship_id` | Identifier | Mandatory | Participant D14 in RD19. |
| `financial_movement_id` | Identifier | Mandatory | Participant E12 in RD19. |

### L-RD25

**`consent_asset_scope`** · D · Business

Preserve consent grant covers asset media asset.

| Property | Definition |
| --- | --- |
| Conceptual sources | D10, D07 · RD25 |
| Primary key | `consent_grant_id` + `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD25-1 `consent_grant_id` → `consent_grant` (`consent_grant_id`)<br>FK-RD25-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-RD25, FK-RD25-1, FK-RD25-2, NN-RD25, DM-RD25, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | A grant can cover several assets or an explicit publication scope. Check the correct subject, use, date and withdrawal on each publication. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `consent_grant_id` | Identifier | Mandatory | Participant D10 in RD25. |
| `media_asset_id` | Identifier | Mandatory | Participant D07 in RD25. |

### L-RD26

**`consent_release_scope`** · D · Business

Preserve consent grant covers release content release.

| Property | Definition |
| --- | --- |
| Conceptual sources | D10, D05 · RD26 |
| Primary key | `consent_grant_id` + `content_release_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD26-1 `consent_grant_id` → `consent_grant` (`consent_grant_id`)<br>FK-RD26-2 `content_release_id` → `content_release` (`content_release_id`) |
| Integrity | PK-RD26, FK-RD26-1, FK-RD26-2, NN-RD26, DM-RD26, LC-D02 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Use when a grant is bounded to named releases. Broad scope requires evidence and applicability review, never just album rights. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-007, FR-CMS-008 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `consent_grant_id` | Identifier | Mandatory | Participant D10 in RD26. |
| `content_release_id` | Identifier | Mandatory | Participant D05 in RD26. |

### L-RD28

**`consent_evidence`** · D · Business

Preserve consent grant supported by media asset.

| Property | Definition |
| --- | --- |
| Conceptual sources | D10, D07 · RD28 |
| Primary key | `consent_grant_id` + `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RD28-1 `consent_grant_id` → `consent_grant` (`consent_grant_id`)<br>FK-RD28-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-RD28, FK-RD28-1, FK-RD28-2, NN-RD28, DM-RD28 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Optional restricted proof document for an individual grant. Evidence is mandatory even if no separate proof file exists. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `consent_grant_id` | Identifier | Mandatory | Participant D10 in RD28. |
| `media_asset_id` | Identifier | Mandatory | Participant D07 in RD28. |

## E · Finance and accounting

### L-E01

**`financial_obligation`** · E · Business

Amount assessed to one student for an annual term or paid registration

| Property | Definition |
| --- | --- |
| Conceptual sources | E01 · RE01, RE02, RE04 |
| Primary key | `financial_obligation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | annual_membership_id<br>event_registration_id |
| Foreign keys | FK-E01-1 `annual_membership_id` → `annual_membership` (`annual_membership_id`) optional<br>FK-E01-2 `event_registration_id` → `event_registration` (`event_registration_id`) optional<br>FK-E01-3 `annual_fee_edition_id` → `annual_fee_edition` (`annual_fee_edition_id`) optional |
| Integrity | PK-E01, UK-E01-1, UK-E01-2, FK-E01-1, FK-E01-2, FK-E01-3, NN-E01, DM-E01, LC-A05, LC-B02, LC-B03, LC-E01, LC-E03, LC-E08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep original quote, effective coverage and decisions after release. Do not discard a balance on cancellation. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | `outstanding`, `satisfied` |
| Related requirements | FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-FIN-001, FR-FIN-002, FR-FIN-003, FR-GOV-002, FR-GOV-003, FR-GOV-004, FR-GOV-005 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_obligation_id` | Identifier | Mandatory | Identifies this financial obligation across its history. |
| `assessed_amount` | Money | Mandatory | Charge frozen at assessment. |
| `assessed_at` | Instant | Mandatory | When the debt was established. |
| `annual_membership_id` | Identifier | Optional | Financial obligation assesses dues Annual membership through RE01. |
| `event_registration_id` | Identifier | Optional | Financial obligation charges booking Registration through RE02. |
| `annual_fee_edition_id` | Identifier | Optional | Financial obligation applies fee Annual fee edition through RE04. |

### L-E02

**`annual_fee_edition`** · E · Business

Authorized annual dues price effective for a year

| Property | Definition |
| --- | --- |
| Conceptual sources | E02 · RE03 |
| Primary key | `annual_fee_edition_id` |
| Alternate candidate keys | academic_year_id + effective_from |
| Uniqueness when present | — |
| Foreign keys | FK-E02-1 `academic_year_id` → `academic_year` (`academic_year_id`) |
| Integrity | PK-E02, AK-E02-1, FK-E02-1, NN-E02, DM-E02, LC-E01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep prior effective rates and preserve terms already assessed. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-001, FR-GOV-003, FR-GOV-004 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `annual_fee_edition_id` | Identifier | Mandatory | Identifies this annual fee edition across its history. |
| `dues_amount` | Money | Mandatory | Rate used for new yearly assessments. |
| `effective_from` | Instant | Mandatory | Start of applicability of this fee. |
| `effective_until` | Instant | Optional | End of applicability for new assessments. |
| `academic_year_id` | Identifier | Mandatory | Annual fee edition prices year Academic year through RE03. |

### L-E03

**`payment_receipt`** · E · Business

Actual money received from one student

| Property | Definition |
| --- | --- |
| Conceptual sources | E03 · RE05, RE06 |
| Primary key | `payment_receipt_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E03-1 `payer_person_id` → `person` (`person_id`)<br>FK-E03-2 `recorder_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E03, FK-E03-1, FK-E03-2, NN-E03, DM-E03, LC-E02, LC-E06, LC-E08, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain original funds and evidence. Reconcile available, reserved, allocated and returned portions without double counting. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | `unallocated_amount`, `available_remainder`, `reserved_for_review`, `returned_total` |
| Related requirements | FR-FIN-004, FR-FIN-006, FR-FIN-007, FR-FIN-017, FR-GOV-006, FR-GOV-007, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-007 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `payment_receipt_id` | Identifier | Mandatory | Identifies this payment receipt across its history. |
| `received_amount` | Money | Mandatory | Actual money taken in. |
| `received_at` | Instant | Mandatory | When the student paid. |
| `method` | Code | Mandatory | Cash, bank transfer or other recorded manual method |
| `receipt_reference` | Text | Mandatory | External or manual evidence designation where supplied. |
| `recording_time` | Instant | Mandatory | When the club recorded the receipt. |
| `payer_person_id` | Identifier | Mandatory | Payment receipt received from Person through RE05. |
| `recorder_actor_id` | Identifier | Mandatory | Payment receipt recorded by Historical actor through RE06. |

### L-E04

**`payment_allocation`** · E · Business

One portion of a receipt applied to an obligation

| Property | Definition |
| --- | --- |
| Conceptual sources | E04 · RE07, RE08, RE09, RE10 |
| Primary key | `payment_allocation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E04-1 `payment_receipt_id` → `payment_receipt` (`payment_receipt_id`)<br>FK-E04-2 `obligation_id` → `financial_obligation` (`financial_obligation_id`)<br>FK-E04-3 `adjusted_allocation_id` → `payment_allocation` (`payment_allocation_id`) optional<br>FK-E04-4 `attributed_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E04, FK-E04-1, FK-E04-2, FK-E04-3, FK-E04-4, NN-E04, DM-E04, LC-E02, LC-E03, LC-E05, LC-E08, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve original amount, time and authorized changes. Several installments may serve one debt. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-007, FR-FIN-001, FR-FIN-002, FR-FIN-003, FR-FIN-004, FR-FIN-006, FR-FIN-011, FR-FIN-017, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `payment_allocation_id` | Identifier | Mandatory | Identifies this payment allocation across its history. |
| `allocated_amount` | Money | Mandatory | Individual portion applied from the receipt. |
| `assigned_at` | Instant | Mandatory | When that portion was attributed. |
| `allocation_standing` | Code | Mandatory | Current application or compensating status for the original share. |
| `correction_reason` | Text | Optional | Basis for an authorized adjustment. |
| `payment_receipt_id` | Identifier | Mandatory | Payment allocation references Payment receipt through RE07. |
| `obligation_id` | Identifier | Mandatory | Payment allocation applied to Financial obligation through RE08. |
| `adjusted_allocation_id` | Identifier | Optional | Payment allocation adjusts portion Payment allocation through RE09. |
| `attributed_actor_id` | Identifier | Mandatory | Payment allocation attributed by Historical actor through RE10. |
| `adjustment_kind` | Code | Mandatory | Recorded adjustment kind for payment allocation. |

### L-E05

**`payment_verification`** · E · Business

Treasurer’s finding on a receipt and its examined allocations

| Property | Definition |
| --- | --- |
| Conceptual sources | E05 · RE11, RE13 |
| Primary key | `payment_verification_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E05-1 `payment_receipt_id` → `payment_receipt` (`payment_receipt_id`)<br>FK-E05-2 `verifier_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E05, FK-E05-1, FK-E05-2, NN-E05, DM-E05, LC-B03, LC-E02, LC-E03, LC-E05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep each check, evidence, actor and outcome. Repeated checks cannot multiply a portion. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-003, FR-FIN-004, FR-FIN-006, FR-FIN-017, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `payment_verification_id` | Identifier | Mandatory | Identifies this payment verification across its history. |
| `checked_at` | Instant | Mandatory | When the treasurer assessed the receipt. |
| `finding` | Code | Mandatory | Whether the examined funds and portions were verified. |
| `evidence_assessment` | Text | Mandatory | Check of amount, method and supporting material. |
| `discrepancy_reason` | Text | Optional | Explanation for a mismatch. |
| `payment_receipt_id` | Identifier | Mandatory | Payment verification checks receipt Payment receipt through RE11. |
| `verifier_actor_id` | Identifier | Mandatory | Payment verification checked by Historical actor through RE13. |

### L-E06

**`waiver_proposal`** · E · Business

Treasurer’s justified request for partial or full relief of one debt

| Property | Definition |
| --- | --- |
| Conceptual sources | E06 · RE14, RE15 |
| Primary key | `waiver_proposal_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E06-1 `obligation_id` → `financial_obligation` (`financial_obligation_id`)<br>FK-E06-2 `proposer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E06, FK-E06-1, FK-E06-2, NN-E06, DM-E06, LC-E03, LC-E05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain every proposal including rejected and pending requests. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-007, FR-FIN-001, FR-FIN-002, FR-FIN-003, FR-FIN-010, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `waiver_proposal_id` | Identifier | Mandatory | Identifies this waiver proposal across its history. |
| `proposed_relief` | Money | Mandatory | Noncash relief requested against the remaining charge. |
| `justification` | Text | Mandatory | Treasurer’s reason for relief. |
| `proposed_at` | Instant | Mandatory | When the treasurer submitted it. |
| `obligation_id` | Identifier | Mandatory | Waiver proposal seeks relief Financial obligation through RE14. |
| `proposer_actor_id` | Identifier | Mandatory | Waiver proposal proposed by Historical actor through RE15. |

### L-E07

**`waiver_decision`** · E · Business

Independent presidential disposition of a specific proposal

| Property | Definition |
| --- | --- |
| Conceptual sources | E07 · RE16, RE17 |
| Primary key | `waiver_decision_id` |
| Alternate candidate keys | waiver_proposal_id |
| Uniqueness when present | — |
| Foreign keys | FK-E07-1 `waiver_proposal_id` → `waiver_proposal` (`waiver_proposal_id`)<br>FK-E07-2 `decision_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E07, AK-E07-1, FK-E07-1, FK-E07-2, NN-E07, DM-E07, LC-B03, LC-E03, LC-E05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain decision actor, time and amount by immutable proposal. New terms require a new proposal. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-003, FR-FIN-010, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `waiver_decision_id` | Identifier | Mandatory | Identifies this waiver decision across its history. |
| `decision` | Code | Mandatory | Approve or reject |
| `decision_time` | Instant | Mandatory | When the president ruled. |
| `reason` | Text | Optional | Explanation of approval or refusal. |
| `waiver_proposal_id` | Identifier | Mandatory | Waiver decision references Waiver proposal through RE16. |
| `decision_actor_id` | Identifier | Mandatory | Waiver decision decided by Historical actor through RE17. |

### L-E08

**`refund_review`** · E · Business

Case evaluating return of funds for a specified obligation

| Property | Definition |
| --- | --- |
| Conceptual sources | E08 · RE18, RE19 |
| Primary key | `refund_review_id` |
| Alternate candidate keys | — |
| Uniqueness when present | expired_reservation_id |
| Foreign keys | FK-E08-1 `obligation_id` → `financial_obligation` (`financial_obligation_id`)<br>FK-E08-2 `expired_reservation_id` → `seat_reservation` (`seat_reservation_id`) optional |
| Integrity | PK-E08, UK-E08-1, FK-E08-1, FK-E08-2, NN-E08, DM-E08, LC-B03, LC-B04, LC-E04, LC-E05, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | At unsatisfied expiry with received funds open once against affected allocations. Keep all later outcomes. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-004, FR-EVT-007, FR-EVT-008, FR-FIN-001, FR-FIN-002, FR-FIN-003, FR-FIN-011, FR-FIN-018 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_review_id` | Identifier | Mandatory | Identifies this refund review across its history. |
| `opened_at` | Instant | Mandatory | When the case was created. |
| `review_basis` | Text | Mandatory | Event or approved ground requiring review. |
| `review_standing` | Code | Mandatory | Current progress of adjudication. |
| `amount_under_review` | Money | Mandatory | Amount documented at case opening. Later reconciled portions retain their own amounts and times. |
| `review_due` | Instant | Optional | Configured deadline for review. |
| `decision_due` | Instant | Optional | Current due time for the outstanding decision stage. |
| `pause_review_date` | Date | Optional | When to recheck a documented missing-evidence pause. |
| `obligation_id` | Identifier | Mandatory | Refund review reviews debt Financial obligation through RE18. |
| `expired_reservation_id` | Identifier | Optional | Refund review reviews expiry Seat reservation through RE19. |
| `review_cause` | Code | Mandatory | Applicable expiry, club cancellation, timely participant cancellation or late-payment condition. |

### L-E09

**`refund_reviewed_portion`** · E · Business

Amount of one original allocation considered in a refund case

| Property | Definition |
| --- | --- |
| Conceptual sources | E09 · RE20, RE21 |
| Primary key | `refund_reviewed_portion_id` |
| Alternate candidate keys | refund_review_id + original_allocation_id |
| Uniqueness when present | — |
| Foreign keys | FK-E09-1 `refund_review_id` → `refund_review` (`refund_review_id`)<br>FK-E09-2 `original_allocation_id` → `payment_allocation` (`payment_allocation_id`) |
| Integrity | PK-E09, AK-E09-1, FK-E09-1, FK-E09-2, NN-E09, DM-E09, LC-E04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve examined money and its original allocation even while verification is pending. Never refund relief. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-008, FR-FIN-006, FR-FIN-011, FR-FIN-017, FR-FIN-018 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_reviewed_portion_id` | Identifier | Mandatory | Identifies this reviewed portion across its history. |
| `reviewed_amount` | Money | Mandatory | Money from this original allocation considered in the case. |
| `review_finding` | Code | Optional | Determination about the refundable portion. |
| `refund_review_id` | Identifier | Mandatory | Reviewed portion references Refund review through RE20. |
| `original_allocation_id` | Identifier | Mandatory | Reviewed portion traces allocation Payment allocation through RE21. |

### L-E10

**`refund_decision`** · E · Business

Recorded authorization or refusal following a review

| Property | Definition |
| --- | --- |
| Conceptual sources | E10 · RE22, RE23 |
| Primary key | `refund_decision_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E10-1 `refund_review_id` → `refund_review` (`refund_review_id`)<br>FK-E10-2 `authorizer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E10, FK-E10-1, FK-E10-2, NN-E10, DM-E10, LC-E04, LC-E05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain successive independent presidential decisions, exact amounts and traced authority. Preserve refusals. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-008, FR-FIN-011, FR-FIN-018, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_decision_id` | Identifier | Mandatory | Identifies this refund decision across its history. |
| `decided_at` | Instant | Mandatory | When the responsible authority ruled. |
| `decision` | Code | Mandatory | Authorize or decline |
| `authorized_amount` | Money | Optional | Total permitted under this particular affirmative decision. |
| `reason` | Text | Mandatory | Basis for approval or refusal. |
| `payout_due` | Instant | Optional | Applicable due instant for an authorized return. |
| `refund_review_id` | Identifier | Mandatory | Refund decision references Refund review through RE22. |
| `authorizer_actor_id` | Identifier | Mandatory | Refund decision authorized actor Historical actor through RE23. |

### L-E11

**`refund_execution`** · E · Business

Actual monetary return under authorization

| Property | Definition |
| --- | --- |
| Conceptual sources | E11 · RE24, RE26 |
| Primary key | `refund_execution_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E11-1 `refund_decision_id` → `refund_decision` (`refund_decision_id`)<br>FK-E11-2 `executor_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E11, FK-E11-1, FK-E11-2, NN-E11, DM-E11, LC-E04, LC-E05, LC-E06, LC-E08, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Require a distinct authorized treasury executor, evidence and original shares for each partial or full payout. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-011, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_execution_id` | Identifier | Mandatory | Identifies this refund execution across its history. |
| `returned_amount` | Money | Mandatory | Money actually given back. |
| `returned_at` | Instant | Mandatory | When the return occurred. |
| `payout_evidence` | Text | Mandatory | Evidence of the completed disbursement. |
| `return_method` | Code | Mandatory | Approved means of returning money. |
| `refund_decision_id` | Identifier | Mandatory | Refund execution references Refund decision through RE24. |
| `executor_actor_id` | Identifier | Mandatory | Refund execution executed by Historical actor through RE26. |

### L-E12

**`financial_movement`** · E · Business

A submitted or draft monetary effect proposed for accounting

| Property | Definition |
| --- | --- |
| Conceptual sources | E12 · RE27, RE28, RE29, RE30 |
| Primary key | `financial_movement_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E12-1 `receipt_source_id` → `payment_receipt` (`payment_receipt_id`) optional<br>FK-E12-2 `refund_execution_source_id` → `refund_execution` (`refund_execution_id`) optional<br>FK-E12-3 `originator_actor_id` → `historical_actor` (`historical_actor_id`)<br>FK-E12-4 `financial_category_id` → `financial_category` (`financial_category_id`) optional |
| Integrity | PK-E12, FK-E12-1, FK-E12-2, FK-E12-3, FK-E12-4, NN-E12, DM-E12, LC-E05, LC-E06, LC-E08, LC-E09, LC-E10 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve terms reviewed and original history. A validated effect cannot be overwritten or deleted. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-004, FR-FIN-005, FR-FIN-006, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-011, FR-FIN-012, FR-FIN-017, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | LC-E10 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_movement_id` | Identifier | Mandatory | Identifies this financial transaction across its history. |
| `direction` | Code | Mandatory | Income or expense with adjustment nature identified separately |
| `nature` | Code | Mandatory | Original, refund, reversal or replacement |
| `amount` | Money | Mandatory | Magnitude of the proposed effect. |
| `description` | Text | Mandatory | Business reason for the movement. |
| `effective_date` | Date | Mandatory | Intended financial date. |
| `review_standing` | Code | Mandatory | Current progress toward independent approval. |
| `receipt_source_id` | Identifier | Optional | Financial transaction recognizes receipt Payment receipt through RE27. |
| `refund_execution_source_id` | Identifier | Optional | Financial transaction recognizes return Refund execution through RE28. |
| `originator_actor_id` | Identifier | Mandatory | Financial transaction originated by Historical actor through RE29. |
| `financial_category_id` | Identifier | Optional | Financial transaction categorized as Financial category through RE30. |
| `submitted_at` | Instant | Optional | Recorded submitted at for financial movement. |
| `submission_version` | Ordinal | Mandatory | Version of the proposed terms examined by an approver. Once submitted, any changed proposal requires a distinct immutable movement occurrence. |

### L-E13

**`financial_category`** · E · Business

Financial classification for plans and movements

| Property | Definition |
| --- | --- |
| Conceptual sources | E13 · — |
| Primary key | `financial_category_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-E13, NN-E13, DM-E13 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retire without rewriting past classification. Keep applicable income proof requirements. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-005, FR-FIN-012 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_category_id` | Identifier | Mandatory | Identifies this financial category across its history. |
| `classification_label` | Text | Mandatory | Name for financial analysis and allocation. |
| `income_proof_required` | Boolean | Mandatory | Whether income in scope requires proof. |
| `active_from` | Date | Optional | Beginning of permitted use. |
| `retired_on` | Date | Optional | End of availability for new movements. |

### L-E14

**`supporting_document`** · E · Business

Authorized evidential use of an asset for a financial submission

| Property | Definition |
| --- | --- |
| Conceptual sources | E14 · RE31, RE32, RE33 |
| Primary key | `supporting_document_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E14-1 `financial_movement_id` → `financial_movement` (`financial_movement_id`) optional<br>FK-E14-2 `payment_receipt_id` → `payment_receipt` (`payment_receipt_id`) optional<br>FK-E14-3 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-E14, FK-E14-1, FK-E14-2, FK-E14-3, NN-E14, DM-E14, LC-E06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve reviewed proof versions and supersession history under justified controls. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-FIN-004, FR-FIN-005, FR-FIN-006, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-017, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `supporting_document_id` | Identifier | Mandatory | Identifies this supporting document across its history. |
| `evidence_purpose` | Text | Mandatory | What the proof substantiates. |
| `attached_at` | Instant | Mandatory | When this version was offered for review. |
| `evidence_standing` | Code | Mandatory | Whether proof is currently applicable to these terms. |
| `financial_movement_id` | Identifier | Optional | Supporting document references Financial transaction through RE31. |
| `payment_receipt_id` | Identifier | Optional | Supporting document references Payment receipt through RE32. |
| `media_asset_id` | Identifier | Mandatory | Supporting document uses evidence Media asset through RE33. |

### L-E15

**`posting_decision`** · E · Business

Independent presidential decision on one financial submission

| Property | Definition |
| --- | --- |
| Conceptual sources | E15 · RE35, RE36 |
| Primary key | `posting_decision_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E15-1 `financial_movement_id` → `financial_movement` (`financial_movement_id`)<br>FK-E15-2 `approver_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E15, FK-E15-1, FK-E15-2, NN-E15, DM-E15, LC-E05, LC-E06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve every decision, its terms and actor. Rejection after verification requires discrepancy review. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-005, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `posting_decision_id` | Identifier | Mandatory | Identifies this posting decision across its history. |
| `decision` | Code | Mandatory | Approve or reject |
| `decided_at` | Instant | Mandatory | When the independent president ruled. |
| `basis` | Text | Mandatory | Reason for the posting decision. |
| `discrepancy_disposition` | Code | Optional | Progress of any controlled discrepancy review. |
| `financial_movement_id` | Identifier | Mandatory | Posting decision references Financial transaction through RE35. |
| `approver_actor_id` | Identifier | Mandatory | Posting decision ruled by Historical actor through RE36. |

### L-E16

**`ledger_posting`** · E · Business

Official recognition of a single approved effect

| Property | Definition |
| --- | --- |
| Conceptual sources | E16 · RE37 |
| Primary key | `ledger_posting_id` |
| Alternate candidate keys | posting_decision_id |
| Uniqueness when present | — |
| Foreign keys | FK-E16-1 `posting_decision_id` → `posting_decision` (`posting_decision_id`) |
| Integrity | PK-E16, AK-E16-1, FK-E16-1, NN-E16, DM-E16, LC-E06, LC-E09, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Immutable history. Correct only through separately approved compensating effects. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-014 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `ledger_posting_id` | Identifier | Mandatory | Identifies this ledger posting across its history. |
| `posted_at` | Instant | Mandatory | When recognition became official. |
| `accounting_date` | Date | Mandatory | Local posting date used for recognition, distinct from the economic date. |
| `posting_decision_id` | Identifier | Mandatory | Ledger posting references Posting decision through RE37. |

### L-E17

**`financial_correction`** · E · Business

Justified case relating an original posting to reversal and replacement effects

| Property | Definition |
| --- | --- |
| Conceptual sources | E17 · RE38, RE39, RE40, RE41 |
| Primary key | `financial_correction_id` |
| Alternate candidate keys | — |
| Uniqueness when present | reversal_movement_id<br>replacement_movement_id |
| Foreign keys | FK-E17-1 `original_posting_id` → `ledger_posting` (`ledger_posting_id`)<br>FK-E17-2 `reversal_movement_id` → `financial_movement` (`financial_movement_id`) optional<br>FK-E17-3 `replacement_movement_id` → `financial_movement` (`financial_movement_id`) optional<br>FK-E17-4 `opened_by_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E17, UK-E17-1, UK-E17-2, FK-E17-1, FK-E17-2, FK-E17-3, FK-E17-4, NN-E17, DM-E17, LC-E06 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep original and corrective authorizations. Pending corrections leave official totals unchanged. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-005, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-014, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_correction_id` | Identifier | Mandatory | Identifies this financial correction across its history. |
| `opened_at` | Instant | Mandatory | When the correction was proposed. |
| `reason` | Text | Mandatory | Reason the original needs compensation. |
| `correction_stage` | Code | Mandatory | Progress of reversal and replacement. |
| `original_posting_id` | Identifier | Mandatory | Financial correction references Ledger posting through RE38. |
| `reversal_movement_id` | Identifier | Optional | Financial correction requests reversal Financial transaction through RE39. |
| `replacement_movement_id` | Identifier | Optional | Financial correction requests replacement Financial transaction through RE40. |
| `opened_by_actor_id` | Identifier | Mandatory | Financial correction opened by Historical actor through RE41. |

### L-E18

**`annual_budget`** · E · Business

The club’s overall plan for an approved reporting year

| Property | Definition |
| --- | --- |
| Conceptual sources | E18 · — |
| Primary key | `annual_budget_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-E18, NN-E18, DM-E18, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Keep past plans and revisions separate from annual membership policy. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-012, FR-FIN-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `annual_budget_id` | Identifier | Mandatory | Identifies this annual budget across its history. |
| `period_designation` | Text | Mandatory | Name of the overall financial year. |
| `period_start` | Date | Mandatory | Beginning of the planning horizon. |
| `period_end` | Date | Mandatory | End of the planning horizon. |
| `plan_standing` | Code | Mandatory | Whether the plan is approved and applicable. |

### L-E19

**`category_allocation`** · E · Business

Portion of an annual plan assigned to a financial category

| Property | Definition |
| --- | --- |
| Conceptual sources | E19 · RE42, RE43 |
| Primary key | `category_allocation_id` |
| Alternate candidate keys | annual_budget_id + financial_category_id |
| Uniqueness when present | — |
| Foreign keys | FK-E19-1 `annual_budget_id` → `annual_budget` (`annual_budget_id`)<br>FK-E19-2 `financial_category_id` → `financial_category` (`financial_category_id`) |
| Integrity | PK-E19, AK-E19-1, FK-E19-1, FK-E19-2, NN-E19, DM-E19, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain allocations and revised limits without adding to the plan. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | `undistributed` |
| Related requirements | FR-FIN-005, FR-FIN-012, FR-FIN-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `category_allocation_id` | Identifier | Mandatory | Identifies this category allocation across its history. |
| `allocation_purpose` | Text | Mandatory | What this share of the annual envelope funds. |
| `annual_budget_id` | Identifier | Mandatory | Category allocation references Annual budget through RE42. |
| `financial_category_id` | Identifier | Mandatory | Category allocation names category Financial category through RE43. |

### L-E20

**`event_allocation`** · E · Business

Portion of one category allocation reserved for an event

| Property | Definition |
| --- | --- |
| Conceptual sources | E20 · RE44, RE45 |
| Primary key | `event_allocation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E20-1 `category_allocation_id` → `category_allocation` (`category_allocation_id`)<br>FK-E20-2 `event_id` → `event` (`event_id`) |
| Integrity | PK-E20, FK-E20-1, FK-E20-2, NN-E20, DM-E20, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve one parent per allocation. The same event may draw concurrently from multiple categories. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-001, FR-EVT-002, FR-EVT-009, FR-FIN-012, FR-FIN-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `event_allocation_id` | Identifier | Mandatory | Identifies this event allocation across its history. |
| `purpose` | Text | Mandatory | Event expenditure covered by this subdivision. |
| `category_allocation_id` | Identifier | Mandatory | Event allocation references Category allocation through RE44. |
| `event_id` | Identifier | Mandatory | Event allocation funds event Event through RE45. |

### L-E21

**`budget_revision`** · E · Business

Dated edition of the authorized limit at one budget level

| Property | Definition |
| --- | --- |
| Conceptual sources | E21 · RE50, RE51, RE52, RE53 |
| Primary key | `budget_revision_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E21-1 `annual_budget_id` → `annual_budget` (`annual_budget_id`) optional<br>FK-E21-2 `category_allocation_id` → `category_allocation` (`category_allocation_id`) optional<br>FK-E21-3 `event_allocation_id` → `event_allocation` (`event_allocation_id`) optional<br>FK-E21-4 `recorder_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E21, FK-E21-1, FK-E21-2, FK-E21-3, FK-E21-4, NN-E21, DM-E21, LC-E07, LC-E08, LC-E10 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | One applicable edition per scope at evaluation. Keep history of every previous amount. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | `committed`, `posted_spend`, `available` |
| Related requirements | FR-FIN-012, FR-FIN-013, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | LC-E10 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `budget_revision_id` | Identifier | Mandatory | Identifies this budget revision across its history. |
| `allocated_limit` | Money | Mandatory | Total limit in this edition, not an increment. |
| `effective_at` | Instant | Mandatory | When this limit became applicable. |
| `reason` | Text | Mandatory | Why the limit was established or changed. |
| `annual_budget_id` | Identifier | Optional | Budget revision revises plan Annual budget through RE50. |
| `category_allocation_id` | Identifier | Optional | Budget revision revises category Category allocation through RE51. |
| `event_allocation_id` | Identifier | Optional | Budget revision revises event Event allocation through RE52. |
| `recorder_actor_id` | Identifier | Mandatory | Budget revision recorded by Historical actor through RE53. |

### L-E22

**`financial_commitment`** · E · Business

Amount of expenditure reserved against a plan

| Property | Definition |
| --- | --- |
| Conceptual sources | E22 · RE49 |
| Primary key | `financial_commitment_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E22-1 `expense_distribution_id` → `expense_distribution` (`expense_distribution_id`) |
| Integrity | PK-E22, FK-E22-1, NN-E22, DM-E22, LC-E07, LC-E08 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Reserve on qualifying cleared submission. Release on refusal or withdrawal, or convert once at posting. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-012, FR-FIN-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_commitment_id` | Identifier | Mandatory | Identifies this financial commitment across its history. |
| `committed_amount` | Money | Mandatory | Amount of the cost set aside. |
| `reserved_at` | Instant | Mandatory | When availability first reflects this portion. |
| `released_at` | Instant | Optional | When it stopped reserving funds. |
| `disposition` | Code | Mandatory | Whether outstanding, released or converted. |
| `expense_distribution_id` | Identifier | Mandatory | Financial commitment reserves share Expense distribution through RE49. |

### L-E23

**`expense_distribution`** · E · Business

Portion of an expense attributed to a category and potentially a nested event allocation

| Property | Definition |
| --- | --- |
| Conceptual sources | E23 · RE46, RE47, RE48 |
| Primary key | `expense_distribution_id` |
| Alternate candidate keys | movement_id + share_order |
| Uniqueness when present | — |
| Foreign keys | FK-E23-1 `movement_id` → `financial_movement` (`financial_movement_id`)<br>FK-E23-2 `category_allocation_id` → `category_allocation` (`category_allocation_id`)<br>FK-E23-3 `event_allocation_id` → `event_allocation` (`event_allocation_id`) optional |
| Integrity | PK-E23, AK-E23-1, FK-E23-1, FK-E23-2, FK-E23-3, NN-E23, DM-E23, LC-E07, LC-E08, LC-E10 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Allow multiple reconciled shares. Preserve each approved breakdown and applicable revisions and recheck material changes. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-005, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-012, FR-FIN-013 |
| Provisional constraints | LC-E10 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `expense_distribution_id` | Identifier | Mandatory | Identifies this expense distribution across its history. |
| `applied_amount` | Money | Mandatory | Part of the expense attributed to this budget path. |
| `attributed_at` | Instant | Mandatory | When the distribution was determined. |
| `distribution_basis` | Text | Mandatory | Reviewed split including order, calculation and disposition of rounding differences. |
| `movement_id` | Identifier | Mandatory | Expense distribution distributes expense Financial transaction through RE46. |
| `category_allocation_id` | Identifier | Mandatory | Expense distribution draws on category Category allocation through RE47. |
| `event_allocation_id` | Identifier | Optional | Expense distribution draws on event Event allocation through RE48. |
| `share_order` | Ordinal | Mandatory | Recorded share order for expense distribution. |

### L-E24

**`overrun_request`** · E · Business

Proposed exception to a particular effective limit for a defined expense

| Property | Definition |
| --- | --- |
| Conceptual sources | E24 · RE54, RE55, RE56 |
| Primary key | `overrun_request_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E24-1 `budget_revision_id` → `budget_revision` (`budget_revision_id`)<br>FK-E24-2 `financial_movement_id` → `financial_movement` (`financial_movement_id`)<br>FK-E24-3 `requester_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E24, FK-E24-1, FK-E24-2, FK-E24-3, NN-E24, DM-E24, LC-E05, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve exact basis and amount. Changed terms cannot reuse a decision. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-005, FR-FIN-007, FR-FIN-008, FR-FIN-009, FR-FIN-012, FR-FIN-013, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `overrun_request_id` | Identifier | Mandatory | Identifies this overrun request across its history. |
| `requested_excess` | Money | Mandatory | Specific amount beyond the applicable limit. |
| `submitted_at` | Instant | Mandatory | When exception authority was requested. |
| `justification` | Text | Mandatory | Business grounds for excess spending. |
| `budget_revision_id` | Identifier | Mandatory | Overrun request exceeds limit Budget revision through RE54. |
| `financial_movement_id` | Identifier | Mandatory | Overrun request covers expenditure Financial transaction through RE55. |
| `requester_actor_id` | Identifier | Mandatory | Overrun request requested by Historical actor through RE56. |

### L-E25

**`overrun_decision`** · E · Business

Independent presidential response to the excess request

| Property | Definition |
| --- | --- |
| Conceptual sources | E25 · RE57, RE58 |
| Primary key | `overrun_decision_id` |
| Alternate candidate keys | overrun_request_id |
| Uniqueness when present | — |
| Foreign keys | FK-E25-1 `overrun_request_id` → `overrun_request` (`overrun_request_id`)<br>FK-E25-2 `approver_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-E25, AK-E25-1, FK-E25-1, FK-E25-2, NN-E25, DM-E25, LC-E05, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain approval or refusal, reviewed limit and scope. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-013, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `overrun_decision_id` | Identifier | Mandatory | Identifies this overrun decision across its history. |
| `finding` | Code | Mandatory | Approve or reject |
| `decided_at` | Instant | Mandatory | When exception authority was determined. |
| `decision_basis` | Text | Mandatory | Reason for permitting or declining excess. |
| `overrun_request_id` | Identifier | Mandatory | Overrun decision references Overrun request through RE57. |
| `approver_actor_id` | Identifier | Mandatory | Overrun decision approved actor Historical actor through RE58. |

### L-E26

**`financial_statement`** · E · Business

Scoped monthly or annual statement as of an agreed instant

| Property | Definition |
| --- | --- |
| Conceptual sources | E26 · — |
| Primary key | `financial_statement_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-E26, NN-E26, DM-E26, LC-E09 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain issued statement parameters and exact as-of basis where required. Live dashboards remain calculations. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | `official_net` |
| Related requirements | FR-FIN-014, FR-FIN-015, FR-FIN-016 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_statement_id` | Identifier | Mandatory | Identifies this financial report across its history. |
| `period_kind` | Code | Mandatory | Monthly or annual |
| `from_date` | Date | Mandatory | Beginning of the period under review. |
| `through_date` | Date | Mandatory | Last included local date. The next local period start is exclusive. |
| `as_of` | Instant | Mandatory | Recognition cutoff for this statement. |
| `report_scope` | Text | Mandatory | Approved filters and authorized detail. |
| `issued_at` | Instant | Mandatory | Recorded issued at for financial statement. |
| `recognition_period_start` | Instant | Mandatory | Recorded recognition period start for financial statement. |
| `next_recognition_period_start` | Instant | Mandatory | Recorded next recognition period start for financial statement. |

### L-E27

**`report_export`** · E · Business

A request and its resulting authorized financial rendition

| Property | Definition |
| --- | --- |
| Conceptual sources | E27 · RE60, RE61, RE62 |
| Primary key | `report_export_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E27-1 `financial_statement_id` → `financial_statement` (`financial_statement_id`)<br>FK-E27-2 `requester_actor_id` → `historical_actor` (`historical_actor_id`)<br>FK-E27-3 `artifact_asset_id` → `media_asset` (`media_asset_id`) optional |
| Integrity | PK-E27, FK-E27-1, FK-E27-2, FK-E27-3, NN-E27, DM-E27, LC-E09 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Pending may have no output. Retain outcome and recheck download rights even after generation. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-009, FR-FIN-014, FR-FIN-015, FR-FIN-016, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `report_export_id` | Identifier | Mandatory | Identifies this report export across its history. |
| `requested_at` | Instant | Mandatory | When the authorized export was requested. |
| `format` | Code | Mandatory | PDF or Excel |
| `outcome` | Code | Mandatory | Progress or result of the rendition request. |
| `produced_at` | Instant | Optional | When the finished rendition became available. |
| `financial_statement_id` | Identifier | Mandatory | Report export references Financial report through RE60. |
| `requester_actor_id` | Identifier | Mandatory | Report export requested by Historical actor through RE61. |
| `artifact_asset_id` | Identifier | Optional | Report export delivers artifact Media asset through RE62. |

### L-E28

**`receipt_reconciliation`** · E · Business

One documented review or redistribution of part of a receipt

| Property | Definition |
| --- | --- |
| Conceptual sources | E28 · RE64, RE66, RE67 |
| Primary key | `receipt_reconciliation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E28-1 `payment_receipt_id` → `payment_receipt` (`payment_receipt_id`)<br>FK-E28-2 `reconciler_actor_id` → `historical_actor` (`historical_actor_id`)<br>FK-E28-3 `redistribution_authorizer_id` → `historical_actor` (`historical_actor_id`) optional |
| Integrity | PK-E28, FK-E28-1, FK-E28-2, FK-E28-3, NN-E28, DM-E28, LC-E02, LC-E04, LC-S02, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain instructions, classification and prior actions. Wholly unmatched money remains outside the payout path. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-004, FR-FIN-006, FR-FIN-017, FR-GOV-007, FR-ID-008, FR-SHR-007 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `receipt_reconciliation_id` | Identifier | Mandatory | Identifies one receipt reconciliation. |
| `reviewed_amount` | Money | Mandatory | Portion of the actual receipt under reconciliation. |
| `fund_status` | Code | Mandatory | Available, reserved for review, allocated or returned at this review. |
| `reviewed_at` | Instant | Mandatory | Time of treasury reconciliation. |
| `instructions` | Text | Optional | Documented direction for redistribution. |
| `authorization_evidence` | Text | Optional | Independent outcome, time and materiality basis. |
| `payment_receipt_id` | Identifier | Mandatory | Receipt reconciliation reconciles receipt Payment receipt through RE64. |
| `reconciler_actor_id` | Identifier | Mandatory | Receipt reconciliation reconciled by Historical actor through RE66. |
| `redistribution_authorizer_id` | Identifier | Optional | Receipt reconciliation redistribution authorized by Historical actor through RE67. |

### L-E29

**`receipt_fund_hold`** · E · Business

Isolate a reserved amount of a receipt from ordinary availability without double counting

| Property | Definition |
| --- | --- |
| Conceptual sources | E03, E04, E08, E28 · — |
| Primary key | `receipt_fund_hold_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E29-1 `reconciliation_id` → `receipt_reconciliation` (`receipt_reconciliation_id`)<br>FK-E29-2 `payment_allocation_id` → `payment_allocation` (`payment_allocation_id`) optional<br>FK-E29-3 `refund_review_id` → `refund_review` (`refund_review_id`) optional |
| Integrity | PK-E29, FK-E29-1, FK-E29-2, FK-E29-3, NN-E29, DM-E29, LC-E02, LC-E04, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-017, FR-FIN-018 |
| Provisional constraints | LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `receipt_fund_hold_id` | Identifier | Mandatory | Stable record identifier. |
| `reconciliation_id` | Identifier | Mandatory | Recorded reconciliation id for receipt fund hold. |
| `payment_allocation_id` | Identifier | Optional | Recorded payment allocation id for receipt fund hold. |
| `refund_review_id` | Identifier | Optional | Recorded refund review id for receipt fund hold. |
| `amount` | Money | Mandatory | Recorded amount for receipt fund hold. |
| `held_at` | Instant | Mandatory | Recorded held at for receipt fund hold. |
| `released_at` | Instant | Optional | Recorded released at for receipt fund hold. |
| `release_reason` | Text | Optional | Recorded release reason for receipt fund hold. |

### L-E30

**`posting_budget_use`** · E · Business

Preserve exact official budget attribution and compensating effects

| Property | Definition |
| --- | --- |
| Conceptual sources | E16, E23 · — |
| Primary key | `ledger_posting_id` + `expense_distribution_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-E30-1 `ledger_posting_id` → `ledger_posting` (`ledger_posting_id`)<br>FK-E30-2 `expense_distribution_id` → `expense_distribution` (`expense_distribution_id`) |
| Integrity | PK-E30, FK-E30-1, FK-E30-2, NN-E30, DM-E30, LC-E07, LC-E10 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-008, FR-FIN-009, FR-FIN-012, FR-FIN-013, FR-FIN-014 |
| Provisional constraints | LC-E10 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `ledger_posting_id` | Identifier | Mandatory | Recorded ledger posting id for posting budget use. |
| `expense_distribution_id` | Identifier | Mandatory | Recorded expense distribution id for posting budget use. |
| `recognized_amount` | SignedMoney | Mandatory | Recorded recognized amount for posting budget use. |

### L-E31

**`refund_review_origin`** · E · Business

Keep cause-specific evidence and deduplicate cancellation and late-money reviews

| Property | Definition |
| --- | --- |
| Conceptual sources | E08, B01, B08, E03 · — |
| Primary key | `refund_review_origin_id` |
| Alternate candidate keys | refund_review_id |
| Uniqueness when present | — |
| Foreign keys | FK-E31-1 `refund_review_id` → `refund_review` (`refund_review_id`)<br>FK-E31-2 `cancelled_event_id` → `event` (`event_id`) optional<br>FK-E31-3 `cancelled_registration_id` → `event_registration` (`event_registration_id`) optional<br>FK-E31-4 `late_receipt_id` → `payment_receipt` (`payment_receipt_id`) optional |
| Integrity | PK-E31, AK-E31-1, FK-E31-1, FK-E31-2, FK-E31-3, FK-E31-4, NN-E31, DM-E31, LC-B04, LC-E04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve source-version identity and justified history. Apply the owning domain lifecycle. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-EVT-001, FR-EVT-002, FR-EVT-003, FR-EVT-004, FR-EVT-006, FR-EVT-007, FR-EVT-008, FR-EVT-009, FR-EVT-010, FR-FIN-004, FR-FIN-006, FR-FIN-011, FR-FIN-017, FR-FIN-018 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_review_origin_id` | Identifier | Mandatory | Stable record identifier. |
| `refund_review_id` | Identifier | Mandatory | Recorded refund review id for refund review origin. |
| `cancelled_event_id` | Identifier | Optional | Recorded cancelled event id for refund review origin. |
| `cancelled_registration_id` | Identifier | Optional | Recorded cancelled registration id for refund review origin. |
| `late_receipt_id` | Identifier | Optional | Recorded late receipt id for refund review origin. |
| `recorded_at` | Instant | Mandatory | Recorded recorded at for refund review origin. |

### L-RE12

**`verification_allocation`** · E · Business

Preserve payment verification checks allocation payment allocation.

| Property | Definition |
| --- | --- |
| Conceptual sources | E05, E04 · RE12 |
| Primary key | `payment_verification_id` + `payment_allocation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE12-1 `payment_verification_id` → `payment_verification` (`payment_verification_id`)<br>FK-RE12-2 `payment_allocation_id` → `payment_allocation` (`payment_allocation_id`) |
| Integrity | PK-RE12, FK-RE12-1, FK-RE12-2, NN-RE12, DM-RE12, LC-E02, LC-E03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | The check covers actual portions of that receipt. Only positively verified effective portions count. Reverify every replacement. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-003, FR-FIN-006, FR-FIN-011, FR-FIN-017 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `payment_verification_id` | Identifier | Mandatory | Participant E05 in RE12. |
| `payment_allocation_id` | Identifier | Mandatory | Participant E04 in RE12. |

### L-RE25

**`refund_execution_share`** · E · Business

Preserve refund execution returns portion reviewed portion.

| Property | Definition |
| --- | --- |
| Conceptual sources | E11, E09 · RE25 |
| Primary key | `refund_execution_id` + `reviewed_portion_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE25-1 `refund_execution_id` → `refund_execution` (`refund_execution_id`)<br>FK-RE25-2 `reviewed_portion_id` → `refund_reviewed_portion` (`refund_reviewed_portion_id`) |
| Integrity | PK-RE25, FK-RE25-1, FK-RE25-2, NN-RE25, DM-RE25, LC-E02, LC-E04, LC-E08, LC-E10, LC-E11 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Trace each actual payout to one or more authorized reviewed shares. Shares sum exactly to that execution. Bound cumulative returns across cases. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-011, FR-FIN-018 |
| Provisional constraints | LC-E10, LC-E11 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_execution_id` | Identifier | Mandatory | Participant E11 in RE25. |
| `reviewed_portion_id` | Identifier | Mandatory | Participant E09 in RE25. |
| `returned_share` | Money | Mandatory | Part of this execution applied to this reviewed portion |

### L-RE34

**`verification_document`** · E · Business

Preserve payment verification examines evidence supporting document.

| Property | Definition |
| --- | --- |
| Conceptual sources | E05, E14 · RE34 |
| Primary key | `payment_verification_id` + `supporting_document_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE34-1 `payment_verification_id` → `payment_verification` (`payment_verification_id`)<br>FK-RE34-2 `supporting_document_id` → `supporting_document` (`supporting_document_id`) |
| Integrity | PK-RE34, FK-RE34-1, FK-RE34-2, NN-RE34, DM-RE34 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Only relevant cleared evidence is usable. A manual check with no required file still records its basis. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-003, FR-FIN-005, FR-FIN-006, FR-FIN-007, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `payment_verification_id` | Identifier | Mandatory | Participant E05 in RE34. |
| `supporting_document_id` | Identifier | Mandatory | Participant E14 in RE34. |

### L-RE59

**`statement_posting`** · E · Business

Preserve financial report includes posting ledger posting.

| Property | Definition |
| --- | --- |
| Conceptual sources | E26, E16 · RE59 |
| Primary key | `financial_statement_id` + `ledger_posting_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE59-1 `financial_statement_id` → `financial_statement` (`financial_statement_id`)<br>FK-RE59-2 `ledger_posting_id` → `ledger_posting` (`ledger_posting_id`) |
| Integrity | PK-RE59, FK-RE59-1, FK-RE59-2, NN-RE59, DM-RE59, LC-E09 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Select distinct official postings at cutoff by posting period, including corrections in their own periods. Keep economic dates separate and preserve issued scope. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-008, FR-FIN-009, FR-FIN-014, FR-FIN-015, FR-FIN-016 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_statement_id` | Identifier | Mandatory | Participant E26 in RE59. |
| `ledger_posting_id` | Identifier | Mandatory | Participant E16 in RE59. |

### L-RE63

**`statement_public_summary`** · E · Business

Preserve financial report summarized in content release.

| Property | Definition |
| --- | --- |
| Conceptual sources | E26, D05 · RE63 |
| Primary key | `financial_statement_id` + `content_release_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE63-1 `financial_statement_id` → `financial_statement` (`financial_statement_id`)<br>FK-RE63-2 `content_release_id` → `content_release` (`content_release_id`) |
| Integrity | PK-RE63, FK-RE63-1, FK-RE63-2, NN-RE63, DM-RE63 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Optional aggregate release only if enabled and separately reviewed. Never expose evidence or raw private totals. Grouping provisional. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-001, FR-CMS-002, FR-CMS-003, FR-CMS-007, FR-FIN-014, FR-FIN-015, FR-FIN-016 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `financial_statement_id` | Identifier | Mandatory | Participant E26 in RE63. |
| `content_release_id` | Identifier | Mandatory | Participant D05 in RE63. |

### L-RE65

**`reconciliation_allocation`** · E · Business

Preserve receipt reconciliation reconciles portions payment allocation.

| Property | Definition |
| --- | --- |
| Conceptual sources | E28, E04 · RE65 |
| Primary key | `receipt_reconciliation_id` + `payment_allocation_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE65-1 `receipt_reconciliation_id` → `receipt_reconciliation` (`receipt_reconciliation_id`)<br>FK-RE65-2 `payment_allocation_id` → `payment_allocation` (`payment_allocation_id`) |
| Integrity | PK-RE65, FK-RE65-1, FK-RE65-2, NN-RE65, DM-RE65 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Match the original receipt, debtor and correction chain. No portion is invented for a residual without a charge. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-004, FR-FIN-006, FR-FIN-011, FR-FIN-017 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `receipt_reconciliation_id` | Identifier | Mandatory | Participant E28 in RE65. |
| `payment_allocation_id` | Identifier | Mandatory | Participant E04 in RE65. |

### L-RE68

**`distribution_budget_revision`** · E · Business

Preserve expense distribution checked against budget revision.

| Property | Definition |
| --- | --- |
| Conceptual sources | E23, E21 · RE68 |
| Primary key | `expense_distribution_id` + `budget_revision_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE68-1 `expense_distribution_id` → `expense_distribution` (`expense_distribution_id`)<br>FK-RE68-2 `budget_revision_id` → `budget_revision` (`budget_revision_id`) |
| Integrity | PK-RE68, FK-RE68-1, FK-RE68-2, NN-RE68, DM-RE68, LC-E07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve each applicable annual, category and event revision for the approved distribution. Recheck changes before consumption. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-012, FR-FIN-013 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `expense_distribution_id` | Identifier | Mandatory | Participant E23 in RE68. |
| `budget_revision_id` | Identifier | Mandatory | Participant E21 in RE68. |

### L-RE69

**`refund_authorized_share`** · E · Business

Preserve refund decision authorizes portions reviewed portion.

| Property | Definition |
| --- | --- |
| Conceptual sources | E10, E09 · RE69 |
| Primary key | `refund_decision_id` + `reviewed_portion_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RE69-1 `refund_decision_id` → `refund_decision` (`refund_decision_id`)<br>FK-RE69-2 `reviewed_portion_id` → `refund_reviewed_portion` (`refund_reviewed_portion_id`) |
| Integrity | PK-RE69, FK-RE69-1, FK-RE69-2, NN-RE69, DM-RE69, LC-E04, LC-E08, LC-E10 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Each positive decision authorizes specific examined shares in its own review. Refusals grant nothing. Revisions cannot duplicate prior authority. |
| Sensitivity | Financially sensitive · role-restricted |
| Derived attributes | — |
| Related requirements | FR-FIN-011, FR-FIN-018 |
| Provisional constraints | LC-E10 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `refund_decision_id` | Identifier | Mandatory | Participant E10 in RE69. |
| `reviewed_portion_id` | Identifier | Mandatory | Participant E09 in RE69. |
| `authorized_share` | Money | Mandatory | Part of the decision authorized against a reviewed portion. |

## S · Shared concepts and accountability

### L-RS05

**`privacy_request_asset`** · S · Business

Preserve privacy request identifies media media asset.

| Property | Definition |
| --- | --- |
| Conceptual sources | S03, D07 · RS05 |
| Primary key | `privacy_request_id` + `media_asset_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RS05-1 `privacy_request_id` → `privacy_request` (`privacy_request_id`)<br>FK-RS05-2 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-RS05, FK-RS05-1, FK-RS05-2, NN-RS05, DM-RS05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Removal requires media in scope once identified. A case may cover multiple uses. No deletion by mere reference. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-006, FR-CMS-007, FR-CMS-008, FR-CMS-009, FR-ID-008, FR-SHR-009 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_request_id` | Identifier | Mandatory | Participant S03 in RS05. |
| `media_asset_id` | Identifier | Mandatory | Participant D07 in RS05. |

### L-RS08

**`disposition_posting`** · S · Business

Preserve privacy disposition preserves finance ledger posting.

| Property | Definition |
| --- | --- |
| Conceptual sources | S04, E16 · RS08 |
| Primary key | `privacy_disposition_id` + `ledger_posting_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RS08-1 `privacy_disposition_id` → `privacy_disposition` (`privacy_disposition_id`)<br>FK-RS08-2 `ledger_posting_id` → `ledger_posting` (`ledger_posting_id`) |
| Integrity | PK-RS08, FK-RS08-1, FK-RS08-2, NN-RS08, DM-RS08, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | When necessary document the justified posting history retained for this disposition. Exact granularity provisional. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-009, FR-FIN-008, FR-FIN-009, FR-FIN-014, FR-ID-008, FR-SHR-010 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_disposition_id` | Identifier | Mandatory | Participant S04 in RS08. |
| `ledger_posting_id` | Identifier | Mandatory | Participant E16 in RS08. |

### L-RS09

**`disposition_mandate`** · S · Business

Preserve privacy disposition preserves mandate leadership mandate.

| Property | Definition |
| --- | --- |
| Conceptual sources | S04, A16 · RS09 |
| Primary key | `privacy_disposition_id` + `presidential_mandate_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RS09-1 `privacy_disposition_id` → `privacy_disposition` (`privacy_disposition_id`)<br>FK-RS09-2 `presidential_mandate_id` → `presidential_mandate` (`presidential_mandate_id`) |
| Integrity | PK-RS09, FK-RS09-1, FK-RS09-2, NN-RS09, DM-RS09, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Where justified keep governance and term continuity after access ends. Exact granularity provisional. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-004, FR-CMS-009, FR-GOV-008, FR-GOV-009, FR-ID-008, FR-SHR-010 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_disposition_id` | Identifier | Mandatory | Participant S04 in RS09. |
| `presidential_mandate_id` | Identifier | Mandatory | Participant A16 in RS09. |

### L-RS10

**`disposition_audit`** · S · Business

Preserve privacy disposition preserves evidence audit event.

| Property | Definition |
| --- | --- |
| Conceptual sources | S04, S02 · RS10 |
| Primary key | `privacy_disposition_id` + `audit_event_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-RS10-1 `privacy_disposition_id` → `privacy_disposition` (`privacy_disposition_id`)<br>FK-RS10-2 `audit_event_id` → `audit_event` (`audit_event_id`) |
| Integrity | PK-RS10, FK-RS10-1, FK-RS10-2, NN-RS10, DM-RS10, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain justified administrative and decision evidence only. Exact scope and exceptions require review. |
| Sensitivity | Role-restricted |
| Derived attributes | — |
| Related requirements | FR-CMS-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-010 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_disposition_id` | Identifier | Mandatory | Participant S04 in RS10. |
| `audit_event_id` | Identifier | Mandatory | Participant S02 in RS10. |

### L-S01

**`historical_actor`** · S · Business

Protected attribution of an authorized individual or system operation

| Property | Definition |
| --- | --- |
| Conceptual sources | S01 · RS01 |
| Primary key | `historical_actor_id` |
| Alternate candidate keys | — |
| Uniqueness when present | person_id |
| Foreign keys | FK-S01-1 `person_id` → `person` (`person_id`) optional |
| Integrity | PK-S01, UK-S01-1, FK-S01-1, NN-S01, DM-S01, LC-A06, LC-E05, LC-S01, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Use a stable minimal attribution. A service never satisfies a human approval. Unlink only under qualified disposition. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-GOV-006, FR-GOV-007, FR-ID-001, FR-ID-007, FR-ID-008, FR-ID-009, FR-SHR-007 |
| Provisional constraints | LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `historical_actor_id` | Identifier | Mandatory | Identifies this historical actor across its history. |
| `actor_kind` | Code | Mandatory | Person or authorized service |
| `authority_description` | Text | Mandatory | Minimal context for historical attribution without live login credentials. |
| `person_id` | Identifier | Optional | Historical actor attributes person Person through RS01. |

### L-S02

**`audit_event`** · S · Business

Time-specific evidence of an administrative, access or security outcome

| Property | Definition |
| --- | --- |
| Conceptual sources | S02 · RA36, RE70, RS02 |
| Primary key | `audit_event_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-S02-1 `historical_actor_id` → `historical_actor` (`historical_actor_id`) optional<br>FK-S02-2 `succession_request_id` → `succession_request` (`succession_request_id`) optional<br>FK-S02-3 `refund_review_id` → `refund_review` (`refund_review_id`) optional |
| Integrity | PK-S02, FK-S02-1, FK-S02-2, FK-S02-3, NN-S02, DM-S02, LC-A07, LC-S01 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve authorized and denied attempts with protected attribution, subject to justified retention. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-EVT-008, FR-FIN-011, FR-FIN-018, FR-GOV-007, FR-GOV-009, FR-ID-008, FR-SHR-007 |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `audit_event_id` | Identifier | Mandatory | Identifies this audit event across its history. |
| `occurred_at` | Instant | Mandatory | When the observed operation occurred. |
| `action` | Text | Mandatory | Business operation attempted. |
| `result` | Code | Mandatory | Observed success, denial or failure. |
| `reason` | Text | Optional | Permitted explanation of outcome. |
| `subject_description` | Text | Mandatory | Minimal historical description of affected fact or attempt |
| `authority_exercised` | Text | Optional | Effective authority or purpose relied on. |
| `historical_actor_id` | Identifier | Optional | Audit event records actor Historical actor through RS02. |
| `succession_request_id` | Identifier | Optional | Audit event references Succession request through RA36. |
| `refund_review_id` | Identifier | Optional | Audit event references Refund review through RE70. |
| `case_checkpoint` | Code | Optional | Recorded case checkpoint for audit event. |

### L-S03

**`privacy_request`** · S · Business

Controlled case for account deletion, media removal or other authorized rights handling

| Property | Definition |
| --- | --- |
| Conceptual sources | S03 · RS03, RS04 |
| Primary key | `privacy_request_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-S03-1 `account_identity_id` → `account_identity` (`account_identity_id`) optional<br>FK-S03-2 `media_subject_id` → `media_subject` (`media_subject_id`) optional |
| Integrity | PK-S03, FK-S03-1, FK-S03-2, NN-S03, DM-S03, LC-S01, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Retain case evidence as justified. Media subjects may request removal without accounts. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-008, FR-ID-001, FR-ID-002, FR-ID-004, FR-ID-006, FR-ID-008 |
| Provisional constraints | LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_request_id` | Identifier | Mandatory | Identifies this privacy request across its history. |
| `request_kind` | Code | Mandatory | Account deletion or media removal within V1 |
| `received_at` | Instant | Mandatory | When the request arrived. |
| `requested_scope` | Text | Mandatory | Data or access rights affected. |
| `authority_evidence` | Text | Optional | Evidence of requester authority before disposition. |
| `case_standing` | Code | Mandatory | Progress toward verified resolution. |
| `closed_at` | Instant | Optional | When all required dispositions were recorded. |
| `account_identity_id` | Identifier | Optional | Privacy request concerns account Account identity through RS03. |
| `media_subject_id` | Identifier | Optional | Privacy request represents subject Media subject through RS04. |

### L-S04

**`privacy_disposition`** · S · Business

Decision and action for one information scope under an applicable retention rule

| Property | Definition |
| --- | --- |
| Conceptual sources | S04 · RS06, RS07, RS11 |
| Primary key | `privacy_disposition_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-S04-1 `privacy_request_id` → `privacy_request` (`privacy_request_id`) optional<br>FK-S04-2 `decider_actor_id` → `historical_actor` (`historical_actor_id`)<br>FK-S04-3 `retention_policy_edition_id` → `retention_policy_edition` (`retention_policy_edition_id`) |
| Integrity | PK-S04, FK-S04-1, FK-S04-2, FK-S04-3, NN-S04, DM-S04, LC-S01, LC-S04, LC-S05 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Apply the purpose-specific policy to a request scope or a scheduled disposition. Record holds, copies and evidence of completion. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-008, FR-CMS-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-010 |
| Provisional constraints | LC-S04, LC-S05 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `privacy_disposition_id` | Identifier | Mandatory | Identifies this privacy disposition across its history. |
| `information_class` | Text | Mandatory | Category of information under review. |
| `decision_basis` | Text | Mandatory | Justification for removal, restriction or retention. |
| `action` | Code | Mandatory | Selected treatment of this category. |
| `decided_at` | Instant | Mandatory | When the authorized determination occurred. |
| `applied_at` | Instant | Optional | When that treatment took effect. |
| `review_due` | Date | Optional | Next required review where applicable. |
| `affected_scope` | Text | Mandatory | Protected record or copy scope subject to this disposition. |
| `trigger_time` | Instant | Mandatory | When the applicable purpose-specific condition occurred. |
| `completion_evidence` | Text | Optional | Proof of actions and copy treatment. |
| `privacy_request_id` | Identifier | Optional | Privacy disposition references Privacy request through RS06. |
| `decider_actor_id` | Identifier | Mandatory | Privacy disposition decided by Historical actor through RS07. |
| `retention_policy_edition_id` | Identifier | Mandatory | Privacy disposition applies schedule Retention policy edition through RS11. |

### L-S06

**`retention_policy_edition`** · S · Business

One version of a retention rule for a purpose and category

| Property | Definition |
| --- | --- |
| Conceptual sources | S06 · — |
| Primary key | `retention_policy_edition_id` |
| Alternate candidate keys | purpose + information_class + policy_version |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-S06, AK-S06-1, NN-S06, DM-S06, LC-S01, LC-S02, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Preserve the applicable edition and evidence of authority. No effective rule without qualified confirmation. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-ID-008, FR-SHR-010 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `retention_policy_edition_id` | Identifier | Mandatory | Identifies one retention policy edition. |
| `policy_version` | Text | Mandatory | Applicable approved schedule edition. |
| `purpose` | Text | Mandatory | Documented justification for the processing purpose. |
| `information_class` | Code | Mandatory | Category governed by this edition. |
| `trigger` | Text | Mandatory | Event that starts the approved schedule. |
| `duration_or_end_condition` | Text | Mandatory | Approved interval or event ending necessary retention. |
| `authority_evidence` | Text | Mandatory | Evidence and approved basis for applying the rule. |
| `disposition_rule` | Text | Mandatory | Authorized action when due, including applicable copies. |
| `confirmed_at` | Instant | Optional | Recorded confirmed at for retention policy edition. |

### L-S07

**`retention_hold`** · S · Business

One authorized exception delaying disposition within a defined scope

| Property | Definition |
| --- | --- |
| Conceptual sources | S07 · RS12, RS13 |
| Primary key | `retention_hold_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | FK-S07-1 `privacy_disposition_id` → `privacy_disposition` (`privacy_disposition_id`)<br>FK-S07-2 `authorizer_actor_id` → `historical_actor` (`historical_actor_id`) |
| Integrity | PK-S07, FK-S07-1, FK-S07-2, NN-S07, DM-S07, LC-S01, LC-S04 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Review each exception and preserve release evidence. A hold on one scope cannot revive access or extend other scopes. |
| Sensitivity | Role-restricted · personally or security-sensitive |
| Derived attributes | — |
| Related requirements | FR-CMS-009, FR-GOV-007, FR-ID-008, FR-SHR-007, FR-SHR-010 |
| Provisional constraints | LC-S04 |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `retention_hold_id` | Identifier | Mandatory | Identifies one retention hold. |
| `grounds` | Text | Mandatory | Documented reason and scope of this hold. |
| `effective_from` | Instant | Mandatory | Start of the exception. |
| `review_due` | Date | Mandatory | Required reassessment date. |
| `released_at` | Instant | Optional | Recorded release of this hold. |
| `privacy_disposition_id` | Identifier | Mandatory | Retention hold defers disposition Privacy disposition through RS12. |
| `authorizer_actor_id` | Identifier | Mandatory | Retention hold hold authorized by Historical actor through RS13. |

## Infrastructure candidates

### L-I01

**`transactional_outbox`** · S · Infrastructure

Commit a work intent with its domain effect

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `intent_id` |
| Alternate candidate keys | producer_module + event_kind + effect_ref |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-I01, AK-I01-1, NN-I01, DM-I01, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `intent_id` | Identifier | Mandatory | Operational intent id. |
| `producer_module` | Code | Mandatory | Operational producer module. |
| `event_kind` | Code | Mandatory | Operational event kind. |
| `effect_ref` | OpaqueReference | Mandatory | Operational effect ref. |
| `occurred_at` | Instant | Mandatory | Operational occurred at. |
| `state` | Code | Mandatory | Operational state. |
| `protected_payload` | Evidence | Optional | Operational protected payload. |

### L-I02

**`background_job`** · S · Infrastructure

Schedule and invoke idempotent work using a source intent

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `job_id` |
| Alternate candidate keys | intent_id + work_kind |
| Uniqueness when present | — |
| Foreign keys | FK-I02-1 `intent_id` → `transactional_outbox` (`intent_id`) |
| Integrity | PK-I02, AK-I02-1, FK-I02-1, NN-I02, DM-I02, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `job_id` | Identifier | Mandatory | Operational job id. |
| `intent_id` | Identifier | Mandatory | Operational intent id. |
| `work_kind` | Code | Mandatory | Operational work kind. |
| `eligible_at` | Instant | Mandatory | Operational eligible at. |
| `state` | Code | Mandatory | Operational state. |
| `attempt_limit` | Ordinal | Mandatory | Operational attempt limit. |

### L-I03

**`job_attempt`** · S · Infrastructure

Preserve retries and errors independently of job scheduling

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `attempt_id` |
| Alternate candidate keys | job_id + attempt_number |
| Uniqueness when present | — |
| Foreign keys | FK-I03-1 `job_id` → `background_job` (`job_id`) |
| Integrity | PK-I03, AK-I03-1, FK-I03-1, NN-I03, DM-I03, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `attempt_id` | Identifier | Mandatory | Operational attempt id. |
| `job_id` | Identifier | Mandatory | Operational job id. |
| `attempt_number` | Ordinal | Mandatory | Operational attempt number. |
| `started_at` | Instant | Mandatory | Operational started at. |
| `outcome` | Code | Mandatory | Operational outcome. |
| `finished_at` | Instant | Optional | Operational finished at. |
| `redacted_error` | Text | Optional | Operational redacted error. |

### L-I04

**`delivery_deduplication`** · C · Infrastructure

Record one logical channel request for a delivery despite retry or timeout

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `receipt_id` |
| Alternate candidate keys | delivery_id + dispatch_key<br>dispatch_key |
| Uniqueness when present | — |
| Foreign keys | FK-I04-1 `delivery_id` → `notification_delivery` (`notification_delivery_id`) |
| Integrity | PK-I04, AK-I04-1, AK-I04-2, FK-I04-1, NN-I04, DM-I04, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `receipt_id` | Identifier | Mandatory | Operational receipt id. |
| `delivery_id` | Identifier | Mandatory | Operational delivery id. |
| `dispatch_key` | OpaqueReference | Mandatory | Operational dispatch key. |
| `outcome` | Code | Mandatory | Operational outcome. |
| `provider_reference` | OpaqueReference | Optional | Operational provider reference. |

### L-I05

**`idempotency_record`** · S · Infrastructure

Correlate bounded retries with committed commands

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `record_id` |
| Alternate candidate keys | operation_scope + requester_scope + request_key |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-I05, AK-I05-1, NN-I05, DM-I05, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `record_id` | Identifier | Mandatory | Operational record id. |
| `operation_scope` | Code | Mandatory | Operational operation scope. |
| `requester_scope` | OpaqueReference | Mandatory | Operational requester scope. |
| `request_key` | OpaqueReference | Mandatory | Operational request key. |
| `input_fingerprint` | OpaqueReference | Mandatory | Operational input fingerprint. |
| `outcome_ref` | OpaqueReference | Optional | Operational outcome ref. |
| `expires_at` | Instant | Mandatory | Operational expires at. |

### L-I06

**`worker_lease`** · S · Infrastructure

Coordinate work claims and fence stale workers

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `lease_id` |
| Alternate candidate keys | job_id + lease_generation |
| Uniqueness when present | — |
| Foreign keys | FK-I06-1 `job_id` → `background_job` (`job_id`) |
| Integrity | PK-I06, AK-I06-1, FK-I06-1, NN-I06, DM-I06, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `lease_id` | Identifier | Mandatory | Operational lease id. |
| `job_id` | Identifier | Mandatory | Operational job id. |
| `lease_generation` | Ordinal | Mandatory | Operational lease generation. |
| `worker_ref` | OpaqueReference | Mandatory | Operational worker ref. |
| `acquired_at` | Instant | Mandatory | Operational acquired at. |
| `expires_at` | Instant | Mandatory | Operational expires at. |
| `released_at` | Instant | Optional | Operational released at. |

### L-I07

**`object_inventory`** · D · Infrastructure

Bind a vetted logical asset to external version and verified technical metadata

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `inventory_id` |
| Alternate candidate keys | provider_namespace + object_version |
| Uniqueness when present | — |
| Foreign keys | FK-I07-1 `media_asset_id` → `media_asset` (`media_asset_id`) |
| Integrity | PK-I07, AK-I07-1, FK-I07-1, NN-I07, DM-I07 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `inventory_id` | Identifier | Mandatory | Operational inventory id. |
| `media_asset_id` | Identifier | Mandatory | Operational media asset id. |
| `provider_namespace` | Code | Mandatory | Operational provider namespace. |
| `object_version` | ExternalObject | Mandatory | Operational object version. |
| `checksum` | OpaqueReference | Optional | Operational checksum. |
| `scan_outcome` | Code | Mandatory | Operational scan outcome. |
| `observed_at` | Instant | Mandatory | Operational observed at. |

### L-I08

**`export_job_link`** · E · Infrastructure

Track scheduled rendering and projection delivery separately from E27

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `export_job_link_id` |
| Alternate candidate keys | report_export_id + job_id |
| Uniqueness when present | — |
| Foreign keys | FK-I08-1 `report_export_id` → `report_export` (`report_export_id`)<br>FK-I08-2 `job_id` → `background_job` (`job_id`) |
| Integrity | PK-I08, AK-I08-1, FK-I08-1, FK-I08-2, NN-I08, DM-I08, LC-S03 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `export_job_link_id` | Identifier | Mandatory | Operational export job link id. |
| `report_export_id` | Identifier | Mandatory | Operational report export id. |
| `job_id` | Identifier | Mandatory | Operational job id. |

### L-I09

**`security_operation_record`** · S · Infrastructure

Retain authorized short-lived operational evidence for recovery and isolation

| Property | Definition |
| --- | --- |
| Conceptual sources | — · — |
| Primary key | `record_id` |
| Alternate candidate keys | — |
| Uniqueness when present | — |
| Foreign keys | — |
| Integrity | PK-I09, NN-I09, DM-I09 · Association conditions in the [mapping](conceptual_to_logical_mapping.md) |
| Historical behavior | Bound retries and retention by confirmed operational need. Preserve authoritative domain evidence separately. |
| Sensitivity | Infrastructure-only · security-sensitive |
| Derived attributes | — |
| Related requirements | FR-SHR-006, FR-SHR-007, FR-SHR-008 as applicable |
| Provisional constraints | — |

| Attribute | Logical domain | Presence | Fact |
| --- | --- | --- | --- |
| `record_id` | Identifier | Mandatory | Operational record id. |
| `operation_kind` | Code | Mandatory | Operational operation kind. |
| `observed_at` | Instant | Mandatory | Operational observed at. |
| `outcome` | Code | Mandatory | Operational outcome. |
| `safe_context` | Evidence | Optional | Operational safe context. |
| `review_at` | Instant | Optional | Operational review at. |
