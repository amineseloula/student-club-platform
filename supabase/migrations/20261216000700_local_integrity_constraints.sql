-- LDC Task 006B · local integrity constraints
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

CREATE UNIQUE INDEX uk_a02_1 ON ldc_identity.account_identity (provider_namespace, external_subject) WHERE provider_namespace IS NOT NULL AND external_subject IS NOT NULL;

ALTER TABLE ldc_identity.account_identity ADD CONSTRAINT ck_a02_scalar CHECK (pg_catalog.isfinite(mailbox_confirmed_at) AND pg_catalog.isfinite(revoked_at));

ALTER TABLE ldc_identity.academic_identifier_assignment ADD CONSTRAINT ck_a04_scalar CHECK (pg_catalog.isfinite(valid_from) AND pg_catalog.isfinite(valid_until) AND pg_catalog.isfinite(authorized_at));

ALTER TABLE ldc_identity.verification_request ADD CONSTRAINT ck_a05_scalar CHECK (pg_catalog.isfinite(submitted_at) AND pg_catalog.isfinite(withdrawn_at));

ALTER TABLE ldc_identity.verification_decision ADD CONSTRAINT ck_a06_scalar CHECK (pg_catalog.isfinite(decided_at));

CREATE UNIQUE INDEX uk_a07_1 ON ldc_identity.academic_program_edition (program_code, effective_from) WHERE program_code IS NOT NULL AND effective_from IS NOT NULL;

ALTER TABLE ldc_identity.academic_program_edition ADD CONSTRAINT ck_a07_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(retired_on));

ALTER TABLE ldc_identity.academic_year ADD CONSTRAINT ck_a08_scalar CHECK (pg_catalog.isfinite(starts_on) AND pg_catalog.isfinite(ends_on) AND pg_catalog.isfinite(applications_open) AND pg_catalog.isfinite(applications_close) AND pg_catalog.isfinite(late_opening) AND pg_catalog.isfinite(late_closing));

ALTER TABLE ldc_identity.membership_identity ADD CONSTRAINT ck_a09_scalar CHECK (pg_catalog.isfinite(first_admitted_at));

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT ck_a10_scalar CHECK (pg_catalog.isfinite(submitted_at) AND pg_catalog.isfinite(terms_accepted_at) AND pg_catalog.isfinite(withdrawn_at));

ALTER TABLE ldc_identity.membership_decision ADD CONSTRAINT ck_a11_scalar CHECK (pg_catalog.isfinite(decision_time));

ALTER TABLE ldc_identity.annual_membership ADD CONSTRAINT ck_a12_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(effective_until));

ALTER TABLE ldc_identity.role_grant ADD CONSTRAINT ck_a15_scalar CHECK (pg_catalog.isfinite(starts_at) AND pg_catalog.isfinite(ends_at) AND pg_catalog.isfinite(granted_at) AND pg_catalog.isfinite(revoked_at));

CREATE UNIQUE INDEX uk_a16_1 ON ldc_identity.presidential_mandate (installed_by_request_id) WHERE installed_by_request_id IS NOT NULL;

ALTER TABLE ldc_identity.presidential_mandate ADD CONSTRAINT ck_a16_scalar CHECK (pg_catalog.isfinite(term_start) AND pg_catalog.isfinite(term_end) AND pg_catalog.isfinite(actual_end));

ALTER TABLE ldc_identity.succession_request ADD CONSTRAINT ck_a17_scalar CHECK (pg_catalog.isfinite(proposed_at) AND pg_catalog.isfinite(proposed_start) AND pg_catalog.isfinite(proposed_end) AND pg_catalog.isfinite(offer_expires) AND pg_catalog.isfinite(outcome_at));

ALTER TABLE ldc_identity.succession_response ADD CONSTRAINT ck_a18_scalar CHECK (pg_catalog.isfinite(responded_at));

ALTER TABLE ldc_identity.club_configuration_edition ADD CONSTRAINT ck_a19_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(effective_until));

ALTER TABLE ldc_identity.calendar_interval ADD CONSTRAINT ck_a20_scalar CHECK (pg_catalog.isfinite(start_date) AND pg_catalog.isfinite(end_date));

ALTER TABLE ldc_identity.study_level_edition ADD CONSTRAINT ck_a21_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(retired_on));

