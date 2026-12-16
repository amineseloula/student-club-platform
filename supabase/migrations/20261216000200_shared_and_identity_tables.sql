-- LDC Task 006B · shared and identity tables
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

-- L-RS05 · Preserve privacy request identifies media media asset.

CREATE TABLE ldc_shared.privacy_request_asset (
    privacy_request_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_rs05 PRIMARY KEY (privacy_request_id, media_asset_id)
);

ALTER TABLE ldc_shared.privacy_request_asset ENABLE ROW LEVEL SECURITY;

-- L-RS08 · Preserve privacy disposition preserves finance ledger posting.

CREATE TABLE ldc_shared.disposition_posting (
    privacy_disposition_id uuid NOT NULL,
    ledger_posting_id uuid NOT NULL,
    CONSTRAINT pk_rs08 PRIMARY KEY (privacy_disposition_id, ledger_posting_id)
);

ALTER TABLE ldc_shared.disposition_posting ENABLE ROW LEVEL SECURITY;

-- L-RS09 · Preserve privacy disposition preserves mandate leadership mandate.

CREATE TABLE ldc_shared.disposition_mandate (
    privacy_disposition_id uuid NOT NULL,
    presidential_mandate_id uuid NOT NULL,
    CONSTRAINT pk_rs09 PRIMARY KEY (privacy_disposition_id, presidential_mandate_id)
);

ALTER TABLE ldc_shared.disposition_mandate ENABLE ROW LEVEL SECURITY;

-- L-RS10 · Preserve privacy disposition preserves evidence audit event.

CREATE TABLE ldc_shared.disposition_audit (
    privacy_disposition_id uuid NOT NULL,
    audit_event_id uuid NOT NULL,
    CONSTRAINT pk_rs10 PRIMARY KEY (privacy_disposition_id, audit_event_id)
);

ALTER TABLE ldc_shared.disposition_audit ENABLE ROW LEVEL SECURITY;

-- L-S01 · Protected attribution of an authorized individual or system operation

CREATE TABLE ldc_shared.historical_actor (
    historical_actor_id uuid NOT NULL,
    actor_kind text NOT NULL,
    authority_description text NOT NULL,
    person_id uuid,
    CONSTRAINT pk_s01 PRIMARY KEY (historical_actor_id)
);

ALTER TABLE ldc_shared.historical_actor ENABLE ROW LEVEL SECURITY;

-- L-S02 · Time-specific evidence of an administrative, access or security outcome

CREATE TABLE ldc_shared.audit_event (
    audit_event_id uuid NOT NULL,
    occurred_at timestamptz NOT NULL,
    action text NOT NULL,
    result text NOT NULL,
    reason text,
    subject_description text NOT NULL,
    authority_exercised text,
    historical_actor_id uuid,
    succession_request_id uuid,
    refund_review_id uuid,
    case_checkpoint text,
    CONSTRAINT pk_s02 PRIMARY KEY (audit_event_id)
);

ALTER TABLE ldc_shared.audit_event ENABLE ROW LEVEL SECURITY;

-- L-S03 · Controlled case for account deletion, media removal or other authorized rights handling

CREATE TABLE ldc_shared.privacy_request (
    privacy_request_id uuid NOT NULL,
    request_kind text NOT NULL,
    received_at timestamptz NOT NULL,
    requested_scope text NOT NULL,
    authority_evidence text,
    case_standing text NOT NULL,
    closed_at timestamptz,
    account_identity_id uuid,
    media_subject_id uuid,
    CONSTRAINT pk_s03 PRIMARY KEY (privacy_request_id)
);

ALTER TABLE ldc_shared.privacy_request ENABLE ROW LEVEL SECURITY;

-- L-S04 · Decision and action for one information scope under an applicable retention rule

CREATE TABLE ldc_shared.privacy_disposition (
    privacy_disposition_id uuid NOT NULL,
    information_class text NOT NULL,
    decision_basis text NOT NULL,
    action text NOT NULL,
    decided_at timestamptz NOT NULL,
    applied_at timestamptz,
    review_due date,
    affected_scope text NOT NULL,
    trigger_time timestamptz NOT NULL,
    completion_evidence text,
    privacy_request_id uuid,
    decider_actor_id uuid NOT NULL,
    retention_policy_edition_id uuid NOT NULL,
    CONSTRAINT pk_s04 PRIMARY KEY (privacy_disposition_id)
);

