-- LDC Task 006B · events and finance tables
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

-- L-B01 · One club activity from planning to closure

CREATE TABLE ldc_event.event (
    event_id uuid NOT NULL,
    publication_standing text NOT NULL,
    published_at timestamptz,
    cancelled_at timestamptz,
    cancellation_reason text,
    cancellation_terms_applied text,
    event_category_id uuid,
    cover_asset_id uuid,
    publisher_actor_id uuid,
    cancellation_actor_id uuid,
    CONSTRAINT pk_b01 PRIMARY KEY (event_id)
);

ALTER TABLE ldc_event.event ENABLE ROW LEVEL SECURITY;

-- L-B02 · Classification for discovering activities

CREATE TABLE ldc_event.event_category (
    event_category_id uuid NOT NULL,
    category_label text NOT NULL,
    retired_on date,
    CONSTRAINT pk_b02 PRIMARY KEY (event_category_id)
);

ALTER TABLE ldc_event.event_category ENABLE ROW LEVEL SECURITY;

-- L-B03 · Event presentation in one language

CREATE TABLE ldc_event.event_translation (
    event_translation_id uuid NOT NULL,
    title text NOT NULL,
    description text,
    presentation_standing text NOT NULL,
    event_id uuid NOT NULL,
    language_code ldc_shared.language_code NOT NULL,
    wording_version bigint NOT NULL,
    CONSTRAINT pk_b03 PRIMARY KEY (event_translation_id),
    CONSTRAINT ak_b03_1 UNIQUE (event_id, language_code, wording_version)
);

ALTER TABLE ldc_event.event_translation ENABLE ROW LEVEL SECURITY;

-- L-B04 · One dated plan for activity times and booking cutoffs

CREATE TABLE ldc_event.event_schedule (
    event_schedule_id uuid NOT NULL,
    effective_from timestamptz NOT NULL,
    start timestamptz NOT NULL,
    finish timestamptz NOT NULL,
    location text NOT NULL,
    registration_opens timestamptz,
    registration_closes timestamptz NOT NULL,
    cancellation_cutoff timestamptz NOT NULL,
    payment_deadline_rule text,
    latest_admissible_payment timestamptz,
    promotion_window bigint,
    event_id uuid NOT NULL,
    CONSTRAINT pk_b04 PRIMARY KEY (event_schedule_id),
    CONSTRAINT ak_b04_1 UNIQUE (event_id, effective_from)
);

ALTER TABLE ldc_event.event_schedule ENABLE ROW LEVEL SECURITY;

-- L-B05 · One ordered stage of an event plan

CREATE TABLE ldc_event.itinerary_item (
    itinerary_item_id uuid NOT NULL,
    position bigint NOT NULL,
    stage_description text NOT NULL,
    meeting_place text,
    planned_time timestamptz,
    event_schedule_id uuid NOT NULL,
    CONSTRAINT pk_b05 PRIMARY KEY (itinerary_item_id),
    CONSTRAINT ak_b05_1 UNIQUE (event_schedule_id, position)
);

ALTER TABLE ldc_event.itinerary_item ENABLE ROW LEVEL SECURITY;

-- L-B06 · Effective terms controlling an event offer

CREATE TABLE ldc_event.admission_policy (
    admission_policy_id uuid NOT NULL,
    effective_from timestamptz NOT NULL,
    eligibility text NOT NULL,
    capacity_mode text NOT NULL,
    seat_limit bigint,
    waiting_enabled boolean NOT NULL,
    price ldc_shared.money_dzd NOT NULL,
    certificate_enabled boolean NOT NULL,
    cancellation_terms text,
    reentry_permitted boolean NOT NULL,
    event_id uuid NOT NULL,
    CONSTRAINT pk_b06 PRIMARY KEY (admission_policy_id),
    CONSTRAINT ak_b06_1 UNIQUE (event_id, effective_from)
);

ALTER TABLE ldc_event.admission_policy ENABLE ROW LEVEL SECURITY;

-- L-B07 · An individual participation instruction or prerequisite

CREATE TABLE ldc_event.event_requirement (
    event_requirement_id uuid NOT NULL,
    instruction text NOT NULL,
    requirement_kind text NOT NULL,
    admission_policy_id uuid NOT NULL,
    CONSTRAINT pk_b07 PRIMARY KEY (event_requirement_id)
);

ALTER TABLE ldc_event.event_requirement ENABLE ROW LEVEL SECURITY;

-- L-B08 · An individual student’s attempt to secure one event place