ALTER TABLE ldc_identity.identifier_rule_edition ADD CONSTRAINT ck_a22_scalar CHECK (pg_catalog.isfinite(confirmed_at) AND pg_catalog.isfinite(active_from) AND pg_catalog.isfinite(active_until));

ALTER TABLE ldc_identity.review_policy_edition ADD CONSTRAINT ck_a23_scalar CHECK (pg_catalog.isfinite(confirmed_at));

ALTER TABLE ldc_event.event ADD CONSTRAINT ck_b01_scalar CHECK (pg_catalog.isfinite(published_at) AND pg_catalog.isfinite(cancelled_at));

ALTER TABLE ldc_event.event_category ADD CONSTRAINT ck_b02_scalar CHECK (pg_catalog.isfinite(retired_on));

ALTER TABLE ldc_event.event_translation ADD CONSTRAINT ck_b03_scalar CHECK (wording_version > 0);

ALTER TABLE ldc_event.event_schedule ADD CONSTRAINT ck_b04_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(start) AND pg_catalog.isfinite(finish) AND pg_catalog.isfinite(registration_opens) AND pg_catalog.isfinite(registration_closes) AND pg_catalog.isfinite(cancellation_cutoff) AND pg_catalog.isfinite(latest_admissible_payment) AND promotion_window >= 0);

ALTER TABLE ldc_event.itinerary_item ADD CONSTRAINT ck_b05_scalar CHECK (position > 0 AND pg_catalog.isfinite(planned_time));

ALTER TABLE ldc_event.admission_policy ADD CONSTRAINT ck_b06_scalar CHECK (pg_catalog.isfinite(effective_from) AND seat_limit > 0);

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT ck_b08_scalar CHECK (pg_catalog.isfinite(requested_at) AND pg_catalog.isfinite(confirmed_at) AND pg_catalog.isfinite(cancelled_at));

CREATE UNIQUE INDEX uk_b09_1 ON ldc_event.seat_reservation (promoted_waitlist_entry_id) WHERE promoted_waitlist_entry_id IS NOT NULL;

ALTER TABLE ldc_event.seat_reservation ADD CONSTRAINT ck_b09_scalar CHECK (pg_catalog.isfinite(allocated_at) AND pg_catalog.isfinite(payment_due) AND pg_catalog.isfinite(released_at));

ALTER TABLE ldc_event.waitlist_entry ADD CONSTRAINT ck_b10_scalar CHECK (pg_catalog.isfinite(joined_at) AND arrival_order > 0 AND pg_catalog.isfinite(promoted_at) AND pg_catalog.isfinite(left_at));

ALTER TABLE ldc_event.ticket ADD CONSTRAINT ck_b11_scalar CHECK (pg_catalog.isfinite(issued_at) AND pg_catalog.isfinite(invalidated_at) AND pg_catalog.isfinite(redeemed_at));

CREATE UNIQUE INDEX uk_b12_1 ON ldc_event.attendance_record (redeemed_ticket_id) WHERE redeemed_ticket_id IS NOT NULL;

ALTER TABLE ldc_event.attendance_record ADD CONSTRAINT ck_b12_scalar CHECK (pg_catalog.isfinite(observed_at));

ALTER TABLE ldc_event.attendance_correction ADD CONSTRAINT ck_b13_scalar CHECK (pg_catalog.isfinite(recorded_at));

ALTER TABLE ldc_event.event_feedback ADD CONSTRAINT ck_b14_scalar CHECK (pg_catalog.isfinite(submitted_at) AND rating > 0);

ALTER TABLE ldc_event.event_certificate ADD CONSTRAINT ck_b15_scalar CHECK (pg_catalog.isfinite(issued_at) AND pg_catalog.isfinite(revoked_at));

ALTER TABLE ldc_event.event_publication ADD CONSTRAINT ck_b17_scalar CHECK (pg_catalog.isfinite(released_at) AND pg_catalog.isfinite(superseded_at));

ALTER TABLE ldc_event.certificate_status_event ADD CONSTRAINT ck_b19_scalar CHECK (pg_catalog.isfinite(occurred_at));

ALTER TABLE ldc_comms.announcement ADD CONSTRAINT ck_c01_scalar CHECK (pg_catalog.isfinite(created_at));

ALTER TABLE ldc_comms.announcement_edition ADD CONSTRAINT ck_c02_scalar CHECK (pg_catalog.isfinite(scheduled_for) AND pg_catalog.isfinite(published_at) AND pg_catalog.isfinite(archived_at));