ALTER TABLE ldc_shared.privacy_disposition ENABLE ROW LEVEL SECURITY;

-- L-S06 · One version of a retention rule for a purpose and category

CREATE TABLE ldc_shared.retention_policy_edition (
    retention_policy_edition_id uuid NOT NULL,
    policy_version text NOT NULL,
    purpose text NOT NULL,
    information_class text NOT NULL,
    trigger text NOT NULL,
    duration_or_end_condition text NOT NULL,
    authority_evidence text NOT NULL,
    disposition_rule text NOT NULL,
    confirmed_at timestamptz,
    CONSTRAINT pk_s06 PRIMARY KEY (retention_policy_edition_id),
    CONSTRAINT ak_s06_1 UNIQUE (purpose, information_class, policy_version)
);

ALTER TABLE ldc_shared.retention_policy_edition ENABLE ROW LEVEL SECURITY;

-- L-S07 · One authorized exception delaying disposition within a defined scope

CREATE TABLE ldc_shared.retention_hold (
    retention_hold_id uuid NOT NULL,
    grounds text NOT NULL,
    effective_from timestamptz NOT NULL,
    review_due date NOT NULL,
    released_at timestamptz,
    privacy_disposition_id uuid NOT NULL,
    authorizer_actor_id uuid NOT NULL,
    CONSTRAINT pk_s07 PRIMARY KEY (retention_hold_id)
);

ALTER TABLE ldc_shared.retention_hold ENABLE ROW LEVEL SECURITY;

-- L-A01 · Individual recognized by the club across roles and years

CREATE TABLE ldc_identity.person (
    person_id uuid NOT NULL,
    preferred_name text,
    biography text,
    profile_contact text,
    preferred_language_code ldc_shared.language_code,
    CONSTRAINT pk_a01 PRIMARY KEY (person_id)
);

ALTER TABLE ldc_identity.person ENABLE ROW LEVEL SECURITY;

-- L-A02 · Local recognition of an institutional authentication subject

CREATE TABLE ldc_identity.account_identity (
    account_identity_id uuid NOT NULL,
    institutional_email text,
    mailbox_confirmed_at timestamptz,
    access_standing text NOT NULL,
    revoked_at timestamptz,
    person_id uuid,
    provider_namespace text,
    external_subject text,
    CONSTRAINT pk_a02 PRIMARY KEY (account_identity_id)
);

ALTER TABLE ldc_identity.account_identity ENABLE ROW LEVEL SECURITY;

-- L-A03 · Academic identity of a person presenting ESTIN credentials

CREATE TABLE ldc_identity.student_identity (
    student_identity_id uuid NOT NULL,
    declared_study_level_id uuid,
    person_id uuid NOT NULL,
    CONSTRAINT pk_a03 PRIMARY KEY (student_identity_id),
    CONSTRAINT ak_a03_1 UNIQUE (person_id)
);

ALTER TABLE ldc_identity.student_identity ENABLE ROW LEVEL SECURITY;

-- L-A04 · Period in which an academic identifier is attributable to a student

CREATE TABLE ldc_identity.academic_identifier_assignment (
    academic_identifier_assignment_id uuid NOT NULL,
    academic_number text NOT NULL,
    valid_from timestamptz NOT NULL,
    valid_until timestamptz,
    verification_evidence text NOT NULL,
    authorized_at timestamptz NOT NULL,
    comparison_value text NOT NULL,
    identifier_rule_edition_id uuid NOT NULL,
    student_identity_id uuid NOT NULL,
    authorized_actor_id uuid NOT NULL,
    CONSTRAINT pk_a04 PRIMARY KEY (academic_identifier_assignment_id)
);

ALTER TABLE ldc_identity.academic_identifier_assignment ENABLE ROW LEVEL SECURITY;

-- L-A05 · Student request for a board identity review

CREATE TABLE ldc_identity.verification_request (
    verification_request_id uuid NOT NULL,
    submitted_at timestamptz NOT NULL,
    evidence_description text NOT NULL,
    review_progress text NOT NULL,
    verification_purpose text NOT NULL,
    submitted_identifier text NOT NULL,
    review_policy_edition_id uuid NOT NULL,
    withdrawn_at timestamptz,
    student_identity_id uuid NOT NULL,
    program_edition_id uuid,
    study_level_edition_id uuid,
    CONSTRAINT pk_a05 PRIMARY KEY (verification_request_id)
);