CREATE TABLE ldc_event.event_registration (
    event_registration_id uuid NOT NULL,
    requested_at timestamptz NOT NULL,
    registration_standing text NOT NULL,
    eligibility_finding text NOT NULL,
    confirmed_at timestamptz,
    cancelled_at timestamptz,
    cancellation_basis text,
    event_id uuid NOT NULL,
    admission_policy_id uuid NOT NULL,
    event_schedule_id uuid NOT NULL,
    student_identity_id uuid NOT NULL,
    annual_membership_id uuid,
    cancellation_actor_id uuid,
    CONSTRAINT pk_b08 PRIMARY KEY (event_registration_id)
);

ALTER TABLE ldc_event.event_registration ENABLE ROW LEVEL SECURITY;

-- L-B09 · Capacity claimed for an admitted or temporarily held registration

CREATE TABLE ldc_event.seat_reservation (
    seat_reservation_id uuid NOT NULL,
    allocated_at timestamptz NOT NULL,
    quoted_amount ldc_shared.money_dzd NOT NULL,
    payment_due timestamptz,
    released_at timestamptz,
    release_basis text,
    event_registration_id uuid NOT NULL,
    promoted_waitlist_entry_id uuid,
    CONSTRAINT pk_b09 PRIMARY KEY (seat_reservation_id),
    CONSTRAINT ak_b09_1 UNIQUE (event_registration_id)
);

ALTER TABLE ldc_event.seat_reservation ENABLE ROW LEVEL SECURITY;

-- L-B10 · A dated place in the event’s queue

CREATE TABLE ldc_event.waitlist_entry (
    waitlist_entry_id uuid NOT NULL,
    joined_at timestamptz NOT NULL,
    arrival_order bigint NOT NULL,
    queue_standing text NOT NULL,
    last_eligibility_finding text,
    promoted_at timestamptz,
    event_registration_id uuid NOT NULL,
    left_at timestamptz,
    CONSTRAINT pk_b10 PRIMARY KEY (waitlist_entry_id)
);

ALTER TABLE ldc_event.waitlist_entry ENABLE ROW LEVEL SECURITY;

-- L-B11 · A unique event admission entitlement for a confirmation

CREATE TABLE ldc_event.ticket (
    ticket_id uuid NOT NULL,
    issued_at timestamptz NOT NULL,
    invalidated_at timestamptz,
    redeemed_at timestamptz,
    event_registration_id uuid NOT NULL,
    credential_reference text NOT NULL,
    CONSTRAINT pk_b11 PRIMARY KEY (ticket_id),
    CONSTRAINT ak_b11_1 UNIQUE (credential_reference)
);

ALTER TABLE ldc_event.ticket ENABLE ROW LEVEL SECURITY;

-- L-B12 · Original observation of attendance for a registration

CREATE TABLE ldc_event.attendance_record (
    attendance_record_id uuid NOT NULL,
    observed_at timestamptz NOT NULL,
    method text NOT NULL,
    manual_reason text,
    original_finding text NOT NULL,
    event_registration_id uuid NOT NULL,
    redeemed_ticket_id uuid,
    observer_actor_id uuid NOT NULL,
    CONSTRAINT pk_b12 PRIMARY KEY (attendance_record_id),
    CONSTRAINT ak_b12_1 UNIQUE (event_registration_id)
);

ALTER TABLE ldc_event.attendance_record ENABLE ROW LEVEL SECURITY;

-- L-B13 · A reasoned subsequent change to the attendance finding

CREATE TABLE ldc_event.attendance_correction (
    attendance_correction_id uuid NOT NULL,
    recorded_at timestamptz NOT NULL,
    revised_finding text NOT NULL,
    reason text NOT NULL,
    attendance_record_id uuid NOT NULL,
    correcting_actor_id uuid NOT NULL,
    CONSTRAINT pk_b13 PRIMARY KEY (attendance_correction_id)
);

ALTER TABLE ldc_event.attendance_correction ENABLE ROW LEVEL SECURITY;

-- L-B14 · Optional evaluation by a confirmed attendee

CREATE TABLE ldc_event.event_feedback (
    event_feedback_id uuid NOT NULL,
    submitted_at timestamptz,
    rating bigint,
    recommendation boolean,
    comment text,
    event_id uuid NOT NULL,
    CONSTRAINT pk_b14 PRIMARY KEY (event_feedback_id)
);

ALTER TABLE ldc_event.event_feedback ENABLE ROW LEVEL SECURITY;

-- L-B15 · Issued evidence of attendance at a certificate-enabled event

CREATE TABLE ldc_event.event_certificate (
    event_certificate_id uuid NOT NULL,
    issued_at timestamptz NOT NULL,
    issue_standing text NOT NULL,
    revoked_at timestamptz,
    issue_basis text NOT NULL,
    attendance_record_id uuid NOT NULL,
    rendition_asset_id uuid,
    replaced_certificate_id uuid,
    CONSTRAINT pk_b15 PRIMARY KEY (event_certificate_id)
);

