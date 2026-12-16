# A · Identity and governance

A02 maps a trusted external subject to the application account. Student verification, permanent membership, current annual term, dues and role authority are distinct. Original number and reviewed program or level remain usable historically. The assignment comparison configuration must come from ESTIN. Annual terms preserve a stable club number across gaps. Presidency derives from its matching dated grant, successful handover and current eligibility. Suspension and vacancy boundaries are checked with the effective account and assurance before privilege use.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Identity, authentication and academic review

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
    academic_identifier_assignment {
        Identifier academic_identifier_assignment_id PK
        Identifier identifier_rule_edition_id FK
        Identifier student_identity_id FK
        Identifier authorized_actor_id FK
    }
    verification_request {
        Identifier verification_request_id PK
        Identifier review_policy_edition_id FK
        Identifier student_identity_id FK
        Identifier program_edition_id FK
        Identifier study_level_edition_id FK
    }
    verification_decision {
        Identifier verification_decision_id PK
        Identifier verification_request_id FK
        Identifier reviewer_actor_id FK
    }
    academic_program_edition {
        Identifier academic_program_edition_id PK
    }
    study_level_edition {
        Identifier study_level_edition_id PK
    }
    identifier_rule_edition {
        Identifier identifier_rule_edition_id PK
    }
    review_policy_edition {
        Identifier review_policy_edition_id PK
    }
    verification_assignment {
        Identifier verification_request_id PK, FK
        Identifier academic_identifier_assignment_id PK, FK
    }
    program_edition_label {
        Identifier academic_program_edition_id PK, FK
        LanguageCode language_code PK
    }
    person |o..o{ account_identity : FK_A02_1
    study_level_edition |o..o{ student_identity : FK_A03_1
    person ||..o| student_identity : FK_A03_2
    identifier_rule_edition ||..o{ academic_identifier_assignment : FK_A04_1
    student_identity ||..o{ academic_identifier_assignment : FK_A04_2
    review_policy_edition ||..o{ verification_request : FK_A05_1
    student_identity ||..o{ verification_request : FK_A05_2
    academic_program_edition |o..o{ verification_request : FK_A05_3
    study_level_edition |o..o{ verification_request : FK_A05_4
    verification_request ||..o| verification_decision : FK_A06_1
    verification_request ||..o{ verification_assignment : FK_RA09_1
    academic_identifier_assignment ||..o{ verification_assignment : FK_RA09_2
    academic_program_edition ||..o{ program_edition_label : FK_RA35_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    academic_identifier_assignment {
        Identifier academic_identifier_assignment_id PK
        Identifier identifier_rule_edition_id FK
        Identifier student_identity_id FK
        Identifier authorized_actor_id FK
    }
    verification_decision {
        Identifier verification_decision_id PK
        Identifier verification_request_id FK
        Identifier reviewer_actor_id FK
    }
    historical_actor ||..o{ academic_identifier_assignment : FK_A04_3
    historical_actor ||..o{ verification_decision : FK_A06_2
```

| Relation | Purpose |
| --- | --- |
| [person](../relation_catalog.md#l-a01) | Individual recognized by the club across roles and years |
| [account_identity](../relation_catalog.md#l-a02) | Local recognition of an institutional authentication subject |
| [student_identity](../relation_catalog.md#l-a03) | Academic identity of a person presenting ESTIN credentials |
| [academic_identifier_assignment](../relation_catalog.md#l-a04) | Period in which an academic identifier is attributable to a student |
| [verification_request](../relation_catalog.md#l-a05) | Student request for a board identity review |
| [verification_decision](../relation_catalog.md#l-a06) | Board finding on a particular student request |
| [academic_program_edition](../relation_catalog.md#l-a07) | Institutionally recognized field of study |
| [study_level_edition](../relation_catalog.md#l-a21) | One approved academic level for a period |
| [identifier_rule_edition](../relation_catalog.md#l-a22) | Version approved comparison grammar and cross-edition equivalences |
| [review_policy_edition](../relation_catalog.md#l-a23) | Pin and configure exact institutional requirements and acceptance wording |
| [verification_assignment](../relation_catalog.md#l-ra09) | Preserve verification request substantiates academic identifier assignment. |
| [program_edition_label](../relation_catalog.md#l-ra35) | Preserve academic program names program in language. |

## Admission and renewal

```mermaid
erDiagram
    direction LR
    academic_year {
        Identifier academic_year_id PK
    }
    membership_identity {
        Identifier membership_identity_id PK
        Identifier student_identity_id FK
    }
    membership_request {
        Identifier membership_request_id PK
        Identifier review_policy_edition_id FK
        Identifier student_identity_id FK
        Identifier academic_year_id FK
        Identifier renewing_membership_id FK
        Identifier program_edition_id FK
        Identifier study_level_edition_id FK
    }
    membership_decision {
        Identifier membership_decision_id PK
        Identifier membership_request_id FK
        Identifier reviewer_actor_id FK
    }
    annual_membership {
        Identifier annual_membership_id PK
        Identifier membership_decision_id FK
        Identifier membership_identity_id FK
    }
    club_configuration_edition {
        Identifier club_configuration_edition_id PK
        Identifier issuer_actor_id FK
    }
    calendar_interval {
        Identifier calendar_interval_id PK
        Identifier academic_year_id FK
    }
    academic_year ||..o{ membership_request : FK_A10_3
    membership_identity |o..o{ membership_request : FK_A10_4
    membership_request ||..o| membership_decision : FK_A11_1
    membership_decision ||..o| annual_membership : FK_A12_1
    membership_identity ||..o{ annual_membership : FK_A12_2
    academic_year ||..o{ calendar_interval : FK_A20_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    student_identity {
        Identifier student_identity_id PK
        Identifier declared_study_level_id FK
        Identifier person_id FK
    }
    membership_identity {
        Identifier membership_identity_id PK
        Identifier student_identity_id FK
    }
    review_policy_edition {
        Identifier review_policy_edition_id PK
    }
    membership_request {
        Identifier membership_request_id PK
        Identifier review_policy_edition_id FK
        Identifier student_identity_id FK
        Identifier academic_year_id FK
        Identifier renewing_membership_id FK
        Identifier program_edition_id FK
        Identifier study_level_edition_id FK
    }
    academic_program_edition {
        Identifier academic_program_edition_id PK
    }
    study_level_edition {
        Identifier study_level_edition_id PK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    membership_decision {
        Identifier membership_decision_id PK
        Identifier membership_request_id FK
        Identifier reviewer_actor_id FK
    }
    club_configuration_edition {
        Identifier club_configuration_edition_id PK
        Identifier issuer_actor_id FK
    }
    student_identity ||..o| membership_identity : FK_A09_1
    review_policy_edition ||..o{ membership_request : FK_A10_1
    student_identity ||..o{ membership_request : FK_A10_2
    academic_program_edition ||..o{ membership_request : FK_A10_5
    study_level_edition ||..o{ membership_request : FK_A10_6
    historical_actor ||..o{ membership_decision : FK_A11_2
    historical_actor ||..o{ club_configuration_edition : FK_A19_1
```

| Relation | Purpose |
| --- | --- |
| [academic_year](../relation_catalog.md#l-a08) | Club year for admission, renewal and dues |
| [membership_identity](../relation_catalog.md#l-a09) | Permanent LDC identity of an admitted student |
| [membership_request](../relation_catalog.md#l-a10) | One application or renewal attempt for a target year |
| [membership_decision](../relation_catalog.md#l-a11) | Board disposition of a submitted application or renewal |
| [annual_membership](../relation_catalog.md#l-a12) | Approved membership for one club identity and academic year |
| [club_configuration_edition](../relation_catalog.md#l-a19) | Effective approved settings for the single club |
| [calendar_interval](../relation_catalog.md#l-a20) | Named academic term or closure within the annual calendar |

## Authorization and succession

```mermaid
erDiagram
    direction LR
    role {
        Code role_designation PK
    }
    permission {
        Code permission_designation PK
    }
    role_grant {
        Identifier role_grant_id PK
        Identifier person_id FK
        Code role_id FK
        Identifier grantor_actor_id FK
    }
    presidential_mandate {
        Identifier presidential_mandate_id PK
        Identifier role_grant_id FK
        Identifier installed_by_request_id FK
    }
    succession_request {
        Identifier succession_request_id PK
        Identifier outgoing_mandate_id FK
        Identifier nominee_membership_id FK
    }
    succession_response {
        Identifier succession_response_id PK
        Identifier succession_request_id FK
        Identifier responder_actor_id FK
    }
    mandate_authority_event {
        Identifier mandate_authority_event_id PK
        Identifier mandate_id FK
        Identifier succession_request_id FK
        Identifier audit_event_id FK
        Identifier approver_actor_id FK
    }
    role_permission {
        Code role_designation PK, FK
        Code permission_designation PK, FK
        Instant effective_from PK
    }
    role ||..o{ role_grant : FK_A15_2
    role_grant ||..o| presidential_mandate : FK_A16_1
    succession_request |o..o| presidential_mandate : FK_A16_2
    presidential_mandate ||..o{ succession_request : FK_A17_1
    succession_request ||..o| succession_response : FK_A18_1
    presidential_mandate |o..o{ mandate_authority_event : FK_A24_1
    succession_request |o..o{ mandate_authority_event : FK_A24_2
    role ||..o{ role_permission : FK_RA24_1
    permission ||..o{ role_permission : FK_RA24_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    person {
        Identifier person_id PK
    }
    role_grant {
        Identifier role_grant_id PK
        Identifier person_id FK
        Code role_id FK
        Identifier grantor_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    membership_identity {
        Identifier membership_identity_id PK
        Identifier student_identity_id FK
    }
    succession_request {
        Identifier succession_request_id PK
        Identifier outgoing_mandate_id FK
        Identifier nominee_membership_id FK
    }
    succession_response {
        Identifier succession_response_id PK
        Identifier succession_request_id FK
        Identifier responder_actor_id FK
    }
    audit_event {
        Identifier audit_event_id PK
        Identifier historical_actor_id FK
        Identifier succession_request_id FK
        Identifier refund_review_id FK
    }
    mandate_authority_event {
        Identifier mandate_authority_event_id PK
        Identifier mandate_id FK
        Identifier succession_request_id FK
        Identifier audit_event_id FK
        Identifier approver_actor_id FK
    }
    person ||..o{ role_grant : FK_A15_1
    historical_actor ||..o{ role_grant : FK_A15_3
    membership_identity ||..o{ succession_request : FK_A17_2
    historical_actor ||..o{ succession_response : FK_A18_2
    audit_event ||..o| mandate_authority_event : FK_A24_3
    historical_actor |o..o{ mandate_authority_event : FK_A24_4
```

| Relation | Purpose |
| --- | --- |
| [role](../relation_catalog.md#l-a13) | Named responsibility carrying capabilities |
| [permission](../relation_catalog.md#l-a14) | Defined capability on a class of operations |
| [role_grant](../relation_catalog.md#l-a15) | Dated grant of a role to a person |
| [presidential_mandate](../relation_catalog.md#l-a16) | A configured presidential term for the single club |
| [succession_request](../relation_catalog.md#l-a17) | An incumbent’s proposal naming an eligible successor and proposed dates |
| [succession_response](../relation_catalog.md#l-a18) | Explicit candidate response to a succession proposal |
| [mandate_authority_event](../relation_catalog.md#l-a24) | Preserve eligibility loss, suspension, adjudication and recovery outcomes |
| [role_permission](../relation_catalog.md#l-ra24) | Preserve role authorizes permission. |