ALTER TABLE ldc_identity.verification_request ENABLE ROW LEVEL SECURITY;

-- L-A06 · Board finding on a particular student request

CREATE TABLE ldc_identity.verification_decision (
    verification_decision_id uuid NOT NULL,
    finding text NOT NULL,
    decided_at timestamptz NOT NULL,
    finding_basis text NOT NULL,
    verification_request_id uuid NOT NULL,
    reviewer_actor_id uuid NOT NULL,
    CONSTRAINT pk_a06 PRIMARY KEY (verification_decision_id),
    CONSTRAINT ak_a06_1 UNIQUE (verification_request_id)
);

ALTER TABLE ldc_identity.verification_decision ENABLE ROW LEVEL SECURITY;

-- L-A07 · Institutionally recognized field of study

CREATE TABLE ldc_identity.academic_program_edition (
    academic_program_edition_id uuid NOT NULL,
    program_label text NOT NULL,
    effective_from date,
    retired_on date,
    program_code text NOT NULL,
    CONSTRAINT pk_a07 PRIMARY KEY (academic_program_edition_id)
);

ALTER TABLE ldc_identity.academic_program_edition ENABLE ROW LEVEL SECURITY;

-- L-A08 · Club year for admission, renewal and dues

CREATE TABLE ldc_identity.academic_year (
    academic_year_id uuid NOT NULL,
    year_designation text NOT NULL,
    starts_on date NOT NULL,
    ends_on date NOT NULL,
    applications_open timestamptz,
    applications_close timestamptz,
    late_opening timestamptz,
    late_closing timestamptz,
    late_criteria text,
    CONSTRAINT pk_a08 PRIMARY KEY (academic_year_id),
    CONSTRAINT ak_a08_1 UNIQUE (year_designation)
);

ALTER TABLE ldc_identity.academic_year ENABLE ROW LEVEL SECURITY;

-- L-A09 · Permanent LDC identity of an admitted student

CREATE TABLE ldc_identity.membership_identity (
    membership_identity_id uuid NOT NULL,
    permanent_ldc_number text NOT NULL,
    first_admitted_at timestamptz NOT NULL,
    student_identity_id uuid NOT NULL,
    CONSTRAINT pk_a09 PRIMARY KEY (membership_identity_id),
    CONSTRAINT ak_a09_1 UNIQUE (permanent_ldc_number),
    CONSTRAINT ak_a09_2 UNIQUE (student_identity_id)
);

ALTER TABLE ldc_identity.membership_identity ENABLE ROW LEVEL SECURITY;

-- L-A10 · One application or renewal attempt for a target year

CREATE TABLE ldc_identity.membership_request (
    membership_request_id uuid NOT NULL,
    request_kind text NOT NULL,
    submitted_at timestamptz NOT NULL,
    academic_statement text,
    terms_reviewed text,
    terms_accepted_at timestamptz,
    review_stage text NOT NULL,
    review_policy_edition_id uuid NOT NULL,
    late_basis text,
    withdrawn_at timestamptz,
    student_identity_id uuid NOT NULL,
    academic_year_id uuid NOT NULL,
    renewing_membership_id uuid,
    program_edition_id uuid NOT NULL,
    study_level_edition_id uuid NOT NULL,
    CONSTRAINT pk_a10 PRIMARY KEY (membership_request_id)
);

ALTER TABLE ldc_identity.membership_request ENABLE ROW LEVEL SECURITY;

-- L-A11 · Board disposition of a submitted application or renewal

CREATE TABLE ldc_identity.membership_decision (
    membership_decision_id uuid NOT NULL,
    outcome text NOT NULL,
    decision_time timestamptz NOT NULL,
    review_reason text NOT NULL,
    membership_request_id uuid NOT NULL,
    reviewer_actor_id uuid NOT NULL,
    CONSTRAINT pk_a11 PRIMARY KEY (membership_decision_id),
    CONSTRAINT ak_a11_1 UNIQUE (membership_request_id)
);

ALTER TABLE ldc_identity.membership_decision ENABLE ROW LEVEL SECURITY;

-- L-A12 · Approved membership for one club identity and academic year

CREATE TABLE ldc_identity.annual_membership (
    annual_membership_id uuid NOT NULL,
    effective_from date NOT NULL,
    effective_until date NOT NULL,
    membership_decision_id uuid NOT NULL,
    membership_identity_id uuid NOT NULL,
    CONSTRAINT pk_a12 PRIMARY KEY (annual_membership_id),
    CONSTRAINT ak_a12_1 UNIQUE (membership_decision_id)
);