ALTER TABLE ldc_event.event_certificate ENABLE ROW LEVEL SECURITY;

-- L-B16 · Consumption of the one feedback opportunity for an attendance

CREATE TABLE ldc_event.feedback_eligibility_use (
    feedback_eligibility_use_id uuid NOT NULL,
    eligibility_finding text NOT NULL,
    attendance_record_id uuid NOT NULL,
    CONSTRAINT pk_b16 PRIMARY KEY (feedback_eligibility_use_id),
    CONSTRAINT ak_b16_1 UNIQUE (attendance_record_id)
);

ALTER TABLE ldc_event.feedback_eligibility_use ENABLE ROW LEVEL SECURITY;

-- L-B17 · Pin released schedule, terms and wording. Resolve the event through the schedule and require the policy to match.

CREATE TABLE ldc_event.event_publication (
    event_publication_id uuid NOT NULL,
    event_schedule_id uuid NOT NULL,
    admission_policy_id uuid NOT NULL,
    publisher_actor_id uuid NOT NULL,
    released_at timestamptz NOT NULL,
    superseded_at timestamptz,
    CONSTRAINT pk_b17 PRIMARY KEY (event_publication_id)
);

ALTER TABLE ldc_event.event_publication ENABLE ROW LEVEL SECURITY;

-- L-B18 · Reproduce exact published text for each released language

CREATE TABLE ldc_event.event_publication_wording (
    event_publication_id uuid NOT NULL,
    event_translation_id uuid NOT NULL,
    CONSTRAINT pk_b18 PRIMARY KEY (event_publication_id, event_translation_id)
);

ALTER TABLE ldc_event.event_publication_wording ENABLE ROW LEVEL SECURITY;

-- L-B19 · Preserve repeated suspension, clearance or revocation decisions

CREATE TABLE ldc_event.certificate_status_event (
    certificate_status_event_id uuid NOT NULL,
    event_certificate_id uuid NOT NULL,
    attendance_correction_id uuid,
    decider_actor_id uuid NOT NULL,
    occurred_at timestamptz NOT NULL,
    outcome text NOT NULL,
    reason text NOT NULL,
    CONSTRAINT pk_b19 PRIMARY KEY (certificate_status_event_id)
);

ALTER TABLE ldc_event.certificate_status_event ENABLE ROW LEVEL SECURITY;

-- L-E01 · Amount assessed to one student for an annual term or paid registration

CREATE TABLE ldc_finance.financial_obligation (
    financial_obligation_id uuid NOT NULL,
    assessed_amount ldc_shared.money_dzd NOT NULL,
    assessed_at timestamptz NOT NULL,
    annual_membership_id uuid,
    event_registration_id uuid,
    annual_fee_edition_id uuid,
    CONSTRAINT pk_e01 PRIMARY KEY (financial_obligation_id)
);

ALTER TABLE ldc_finance.financial_obligation ENABLE ROW LEVEL SECURITY;

-- L-E02 · Authorized annual dues price effective for a year

CREATE TABLE ldc_finance.annual_fee_edition (
    annual_fee_edition_id uuid NOT NULL,
    dues_amount ldc_shared.money_dzd NOT NULL,
    effective_from timestamptz NOT NULL,
    effective_until timestamptz,
    academic_year_id uuid NOT NULL,
    CONSTRAINT pk_e02 PRIMARY KEY (annual_fee_edition_id),
    CONSTRAINT ak_e02_1 UNIQUE (academic_year_id, effective_from)
);

ALTER TABLE ldc_finance.annual_fee_edition ENABLE ROW LEVEL SECURITY;

-- L-E03 · Actual money received from one student

CREATE TABLE ldc_finance.payment_receipt (
    payment_receipt_id uuid NOT NULL,
    received_amount ldc_shared.money_dzd NOT NULL,
    received_at timestamptz NOT NULL,
    method text NOT NULL,
    receipt_reference text NOT NULL,
    recording_time timestamptz NOT NULL,
    payer_person_id uuid NOT NULL,
    recorder_actor_id uuid NOT NULL,
    CONSTRAINT pk_e03 PRIMARY KEY (payment_receipt_id)
);

ALTER TABLE ldc_finance.payment_receipt ENABLE ROW LEVEL SECURITY;

-- L-E04 · One portion of a receipt applied to an obligation

CREATE TABLE ldc_finance.payment_allocation (
    payment_allocation_id uuid NOT NULL,
    allocated_amount ldc_shared.money_dzd NOT NULL,
    assigned_at timestamptz NOT NULL,
    allocation_standing text NOT NULL,
    correction_reason text,
    payment_receipt_id uuid NOT NULL,
    obligation_id uuid NOT NULL,
    adjusted_allocation_id uuid,
    attributed_actor_id uuid NOT NULL,
    adjustment_kind text NOT NULL,
    CONSTRAINT pk_e04 PRIMARY KEY (payment_allocation_id)
);