ALTER TABLE ldc_comms.audience_criterion ADD CONSTRAINT ck_c04_scalar CHECK (criterion_order > 0);

ALTER TABLE ldc_comms.recipient_snapshot ADD CONSTRAINT ck_c05_scalar CHECK (pg_catalog.isfinite(captured_at));

ALTER TABLE ldc_comms.announcement_read ADD CONSTRAINT ck_c06_scalar CHECK (pg_catalog.isfinite(changed_at));

CREATE UNIQUE INDEX uk_c07_1 ON ldc_comms.notification (reminder_occurrence_id) WHERE reminder_occurrence_id IS NOT NULL;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT ck_c07_scalar CHECK (pg_catalog.isfinite(created_at) AND pg_catalog.isfinite(read_changed_at));

ALTER TABLE ldc_comms.notification_preference ADD CONSTRAINT ck_c08_scalar CHECK (pg_catalog.isfinite(changed_at));

ALTER TABLE ldc_comms.notification_template_edition ADD CONSTRAINT ck_c09_scalar CHECK (pg_catalog.isfinite(effective_from));

ALTER TABLE ldc_comms.notification_delivery ADD CONSTRAINT ck_c10_scalar CHECK (pg_catalog.isfinite(submitted_at) AND pg_catalog.isfinite(outcome_time));

ALTER TABLE ldc_comms.reminder_rule ADD CONSTRAINT ck_c11_scalar CHECK (advance_interval >= 0);

ALTER TABLE ldc_comms.contact_conversation ADD CONSTRAINT ck_c13_scalar CHECK (pg_catalog.isfinite(opened_at));

ALTER TABLE ldc_comms.correspondence_item ADD CONSTRAINT ck_c14_scalar CHECK (pg_catalog.isfinite(recorded_at) AND message_order > 0);

ALTER TABLE ldc_comms.staff_read_progress ADD CONSTRAINT ck_c15_scalar CHECK (pg_catalog.isfinite(updated_at));

ALTER TABLE ldc_comms.correspondence_attempt ADD CONSTRAINT ck_c16_scalar CHECK (pg_catalog.isfinite(attempt_time));

ALTER TABLE ldc_comms.announcement_schedule_approval ADD CONSTRAINT ck_c17_scalar CHECK (pg_catalog.isfinite(approved_at) AND pg_catalog.isfinite(invalidated_at) AND pg_catalog.isfinite(scheduled_for));

ALTER TABLE ldc_content.content_item ADD CONSTRAINT ck_d01_scalar CHECK (pg_catalog.isfinite(created_at));

ALTER TABLE ldc_content.content_locale ADD CONSTRAINT ck_d02_scalar CHECK (pg_catalog.isfinite(first_prepared_at));

ALTER TABLE ldc_content.content_revision ADD CONSTRAINT ck_d03_scalar CHECK (pg_catalog.isfinite(recorded_at));

ALTER TABLE ldc_content.content_release ADD CONSTRAINT ck_d05_scalar CHECK (pg_catalog.isfinite(scheduled_for) AND pg_catalog.isfinite(published_at) AND pg_catalog.isfinite(archived_at));

ALTER TABLE ldc_content.album_placement ADD CONSTRAINT ck_d06_scalar CHECK (display_order > 0);

ALTER TABLE ldc_content.media_asset ADD CONSTRAINT ck_d07_scalar CHECK (measured_size >= 0 AND pg_catalog.isfinite(submitted_at) AND pg_catalog.isfinite(withdrawn_at) AND pg_catalog.isfinite(soft_deleted_at) AND pg_catalog.isfinite(purged_at));

CREATE UNIQUE INDEX uk_d08_1 ON ldc_content.media_subject (person_id) WHERE person_id IS NOT NULL;

ALTER TABLE ldc_content.depiction ADD CONSTRAINT ck_d09_scalar CHECK (pg_catalog.isfinite(identified_at));

ALTER TABLE ldc_content.consent_grant ADD CONSTRAINT ck_d10_scalar CHECK (pg_catalog.isfinite(granted_at) AND pg_catalog.isfinite(valid_until));

ALTER TABLE ldc_content.consent_withdrawal ADD CONSTRAINT ck_d11_scalar CHECK (pg_catalog.isfinite(withdrawn_at));

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT ck_d12_scalar CHECK (pg_catalog.isfinite(opened_at) AND pg_catalog.isfinite(action_time));