ALTER TABLE ldc_identity.annual_membership ENABLE ROW LEVEL SECURITY;

-- L-A13 · Named responsibility carrying capabilities

CREATE TABLE ldc_identity.role (
    role_designation text NOT NULL,
    role_name text NOT NULL,
    responsibility text NOT NULL,
    privileged boolean NOT NULL,
    CONSTRAINT pk_a13 PRIMARY KEY (role_designation)
);

ALTER TABLE ldc_identity.role ENABLE ROW LEVEL SECURITY;

-- L-A14 · Defined capability on a class of operations

CREATE TABLE ldc_identity.permission (
    permission_designation text NOT NULL,
    capability_name text NOT NULL,
    permitted_operation text NOT NULL,
    resource_scope text NOT NULL,
    CONSTRAINT pk_a14 PRIMARY KEY (permission_designation)
);

ALTER TABLE ldc_identity.permission ENABLE ROW LEVEL SECURITY;

-- L-A15 · Dated grant of a role to a person

CREATE TABLE ldc_identity.role_grant (
    role_grant_id uuid NOT NULL,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz,
    granted_at timestamptz NOT NULL,
    revocation_reason text,
    person_id uuid NOT NULL,
    role_id text NOT NULL,
    grantor_actor_id uuid NOT NULL,
    revoked_at timestamptz,
    CONSTRAINT pk_a15 PRIMARY KEY (role_grant_id)
);

ALTER TABLE ldc_identity.role_grant ENABLE ROW LEVEL SECURITY;

-- L-A16 · A configured presidential term for the single club

CREATE TABLE ldc_identity.presidential_mandate (
    presidential_mandate_id uuid NOT NULL,
    term_start timestamptz NOT NULL,
    term_end timestamptz NOT NULL,
    mandate_standing text NOT NULL,
    actual_end timestamptz,
    role_grant_id uuid NOT NULL,
    installed_by_request_id uuid,
    CONSTRAINT pk_a16 PRIMARY KEY (presidential_mandate_id),
    CONSTRAINT ak_a16_1 UNIQUE (role_grant_id)
);

ALTER TABLE ldc_identity.presidential_mandate ENABLE ROW LEVEL SECURITY;

-- L-A17 · An incumbent’s proposal naming an eligible successor and proposed dates

CREATE TABLE ldc_identity.succession_request (
    succession_request_id uuid NOT NULL,
    proposed_at timestamptz NOT NULL,
    proposed_start timestamptz NOT NULL,
    proposed_end timestamptz NOT NULL,
    proposal_outcome text NOT NULL,
    offer_expires timestamptz,
    outgoing_mandate_id uuid NOT NULL,
    nominee_membership_id uuid NOT NULL,
    outcome_at timestamptz,
    closure_evidence text,
    CONSTRAINT pk_a17 PRIMARY KEY (succession_request_id)
);

ALTER TABLE ldc_identity.succession_request ENABLE ROW LEVEL SECURITY;

-- L-A18 · Explicit candidate response to a succession proposal

CREATE TABLE ldc_identity.succession_response (
    succession_response_id uuid NOT NULL,
    response text NOT NULL,
    responded_at timestamptz NOT NULL,
    assurance_finding text NOT NULL,
    succession_request_id uuid NOT NULL,
    responder_actor_id uuid NOT NULL,
    CONSTRAINT pk_a18 PRIMARY KEY (succession_response_id),
    CONSTRAINT ak_a18_1 UNIQUE (succession_request_id)
);

ALTER TABLE ldc_identity.succession_response ENABLE ROW LEVEL SECURITY;

-- L-A19 · Effective approved settings for the single club

CREATE TABLE ldc_identity.club_configuration_edition (
    club_configuration_edition_id uuid NOT NULL,
    club_name text NOT NULL,
    effective_from timestamptz NOT NULL,
    effective_until timestamptz,
    calendar_policy text,
    issuer_actor_id uuid NOT NULL,
    CONSTRAINT pk_a19 PRIMARY KEY (club_configuration_edition_id)
);

ALTER TABLE ldc_identity.club_configuration_edition ENABLE ROW LEVEL SECURITY;

-- L-A20 · Named academic term or closure within the annual calendar