ALTER TABLE ldc_finance.payment_allocation ENABLE ROW LEVEL SECURITY;

-- L-E05 · Treasurer’s finding on a receipt and its examined allocations

CREATE TABLE ldc_finance.payment_verification (
    payment_verification_id uuid NOT NULL,
    checked_at timestamptz NOT NULL,
    finding text NOT NULL,
    evidence_assessment text NOT NULL,
    discrepancy_reason text,
    payment_receipt_id uuid NOT NULL,
    verifier_actor_id uuid NOT NULL,
    CONSTRAINT pk_e05 PRIMARY KEY (payment_verification_id)
);

ALTER TABLE ldc_finance.payment_verification ENABLE ROW LEVEL SECURITY;

-- L-E06 · Treasurer’s justified request for partial or full relief of one debt

CREATE TABLE ldc_finance.waiver_proposal (
    waiver_proposal_id uuid NOT NULL,
    proposed_relief ldc_shared.money_dzd NOT NULL,
    justification text NOT NULL,
    proposed_at timestamptz NOT NULL,
    obligation_id uuid NOT NULL,
    proposer_actor_id uuid NOT NULL,
    CONSTRAINT pk_e06 PRIMARY KEY (waiver_proposal_id)
);

ALTER TABLE ldc_finance.waiver_proposal ENABLE ROW LEVEL SECURITY;

-- L-E07 · Independent presidential disposition of a specific proposal

CREATE TABLE ldc_finance.waiver_decision (
    waiver_decision_id uuid NOT NULL,
    decision text NOT NULL,
    decision_time timestamptz NOT NULL,
    reason text,
    waiver_proposal_id uuid NOT NULL,
    decision_actor_id uuid NOT NULL,
    CONSTRAINT pk_e07 PRIMARY KEY (waiver_decision_id),
    CONSTRAINT ak_e07_1 UNIQUE (waiver_proposal_id)
);

ALTER TABLE ldc_finance.waiver_decision ENABLE ROW LEVEL SECURITY;

-- L-E08 · Case evaluating return of funds for a specified obligation

CREATE TABLE ldc_finance.refund_review (
    refund_review_id uuid NOT NULL,
    opened_at timestamptz NOT NULL,
    review_basis text NOT NULL,
    review_standing text NOT NULL,
    amount_under_review ldc_shared.money_dzd NOT NULL,
    review_due timestamptz,
    decision_due timestamptz,
    pause_review_date date,
    obligation_id uuid NOT NULL,
    expired_reservation_id uuid,
    review_cause text NOT NULL,
    CONSTRAINT pk_e08 PRIMARY KEY (refund_review_id)
);

ALTER TABLE ldc_finance.refund_review ENABLE ROW LEVEL SECURITY;

-- L-E09 · Amount of one original allocation considered in a refund case

CREATE TABLE ldc_finance.refund_reviewed_portion (
    refund_reviewed_portion_id uuid NOT NULL,
    reviewed_amount ldc_shared.money_dzd NOT NULL,
    review_finding text,
    refund_review_id uuid NOT NULL,
    original_allocation_id uuid NOT NULL,
    CONSTRAINT pk_e09 PRIMARY KEY (refund_reviewed_portion_id),
    CONSTRAINT ak_e09_1 UNIQUE (refund_review_id, original_allocation_id)
);

ALTER TABLE ldc_finance.refund_reviewed_portion ENABLE ROW LEVEL SECURITY;

-- L-E10 · Recorded authorization or refusal following a review

CREATE TABLE ldc_finance.refund_decision (
    refund_decision_id uuid NOT NULL,
    decided_at timestamptz NOT NULL,
    decision text NOT NULL,
    authorized_amount ldc_shared.money_dzd,
    reason text NOT NULL,
    payout_due timestamptz,
    refund_review_id uuid NOT NULL,
    authorizer_actor_id uuid NOT NULL,
    CONSTRAINT pk_e10 PRIMARY KEY (refund_decision_id)
);

ALTER TABLE ldc_finance.refund_decision ENABLE ROW LEVEL SECURITY;

-- L-E11 · Actual monetary return under authorization

CREATE TABLE ldc_finance.refund_execution (
    refund_execution_id uuid NOT NULL,
    returned_amount ldc_shared.money_dzd NOT NULL,
    returned_at timestamptz NOT NULL,
    payout_evidence text NOT NULL,
    return_method text NOT NULL,
    refund_decision_id uuid NOT NULL,
    executor_actor_id uuid NOT NULL,
    CONSTRAINT pk_e11 PRIMARY KEY (refund_execution_id)
);