ALTER TABLE ldc_content.sponsorship ADD CONSTRAINT ck_d14_scalar CHECK (pg_catalog.isfinite(starts_on) AND pg_catalog.isfinite(ends_on));

ALTER TABLE ldc_content.album_access_grant ADD CONSTRAINT ck_d15_scalar CHECK (pg_catalog.isfinite(starts_at) AND pg_catalog.isfinite(ends_at) AND pg_catalog.isfinite(revoked_at));

ALTER TABLE ldc_content.release_schedule_approval ADD CONSTRAINT ck_d16_scalar CHECK (pg_catalog.isfinite(approved_at) AND pg_catalog.isfinite(invalidated_at) AND pg_catalog.isfinite(scheduled_for));

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT ck_d17_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(authorized_at) AND pg_catalog.isfinite(ended_at));

CREATE UNIQUE INDEX uk_e01_1 ON ldc_finance.financial_obligation (annual_membership_id) WHERE annual_membership_id IS NOT NULL;

CREATE UNIQUE INDEX uk_e01_2 ON ldc_finance.financial_obligation (event_registration_id) WHERE event_registration_id IS NOT NULL;

ALTER TABLE ldc_finance.financial_obligation ADD CONSTRAINT ck_e01_scalar CHECK (pg_catalog.isfinite(assessed_at));

ALTER TABLE ldc_finance.annual_fee_edition ADD CONSTRAINT ck_e02_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(effective_until));

ALTER TABLE ldc_finance.payment_receipt ADD CONSTRAINT ck_e03_scalar CHECK (pg_catalog.isfinite(received_at) AND pg_catalog.isfinite(recording_time));

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT ck_e04_scalar CHECK (pg_catalog.isfinite(assigned_at));

ALTER TABLE ldc_finance.payment_verification ADD CONSTRAINT ck_e05_scalar CHECK (pg_catalog.isfinite(checked_at));

ALTER TABLE ldc_finance.waiver_proposal ADD CONSTRAINT ck_e06_scalar CHECK (pg_catalog.isfinite(proposed_at));

ALTER TABLE ldc_finance.waiver_decision ADD CONSTRAINT ck_e07_scalar CHECK (pg_catalog.isfinite(decision_time));

CREATE UNIQUE INDEX uk_e08_1 ON ldc_finance.refund_review (expired_reservation_id) WHERE expired_reservation_id IS NOT NULL;

ALTER TABLE ldc_finance.refund_review ADD CONSTRAINT ck_e08_scalar CHECK (pg_catalog.isfinite(opened_at) AND pg_catalog.isfinite(review_due) AND pg_catalog.isfinite(decision_due) AND pg_catalog.isfinite(pause_review_date));

ALTER TABLE ldc_finance.refund_decision ADD CONSTRAINT ck_e10_scalar CHECK (pg_catalog.isfinite(decided_at) AND pg_catalog.isfinite(payout_due));

ALTER TABLE ldc_finance.refund_execution ADD CONSTRAINT ck_e11_scalar CHECK (pg_catalog.isfinite(returned_at));

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT ck_e12_scalar CHECK (pg_catalog.isfinite(effective_date) AND pg_catalog.isfinite(submitted_at) AND submission_version > 0);

ALTER TABLE ldc_finance.financial_category ADD CONSTRAINT ck_e13_scalar CHECK (pg_catalog.isfinite(active_from) AND pg_catalog.isfinite(retired_on));

ALTER TABLE ldc_finance.supporting_document ADD CONSTRAINT ck_e14_scalar CHECK (pg_catalog.isfinite(attached_at));

ALTER TABLE ldc_finance.posting_decision ADD CONSTRAINT ck_e15_scalar CHECK (pg_catalog.isfinite(decided_at));

ALTER TABLE ldc_finance.ledger_posting ADD CONSTRAINT ck_e16_scalar CHECK (pg_catalog.isfinite(posted_at) AND pg_catalog.isfinite(accounting_date));

CREATE UNIQUE INDEX uk_e17_1 ON ldc_finance.financial_correction (reversal_movement_id) WHERE reversal_movement_id IS NOT NULL;

CREATE UNIQUE INDEX uk_e17_2 ON ldc_finance.financial_correction (replacement_movement_id) WHERE replacement_movement_id IS NOT NULL;