CREATE TABLE ldc_identity.calendar_interval (
    calendar_interval_id uuid NOT NULL,
    interval_kind text NOT NULL,
    label text NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    academic_year_id uuid NOT NULL,
    CONSTRAINT pk_a20 PRIMARY KEY (calendar_interval_id)
);

ALTER TABLE ldc_identity.calendar_interval ENABLE ROW LEVEL SECURITY;

-- L-A21 · One approved academic level for a period

CREATE TABLE ldc_identity.study_level_edition (
    study_level_edition_id uuid NOT NULL,
    level_code text NOT NULL,
    level_label text NOT NULL,
    effective_from date NOT NULL,
    retired_on date,
    CONSTRAINT pk_a21 PRIMARY KEY (study_level_edition_id),
    CONSTRAINT ak_a21_1 UNIQUE (level_code, effective_from)
);

ALTER TABLE ldc_identity.study_level_edition ENABLE ROW LEVEL SECURITY;

-- L-A22 · Version approved comparison grammar and cross-edition equivalences

CREATE TABLE ldc_identity.identifier_rule_edition (
    identifier_rule_edition_id uuid NOT NULL,
    rule_code text NOT NULL,
    edition text NOT NULL,
    confirmed_at timestamptz,
    approved_specification text NOT NULL,
    active_from timestamptz NOT NULL,
    active_until timestamptz,
    CONSTRAINT pk_a22 PRIMARY KEY (identifier_rule_edition_id),
    CONSTRAINT ak_a22_1 UNIQUE (rule_code, edition)
);

ALTER TABLE ldc_identity.identifier_rule_edition ENABLE ROW LEVEL SECURITY;

-- L-A23 · Pin and configure exact institutional requirements and acceptance wording

CREATE TABLE ldc_identity.review_policy_edition (
    review_policy_edition_id uuid NOT NULL,
    purpose text NOT NULL,
    edition text NOT NULL,
    evidence_rules text NOT NULL,
    terms_version text,
    terms_text text,
    authority_evidence text NOT NULL,
    confirmed_at timestamptz,
    CONSTRAINT pk_a23 PRIMARY KEY (review_policy_edition_id),
    CONSTRAINT ak_a23_1 UNIQUE (purpose, edition)
);

ALTER TABLE ldc_identity.review_policy_edition ENABLE ROW LEVEL SECURITY;

-- L-A24 · Preserve eligibility loss, suspension, adjudication and recovery outcomes

CREATE TABLE ldc_identity.mandate_authority_event (
    mandate_authority_event_id uuid NOT NULL,
    mandate_id uuid,
    succession_request_id uuid,
    audit_event_id uuid NOT NULL,
    action text NOT NULL,
    approver_actor_id uuid,
    authority_evidence text,
    CONSTRAINT pk_a24 PRIMARY KEY (mandate_authority_event_id),
    CONSTRAINT ak_a24_1 UNIQUE (audit_event_id)
);

ALTER TABLE ldc_identity.mandate_authority_event ENABLE ROW LEVEL SECURITY;

-- L-RA09 · Preserve verification request substantiates academic identifier assignment.

CREATE TABLE ldc_identity.verification_assignment (
    verification_request_id uuid NOT NULL,
    academic_identifier_assignment_id uuid NOT NULL,
    CONSTRAINT pk_ra09 PRIMARY KEY (verification_request_id, academic_identifier_assignment_id)
);

ALTER TABLE ldc_identity.verification_assignment ENABLE ROW LEVEL SECURITY;

-- L-RA24 · Preserve role authorizes permission.

CREATE TABLE ldc_identity.role_permission (
    role_designation text NOT NULL,
    permission_designation text NOT NULL,
    effective_from timestamptz NOT NULL,
    effective_until timestamptz,
    CONSTRAINT pk_ra24 PRIMARY KEY (role_designation, permission_designation, effective_from)
);

ALTER TABLE ldc_identity.role_permission ENABLE ROW LEVEL SECURITY;

-- L-RA35 · Preserve academic program names program in language.

CREATE TABLE ldc_identity.program_edition_label (
    academic_program_edition_id uuid NOT NULL,
    language_code ldc_shared.language_code NOT NULL,
    translated_program_label text NOT NULL,
    CONSTRAINT pk_ra35 PRIMARY KEY (academic_program_edition_id, language_code)
);

ALTER TABLE ldc_identity.program_edition_label ENABLE ROW LEVEL SECURITY;