ALTER TABLE ldc_finance.refund_execution ENABLE ROW LEVEL SECURITY;

-- L-E12 · A submitted or draft monetary effect proposed for accounting

CREATE TABLE ldc_finance.financial_movement (
    financial_movement_id uuid NOT NULL,
    direction text NOT NULL,
    nature text NOT NULL,
    amount ldc_shared.money_dzd NOT NULL,
    description text NOT NULL,
    effective_date date NOT NULL,
    review_standing text NOT NULL,
    receipt_source_id uuid,
    refund_execution_source_id uuid,
    originator_actor_id uuid NOT NULL,
    financial_category_id uuid,
    submitted_at timestamptz,
    submission_version bigint NOT NULL,
    receipt_only_return_execution_source_id uuid,
    CONSTRAINT pk_e12 PRIMARY KEY (financial_movement_id)
);

ALTER TABLE ldc_finance.financial_movement ENABLE ROW LEVEL SECURITY;

-- L-E13 · Financial classification for plans and movements

CREATE TABLE ldc_finance.financial_category (
    financial_category_id uuid NOT NULL,
    classification_label text NOT NULL,
    income_proof_required boolean NOT NULL,
    active_from date,
    retired_on date,
    CONSTRAINT pk_e13 PRIMARY KEY (financial_category_id)
);

ALTER TABLE ldc_finance.financial_category ENABLE ROW LEVEL SECURITY;

-- L-E14 · Authorized evidential use of an asset for a financial submission

CREATE TABLE ldc_finance.supporting_document (
    supporting_document_id uuid NOT NULL,
    evidence_purpose text NOT NULL,
    attached_at timestamptz NOT NULL,
    evidence_standing text NOT NULL,
    financial_movement_id uuid,
    payment_receipt_id uuid,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_e14 PRIMARY KEY (supporting_document_id)
);

ALTER TABLE ldc_finance.supporting_document ENABLE ROW LEVEL SECURITY;

-- L-E15 · Independent presidential decision on one financial submission

CREATE TABLE ldc_finance.posting_decision (
    posting_decision_id uuid NOT NULL,
    decision text NOT NULL,
    decided_at timestamptz NOT NULL,
    basis text NOT NULL,
    discrepancy_disposition text,
    financial_movement_id uuid NOT NULL,
    approver_actor_id uuid NOT NULL,
    CONSTRAINT pk_e15 PRIMARY KEY (posting_decision_id)
);

ALTER TABLE ldc_finance.posting_decision ENABLE ROW LEVEL SECURITY;

-- L-E16 · Official recognition of a single approved effect

CREATE TABLE ldc_finance.ledger_posting (
    ledger_posting_id uuid NOT NULL,
    posted_at timestamptz NOT NULL,
    accounting_date date NOT NULL,
    posting_decision_id uuid NOT NULL,
    CONSTRAINT pk_e16 PRIMARY KEY (ledger_posting_id),
    CONSTRAINT ak_e16_1 UNIQUE (posting_decision_id)
);

ALTER TABLE ldc_finance.ledger_posting ENABLE ROW LEVEL SECURITY;

-- L-E17 · Justified case relating an original posting to reversal and replacement effects

CREATE TABLE ldc_finance.financial_correction (
    financial_correction_id uuid NOT NULL,
    opened_at timestamptz NOT NULL,
    reason text NOT NULL,
    correction_stage text NOT NULL,
    original_posting_id uuid NOT NULL,
    reversal_movement_id uuid,
    replacement_movement_id uuid,
    opened_by_actor_id uuid NOT NULL,
    CONSTRAINT pk_e17 PRIMARY KEY (financial_correction_id)
);

ALTER TABLE ldc_finance.financial_correction ENABLE ROW LEVEL SECURITY;

-- L-E18 · The club’s overall plan for an approved reporting year

CREATE TABLE ldc_finance.annual_budget (
    annual_budget_id uuid NOT NULL,
    period_designation text NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    plan_standing text NOT NULL,
    CONSTRAINT pk_e18 PRIMARY KEY (annual_budget_id)
);

ALTER TABLE ldc_finance.annual_budget ENABLE ROW LEVEL SECURITY;

-- L-E19 · Portion of an annual plan assigned to a financial category

CREATE TABLE ldc_finance.category_allocation (
    category_allocation_id uuid NOT NULL,
    allocation_purpose text NOT NULL,
    annual_budget_id uuid NOT NULL,
    financial_category_id uuid NOT NULL,
    CONSTRAINT pk_e19 PRIMARY KEY (category_allocation_id),
    CONSTRAINT ak_e19_1 UNIQUE (annual_budget_id, financial_category_id)
);