ALTER TABLE ldc_finance.financial_correction ADD CONSTRAINT ck_e17_scalar CHECK (pg_catalog.isfinite(opened_at));

ALTER TABLE ldc_finance.annual_budget ADD CONSTRAINT ck_e18_scalar CHECK (pg_catalog.isfinite(period_start) AND pg_catalog.isfinite(period_end));

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT ck_e21_scalar CHECK (pg_catalog.isfinite(effective_at));

ALTER TABLE ldc_finance.financial_commitment ADD CONSTRAINT ck_e22_scalar CHECK (pg_catalog.isfinite(reserved_at) AND pg_catalog.isfinite(released_at));

ALTER TABLE ldc_finance.expense_distribution ADD CONSTRAINT ck_e23_scalar CHECK (pg_catalog.isfinite(attributed_at) AND share_order > 0);

ALTER TABLE ldc_finance.overrun_request ADD CONSTRAINT ck_e24_scalar CHECK (pg_catalog.isfinite(submitted_at));

ALTER TABLE ldc_finance.overrun_decision ADD CONSTRAINT ck_e25_scalar CHECK (pg_catalog.isfinite(decided_at));

ALTER TABLE ldc_finance.financial_statement ADD CONSTRAINT ck_e26_scalar CHECK (pg_catalog.isfinite(from_date) AND pg_catalog.isfinite(through_date) AND pg_catalog.isfinite(as_of) AND pg_catalog.isfinite(issued_at) AND pg_catalog.isfinite(recognition_period_start) AND pg_catalog.isfinite(next_recognition_period_start));

ALTER TABLE ldc_finance.report_export ADD CONSTRAINT ck_e27_scalar CHECK (pg_catalog.isfinite(requested_at) AND pg_catalog.isfinite(produced_at));

ALTER TABLE ldc_finance.receipt_reconciliation ADD CONSTRAINT ck_e28_scalar CHECK (pg_catalog.isfinite(reviewed_at));

ALTER TABLE ldc_finance.receipt_fund_hold ADD CONSTRAINT ck_e29_scalar CHECK (pg_catalog.isfinite(held_at) AND pg_catalog.isfinite(released_at));

ALTER TABLE ldc_finance.refund_review_origin ADD CONSTRAINT ck_e31_scalar CHECK (pg_catalog.isfinite(recorded_at));

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT ck_e32_scalar CHECK (pg_catalog.isfinite(reviewed_at));

ALTER TABLE ldc_finance.receipt_only_return_decision ADD CONSTRAINT ck_e33_scalar CHECK (decision_sequence > 0 AND pg_catalog.isfinite(decided_at));

ALTER TABLE ldc_finance.receipt_only_return_execution ADD CONSTRAINT ck_e34_scalar CHECK (pg_catalog.isfinite(executed_at));

ALTER TABLE ldc_ops.transactional_outbox ADD CONSTRAINT ck_i01_scalar CHECK (pg_catalog.isfinite(occurred_at));

ALTER TABLE ldc_ops.background_job ADD CONSTRAINT ck_i02_scalar CHECK (pg_catalog.isfinite(eligible_at) AND attempt_limit > 0);

ALTER TABLE ldc_ops.job_attempt ADD CONSTRAINT ck_i03_scalar CHECK (attempt_number > 0 AND pg_catalog.isfinite(started_at) AND pg_catalog.isfinite(finished_at));

ALTER TABLE ldc_ops.idempotency_record ADD CONSTRAINT ck_i05_scalar CHECK (pg_catalog.isfinite(expires_at));

ALTER TABLE ldc_ops.worker_lease ADD CONSTRAINT ck_i06_scalar CHECK (lease_generation > 0 AND pg_catalog.isfinite(acquired_at) AND pg_catalog.isfinite(expires_at) AND pg_catalog.isfinite(released_at));

ALTER TABLE ldc_identity.role_permission ADD CONSTRAINT ck_ra24_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(effective_until));

CREATE UNIQUE INDEX uk_s01_1 ON ldc_shared.historical_actor (person_id) WHERE person_id IS NOT NULL;

ALTER TABLE ldc_shared.audit_event ADD CONSTRAINT ck_s02_scalar CHECK (pg_catalog.isfinite(occurred_at));