ALTER TABLE ldc_finance.category_allocation ENABLE ROW LEVEL SECURITY;

-- L-E20 · Portion of one category allocation reserved for an event

CREATE TABLE ldc_finance.event_allocation (
    event_allocation_id uuid NOT NULL,
    purpose text NOT NULL,
    category_allocation_id uuid NOT NULL,
    event_id uuid NOT NULL,
    CONSTRAINT pk_e20 PRIMARY KEY (event_allocation_id)
);

ALTER TABLE ldc_finance.event_allocation ENABLE ROW LEVEL SECURITY;

-- L-E21 · Dated edition of the authorized limit at one budget level

CREATE TABLE ldc_finance.budget_revision (
    budget_revision_id uuid NOT NULL,
    allocated_limit ldc_shared.money_dzd NOT NULL,
    effective_at timestamptz NOT NULL,
    reason text NOT NULL,
    annual_budget_id uuid,
    category_allocation_id uuid,
    event_allocation_id uuid,
    recorder_actor_id uuid NOT NULL,
    CONSTRAINT pk_e21 PRIMARY KEY (budget_revision_id)
);

ALTER TABLE ldc_finance.budget_revision ENABLE ROW LEVEL SECURITY;

-- L-E22 · Amount of expenditure reserved against a plan

CREATE TABLE ldc_finance.financial_commitment (
    financial_commitment_id uuid NOT NULL,
    committed_amount ldc_shared.money_dzd NOT NULL,
    reserved_at timestamptz NOT NULL,
    released_at timestamptz,
    disposition text NOT NULL,
    expense_distribution_id uuid NOT NULL,
    CONSTRAINT pk_e22 PRIMARY KEY (financial_commitment_id)
);

ALTER TABLE ldc_finance.financial_commitment ENABLE ROW LEVEL SECURITY;

-- L-E23 · Portion of an expense attributed to a category and potentially a nested event allocation

CREATE TABLE ldc_finance.expense_distribution (
    expense_distribution_id uuid NOT NULL,
    applied_amount ldc_shared.money_dzd NOT NULL,
    attributed_at timestamptz NOT NULL,
    distribution_basis text NOT NULL,
    movement_id uuid NOT NULL,
    category_allocation_id uuid NOT NULL,
    event_allocation_id uuid,
    share_order bigint NOT NULL,
    CONSTRAINT pk_e23 PRIMARY KEY (expense_distribution_id),
    CONSTRAINT ak_e23_1 UNIQUE (movement_id, share_order)
);

ALTER TABLE ldc_finance.expense_distribution ENABLE ROW LEVEL SECURITY;

-- L-E24 · Proposed exception to a particular effective limit for a defined expense

CREATE TABLE ldc_finance.overrun_request (
    overrun_request_id uuid NOT NULL,
    requested_excess ldc_shared.money_dzd NOT NULL,
    submitted_at timestamptz NOT NULL,
    justification text NOT NULL,
    budget_revision_id uuid NOT NULL,
    financial_movement_id uuid NOT NULL,
    requester_actor_id uuid NOT NULL,
    CONSTRAINT pk_e24 PRIMARY KEY (overrun_request_id)
);

ALTER TABLE ldc_finance.overrun_request ENABLE ROW LEVEL SECURITY;

-- L-E25 · Independent presidential response to the excess request

CREATE TABLE ldc_finance.overrun_decision (
    overrun_decision_id uuid NOT NULL,
    finding text NOT NULL,
    decided_at timestamptz NOT NULL,
    decision_basis text NOT NULL,
    overrun_request_id uuid NOT NULL,
    approver_actor_id uuid NOT NULL,
    CONSTRAINT pk_e25 PRIMARY KEY (overrun_decision_id),
    CONSTRAINT ak_e25_1 UNIQUE (overrun_request_id)
);

ALTER TABLE ldc_finance.overrun_decision ENABLE ROW LEVEL SECURITY;

-- L-E26 · Scoped monthly or annual statement as of an agreed instant

CREATE TABLE ldc_finance.financial_statement (
    financial_statement_id uuid NOT NULL,
    period_kind text NOT NULL,
    from_date date NOT NULL,
    through_date date NOT NULL,
    as_of timestamptz NOT NULL,
    report_scope text NOT NULL,
    issued_at timestamptz NOT NULL,
    recognition_period_start timestamptz NOT NULL,
    next_recognition_period_start timestamptz NOT NULL,
    CONSTRAINT pk_e26 PRIMARY KEY (financial_statement_id)
);

ALTER TABLE ldc_finance.financial_statement ENABLE ROW LEVEL SECURITY;

-- L-E27 · A request and its resulting authorized financial rendition