ALTER TABLE ldc_shared.privacy_request ADD CONSTRAINT ck_s03_scalar CHECK (pg_catalog.isfinite(received_at) AND pg_catalog.isfinite(closed_at));

ALTER TABLE ldc_shared.privacy_disposition ADD CONSTRAINT ck_s04_scalar CHECK (pg_catalog.isfinite(decided_at) AND pg_catalog.isfinite(applied_at) AND pg_catalog.isfinite(review_due) AND pg_catalog.isfinite(trigger_time));

ALTER TABLE ldc_shared.retention_policy_edition ADD CONSTRAINT ck_s06_scalar CHECK (pg_catalog.isfinite(confirmed_at));

ALTER TABLE ldc_shared.retention_hold ADD CONSTRAINT ck_s07_scalar CHECK (pg_catalog.isfinite(effective_from) AND pg_catalog.isfinite(review_due) AND pg_catalog.isfinite(released_at));

ALTER TABLE ldc_identity.account_identity ADD CONSTRAINT ck_a02_binding CHECK ((provider_namespace IS NULL) = (external_subject IS NULL));

ALTER TABLE ldc_identity.academic_identifier_assignment ADD CONSTRAINT ck_a04_interval CHECK (valid_until IS NULL OR valid_until > valid_from);

ALTER TABLE ldc_identity.presidential_mandate ADD CONSTRAINT ck_a16_interval CHECK (term_end > term_start AND (actual_end IS NULL OR (actual_end >= term_start AND actual_end <= term_end)));

ALTER TABLE ldc_finance.financial_obligation ADD CONSTRAINT ck_e01_origin CHECK ((annual_membership_id IS NOT NULL AND event_registration_id IS NULL AND annual_fee_edition_id IS NOT NULL) OR (annual_membership_id IS NULL AND event_registration_id IS NOT NULL AND annual_fee_edition_id IS NULL));

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT ck_e21_scope CHECK (pg_catalog.num_nonnulls(annual_budget_id, category_allocation_id, event_allocation_id) = 1);

ALTER TABLE ldc_finance.financial_statement ADD CONSTRAINT ck_e26_period CHECK (recognition_period_start < next_recognition_period_start);

ALTER TABLE ldc_finance.receipt_fund_hold ADD CONSTRAINT ck_e29_amount CHECK (amount > 0);

ALTER TABLE ldc_finance.refund_execution_share ADD CONSTRAINT ck_re25_amount CHECK (returned_share > 0);

ALTER TABLE ldc_finance.refund_authorized_share ADD CONSTRAINT ck_re69_amount CHECK (authorized_share > 0);

ALTER TABLE ldc_finance.payment_receipt ADD CONSTRAINT ck_e03_amount CHECK (received_amount > 0);

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT ck_e04_amount CHECK (allocated_amount > 0);

ALTER TABLE ldc_finance.refund_execution ADD CONSTRAINT ck_e11_amount CHECK (returned_amount > 0);

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT ck_e32_review CHECK (reviewed_amount > 0 AND status IN ('open', 'closed'));

ALTER TABLE ldc_finance.receipt_only_return_decision ADD CONSTRAINT ck_e33_decision CHECK ((outcome = 'approved' AND approved_amount IS NOT NULL AND approved_amount > 0) OR (outcome = 'refused' AND approved_amount IS NULL));

ALTER TABLE ldc_finance.receipt_only_return_execution ADD CONSTRAINT ck_e34_amount CHECK (amount > 0);

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT ck_d17_interval CHECK ((ended_at IS NULL OR ended_at > effective_from) AND (replacement_of_id IS NULL OR replacement_of_id <> profile_image_assignment_id));

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT ck_e12_exclusive_source CHECK (pg_catalog.num_nonnulls(receipt_source_id, refund_execution_source_id, receipt_only_return_execution_source_id) <= 1 AND (receipt_only_return_execution_source_id IS NULL OR nature = 'refund') AND (submitted_at IS NULL OR nature <> 'refund' OR pg_catalog.num_nonnulls(refund_execution_source_id, receipt_only_return_execution_source_id) = 1));

CREATE UNIQUE INDEX uk_e32_open_receipt ON ldc_finance.receipt_only_return_review (payment_receipt_id) WHERE status = 'open';

CREATE UNIQUE INDEX uk_d17_open_profile ON ldc_content.profile_image_assignment (person_id) WHERE ended_at IS NULL;