CREATE TABLE ldc_finance.report_export (
    report_export_id uuid NOT NULL,
    requested_at timestamptz NOT NULL,
    format text NOT NULL,
    outcome text NOT NULL,
    produced_at timestamptz,
    financial_statement_id uuid NOT NULL,
    requester_actor_id uuid NOT NULL,
    artifact_asset_id uuid,
    CONSTRAINT pk_e27 PRIMARY KEY (report_export_id)
);

ALTER TABLE ldc_finance.report_export ENABLE ROW LEVEL SECURITY;

-- L-E28 · One documented review or redistribution of part of a receipt

CREATE TABLE ldc_finance.receipt_reconciliation (
    receipt_reconciliation_id uuid NOT NULL,
    reviewed_amount ldc_shared.money_dzd NOT NULL,
    fund_status text NOT NULL,
    reviewed_at timestamptz NOT NULL,
    instructions text,
    authorization_evidence text,
    payment_receipt_id uuid NOT NULL,
    reconciler_actor_id uuid NOT NULL,
    redistribution_authorizer_id uuid,
    CONSTRAINT pk_e28 PRIMARY KEY (receipt_reconciliation_id)
);

ALTER TABLE ldc_finance.receipt_reconciliation ENABLE ROW LEVEL SECURITY;

-- L-E29 · Isolate a reserved amount of a receipt from ordinary availability without double counting

CREATE TABLE ldc_finance.receipt_fund_hold (
    receipt_fund_hold_id uuid NOT NULL,
    reconciliation_id uuid NOT NULL,
    payment_allocation_id uuid,
    refund_review_id uuid,
    amount ldc_shared.money_dzd NOT NULL,
    held_at timestamptz NOT NULL,
    released_at timestamptz,
    release_reason text,
    CONSTRAINT pk_e29 PRIMARY KEY (receipt_fund_hold_id)
);

ALTER TABLE ldc_finance.receipt_fund_hold ENABLE ROW LEVEL SECURITY;

-- L-E30 · Preserve exact official budget attribution and compensating effects

CREATE TABLE ldc_finance.posting_budget_use (
    ledger_posting_id uuid NOT NULL,
    expense_distribution_id uuid NOT NULL,
    recognized_amount ldc_shared.signed_money_dzd NOT NULL,
    CONSTRAINT pk_e30 PRIMARY KEY (ledger_posting_id, expense_distribution_id)
);

ALTER TABLE ldc_finance.posting_budget_use ENABLE ROW LEVEL SECURITY;

-- L-E31 · Keep cause-specific evidence and deduplicate cancellation and late-money reviews

CREATE TABLE ldc_finance.refund_review_origin (
    refund_review_origin_id uuid NOT NULL,
    refund_review_id uuid NOT NULL,
    cancelled_event_id uuid,
    cancelled_registration_id uuid,
    late_receipt_id uuid,
    recorded_at timestamptz NOT NULL,
    CONSTRAINT pk_e31 PRIMARY KEY (refund_review_origin_id),
    CONSTRAINT ak_e31_1 UNIQUE (refund_review_id)
);

ALTER TABLE ldc_finance.refund_review_origin ENABLE ROW LEVEL SECURITY;

-- L-E32 · Verified unallocated receipt review and reserved refundable funds

CREATE TABLE ldc_finance.receipt_only_return_review (
    return_review_id uuid NOT NULL,
    payment_receipt_id uuid NOT NULL,
    verification_id uuid NOT NULL,
    reconciliation_id uuid NOT NULL,
    refundable_hold_id uuid NOT NULL,
    review_identity text NOT NULL,
    received_evidence text NOT NULL,
    return_grounds text NOT NULL,
    reviewed_amount ldc_shared.money_dzd NOT NULL,
    reviewed_at timestamptz NOT NULL,
    reviewer_actor_id uuid NOT NULL,
    status text NOT NULL,
    CONSTRAINT pk_e32 PRIMARY KEY (return_review_id),
    CONSTRAINT ak_e32_1 UNIQUE (payment_receipt_id, review_identity)
);

ALTER TABLE ldc_finance.receipt_only_return_review ENABLE ROW LEVEL SECURITY;

-- L-E33 · Independent ruling on reserved receipt-only money

CREATE TABLE ldc_finance.receipt_only_return_decision (
    return_decision_id uuid NOT NULL,
    return_review_id uuid NOT NULL,
    decision_sequence bigint NOT NULL,
    outcome text NOT NULL,
    authorizer_actor_id uuid NOT NULL,
    decided_at timestamptz NOT NULL,
    decision_basis text NOT NULL,
    approved_amount ldc_shared.money_dzd,
    CONSTRAINT pk_e33 PRIMARY KEY (return_decision_id),
    CONSTRAINT ak_e33_1 UNIQUE (return_review_id, decision_sequence)
);

ALTER TABLE ldc_finance.receipt_only_return_decision ENABLE ROW LEVEL SECURITY;

-- L-E34 · Actual distinct authorized partial return and evidence

CREATE TABLE ldc_finance.receipt_only_return_execution (
    return_execution_id uuid NOT NULL,
    return_decision_id uuid NOT NULL,
    executor_actor_id uuid NOT NULL,
    amount ldc_shared.money_dzd NOT NULL,
    executed_at timestamptz NOT NULL,
    payout_evidence text NOT NULL,
    execution_key text NOT NULL,
    verified_external_reference text,
    CONSTRAINT pk_e34 PRIMARY KEY (return_execution_id),
    CONSTRAINT ak_e34_1 UNIQUE (return_decision_id, execution_key)
);

ALTER TABLE ldc_finance.receipt_only_return_execution ENABLE ROW LEVEL SECURITY;

-- L-RE12 · Preserve payment verification checks allocation payment allocation.

CREATE TABLE ldc_finance.verification_allocation (
    payment_verification_id uuid NOT NULL,
    payment_allocation_id uuid NOT NULL,
    CONSTRAINT pk_re12 PRIMARY KEY (payment_verification_id, payment_allocation_id)
);

ALTER TABLE ldc_finance.verification_allocation ENABLE ROW LEVEL SECURITY;

-- L-RE25 · Preserve refund execution returns portion reviewed portion.

CREATE TABLE ldc_finance.refund_execution_share (
    refund_execution_id uuid NOT NULL,
    reviewed_portion_id uuid NOT NULL,
    returned_share ldc_shared.money_dzd NOT NULL,
    CONSTRAINT pk_re25 PRIMARY KEY (refund_execution_id, reviewed_portion_id)
);

ALTER TABLE ldc_finance.refund_execution_share ENABLE ROW LEVEL SECURITY;

-- L-RE34 · Preserve payment verification examines evidence supporting document.

CREATE TABLE ldc_finance.verification_document (
    payment_verification_id uuid NOT NULL,
    supporting_document_id uuid NOT NULL,
    CONSTRAINT pk_re34 PRIMARY KEY (payment_verification_id, supporting_document_id)
);

ALTER TABLE ldc_finance.verification_document ENABLE ROW LEVEL SECURITY;

-- L-RE59 · Preserve financial report includes posting ledger posting.

CREATE TABLE ldc_finance.statement_posting (
    financial_statement_id uuid NOT NULL,
    ledger_posting_id uuid NOT NULL,
    CONSTRAINT pk_re59 PRIMARY KEY (financial_statement_id, ledger_posting_id)
);

ALTER TABLE ldc_finance.statement_posting ENABLE ROW LEVEL SECURITY;

-- L-RE63 · Preserve financial report summarized in content release.

CREATE TABLE ldc_finance.statement_public_summary (
    financial_statement_id uuid NOT NULL,
    content_release_id uuid NOT NULL,
    CONSTRAINT pk_re63 PRIMARY KEY (financial_statement_id, content_release_id)
);

ALTER TABLE ldc_finance.statement_public_summary ENABLE ROW LEVEL SECURITY;

-- L-RE65 · Preserve receipt reconciliation reconciles portions payment allocation.

CREATE TABLE ldc_finance.reconciliation_allocation (
    receipt_reconciliation_id uuid NOT NULL,
    payment_allocation_id uuid NOT NULL,
    CONSTRAINT pk_re65 PRIMARY KEY (receipt_reconciliation_id, payment_allocation_id)
);

ALTER TABLE ldc_finance.reconciliation_allocation ENABLE ROW LEVEL SECURITY;

-- L-RE68 · Preserve expense distribution checked against budget revision.

CREATE TABLE ldc_finance.distribution_budget_revision (
    expense_distribution_id uuid NOT NULL,
    budget_revision_id uuid NOT NULL,
    CONSTRAINT pk_re68 PRIMARY KEY (expense_distribution_id, budget_revision_id)
);

ALTER TABLE ldc_finance.distribution_budget_revision ENABLE ROW LEVEL SECURITY;

-- L-RE69 · Preserve refund decision authorizes portions reviewed portion.

CREATE TABLE ldc_finance.refund_authorized_share (
    refund_decision_id uuid NOT NULL,
    reviewed_portion_id uuid NOT NULL,
    authorized_share ldc_shared.money_dzd NOT NULL,
    CONSTRAINT pk_re69 PRIMARY KEY (refund_decision_id, reviewed_portion_id)
);

ALTER TABLE ldc_finance.refund_authorized_share ENABLE ROW LEVEL SECURITY;
