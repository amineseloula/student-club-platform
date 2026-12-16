# Physical constraint catalog

Names below preserve the MLD IDs. PostgreSQL constraint names can use their lowercase underscore equivalents. Start with immediate real PKs and unique constraints, matching FK operand types and non-cascading references. Declare intentional cycle handling in the migration plan. Optional uniqueness applies to complete operands only. PostgreSQL supports PK, FK, uniqueness and exclusion mechanisms. A row CHECK cannot evaluate current data from other rows safely. [PostgreSQL constraints](https://www.postgresql.org/docs/17/ddl-constraints.html)

## Structural mapping

| MLD constraint | Relation and columns | Proposed primitive |
| --- | --- | --- |
| AK-A03-1 | ldc_identity.student_identity · person_id | UNIQUE constraint and its index |
| AK-A06-1 | ldc_identity.verification_decision · verification_request_id | UNIQUE constraint and its index |
| AK-A08-1 | ldc_identity.academic_year · year_designation | UNIQUE constraint and its index |
| AK-A09-1 | ldc_identity.membership_identity · permanent_ldc_number | UNIQUE constraint and its index |
| AK-A09-2 | ldc_identity.membership_identity · student_identity_id | UNIQUE constraint and its index |
| AK-A11-1 | ldc_identity.membership_decision · membership_request_id | UNIQUE constraint and its index |
| AK-A12-1 | ldc_identity.annual_membership · membership_decision_id | UNIQUE constraint and its index |
| AK-A16-1 | ldc_identity.presidential_mandate · role_grant_id | UNIQUE constraint and its index |
| AK-A18-1 | ldc_identity.succession_response · succession_request_id | UNIQUE constraint and its index |
| AK-A21-1 | ldc_identity.study_level_edition · level_code, effective_from | UNIQUE constraint and its index |
| AK-A22-1 | ldc_identity.identifier_rule_edition · rule_code, edition | UNIQUE constraint and its index |
| AK-A23-1 | ldc_identity.review_policy_edition · purpose, edition | UNIQUE constraint and its index |
| AK-A24-1 | ldc_identity.mandate_authority_event · audit_event_id | UNIQUE constraint and its index |
| AK-B03-1 | ldc_event.event_translation · event_id, language_code, wording_version | UNIQUE constraint and its index |
| AK-B04-1 | ldc_event.event_schedule · event_id, effective_from | UNIQUE constraint and its index |
| AK-B05-1 | ldc_event.itinerary_item · event_schedule_id, position | UNIQUE constraint and its index |
| AK-B06-1 | ldc_event.admission_policy · event_id, effective_from | UNIQUE constraint and its index |
| AK-B09-1 | ldc_event.seat_reservation · event_registration_id | UNIQUE constraint and its index |
| AK-B11-1 | ldc_event.ticket · credential_reference | UNIQUE constraint and its index |
| AK-B12-1 | ldc_event.attendance_record · event_registration_id | UNIQUE constraint and its index |
| AK-B16-1 | ldc_event.feedback_eligibility_use · attendance_record_id | UNIQUE constraint and its index |
| AK-C03-1 | ldc_comms.announcement_translation · announcement_edition_id, language_code | UNIQUE constraint and its index |
| AK-C04-1 | ldc_comms.audience_criterion · announcement_edition_id, criterion_order | UNIQUE constraint and its index |
| AK-C05-1 | ldc_comms.recipient_snapshot · announcement_edition_id, person_id | UNIQUE constraint and its index |
| AK-C06-1 | ldc_comms.announcement_read · announcement_edition_id, person_id | UNIQUE constraint and its index |
| AK-C07-1 | ldc_comms.notification · person_id, template_edition_id, outcome_occurrence | UNIQUE constraint and its index |
| AK-C09-1 | ldc_comms.notification_template_edition · purpose, effective_from | UNIQUE constraint and its index |
| AK-C10-1 | ldc_comms.notification_delivery · notification_id, channel | UNIQUE constraint and its index |
| AK-C12-1 | ldc_comms.reminder_occurrence · reminder_rule_id, event_registration_id | UNIQUE constraint and its index |
| AK-C14-1 | ldc_comms.correspondence_item · conversation_id, message_order | UNIQUE constraint and its index |
| AK-C15-1 | ldc_comms.staff_read_progress · conversation_id, reader_person_id | UNIQUE constraint and its index |
| AK-C17-1 | ldc_comms.announcement_schedule_approval · announcement_edition_id, approved_at | UNIQUE constraint and its index |
| AK-D02-1 | ldc_content.content_locale · content_item_id, language_code | UNIQUE constraint and its index |
| AK-D03-1 | ldc_content.content_revision · localized_version_id | UNIQUE constraint and its index |
| AK-D06-1 | ldc_content.album_placement · content_release_id, display_order | UNIQUE constraint and its index |
| AK-D09-1 | ldc_content.depiction · media_asset_id, media_subject_id | UNIQUE constraint and its index |
| AK-D15-1 | ldc_content.album_access_grant · content_release_id, person_id, starts_at | UNIQUE constraint and its index |
| AK-D16-1 | ldc_content.release_schedule_approval · content_release_id, approved_at | UNIQUE constraint and its index |
| AK-E02-1 | ldc_finance.annual_fee_edition · academic_year_id, effective_from | UNIQUE constraint and its index |
| AK-E07-1 | ldc_finance.waiver_decision · waiver_proposal_id | UNIQUE constraint and its index |
| AK-E09-1 | ldc_finance.refund_reviewed_portion · refund_review_id, original_allocation_id | UNIQUE constraint and its index |
| AK-E16-1 | ldc_finance.ledger_posting · posting_decision_id | UNIQUE constraint and its index |
| AK-E19-1 | ldc_finance.category_allocation · annual_budget_id, financial_category_id | UNIQUE constraint and its index |
| AK-E23-1 | ldc_finance.expense_distribution · movement_id, share_order | UNIQUE constraint and its index |
| AK-E25-1 | ldc_finance.overrun_decision · overrun_request_id | UNIQUE constraint and its index |
| AK-E31-1 | ldc_finance.refund_review_origin · refund_review_id | UNIQUE constraint and its index |
| AK-I01-1 | ldc_ops.transactional_outbox · producer_module, event_kind, effect_ref | UNIQUE constraint and its index |
| AK-I02-1 | ldc_ops.background_job · intent_id, work_kind | UNIQUE constraint and its index |
| AK-I03-1 | ldc_ops.job_attempt · job_id, attempt_number | UNIQUE constraint and its index |
| AK-I04-1 | ldc_ops.delivery_deduplication · delivery_id, dispatch_key | UNIQUE constraint and its index |
| AK-I04-2 | ldc_ops.delivery_deduplication · dispatch_key | UNIQUE constraint and its index |
| AK-I05-1 | ldc_ops.idempotency_record · operation_scope, requester_scope, request_key | UNIQUE constraint and its index |
| AK-I06-1 | ldc_ops.worker_lease · job_id, lease_generation | UNIQUE constraint and its index |
| AK-I07-1 | ldc_ops.object_inventory · provider_namespace, object_version | UNIQUE constraint and its index |
| AK-I08-1 | ldc_ops.export_job_link · report_export_id, job_id | UNIQUE constraint and its index |
| AK-S06-1 | ldc_shared.retention_policy_edition · purpose, information_class, policy_version | UNIQUE constraint and its index |
| DM-A01 | ldc_identity.person · person_id, preferred_name, biography, profile_contact, preferred_language_code | Mapped PostgreSQL types and approved value domains |
| DM-A02 | ldc_identity.account_identity · account_identity_id, institutional_email, mailbox_confirmed_at, access_standing, revoked_at, person_id, provider_namespace, external_subject | Mapped PostgreSQL types and approved value domains |
| DM-A03 | ldc_identity.student_identity · student_identity_id, declared_study_level_id, person_id | Mapped PostgreSQL types and approved value domains |
| DM-A04 | ldc_identity.academic_identifier_assignment · academic_identifier_assignment_id, academic_number, valid_from, valid_until, verification_evidence, authorized_at, comparison_value, identifier_rule_edition_id, student_identity_id, authorized_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-A05 | ldc_identity.verification_request · verification_request_id, submitted_at, evidence_description, review_progress, verification_purpose, submitted_identifier, review_policy_edition_id, withdrawn_at, student_identity_id, program_edition_id, study_level_edition_id | Mapped PostgreSQL types and approved value domains |
| DM-A06 | ldc_identity.verification_decision · verification_decision_id, finding, decided_at, finding_basis, verification_request_id, reviewer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-A07 | ldc_identity.academic_program_edition · academic_program_edition_id, program_label, effective_from, retired_on, program_code | Mapped PostgreSQL types and approved value domains |
| DM-A08 | ldc_identity.academic_year · academic_year_id, year_designation, starts_on, ends_on, applications_open, applications_close, late_opening, late_closing, late_criteria | Mapped PostgreSQL types and approved value domains |
| DM-A09 | ldc_identity.membership_identity · membership_identity_id, permanent_ldc_number, first_admitted_at, student_identity_id | Mapped PostgreSQL types and approved value domains |
| DM-A10 | ldc_identity.membership_request · membership_request_id, request_kind, submitted_at, academic_statement, terms_reviewed, terms_accepted_at, review_stage, review_policy_edition_id, late_basis, withdrawn_at, student_identity_id, academic_year_id, renewing_membership_id, program_edition_id, study_level_edition_id | Mapped PostgreSQL types and approved value domains |
| DM-A11 | ldc_identity.membership_decision · membership_decision_id, outcome, decision_time, review_reason, membership_request_id, reviewer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-A12 | ldc_identity.annual_membership · annual_membership_id, effective_from, effective_until, membership_decision_id, membership_identity_id | Mapped PostgreSQL types and approved value domains |
| DM-A13 | ldc_identity.role · role_designation, role_name, responsibility, privileged | Mapped PostgreSQL types and approved value domains |
| DM-A14 | ldc_identity.permission · permission_designation, capability_name, permitted_operation, resource_scope | Mapped PostgreSQL types and approved value domains |
| DM-A15 | ldc_identity.role_grant · role_grant_id, starts_at, ends_at, granted_at, revocation_reason, person_id, role_id, grantor_actor_id, revoked_at | Mapped PostgreSQL types and approved value domains |
| DM-A16 | ldc_identity.presidential_mandate · presidential_mandate_id, term_start, term_end, mandate_standing, actual_end, role_grant_id, installed_by_request_id | Mapped PostgreSQL types and approved value domains |
| DM-A17 | ldc_identity.succession_request · succession_request_id, proposed_at, proposed_start, proposed_end, proposal_outcome, offer_expires, outgoing_mandate_id, nominee_membership_id, outcome_at, closure_evidence | Mapped PostgreSQL types and approved value domains |
| DM-A18 | ldc_identity.succession_response · succession_response_id, response, responded_at, assurance_finding, succession_request_id, responder_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-A19 | ldc_identity.club_configuration_edition · club_configuration_edition_id, club_name, effective_from, effective_until, calendar_policy, issuer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-A20 | ldc_identity.calendar_interval · calendar_interval_id, interval_kind, label, start_date, end_date, academic_year_id | Mapped PostgreSQL types and approved value domains |
| DM-A21 | ldc_identity.study_level_edition · study_level_edition_id, level_code, level_label, effective_from, retired_on | Mapped PostgreSQL types and approved value domains |
| DM-A22 | ldc_identity.identifier_rule_edition · identifier_rule_edition_id, rule_code, edition, confirmed_at, approved_specification, active_from, active_until | Mapped PostgreSQL types and approved value domains |
| DM-A23 | ldc_identity.review_policy_edition · review_policy_edition_id, purpose, edition, evidence_rules, terms_version, terms_text, authority_evidence, confirmed_at | Mapped PostgreSQL types and approved value domains |
| DM-A24 | ldc_identity.mandate_authority_event · mandate_authority_event_id, mandate_id, succession_request_id, audit_event_id, action, approver_actor_id, authority_evidence | Mapped PostgreSQL types and approved value domains |
| DM-B01 | ldc_event.event · event_id, publication_standing, published_at, cancelled_at, cancellation_reason, cancellation_terms_applied, event_category_id, cover_asset_id, publisher_actor_id, cancellation_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-B02 | ldc_event.event_category · event_category_id, category_label, retired_on | Mapped PostgreSQL types and approved value domains |
| DM-B03 | ldc_event.event_translation · event_translation_id, title, description, presentation_standing, event_id, language_code, wording_version | Mapped PostgreSQL types and approved value domains |
| DM-B04 | ldc_event.event_schedule · event_schedule_id, effective_from, start, finish, location, registration_opens, registration_closes, cancellation_cutoff, payment_deadline_rule, latest_admissible_payment, promotion_window, event_id | Mapped PostgreSQL types and approved value domains |
| DM-B05 | ldc_event.itinerary_item · itinerary_item_id, position, stage_description, meeting_place, planned_time, event_schedule_id | Mapped PostgreSQL types and approved value domains |
| DM-B06 | ldc_event.admission_policy · admission_policy_id, effective_from, eligibility, capacity_mode, seat_limit, waiting_enabled, price, certificate_enabled, cancellation_terms, reentry_permitted, event_id | Mapped PostgreSQL types and approved value domains |
| DM-B07 | ldc_event.event_requirement · event_requirement_id, instruction, requirement_kind, admission_policy_id | Mapped PostgreSQL types and approved value domains |
| DM-B08 | ldc_event.event_registration · event_registration_id, requested_at, registration_standing, eligibility_finding, confirmed_at, cancelled_at, cancellation_basis, event_id, admission_policy_id, event_schedule_id, student_identity_id, annual_membership_id, cancellation_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-B09 | ldc_event.seat_reservation · seat_reservation_id, allocated_at, quoted_amount, payment_due, released_at, release_basis, event_registration_id, promoted_waitlist_entry_id | Mapped PostgreSQL types and approved value domains |
| DM-B10 | ldc_event.waitlist_entry · waitlist_entry_id, joined_at, arrival_order, queue_standing, last_eligibility_finding, promoted_at, event_registration_id, left_at | Mapped PostgreSQL types and approved value domains |
| DM-B11 | ldc_event.ticket · ticket_id, issued_at, invalidated_at, redeemed_at, event_registration_id, credential_reference | Mapped PostgreSQL types and approved value domains |
| DM-B12 | ldc_event.attendance_record · attendance_record_id, observed_at, method, manual_reason, original_finding, event_registration_id, redeemed_ticket_id, observer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-B13 | ldc_event.attendance_correction · attendance_correction_id, recorded_at, revised_finding, reason, attendance_record_id, correcting_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-B14 | ldc_event.event_feedback · event_feedback_id, submitted_at, rating, recommendation, comment, event_id | Mapped PostgreSQL types and approved value domains |
| DM-B15 | ldc_event.event_certificate · event_certificate_id, issued_at, issue_standing, revoked_at, issue_basis, attendance_record_id, rendition_asset_id, replaced_certificate_id | Mapped PostgreSQL types and approved value domains |
| DM-B16 | ldc_event.feedback_eligibility_use · feedback_eligibility_use_id, eligibility_finding, attendance_record_id | Mapped PostgreSQL types and approved value domains |
| DM-B17 | ldc_event.event_publication · event_publication_id, event_schedule_id, admission_policy_id, publisher_actor_id, released_at, superseded_at | Mapped PostgreSQL types and approved value domains |
| DM-B18 | ldc_event.event_publication_wording · event_publication_id, event_translation_id | Mapped PostgreSQL types and approved value domains |
| DM-B19 | ldc_event.certificate_status_event · certificate_status_event_id, event_certificate_id, attendance_correction_id, decider_actor_id, occurred_at, outcome, reason | Mapped PostgreSQL types and approved value domains |
| DM-C01 | ldc_comms.announcement · announcement_id, created_at, editorial_title | Mapped PostgreSQL types and approved value domains |
| DM-C02 | ldc_comms.announcement_edition · announcement_edition_id, release_stage, scheduled_for, published_at, archived_at, pinned, announcement_id, published_by_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-C03 | ldc_comms.announcement_translation · announcement_translation_id, subject, message, announcement_edition_id, language_code | Mapped PostgreSQL types and approved value domains |
| DM-C04 | ldc_comms.audience_criterion · audience_criterion_id, audience_kind, announcement_edition_id, criterion_order | Mapped PostgreSQL types and approved value domains |
| DM-C05 | ldc_comms.recipient_snapshot · recipient_snapshot_id, captured_at, selection_basis, announcement_edition_id, person_id | Mapped PostgreSQL types and approved value domains |
| DM-C06 | ldc_comms.announcement_read · announcement_read_id, read, changed_at, announcement_edition_id, person_id | Mapped PostgreSQL types and approved value domains |
| DM-C07 | ldc_comms.notification · notification_id, created_at, outcome_description, read, read_changed_at, recipient_snapshot_id, person_id, template_edition_id, reminder_occurrence_id, language_code, verification_decision_id, membership_decision_id, payment_verification_id, waiver_decision_id, event_registration_id, seat_reservation_id, waitlist_entry_id, refund_review_id, outcome_occurrence | Mapped PostgreSQL types and approved value domains |
| DM-C08 | ldc_comms.notification_preference · notification_preference_id, channel, optional_delivery_enabled, changed_at, person_id, template_edition_id | Mapped PostgreSQL types and approved value domains |
| DM-C09 | ldc_comms.notification_template_edition · notification_template_edition_id, purpose, essential, effective_from, wording_guidance | Mapped PostgreSQL types and approved value domains |
| DM-C10 | ldc_comms.notification_delivery · notification_delivery_id, channel, delivery_outcome, submitted_at, outcome_time, notification_id | Mapped PostgreSQL types and approved value domains |
| DM-C11 | ldc_comms.reminder_rule · reminder_rule_id, advance_interval, enabled, event_schedule_id | Mapped PostgreSQL types and approved value domains |
| DM-C12 | ldc_comms.reminder_occurrence · reminder_occurrence_id, reminder_standing, reminder_rule_id, event_registration_id | Mapped PostgreSQL types and approved value domains |
| DM-C13 | ldc_comms.contact_conversation · contact_conversation_id, opened_at, subject, contact_name, reply_address, handling_stage, consent_indication | Mapped PostgreSQL types and approved value domains |
| DM-C14 | ldc_comms.correspondence_item · correspondence_item_id, direction, message, recorded_at, delivery_finding, external_correspondent, message_order, conversation_id, handler_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-C15 | ldc_comms.staff_read_progress · staff_read_progress_id, updated_at, conversation_id, reader_person_id, last_read_item_id | Mapped PostgreSQL types and approved value domains |
| DM-C16 | ldc_comms.correspondence_attempt · correspondence_attempt_id, attempt_time, direction, correlation_evidence, outcome, correspondence_item_id, staff_actor_id, provider_namespace, external_message_ref | Mapped PostgreSQL types and approved value domains |
| DM-C17 | ldc_comms.announcement_schedule_approval · announcement_schedule_approval_id, announcement_edition_id, approver_actor_id, approved_at, invalidated_at, scheduled_for | Mapped PostgreSQL types and approved value domains |
| DM-D01 | ldc_content.content_item · content_item_id, content_kind, created_at, section_purpose, event_id, partner_id | Mapped PostgreSQL types and approved value domains |
| DM-D02 | ldc_content.content_locale · content_locale_id, first_prepared_at, content_item_id, language_code | Mapped PostgreSQL types and approved value domains |
| DM-D03 | ldc_content.content_revision · content_revision_id, recorded_at, change_summary, restoration_note, localized_version_id, title, body, summary, display_caption, content_locale_id, restored_from_revision_id, editor_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-D05 | ldc_content.content_release · content_release_id, stage, scheduled_for, published_at, archived_at, featured, visibility, content_item_id, publisher_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-D06 | ldc_content.album_placement · album_placement_id, display_order, is_cover, caption, content_release_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-D07 | ldc_content.media_asset · media_asset_id, purpose, media_kind, measured_size, classification, clearance, approval_standing, submitted_at, withdrawn_at, soft_deleted_at, purged_at, source_asset_id, supplier_actor_id, object_version_ref | Mapped PostgreSQL types and approved value domains |
| DM-D08 | ldc_content.media_subject · media_subject_id, protected_designation, representation_basis, person_id | Mapped PostgreSQL types and approved value domains |
| DM-D09 | ldc_content.depiction · depiction_id, identified_at, identification_basis, media_subject_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-D10 | ldc_content.consent_grant · consent_grant_id, granted_at, evidence_description, authorized_purpose, publication_scope, valid_until, media_subject_id | Mapped PostgreSQL types and approved value domains |
| DM-D11 | ldc_content.consent_withdrawal · consent_withdrawal_id, withdrawn_at, affected_scope, evidence_description, consent_grant_id | Mapped PostgreSQL types and approved value domains |
| DM-D12 | ldc_content.publication_review · publication_review_id, opened_at, affected_use, disposition, action_time, residual_exposure, consent_withdrawal_id, reviewed_asset_id, content_release_id, replacement_asset_id, reviewer_actor_id, privacy_request_id | Mapped PostgreSQL types and approved value domains |
| DM-D13 | ldc_content.partner · partner_id, recognized_name, relationship_description, partner_standing | Mapped PostgreSQL types and approved value domains |
| DM-D14 | ldc_content.sponsorship · sponsorship_id, contribution_description, starts_on, ends_on, partner_id | Mapped PostgreSQL types and approved value domains |
| DM-D15 | ldc_content.album_access_grant · album_access_grant_id, content_release_id, person_id, issuer_actor_id, starts_at, ends_at, revoked_at, authority_evidence | Mapped PostgreSQL types and approved value domains |
| DM-D16 | ldc_content.release_schedule_approval · release_schedule_approval_id, content_release_id, approver_actor_id, approved_at, invalidated_at, scheduled_for | Mapped PostgreSQL types and approved value domains |
| DM-E01 | ldc_finance.financial_obligation · financial_obligation_id, assessed_amount, assessed_at, annual_membership_id, event_registration_id, annual_fee_edition_id | Mapped PostgreSQL types and approved value domains |
| DM-E02 | ldc_finance.annual_fee_edition · annual_fee_edition_id, dues_amount, effective_from, effective_until, academic_year_id | Mapped PostgreSQL types and approved value domains |
| DM-E03 | ldc_finance.payment_receipt · payment_receipt_id, received_amount, received_at, method, receipt_reference, recording_time, payer_person_id, recorder_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E04 | ldc_finance.payment_allocation · payment_allocation_id, allocated_amount, assigned_at, allocation_standing, correction_reason, payment_receipt_id, obligation_id, adjusted_allocation_id, attributed_actor_id, adjustment_kind | Mapped PostgreSQL types and approved value domains |
| DM-E05 | ldc_finance.payment_verification · payment_verification_id, checked_at, finding, evidence_assessment, discrepancy_reason, payment_receipt_id, verifier_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E06 | ldc_finance.waiver_proposal · waiver_proposal_id, proposed_relief, justification, proposed_at, obligation_id, proposer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E07 | ldc_finance.waiver_decision · waiver_decision_id, decision, decision_time, reason, waiver_proposal_id, decision_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E08 | ldc_finance.refund_review · refund_review_id, opened_at, review_basis, review_standing, amount_under_review, review_due, decision_due, pause_review_date, obligation_id, expired_reservation_id, review_cause | Mapped PostgreSQL types and approved value domains |
| DM-E09 | ldc_finance.refund_reviewed_portion · refund_reviewed_portion_id, reviewed_amount, review_finding, refund_review_id, original_allocation_id | Mapped PostgreSQL types and approved value domains |
| DM-E10 | ldc_finance.refund_decision · refund_decision_id, decided_at, decision, authorized_amount, reason, payout_due, refund_review_id, authorizer_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E11 | ldc_finance.refund_execution · refund_execution_id, returned_amount, returned_at, payout_evidence, return_method, refund_decision_id, executor_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E12 | ldc_finance.financial_movement · financial_movement_id, direction, nature, amount, description, effective_date, review_standing, receipt_source_id, refund_execution_source_id, originator_actor_id, financial_category_id, submitted_at, submission_version | Mapped PostgreSQL types and approved value domains |
| DM-E13 | ldc_finance.financial_category · financial_category_id, classification_label, income_proof_required, active_from, retired_on | Mapped PostgreSQL types and approved value domains |
| DM-E14 | ldc_finance.supporting_document · supporting_document_id, evidence_purpose, attached_at, evidence_standing, financial_movement_id, payment_receipt_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-E15 | ldc_finance.posting_decision · posting_decision_id, decision, decided_at, basis, discrepancy_disposition, financial_movement_id, approver_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E16 | ldc_finance.ledger_posting · ledger_posting_id, posted_at, accounting_date, posting_decision_id | Mapped PostgreSQL types and approved value domains |
| DM-E17 | ldc_finance.financial_correction · financial_correction_id, opened_at, reason, correction_stage, original_posting_id, reversal_movement_id, replacement_movement_id, opened_by_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E18 | ldc_finance.annual_budget · annual_budget_id, period_designation, period_start, period_end, plan_standing | Mapped PostgreSQL types and approved value domains |
| DM-E19 | ldc_finance.category_allocation · category_allocation_id, allocation_purpose, annual_budget_id, financial_category_id | Mapped PostgreSQL types and approved value domains |
| DM-E20 | ldc_finance.event_allocation · event_allocation_id, purpose, category_allocation_id, event_id | Mapped PostgreSQL types and approved value domains |
| DM-E21 | ldc_finance.budget_revision · budget_revision_id, allocated_limit, effective_at, reason, annual_budget_id, category_allocation_id, event_allocation_id, recorder_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E22 | ldc_finance.financial_commitment · financial_commitment_id, committed_amount, reserved_at, released_at, disposition, expense_distribution_id | Mapped PostgreSQL types and approved value domains |
| DM-E23 | ldc_finance.expense_distribution · expense_distribution_id, applied_amount, attributed_at, distribution_basis, movement_id, category_allocation_id, event_allocation_id, share_order | Mapped PostgreSQL types and approved value domains |
| DM-E24 | ldc_finance.overrun_request · overrun_request_id, requested_excess, submitted_at, justification, budget_revision_id, financial_movement_id, requester_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E25 | ldc_finance.overrun_decision · overrun_decision_id, finding, decided_at, decision_basis, overrun_request_id, approver_actor_id | Mapped PostgreSQL types and approved value domains |
| DM-E26 | ldc_finance.financial_statement · financial_statement_id, period_kind, from_date, through_date, as_of, report_scope, issued_at, recognition_period_start, next_recognition_period_start | Mapped PostgreSQL types and approved value domains |
| DM-E27 | ldc_finance.report_export · report_export_id, requested_at, format, outcome, produced_at, financial_statement_id, requester_actor_id, artifact_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-E28 | ldc_finance.receipt_reconciliation · receipt_reconciliation_id, reviewed_amount, fund_status, reviewed_at, instructions, authorization_evidence, payment_receipt_id, reconciler_actor_id, redistribution_authorizer_id | Mapped PostgreSQL types and approved value domains |
| DM-E29 | ldc_finance.receipt_fund_hold · receipt_fund_hold_id, reconciliation_id, payment_allocation_id, refund_review_id, amount, held_at, released_at, release_reason | Mapped PostgreSQL types and approved value domains |
| DM-E30 | ldc_finance.posting_budget_use · ledger_posting_id, expense_distribution_id, recognized_amount | Mapped PostgreSQL types and approved value domains |
| DM-E31 | ldc_finance.refund_review_origin · refund_review_origin_id, refund_review_id, cancelled_event_id, cancelled_registration_id, late_receipt_id, recorded_at | Mapped PostgreSQL types and approved value domains |
| DM-I01 | ldc_ops.transactional_outbox · intent_id, producer_module, event_kind, effect_ref, occurred_at, state, protected_payload | Mapped PostgreSQL types and approved value domains |
| DM-I02 | ldc_ops.background_job · job_id, intent_id, work_kind, eligible_at, state, attempt_limit | Mapped PostgreSQL types and approved value domains |
| DM-I03 | ldc_ops.job_attempt · attempt_id, job_id, attempt_number, started_at, outcome, finished_at, redacted_error | Mapped PostgreSQL types and approved value domains |
| DM-I04 | ldc_ops.delivery_deduplication · receipt_id, delivery_id, dispatch_key, outcome, provider_reference | Mapped PostgreSQL types and approved value domains |
| DM-I05 | ldc_ops.idempotency_record · record_id, operation_scope, requester_scope, request_key, input_fingerprint, outcome_ref, expires_at | Mapped PostgreSQL types and approved value domains |
| DM-I06 | ldc_ops.worker_lease · lease_id, job_id, lease_generation, worker_ref, acquired_at, expires_at, released_at | Mapped PostgreSQL types and approved value domains |
| DM-I07 | ldc_ops.object_inventory · inventory_id, media_asset_id, provider_namespace, object_version, checksum, scan_outcome, observed_at | Mapped PostgreSQL types and approved value domains |
| DM-I08 | ldc_ops.export_job_link · export_job_link_id, report_export_id, job_id | Mapped PostgreSQL types and approved value domains |
| DM-I09 | ldc_ops.security_operation_record · record_id, operation_kind, observed_at, outcome, safe_context, review_at | Mapped PostgreSQL types and approved value domains |
| DM-RA09 | ldc_identity.verification_assignment · verification_request_id, academic_identifier_assignment_id | Mapped PostgreSQL types and approved value domains |
| DM-RA24 | ldc_identity.role_permission · role_designation, permission_designation, effective_from, effective_until | Mapped PostgreSQL types and approved value domains |
| DM-RA35 | ldc_identity.program_edition_label · academic_program_edition_id, language_code, translated_program_label | Mapped PostgreSQL types and approved value domains |
| DM-RC05 | ldc_comms.audience_role · audience_criterion_id, role_id | Mapped PostgreSQL types and approved value domains |
| DM-RC06 | ldc_comms.audience_event · audience_criterion_id, event_id | Mapped PostgreSQL types and approved value domains |
| DM-RC07 | ldc_comms.announcement_attachment · announcement_edition_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-RC11 | ldc_comms.recipient_match · recipient_snapshot_id, audience_criterion_id | Mapped PostgreSQL types and approved value domains |
| DM-RC12 | ldc_comms.recipient_role_match · recipient_snapshot_id, role_grant_id, audience_criterion_id | Mapped PostgreSQL types and approved value domains |
| DM-RC13 | ldc_comms.recipient_event_match · recipient_snapshot_id, event_registration_id, audience_criterion_id | Mapped PostgreSQL types and approved value domains |
| DM-RD09 | ldc_content.release_wording · content_release_id, content_revision_id | Mapped PostgreSQL types and approved value domains |
| DM-RD11 | ldc_content.release_related_article · content_release_id, content_item_id | Mapped PostgreSQL types and approved value domains |
| DM-RD15 | ldc_content.release_embed · content_release_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-RD19 | ldc_content.sponsorship_movement · sponsorship_id, financial_movement_id | Mapped PostgreSQL types and approved value domains |
| DM-RD25 | ldc_content.consent_asset_scope · consent_grant_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-RD26 | ldc_content.consent_release_scope · consent_grant_id, content_release_id | Mapped PostgreSQL types and approved value domains |
| DM-RD28 | ldc_content.consent_evidence · consent_grant_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-RE12 | ldc_finance.verification_allocation · payment_verification_id, payment_allocation_id | Mapped PostgreSQL types and approved value domains |
| DM-RE25 | ldc_finance.refund_execution_share · refund_execution_id, reviewed_portion_id, returned_share | Mapped PostgreSQL types and approved value domains |
| DM-RE34 | ldc_finance.verification_document · payment_verification_id, supporting_document_id | Mapped PostgreSQL types and approved value domains |
| DM-RE59 | ldc_finance.statement_posting · financial_statement_id, ledger_posting_id | Mapped PostgreSQL types and approved value domains |
| DM-RE63 | ldc_finance.statement_public_summary · financial_statement_id, content_release_id | Mapped PostgreSQL types and approved value domains |
| DM-RE65 | ldc_finance.reconciliation_allocation · receipt_reconciliation_id, payment_allocation_id | Mapped PostgreSQL types and approved value domains |
| DM-RE68 | ldc_finance.distribution_budget_revision · expense_distribution_id, budget_revision_id | Mapped PostgreSQL types and approved value domains |
| DM-RE69 | ldc_finance.refund_authorized_share · refund_decision_id, reviewed_portion_id, authorized_share | Mapped PostgreSQL types and approved value domains |
| DM-RS05 | ldc_shared.privacy_request_asset · privacy_request_id, media_asset_id | Mapped PostgreSQL types and approved value domains |
| DM-RS08 | ldc_shared.disposition_posting · privacy_disposition_id, ledger_posting_id | Mapped PostgreSQL types and approved value domains |
| DM-RS09 | ldc_shared.disposition_mandate · privacy_disposition_id, presidential_mandate_id | Mapped PostgreSQL types and approved value domains |
| DM-RS10 | ldc_shared.disposition_audit · privacy_disposition_id, audit_event_id | Mapped PostgreSQL types and approved value domains |
| DM-S01 | ldc_shared.historical_actor · historical_actor_id, actor_kind, authority_description, person_id | Mapped PostgreSQL types and approved value domains |
| DM-S02 | ldc_shared.audit_event · audit_event_id, occurred_at, action, result, reason, subject_description, authority_exercised, historical_actor_id, succession_request_id, refund_review_id, case_checkpoint | Mapped PostgreSQL types and approved value domains |
| DM-S03 | ldc_shared.privacy_request · privacy_request_id, request_kind, received_at, requested_scope, authority_evidence, case_standing, closed_at, account_identity_id, media_subject_id | Mapped PostgreSQL types and approved value domains |
| DM-S04 | ldc_shared.privacy_disposition · privacy_disposition_id, information_class, decision_basis, action, decided_at, applied_at, review_due, affected_scope, trigger_time, completion_evidence, privacy_request_id, decider_actor_id, retention_policy_edition_id | Mapped PostgreSQL types and approved value domains |
| DM-S06 | ldc_shared.retention_policy_edition · retention_policy_edition_id, policy_version, purpose, information_class, trigger, duration_or_end_condition, authority_evidence, disposition_rule, confirmed_at | Mapped PostgreSQL types and approved value domains |
| DM-S07 | ldc_shared.retention_hold · retention_hold_id, grounds, effective_from, review_due, released_at, privacy_disposition_id, authorizer_actor_id | Mapped PostgreSQL types and approved value domains |
| FK-A02-1 | ldc_identity.account_identity · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-A03-1 | ldc_identity.student_identity · declared_study_level_id | Foreign key with NO ACTION to ldc_identity.study_level_edition (study_level_edition_id) |
| FK-A03-2 | ldc_identity.student_identity · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-A04-1 | ldc_identity.academic_identifier_assignment · identifier_rule_edition_id | Foreign key with NO ACTION to ldc_identity.identifier_rule_edition (identifier_rule_edition_id) |
| FK-A04-2 | ldc_identity.academic_identifier_assignment · student_identity_id | Foreign key with NO ACTION to ldc_identity.student_identity (student_identity_id) |
| FK-A04-3 | ldc_identity.academic_identifier_assignment · authorized_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A05-1 | ldc_identity.verification_request · review_policy_edition_id | Foreign key with NO ACTION to ldc_identity.review_policy_edition (review_policy_edition_id) |
| FK-A05-2 | ldc_identity.verification_request · student_identity_id | Foreign key with NO ACTION to ldc_identity.student_identity (student_identity_id) |
| FK-A05-3 | ldc_identity.verification_request · program_edition_id | Foreign key with NO ACTION to ldc_identity.academic_program_edition (academic_program_edition_id) |
| FK-A05-4 | ldc_identity.verification_request · study_level_edition_id | Foreign key with NO ACTION to ldc_identity.study_level_edition (study_level_edition_id) |
| FK-A06-1 | ldc_identity.verification_decision · verification_request_id | Foreign key with NO ACTION to ldc_identity.verification_request (verification_request_id) |
| FK-A06-2 | ldc_identity.verification_decision · reviewer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A09-1 | ldc_identity.membership_identity · student_identity_id | Foreign key with NO ACTION to ldc_identity.student_identity (student_identity_id) |
| FK-A10-1 | ldc_identity.membership_request · review_policy_edition_id | Foreign key with NO ACTION to ldc_identity.review_policy_edition (review_policy_edition_id) |
| FK-A10-2 | ldc_identity.membership_request · student_identity_id | Foreign key with NO ACTION to ldc_identity.student_identity (student_identity_id) |
| FK-A10-3 | ldc_identity.membership_request · academic_year_id | Foreign key with NO ACTION to ldc_identity.academic_year (academic_year_id) |
| FK-A10-4 | ldc_identity.membership_request · renewing_membership_id | Foreign key with NO ACTION to ldc_identity.membership_identity (membership_identity_id) |
| FK-A10-5 | ldc_identity.membership_request · program_edition_id | Foreign key with NO ACTION to ldc_identity.academic_program_edition (academic_program_edition_id) |
| FK-A10-6 | ldc_identity.membership_request · study_level_edition_id | Foreign key with NO ACTION to ldc_identity.study_level_edition (study_level_edition_id) |
| FK-A11-1 | ldc_identity.membership_decision · membership_request_id | Foreign key with NO ACTION to ldc_identity.membership_request (membership_request_id) |
| FK-A11-2 | ldc_identity.membership_decision · reviewer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A12-1 | ldc_identity.annual_membership · membership_decision_id | Foreign key with NO ACTION to ldc_identity.membership_decision (membership_decision_id) |
| FK-A12-2 | ldc_identity.annual_membership · membership_identity_id | Foreign key with NO ACTION to ldc_identity.membership_identity (membership_identity_id) |
| FK-A15-1 | ldc_identity.role_grant · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-A15-2 | ldc_identity.role_grant · role_id | Foreign key with NO ACTION to ldc_identity.role (role_designation) |
| FK-A15-3 | ldc_identity.role_grant · grantor_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A16-1 | ldc_identity.presidential_mandate · role_grant_id | Foreign key with NO ACTION to ldc_identity.role_grant (role_grant_id) |
| FK-A16-2 | ldc_identity.presidential_mandate · installed_by_request_id | Foreign key with NO ACTION to ldc_identity.succession_request (succession_request_id) |
| FK-A17-1 | ldc_identity.succession_request · outgoing_mandate_id | Foreign key with NO ACTION to ldc_identity.presidential_mandate (presidential_mandate_id) |
| FK-A17-2 | ldc_identity.succession_request · nominee_membership_id | Foreign key with NO ACTION to ldc_identity.membership_identity (membership_identity_id) |
| FK-A18-1 | ldc_identity.succession_response · succession_request_id | Foreign key with NO ACTION to ldc_identity.succession_request (succession_request_id) |
| FK-A18-2 | ldc_identity.succession_response · responder_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A19-1 | ldc_identity.club_configuration_edition · issuer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-A20-1 | ldc_identity.calendar_interval · academic_year_id | Foreign key with NO ACTION to ldc_identity.academic_year (academic_year_id) |
| FK-A24-1 | ldc_identity.mandate_authority_event · mandate_id | Foreign key with NO ACTION to ldc_identity.presidential_mandate (presidential_mandate_id) |
| FK-A24-2 | ldc_identity.mandate_authority_event · succession_request_id | Foreign key with NO ACTION to ldc_identity.succession_request (succession_request_id) |
| FK-A24-3 | ldc_identity.mandate_authority_event · audit_event_id | Foreign key with NO ACTION to ldc_shared.audit_event (audit_event_id) |
| FK-A24-4 | ldc_identity.mandate_authority_event · approver_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B01-1 | ldc_event.event · event_category_id | Foreign key with NO ACTION to ldc_event.event_category (event_category_id) |
| FK-B01-2 | ldc_event.event · cover_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-B01-3 | ldc_event.event · publisher_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B01-4 | ldc_event.event · cancellation_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B03-1 | ldc_event.event_translation · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-B04-1 | ldc_event.event_schedule · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-B05-1 | ldc_event.itinerary_item · event_schedule_id | Foreign key with NO ACTION to ldc_event.event_schedule (event_schedule_id) |
| FK-B06-1 | ldc_event.admission_policy · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-B07-1 | ldc_event.event_requirement · admission_policy_id | Foreign key with NO ACTION to ldc_event.admission_policy (admission_policy_id) |
| FK-B08-1 | ldc_event.event_registration · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-B08-2 | ldc_event.event_registration · admission_policy_id | Foreign key with NO ACTION to ldc_event.admission_policy (admission_policy_id) |
| FK-B08-3 | ldc_event.event_registration · event_schedule_id | Foreign key with NO ACTION to ldc_event.event_schedule (event_schedule_id) |
| FK-B08-4 | ldc_event.event_registration · student_identity_id | Foreign key with NO ACTION to ldc_identity.student_identity (student_identity_id) |
| FK-B08-5 | ldc_event.event_registration · annual_membership_id | Foreign key with NO ACTION to ldc_identity.annual_membership (annual_membership_id) |
| FK-B08-6 | ldc_event.event_registration · cancellation_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B09-1 | ldc_event.seat_reservation · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-B09-2 | ldc_event.seat_reservation · promoted_waitlist_entry_id | Foreign key with NO ACTION to ldc_event.waitlist_entry (waitlist_entry_id) |
| FK-B10-1 | ldc_event.waitlist_entry · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-B11-1 | ldc_event.ticket · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-B12-1 | ldc_event.attendance_record · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-B12-2 | ldc_event.attendance_record · redeemed_ticket_id | Foreign key with NO ACTION to ldc_event.ticket (ticket_id) |
| FK-B12-3 | ldc_event.attendance_record · observer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B13-1 | ldc_event.attendance_correction · attendance_record_id | Foreign key with NO ACTION to ldc_event.attendance_record (attendance_record_id) |
| FK-B13-2 | ldc_event.attendance_correction · correcting_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B14-1 | ldc_event.event_feedback · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-B15-1 | ldc_event.event_certificate · attendance_record_id | Foreign key with NO ACTION to ldc_event.attendance_record (attendance_record_id) |
| FK-B15-2 | ldc_event.event_certificate · rendition_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-B15-3 | ldc_event.event_certificate · replaced_certificate_id | Foreign key with NO ACTION to ldc_event.event_certificate (event_certificate_id) |
| FK-B16-1 | ldc_event.feedback_eligibility_use · attendance_record_id | Foreign key with NO ACTION to ldc_event.attendance_record (attendance_record_id) |
| FK-B17-1 | ldc_event.event_publication · event_schedule_id | Foreign key with NO ACTION to ldc_event.event_schedule (event_schedule_id) |
| FK-B17-2 | ldc_event.event_publication · admission_policy_id | Foreign key with NO ACTION to ldc_event.admission_policy (admission_policy_id) |
| FK-B17-3 | ldc_event.event_publication · publisher_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-B18-1 | ldc_event.event_publication_wording · event_publication_id | Foreign key with NO ACTION to ldc_event.event_publication (event_publication_id) |
| FK-B18-2 | ldc_event.event_publication_wording · event_translation_id | Foreign key with NO ACTION to ldc_event.event_translation (event_translation_id) |
| FK-B19-1 | ldc_event.certificate_status_event · event_certificate_id | Foreign key with NO ACTION to ldc_event.event_certificate (event_certificate_id) |
| FK-B19-2 | ldc_event.certificate_status_event · attendance_correction_id | Foreign key with NO ACTION to ldc_event.attendance_correction (attendance_correction_id) |
| FK-B19-3 | ldc_event.certificate_status_event · decider_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-C02-1 | ldc_comms.announcement_edition · announcement_id | Foreign key with NO ACTION to ldc_comms.announcement (announcement_id) |
| FK-C02-2 | ldc_comms.announcement_edition · published_by_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-C03-1 | ldc_comms.announcement_translation · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-C04-1 | ldc_comms.audience_criterion · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-C05-1 | ldc_comms.recipient_snapshot · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-C05-2 | ldc_comms.recipient_snapshot · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-C06-1 | ldc_comms.announcement_read · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-C06-2 | ldc_comms.announcement_read · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-C07-1 | ldc_comms.notification · recipient_snapshot_id | Foreign key with NO ACTION to ldc_comms.recipient_snapshot (recipient_snapshot_id) |
| FK-C07-10 | ldc_comms.notification · seat_reservation_id | Foreign key with NO ACTION to ldc_event.seat_reservation (seat_reservation_id) |
| FK-C07-11 | ldc_comms.notification · waitlist_entry_id | Foreign key with NO ACTION to ldc_event.waitlist_entry (waitlist_entry_id) |
| FK-C07-12 | ldc_comms.notification · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-C07-2 | ldc_comms.notification · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-C07-3 | ldc_comms.notification · template_edition_id | Foreign key with NO ACTION to ldc_comms.notification_template_edition (notification_template_edition_id) |
| FK-C07-4 | ldc_comms.notification · reminder_occurrence_id | Foreign key with NO ACTION to ldc_comms.reminder_occurrence (reminder_occurrence_id) |
| FK-C07-5 | ldc_comms.notification · verification_decision_id | Foreign key with NO ACTION to ldc_identity.verification_decision (verification_decision_id) |
| FK-C07-6 | ldc_comms.notification · membership_decision_id | Foreign key with NO ACTION to ldc_identity.membership_decision (membership_decision_id) |
| FK-C07-7 | ldc_comms.notification · payment_verification_id | Foreign key with NO ACTION to ldc_finance.payment_verification (payment_verification_id) |
| FK-C07-8 | ldc_comms.notification · waiver_decision_id | Foreign key with NO ACTION to ldc_finance.waiver_decision (waiver_decision_id) |
| FK-C07-9 | ldc_comms.notification · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-C08-1 | ldc_comms.notification_preference · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-C08-2 | ldc_comms.notification_preference · template_edition_id | Foreign key with NO ACTION to ldc_comms.notification_template_edition (notification_template_edition_id) |
| FK-C10-1 | ldc_comms.notification_delivery · notification_id | Foreign key with NO ACTION to ldc_comms.notification (notification_id) |
| FK-C11-1 | ldc_comms.reminder_rule · event_schedule_id | Foreign key with NO ACTION to ldc_event.event_schedule (event_schedule_id) |
| FK-C12-1 | ldc_comms.reminder_occurrence · reminder_rule_id | Foreign key with NO ACTION to ldc_comms.reminder_rule (reminder_rule_id) |
| FK-C12-2 | ldc_comms.reminder_occurrence · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-C14-1 | ldc_comms.correspondence_item · conversation_id | Foreign key with NO ACTION to ldc_comms.contact_conversation (contact_conversation_id) |
| FK-C14-2 | ldc_comms.correspondence_item · handler_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-C15-1 | ldc_comms.staff_read_progress · conversation_id | Foreign key with NO ACTION to ldc_comms.contact_conversation (contact_conversation_id) |
| FK-C15-2 | ldc_comms.staff_read_progress · reader_person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-C15-3 | ldc_comms.staff_read_progress · last_read_item_id | Foreign key with NO ACTION to ldc_comms.correspondence_item (correspondence_item_id) |
| FK-C16-1 | ldc_comms.correspondence_attempt · correspondence_item_id | Foreign key with NO ACTION to ldc_comms.correspondence_item (correspondence_item_id) |
| FK-C16-2 | ldc_comms.correspondence_attempt · staff_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-C17-1 | ldc_comms.announcement_schedule_approval · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-C17-2 | ldc_comms.announcement_schedule_approval · approver_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D01-1 | ldc_content.content_item · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-D01-2 | ldc_content.content_item · partner_id | Foreign key with NO ACTION to ldc_content.partner (partner_id) |
| FK-D02-1 | ldc_content.content_locale · content_item_id | Foreign key with NO ACTION to ldc_content.content_item (content_item_id) |
| FK-D03-1 | ldc_content.content_revision · content_locale_id | Foreign key with NO ACTION to ldc_content.content_revision (content_revision_id) |
| FK-D03-2 | ldc_content.content_revision · restored_from_revision_id | Foreign key with NO ACTION to ldc_content.content_revision (content_revision_id) |
| FK-D03-3 | ldc_content.content_revision · editor_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D05-1 | ldc_content.content_release · content_item_id | Foreign key with NO ACTION to ldc_content.content_item (content_item_id) |
| FK-D05-2 | ldc_content.content_release · publisher_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D06-1 | ldc_content.album_placement · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-D06-2 | ldc_content.album_placement · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-D07-1 | ldc_content.media_asset · source_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-D07-2 | ldc_content.media_asset · supplier_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D08-1 | ldc_content.media_subject · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-D09-1 | ldc_content.depiction · media_subject_id | Foreign key with NO ACTION to ldc_content.media_subject (media_subject_id) |
| FK-D09-2 | ldc_content.depiction · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-D10-1 | ldc_content.consent_grant · media_subject_id | Foreign key with NO ACTION to ldc_content.media_subject (media_subject_id) |
| FK-D11-1 | ldc_content.consent_withdrawal · consent_grant_id | Foreign key with NO ACTION to ldc_content.consent_grant (consent_grant_id) |
| FK-D12-1 | ldc_content.publication_review · consent_withdrawal_id | Foreign key with NO ACTION to ldc_content.consent_withdrawal (consent_withdrawal_id) |
| FK-D12-2 | ldc_content.publication_review · reviewed_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-D12-3 | ldc_content.publication_review · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-D12-4 | ldc_content.publication_review · replacement_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-D12-5 | ldc_content.publication_review · reviewer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D12-6 | ldc_content.publication_review · privacy_request_id | Foreign key with NO ACTION to ldc_shared.privacy_request (privacy_request_id) |
| FK-D14-1 | ldc_content.sponsorship · partner_id | Foreign key with NO ACTION to ldc_content.partner (partner_id) |
| FK-D15-1 | ldc_content.album_access_grant · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-D15-2 | ldc_content.album_access_grant · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-D15-3 | ldc_content.album_access_grant · issuer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-D16-1 | ldc_content.release_schedule_approval · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-D16-2 | ldc_content.release_schedule_approval · approver_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E01-1 | ldc_finance.financial_obligation · annual_membership_id | Foreign key with NO ACTION to ldc_identity.annual_membership (annual_membership_id) |
| FK-E01-2 | ldc_finance.financial_obligation · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-E01-3 | ldc_finance.financial_obligation · annual_fee_edition_id | Foreign key with NO ACTION to ldc_finance.annual_fee_edition (annual_fee_edition_id) |
| FK-E02-1 | ldc_finance.annual_fee_edition · academic_year_id | Foreign key with NO ACTION to ldc_identity.academic_year (academic_year_id) |
| FK-E03-1 | ldc_finance.payment_receipt · payer_person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-E03-2 | ldc_finance.payment_receipt · recorder_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E04-1 | ldc_finance.payment_allocation · payment_receipt_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-E04-2 | ldc_finance.payment_allocation · obligation_id | Foreign key with NO ACTION to ldc_finance.financial_obligation (financial_obligation_id) |
| FK-E04-3 | ldc_finance.payment_allocation · adjusted_allocation_id | Foreign key with NO ACTION to ldc_finance.payment_allocation (payment_allocation_id) |
| FK-E04-4 | ldc_finance.payment_allocation · attributed_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E05-1 | ldc_finance.payment_verification · payment_receipt_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-E05-2 | ldc_finance.payment_verification · verifier_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E06-1 | ldc_finance.waiver_proposal · obligation_id | Foreign key with NO ACTION to ldc_finance.financial_obligation (financial_obligation_id) |
| FK-E06-2 | ldc_finance.waiver_proposal · proposer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E07-1 | ldc_finance.waiver_decision · waiver_proposal_id | Foreign key with NO ACTION to ldc_finance.waiver_proposal (waiver_proposal_id) |
| FK-E07-2 | ldc_finance.waiver_decision · decision_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E08-1 | ldc_finance.refund_review · obligation_id | Foreign key with NO ACTION to ldc_finance.financial_obligation (financial_obligation_id) |
| FK-E08-2 | ldc_finance.refund_review · expired_reservation_id | Foreign key with NO ACTION to ldc_event.seat_reservation (seat_reservation_id) |
| FK-E09-1 | ldc_finance.refund_reviewed_portion · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-E09-2 | ldc_finance.refund_reviewed_portion · original_allocation_id | Foreign key with NO ACTION to ldc_finance.payment_allocation (payment_allocation_id) |
| FK-E10-1 | ldc_finance.refund_decision · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-E10-2 | ldc_finance.refund_decision · authorizer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E11-1 | ldc_finance.refund_execution · refund_decision_id | Foreign key with NO ACTION to ldc_finance.refund_decision (refund_decision_id) |
| FK-E11-2 | ldc_finance.refund_execution · executor_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E12-1 | ldc_finance.financial_movement · receipt_source_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-E12-2 | ldc_finance.financial_movement · refund_execution_source_id | Foreign key with NO ACTION to ldc_finance.refund_execution (refund_execution_id) |
| FK-E12-3 | ldc_finance.financial_movement · originator_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E12-4 | ldc_finance.financial_movement · financial_category_id | Foreign key with NO ACTION to ldc_finance.financial_category (financial_category_id) |
| FK-E14-1 | ldc_finance.supporting_document · financial_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E14-2 | ldc_finance.supporting_document · payment_receipt_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-E14-3 | ldc_finance.supporting_document · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-E15-1 | ldc_finance.posting_decision · financial_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E15-2 | ldc_finance.posting_decision · approver_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E16-1 | ldc_finance.ledger_posting · posting_decision_id | Foreign key with NO ACTION to ldc_finance.posting_decision (posting_decision_id) |
| FK-E17-1 | ldc_finance.financial_correction · original_posting_id | Foreign key with NO ACTION to ldc_finance.ledger_posting (ledger_posting_id) |
| FK-E17-2 | ldc_finance.financial_correction · reversal_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E17-3 | ldc_finance.financial_correction · replacement_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E17-4 | ldc_finance.financial_correction · opened_by_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E19-1 | ldc_finance.category_allocation · annual_budget_id | Foreign key with NO ACTION to ldc_finance.annual_budget (annual_budget_id) |
| FK-E19-2 | ldc_finance.category_allocation · financial_category_id | Foreign key with NO ACTION to ldc_finance.financial_category (financial_category_id) |
| FK-E20-1 | ldc_finance.event_allocation · category_allocation_id | Foreign key with NO ACTION to ldc_finance.category_allocation (category_allocation_id) |
| FK-E20-2 | ldc_finance.event_allocation · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-E21-1 | ldc_finance.budget_revision · annual_budget_id | Foreign key with NO ACTION to ldc_finance.annual_budget (annual_budget_id) |
| FK-E21-2 | ldc_finance.budget_revision · category_allocation_id | Foreign key with NO ACTION to ldc_finance.category_allocation (category_allocation_id) |
| FK-E21-3 | ldc_finance.budget_revision · event_allocation_id | Foreign key with NO ACTION to ldc_finance.event_allocation (event_allocation_id) |
| FK-E21-4 | ldc_finance.budget_revision · recorder_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E22-1 | ldc_finance.financial_commitment · expense_distribution_id | Foreign key with NO ACTION to ldc_finance.expense_distribution (expense_distribution_id) |
| FK-E23-1 | ldc_finance.expense_distribution · movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E23-2 | ldc_finance.expense_distribution · category_allocation_id | Foreign key with NO ACTION to ldc_finance.category_allocation (category_allocation_id) |
| FK-E23-3 | ldc_finance.expense_distribution · event_allocation_id | Foreign key with NO ACTION to ldc_finance.event_allocation (event_allocation_id) |
| FK-E24-1 | ldc_finance.overrun_request · budget_revision_id | Foreign key with NO ACTION to ldc_finance.budget_revision (budget_revision_id) |
| FK-E24-2 | ldc_finance.overrun_request · financial_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-E24-3 | ldc_finance.overrun_request · requester_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E25-1 | ldc_finance.overrun_decision · overrun_request_id | Foreign key with NO ACTION to ldc_finance.overrun_request (overrun_request_id) |
| FK-E25-2 | ldc_finance.overrun_decision · approver_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E27-1 | ldc_finance.report_export · financial_statement_id | Foreign key with NO ACTION to ldc_finance.financial_statement (financial_statement_id) |
| FK-E27-2 | ldc_finance.report_export · requester_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E27-3 | ldc_finance.report_export · artifact_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-E28-1 | ldc_finance.receipt_reconciliation · payment_receipt_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-E28-2 | ldc_finance.receipt_reconciliation · reconciler_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E28-3 | ldc_finance.receipt_reconciliation · redistribution_authorizer_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-E29-1 | ldc_finance.receipt_fund_hold · reconciliation_id | Foreign key with NO ACTION to ldc_finance.receipt_reconciliation (receipt_reconciliation_id) |
| FK-E29-2 | ldc_finance.receipt_fund_hold · payment_allocation_id | Foreign key with NO ACTION to ldc_finance.payment_allocation (payment_allocation_id) |
| FK-E29-3 | ldc_finance.receipt_fund_hold · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-E30-1 | ldc_finance.posting_budget_use · ledger_posting_id | Foreign key with NO ACTION to ldc_finance.ledger_posting (ledger_posting_id) |
| FK-E30-2 | ldc_finance.posting_budget_use · expense_distribution_id | Foreign key with NO ACTION to ldc_finance.expense_distribution (expense_distribution_id) |
| FK-E31-1 | ldc_finance.refund_review_origin · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-E31-2 | ldc_finance.refund_review_origin · cancelled_event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-E31-3 | ldc_finance.refund_review_origin · cancelled_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-E31-4 | ldc_finance.refund_review_origin · late_receipt_id | Foreign key with NO ACTION to ldc_finance.payment_receipt (payment_receipt_id) |
| FK-I02-1 | ldc_ops.background_job · intent_id | Foreign key with NO ACTION to ldc_ops.transactional_outbox (intent_id) |
| FK-I03-1 | ldc_ops.job_attempt · job_id | Foreign key with NO ACTION to ldc_ops.background_job (job_id) |
| FK-I04-1 | ldc_ops.delivery_deduplication · delivery_id | Foreign key with NO ACTION to ldc_comms.notification_delivery (notification_delivery_id) |
| FK-I06-1 | ldc_ops.worker_lease · job_id | Foreign key with NO ACTION to ldc_ops.background_job (job_id) |
| FK-I07-1 | ldc_ops.object_inventory · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-I08-1 | ldc_ops.export_job_link · report_export_id | Foreign key with NO ACTION to ldc_finance.report_export (report_export_id) |
| FK-I08-2 | ldc_ops.export_job_link · job_id | Foreign key with NO ACTION to ldc_ops.background_job (job_id) |
| FK-RA09-1 | ldc_identity.verification_assignment · verification_request_id | Foreign key with NO ACTION to ldc_identity.verification_request (verification_request_id) |
| FK-RA09-2 | ldc_identity.verification_assignment · academic_identifier_assignment_id | Foreign key with NO ACTION to ldc_identity.academic_identifier_assignment (academic_identifier_assignment_id) |
| FK-RA24-1 | ldc_identity.role_permission · role_designation | Foreign key with NO ACTION to ldc_identity.role (role_designation) |
| FK-RA24-2 | ldc_identity.role_permission · permission_designation | Foreign key with NO ACTION to ldc_identity.permission (permission_designation) |
| FK-RA35-1 | ldc_identity.program_edition_label · academic_program_edition_id | Foreign key with NO ACTION to ldc_identity.academic_program_edition (academic_program_edition_id) |
| FK-RC05-1 | ldc_comms.audience_role · audience_criterion_id | Foreign key with NO ACTION to ldc_comms.audience_criterion (audience_criterion_id) |
| FK-RC05-2 | ldc_comms.audience_role · role_id | Foreign key with NO ACTION to ldc_identity.role (role_designation) |
| FK-RC06-1 | ldc_comms.audience_event · audience_criterion_id | Foreign key with NO ACTION to ldc_comms.audience_criterion (audience_criterion_id) |
| FK-RC06-2 | ldc_comms.audience_event · event_id | Foreign key with NO ACTION to ldc_event.event (event_id) |
| FK-RC07-1 | ldc_comms.announcement_attachment · announcement_edition_id | Foreign key with NO ACTION to ldc_comms.announcement_edition (announcement_edition_id) |
| FK-RC07-2 | ldc_comms.announcement_attachment · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-RC11-1 | ldc_comms.recipient_match · recipient_snapshot_id | Foreign key with NO ACTION to ldc_comms.recipient_snapshot (recipient_snapshot_id) |
| FK-RC11-2 | ldc_comms.recipient_match · audience_criterion_id | Foreign key with NO ACTION to ldc_comms.audience_criterion (audience_criterion_id) |
| FK-RC12-1 | ldc_comms.recipient_role_match · recipient_snapshot_id | Foreign key with NO ACTION to ldc_comms.recipient_snapshot (recipient_snapshot_id) |
| FK-RC12-2 | ldc_comms.recipient_role_match · role_grant_id | Foreign key with NO ACTION to ldc_identity.role_grant (role_grant_id) |
| FK-RC12-3 | ldc_comms.recipient_role_match · audience_criterion_id | Foreign key with NO ACTION to ldc_comms.audience_criterion (audience_criterion_id) |
| FK-RC12-4 | ldc_comms.recipient_role_match · recipient_snapshot_id, audience_criterion_id | Foreign key with NO ACTION to ldc_comms.recipient_match (recipient_snapshot_id, audience_criterion_id) |
| FK-RC13-1 | ldc_comms.recipient_event_match · recipient_snapshot_id | Foreign key with NO ACTION to ldc_comms.recipient_snapshot (recipient_snapshot_id) |
| FK-RC13-2 | ldc_comms.recipient_event_match · event_registration_id | Foreign key with NO ACTION to ldc_event.event_registration (event_registration_id) |
| FK-RC13-3 | ldc_comms.recipient_event_match · audience_criterion_id | Foreign key with NO ACTION to ldc_comms.audience_criterion (audience_criterion_id) |
| FK-RC13-4 | ldc_comms.recipient_event_match · recipient_snapshot_id, audience_criterion_id | Foreign key with NO ACTION to ldc_comms.recipient_match (recipient_snapshot_id, audience_criterion_id) |
| FK-RD09-1 | ldc_content.release_wording · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-RD09-2 | ldc_content.release_wording · content_revision_id | Foreign key with NO ACTION to ldc_content.content_revision (content_revision_id) |
| FK-RD11-1 | ldc_content.release_related_article · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-RD11-2 | ldc_content.release_related_article · content_item_id | Foreign key with NO ACTION to ldc_content.content_item (content_item_id) |
| FK-RD15-1 | ldc_content.release_embed · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-RD15-2 | ldc_content.release_embed · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-RD19-1 | ldc_content.sponsorship_movement · sponsorship_id | Foreign key with NO ACTION to ldc_content.sponsorship (sponsorship_id) |
| FK-RD19-2 | ldc_content.sponsorship_movement · financial_movement_id | Foreign key with NO ACTION to ldc_finance.financial_movement (financial_movement_id) |
| FK-RD25-1 | ldc_content.consent_asset_scope · consent_grant_id | Foreign key with NO ACTION to ldc_content.consent_grant (consent_grant_id) |
| FK-RD25-2 | ldc_content.consent_asset_scope · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-RD26-1 | ldc_content.consent_release_scope · consent_grant_id | Foreign key with NO ACTION to ldc_content.consent_grant (consent_grant_id) |
| FK-RD26-2 | ldc_content.consent_release_scope · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-RD28-1 | ldc_content.consent_evidence · consent_grant_id | Foreign key with NO ACTION to ldc_content.consent_grant (consent_grant_id) |
| FK-RD28-2 | ldc_content.consent_evidence · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-RE12-1 | ldc_finance.verification_allocation · payment_verification_id | Foreign key with NO ACTION to ldc_finance.payment_verification (payment_verification_id) |
| FK-RE12-2 | ldc_finance.verification_allocation · payment_allocation_id | Foreign key with NO ACTION to ldc_finance.payment_allocation (payment_allocation_id) |
| FK-RE25-1 | ldc_finance.refund_execution_share · refund_execution_id | Foreign key with NO ACTION to ldc_finance.refund_execution (refund_execution_id) |
| FK-RE25-2 | ldc_finance.refund_execution_share · reviewed_portion_id | Foreign key with NO ACTION to ldc_finance.refund_reviewed_portion (refund_reviewed_portion_id) |
| FK-RE34-1 | ldc_finance.verification_document · payment_verification_id | Foreign key with NO ACTION to ldc_finance.payment_verification (payment_verification_id) |
| FK-RE34-2 | ldc_finance.verification_document · supporting_document_id | Foreign key with NO ACTION to ldc_finance.supporting_document (supporting_document_id) |
| FK-RE59-1 | ldc_finance.statement_posting · financial_statement_id | Foreign key with NO ACTION to ldc_finance.financial_statement (financial_statement_id) |
| FK-RE59-2 | ldc_finance.statement_posting · ledger_posting_id | Foreign key with NO ACTION to ldc_finance.ledger_posting (ledger_posting_id) |
| FK-RE63-1 | ldc_finance.statement_public_summary · financial_statement_id | Foreign key with NO ACTION to ldc_finance.financial_statement (financial_statement_id) |
| FK-RE63-2 | ldc_finance.statement_public_summary · content_release_id | Foreign key with NO ACTION to ldc_content.content_release (content_release_id) |
| FK-RE65-1 | ldc_finance.reconciliation_allocation · receipt_reconciliation_id | Foreign key with NO ACTION to ldc_finance.receipt_reconciliation (receipt_reconciliation_id) |
| FK-RE65-2 | ldc_finance.reconciliation_allocation · payment_allocation_id | Foreign key with NO ACTION to ldc_finance.payment_allocation (payment_allocation_id) |
| FK-RE68-1 | ldc_finance.distribution_budget_revision · expense_distribution_id | Foreign key with NO ACTION to ldc_finance.expense_distribution (expense_distribution_id) |
| FK-RE68-2 | ldc_finance.distribution_budget_revision · budget_revision_id | Foreign key with NO ACTION to ldc_finance.budget_revision (budget_revision_id) |
| FK-RE69-1 | ldc_finance.refund_authorized_share · refund_decision_id | Foreign key with NO ACTION to ldc_finance.refund_decision (refund_decision_id) |
| FK-RE69-2 | ldc_finance.refund_authorized_share · reviewed_portion_id | Foreign key with NO ACTION to ldc_finance.refund_reviewed_portion (refund_reviewed_portion_id) |
| FK-RS05-1 | ldc_shared.privacy_request_asset · privacy_request_id | Foreign key with NO ACTION to ldc_shared.privacy_request (privacy_request_id) |
| FK-RS05-2 | ldc_shared.privacy_request_asset · media_asset_id | Foreign key with NO ACTION to ldc_content.media_asset (media_asset_id) |
| FK-RS08-1 | ldc_shared.disposition_posting · privacy_disposition_id | Foreign key with NO ACTION to ldc_shared.privacy_disposition (privacy_disposition_id) |
| FK-RS08-2 | ldc_shared.disposition_posting · ledger_posting_id | Foreign key with NO ACTION to ldc_finance.ledger_posting (ledger_posting_id) |
| FK-RS09-1 | ldc_shared.disposition_mandate · privacy_disposition_id | Foreign key with NO ACTION to ldc_shared.privacy_disposition (privacy_disposition_id) |
| FK-RS09-2 | ldc_shared.disposition_mandate · presidential_mandate_id | Foreign key with NO ACTION to ldc_identity.presidential_mandate (presidential_mandate_id) |
| FK-RS10-1 | ldc_shared.disposition_audit · privacy_disposition_id | Foreign key with NO ACTION to ldc_shared.privacy_disposition (privacy_disposition_id) |
| FK-RS10-2 | ldc_shared.disposition_audit · audit_event_id | Foreign key with NO ACTION to ldc_shared.audit_event (audit_event_id) |
| FK-S01-1 | ldc_shared.historical_actor · person_id | Foreign key with NO ACTION to ldc_identity.person (person_id) |
| FK-S02-1 | ldc_shared.audit_event · historical_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-S02-2 | ldc_shared.audit_event · succession_request_id | Foreign key with NO ACTION to ldc_identity.succession_request (succession_request_id) |
| FK-S02-3 | ldc_shared.audit_event · refund_review_id | Foreign key with NO ACTION to ldc_finance.refund_review (refund_review_id) |
| FK-S03-1 | ldc_shared.privacy_request · account_identity_id | Foreign key with NO ACTION to ldc_identity.account_identity (account_identity_id) |
| FK-S03-2 | ldc_shared.privacy_request · media_subject_id | Foreign key with NO ACTION to ldc_content.media_subject (media_subject_id) |
| FK-S04-1 | ldc_shared.privacy_disposition · privacy_request_id | Foreign key with NO ACTION to ldc_shared.privacy_request (privacy_request_id) |
| FK-S04-2 | ldc_shared.privacy_disposition · decider_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| FK-S04-3 | ldc_shared.privacy_disposition · retention_policy_edition_id | Foreign key with NO ACTION to ldc_shared.retention_policy_edition (retention_policy_edition_id) |
| FK-S07-1 | ldc_shared.retention_hold · privacy_disposition_id | Foreign key with NO ACTION to ldc_shared.privacy_disposition (privacy_disposition_id) |
| FK-S07-2 | ldc_shared.retention_hold · authorizer_actor_id | Foreign key with NO ACTION to ldc_shared.historical_actor (historical_actor_id) |
| NN-A01 | ldc_identity.person · person_id | NOT NULL per declared column |
| NN-A02 | ldc_identity.account_identity · account_identity_id, access_standing | NOT NULL per declared column |
| NN-A03 | ldc_identity.student_identity · student_identity_id, person_id | NOT NULL per declared column |
| NN-A04 | ldc_identity.academic_identifier_assignment · academic_identifier_assignment_id, academic_number, valid_from, verification_evidence, authorized_at, comparison_value, identifier_rule_edition_id, student_identity_id, authorized_actor_id | NOT NULL per declared column |
| NN-A05 | ldc_identity.verification_request · verification_request_id, submitted_at, evidence_description, review_progress, verification_purpose, submitted_identifier, review_policy_edition_id, student_identity_id | NOT NULL per declared column |
| NN-A06 | ldc_identity.verification_decision · verification_decision_id, finding, decided_at, finding_basis, verification_request_id, reviewer_actor_id | NOT NULL per declared column |
| NN-A07 | ldc_identity.academic_program_edition · academic_program_edition_id, program_label, program_code | NOT NULL per declared column |
| NN-A08 | ldc_identity.academic_year · academic_year_id, year_designation, starts_on, ends_on | NOT NULL per declared column |
| NN-A09 | ldc_identity.membership_identity · membership_identity_id, permanent_ldc_number, first_admitted_at, student_identity_id | NOT NULL per declared column |
| NN-A10 | ldc_identity.membership_request · membership_request_id, request_kind, submitted_at, review_stage, review_policy_edition_id, student_identity_id, academic_year_id, program_edition_id, study_level_edition_id | NOT NULL per declared column |
| NN-A11 | ldc_identity.membership_decision · membership_decision_id, outcome, decision_time, review_reason, membership_request_id, reviewer_actor_id | NOT NULL per declared column |
| NN-A12 | ldc_identity.annual_membership · annual_membership_id, effective_from, effective_until, membership_decision_id, membership_identity_id | NOT NULL per declared column |
| NN-A13 | ldc_identity.role · role_designation, role_name, responsibility, privileged | NOT NULL per declared column |
| NN-A14 | ldc_identity.permission · permission_designation, capability_name, permitted_operation, resource_scope | NOT NULL per declared column |
| NN-A15 | ldc_identity.role_grant · role_grant_id, starts_at, granted_at, person_id, role_id, grantor_actor_id | NOT NULL per declared column |
| NN-A16 | ldc_identity.presidential_mandate · presidential_mandate_id, term_start, term_end, mandate_standing, role_grant_id | NOT NULL per declared column |
| NN-A17 | ldc_identity.succession_request · succession_request_id, proposed_at, proposed_start, proposed_end, proposal_outcome, outgoing_mandate_id, nominee_membership_id | NOT NULL per declared column |
| NN-A18 | ldc_identity.succession_response · succession_response_id, response, responded_at, assurance_finding, succession_request_id, responder_actor_id | NOT NULL per declared column |
| NN-A19 | ldc_identity.club_configuration_edition · club_configuration_edition_id, club_name, effective_from, issuer_actor_id | NOT NULL per declared column |
| NN-A20 | ldc_identity.calendar_interval · calendar_interval_id, interval_kind, label, start_date, end_date, academic_year_id | NOT NULL per declared column |
| NN-A21 | ldc_identity.study_level_edition · study_level_edition_id, level_code, level_label, effective_from | NOT NULL per declared column |
| NN-A22 | ldc_identity.identifier_rule_edition · identifier_rule_edition_id, rule_code, edition, approved_specification, active_from | NOT NULL per declared column |
| NN-A23 | ldc_identity.review_policy_edition · review_policy_edition_id, purpose, edition, evidence_rules, authority_evidence | NOT NULL per declared column |
| NN-A24 | ldc_identity.mandate_authority_event · mandate_authority_event_id, audit_event_id, action | NOT NULL per declared column |
| NN-B01 | ldc_event.event · event_id, publication_standing | NOT NULL per declared column |
| NN-B02 | ldc_event.event_category · event_category_id, category_label | NOT NULL per declared column |
| NN-B03 | ldc_event.event_translation · event_translation_id, title, presentation_standing, event_id, language_code, wording_version | NOT NULL per declared column |
| NN-B04 | ldc_event.event_schedule · event_schedule_id, effective_from, start, finish, location, registration_closes, cancellation_cutoff, event_id | NOT NULL per declared column |
| NN-B05 | ldc_event.itinerary_item · itinerary_item_id, position, stage_description, event_schedule_id | NOT NULL per declared column |
| NN-B06 | ldc_event.admission_policy · admission_policy_id, effective_from, eligibility, capacity_mode, waiting_enabled, price, certificate_enabled, reentry_permitted, event_id | NOT NULL per declared column |
| NN-B07 | ldc_event.event_requirement · event_requirement_id, instruction, requirement_kind, admission_policy_id | NOT NULL per declared column |
| NN-B08 | ldc_event.event_registration · event_registration_id, requested_at, registration_standing, eligibility_finding, event_id, admission_policy_id, event_schedule_id, student_identity_id | NOT NULL per declared column |
| NN-B09 | ldc_event.seat_reservation · seat_reservation_id, allocated_at, quoted_amount, event_registration_id | NOT NULL per declared column |
| NN-B10 | ldc_event.waitlist_entry · waitlist_entry_id, joined_at, arrival_order, queue_standing, event_registration_id | NOT NULL per declared column |
| NN-B11 | ldc_event.ticket · ticket_id, issued_at, event_registration_id, credential_reference | NOT NULL per declared column |
| NN-B12 | ldc_event.attendance_record · attendance_record_id, observed_at, method, original_finding, event_registration_id, observer_actor_id | NOT NULL per declared column |
| NN-B13 | ldc_event.attendance_correction · attendance_correction_id, recorded_at, revised_finding, reason, attendance_record_id, correcting_actor_id | NOT NULL per declared column |
| NN-B14 | ldc_event.event_feedback · event_feedback_id, event_id | NOT NULL per declared column |
| NN-B15 | ldc_event.event_certificate · event_certificate_id, issued_at, issue_standing, issue_basis, attendance_record_id | NOT NULL per declared column |
| NN-B16 | ldc_event.feedback_eligibility_use · feedback_eligibility_use_id, eligibility_finding, attendance_record_id | NOT NULL per declared column |
| NN-B17 | ldc_event.event_publication · event_publication_id, event_schedule_id, admission_policy_id, publisher_actor_id, released_at | NOT NULL per declared column |
| NN-B18 | ldc_event.event_publication_wording · event_publication_id, event_translation_id | NOT NULL per declared column |
| NN-B19 | ldc_event.certificate_status_event · certificate_status_event_id, event_certificate_id, decider_actor_id, occurred_at, outcome, reason | NOT NULL per declared column |
| NN-C01 | ldc_comms.announcement · announcement_id, created_at, editorial_title | NOT NULL per declared column |
| NN-C02 | ldc_comms.announcement_edition · announcement_edition_id, release_stage, pinned, announcement_id | NOT NULL per declared column |
| NN-C03 | ldc_comms.announcement_translation · announcement_translation_id, subject, message, announcement_edition_id, language_code | NOT NULL per declared column |
| NN-C04 | ldc_comms.audience_criterion · audience_criterion_id, audience_kind, announcement_edition_id, criterion_order | NOT NULL per declared column |
| NN-C05 | ldc_comms.recipient_snapshot · recipient_snapshot_id, captured_at, selection_basis, announcement_edition_id, person_id | NOT NULL per declared column |
| NN-C06 | ldc_comms.announcement_read · announcement_read_id, read, changed_at, announcement_edition_id, person_id | NOT NULL per declared column |
| NN-C07 | ldc_comms.notification · notification_id, created_at, outcome_description, read, person_id, template_edition_id, language_code, outcome_occurrence | NOT NULL per declared column |
| NN-C08 | ldc_comms.notification_preference · notification_preference_id, channel, optional_delivery_enabled, changed_at, person_id, template_edition_id | NOT NULL per declared column |
| NN-C09 | ldc_comms.notification_template_edition · notification_template_edition_id, purpose, essential, effective_from, wording_guidance | NOT NULL per declared column |
| NN-C10 | ldc_comms.notification_delivery · notification_delivery_id, channel, delivery_outcome, notification_id | NOT NULL per declared column |
| NN-C11 | ldc_comms.reminder_rule · reminder_rule_id, advance_interval, enabled, event_schedule_id | NOT NULL per declared column |
| NN-C12 | ldc_comms.reminder_occurrence · reminder_occurrence_id, reminder_standing, reminder_rule_id, event_registration_id | NOT NULL per declared column |
| NN-C13 | ldc_comms.contact_conversation · contact_conversation_id, opened_at, subject, contact_name, reply_address, handling_stage | NOT NULL per declared column |
| NN-C14 | ldc_comms.correspondence_item · correspondence_item_id, direction, message, recorded_at, message_order, conversation_id | NOT NULL per declared column |
| NN-C15 | ldc_comms.staff_read_progress · staff_read_progress_id, updated_at, conversation_id, reader_person_id, last_read_item_id | NOT NULL per declared column |
| NN-C16 | ldc_comms.correspondence_attempt · correspondence_attempt_id, attempt_time, direction, outcome | NOT NULL per declared column |
| NN-C17 | ldc_comms.announcement_schedule_approval · announcement_schedule_approval_id, announcement_edition_id, approver_actor_id, approved_at, scheduled_for | NOT NULL per declared column |
| NN-D01 | ldc_content.content_item · content_item_id, content_kind, created_at | NOT NULL per declared column |
| NN-D02 | ldc_content.content_locale · content_locale_id, first_prepared_at, content_item_id, language_code | NOT NULL per declared column |
| NN-D03 | ldc_content.content_revision · content_revision_id, recorded_at, localized_version_id, title, content_locale_id, editor_actor_id | NOT NULL per declared column |
| NN-D05 | ldc_content.content_release · content_release_id, stage, featured, visibility, content_item_id | NOT NULL per declared column |
| NN-D06 | ldc_content.album_placement · album_placement_id, display_order, is_cover, content_release_id, media_asset_id | NOT NULL per declared column |
| NN-D07 | ldc_content.media_asset · media_asset_id, purpose, media_kind, measured_size, classification, clearance, approval_standing, submitted_at | NOT NULL per declared column |
| NN-D08 | ldc_content.media_subject · media_subject_id, protected_designation | NOT NULL per declared column |
| NN-D09 | ldc_content.depiction · depiction_id, identified_at, identification_basis, media_subject_id, media_asset_id | NOT NULL per declared column |
| NN-D10 | ldc_content.consent_grant · consent_grant_id, granted_at, evidence_description, authorized_purpose, media_subject_id | NOT NULL per declared column |
| NN-D11 | ldc_content.consent_withdrawal · consent_withdrawal_id, withdrawn_at, affected_scope, evidence_description, consent_grant_id | NOT NULL per declared column |
| NN-D12 | ldc_content.publication_review · publication_review_id, opened_at, affected_use, disposition, reviewed_asset_id | NOT NULL per declared column |
| NN-D13 | ldc_content.partner · partner_id, recognized_name, partner_standing | NOT NULL per declared column |
| NN-D14 | ldc_content.sponsorship · sponsorship_id, contribution_description, partner_id | NOT NULL per declared column |
| NN-D15 | ldc_content.album_access_grant · album_access_grant_id, content_release_id, person_id, issuer_actor_id, starts_at, authority_evidence | NOT NULL per declared column |
| NN-D16 | ldc_content.release_schedule_approval · release_schedule_approval_id, content_release_id, approver_actor_id, approved_at, scheduled_for | NOT NULL per declared column |
| NN-E01 | ldc_finance.financial_obligation · financial_obligation_id, assessed_amount, assessed_at | NOT NULL per declared column |
| NN-E02 | ldc_finance.annual_fee_edition · annual_fee_edition_id, dues_amount, effective_from, academic_year_id | NOT NULL per declared column |
| NN-E03 | ldc_finance.payment_receipt · payment_receipt_id, received_amount, received_at, method, receipt_reference, recording_time, payer_person_id, recorder_actor_id | NOT NULL per declared column |
| NN-E04 | ldc_finance.payment_allocation · payment_allocation_id, allocated_amount, assigned_at, allocation_standing, payment_receipt_id, obligation_id, attributed_actor_id, adjustment_kind | NOT NULL per declared column |
| NN-E05 | ldc_finance.payment_verification · payment_verification_id, checked_at, finding, evidence_assessment, payment_receipt_id, verifier_actor_id | NOT NULL per declared column |
| NN-E06 | ldc_finance.waiver_proposal · waiver_proposal_id, proposed_relief, justification, proposed_at, obligation_id, proposer_actor_id | NOT NULL per declared column |
| NN-E07 | ldc_finance.waiver_decision · waiver_decision_id, decision, decision_time, waiver_proposal_id, decision_actor_id | NOT NULL per declared column |
| NN-E08 | ldc_finance.refund_review · refund_review_id, opened_at, review_basis, review_standing, amount_under_review, obligation_id, review_cause | NOT NULL per declared column |
| NN-E09 | ldc_finance.refund_reviewed_portion · refund_reviewed_portion_id, reviewed_amount, refund_review_id, original_allocation_id | NOT NULL per declared column |
| NN-E10 | ldc_finance.refund_decision · refund_decision_id, decided_at, decision, reason, refund_review_id, authorizer_actor_id | NOT NULL per declared column |
| NN-E11 | ldc_finance.refund_execution · refund_execution_id, returned_amount, returned_at, payout_evidence, return_method, refund_decision_id, executor_actor_id | NOT NULL per declared column |
| NN-E12 | ldc_finance.financial_movement · financial_movement_id, direction, nature, amount, description, effective_date, review_standing, originator_actor_id, submission_version | NOT NULL per declared column |
| NN-E13 | ldc_finance.financial_category · financial_category_id, classification_label, income_proof_required | NOT NULL per declared column |
| NN-E14 | ldc_finance.supporting_document · supporting_document_id, evidence_purpose, attached_at, evidence_standing, media_asset_id | NOT NULL per declared column |
| NN-E15 | ldc_finance.posting_decision · posting_decision_id, decision, decided_at, basis, financial_movement_id, approver_actor_id | NOT NULL per declared column |
| NN-E16 | ldc_finance.ledger_posting · ledger_posting_id, posted_at, accounting_date, posting_decision_id | NOT NULL per declared column |
| NN-E17 | ldc_finance.financial_correction · financial_correction_id, opened_at, reason, correction_stage, original_posting_id, opened_by_actor_id | NOT NULL per declared column |
| NN-E18 | ldc_finance.annual_budget · annual_budget_id, period_designation, period_start, period_end, plan_standing | NOT NULL per declared column |
| NN-E19 | ldc_finance.category_allocation · category_allocation_id, allocation_purpose, annual_budget_id, financial_category_id | NOT NULL per declared column |
| NN-E20 | ldc_finance.event_allocation · event_allocation_id, purpose, category_allocation_id, event_id | NOT NULL per declared column |
| NN-E21 | ldc_finance.budget_revision · budget_revision_id, allocated_limit, effective_at, reason, recorder_actor_id | NOT NULL per declared column |
| NN-E22 | ldc_finance.financial_commitment · financial_commitment_id, committed_amount, reserved_at, disposition, expense_distribution_id | NOT NULL per declared column |
| NN-E23 | ldc_finance.expense_distribution · expense_distribution_id, applied_amount, attributed_at, distribution_basis, movement_id, category_allocation_id, share_order | NOT NULL per declared column |
| NN-E24 | ldc_finance.overrun_request · overrun_request_id, requested_excess, submitted_at, justification, budget_revision_id, financial_movement_id, requester_actor_id | NOT NULL per declared column |
| NN-E25 | ldc_finance.overrun_decision · overrun_decision_id, finding, decided_at, decision_basis, overrun_request_id, approver_actor_id | NOT NULL per declared column |
| NN-E26 | ldc_finance.financial_statement · financial_statement_id, period_kind, from_date, through_date, as_of, report_scope, issued_at, recognition_period_start, next_recognition_period_start | NOT NULL per declared column |
| NN-E27 | ldc_finance.report_export · report_export_id, requested_at, format, outcome, financial_statement_id, requester_actor_id | NOT NULL per declared column |
| NN-E28 | ldc_finance.receipt_reconciliation · receipt_reconciliation_id, reviewed_amount, fund_status, reviewed_at, payment_receipt_id, reconciler_actor_id | NOT NULL per declared column |
| NN-E29 | ldc_finance.receipt_fund_hold · receipt_fund_hold_id, reconciliation_id, amount, held_at | NOT NULL per declared column |
| NN-E30 | ldc_finance.posting_budget_use · ledger_posting_id, expense_distribution_id, recognized_amount | NOT NULL per declared column |
| NN-E31 | ldc_finance.refund_review_origin · refund_review_origin_id, refund_review_id, recorded_at | NOT NULL per declared column |
| NN-I01 | ldc_ops.transactional_outbox · intent_id, producer_module, event_kind, effect_ref, occurred_at, state | NOT NULL per declared column |
| NN-I02 | ldc_ops.background_job · job_id, intent_id, work_kind, eligible_at, state, attempt_limit | NOT NULL per declared column |
| NN-I03 | ldc_ops.job_attempt · attempt_id, job_id, attempt_number, started_at, outcome | NOT NULL per declared column |
| NN-I04 | ldc_ops.delivery_deduplication · receipt_id, delivery_id, dispatch_key, outcome | NOT NULL per declared column |
| NN-I05 | ldc_ops.idempotency_record · record_id, operation_scope, requester_scope, request_key, input_fingerprint, expires_at | NOT NULL per declared column |
| NN-I06 | ldc_ops.worker_lease · lease_id, job_id, lease_generation, worker_ref, acquired_at, expires_at | NOT NULL per declared column |
| NN-I07 | ldc_ops.object_inventory · inventory_id, media_asset_id, provider_namespace, object_version, scan_outcome, observed_at | NOT NULL per declared column |
| NN-I08 | ldc_ops.export_job_link · export_job_link_id, report_export_id, job_id | NOT NULL per declared column |
| NN-I09 | ldc_ops.security_operation_record · record_id, operation_kind, observed_at, outcome | NOT NULL per declared column |
| NN-RA09 | ldc_identity.verification_assignment · verification_request_id, academic_identifier_assignment_id | NOT NULL per declared column |
| NN-RA24 | ldc_identity.role_permission · role_designation, permission_designation, effective_from | NOT NULL per declared column |
| NN-RA35 | ldc_identity.program_edition_label · academic_program_edition_id, language_code, translated_program_label | NOT NULL per declared column |
| NN-RC05 | ldc_comms.audience_role · audience_criterion_id, role_id | NOT NULL per declared column |
| NN-RC06 | ldc_comms.audience_event · audience_criterion_id, event_id | NOT NULL per declared column |
| NN-RC07 | ldc_comms.announcement_attachment · announcement_edition_id, media_asset_id | NOT NULL per declared column |
| NN-RC11 | ldc_comms.recipient_match · recipient_snapshot_id, audience_criterion_id | NOT NULL per declared column |
| NN-RC12 | ldc_comms.recipient_role_match · recipient_snapshot_id, role_grant_id, audience_criterion_id | NOT NULL per declared column |
| NN-RC13 | ldc_comms.recipient_event_match · recipient_snapshot_id, event_registration_id, audience_criterion_id | NOT NULL per declared column |
| NN-RD09 | ldc_content.release_wording · content_release_id, content_revision_id | NOT NULL per declared column |
| NN-RD11 | ldc_content.release_related_article · content_release_id, content_item_id | NOT NULL per declared column |
| NN-RD15 | ldc_content.release_embed · content_release_id, media_asset_id | NOT NULL per declared column |
| NN-RD19 | ldc_content.sponsorship_movement · sponsorship_id, financial_movement_id | NOT NULL per declared column |
| NN-RD25 | ldc_content.consent_asset_scope · consent_grant_id, media_asset_id | NOT NULL per declared column |
| NN-RD26 | ldc_content.consent_release_scope · consent_grant_id, content_release_id | NOT NULL per declared column |
| NN-RD28 | ldc_content.consent_evidence · consent_grant_id, media_asset_id | NOT NULL per declared column |
| NN-RE12 | ldc_finance.verification_allocation · payment_verification_id, payment_allocation_id | NOT NULL per declared column |
| NN-RE25 | ldc_finance.refund_execution_share · refund_execution_id, reviewed_portion_id, returned_share | NOT NULL per declared column |
| NN-RE34 | ldc_finance.verification_document · payment_verification_id, supporting_document_id | NOT NULL per declared column |
| NN-RE59 | ldc_finance.statement_posting · financial_statement_id, ledger_posting_id | NOT NULL per declared column |
| NN-RE63 | ldc_finance.statement_public_summary · financial_statement_id, content_release_id | NOT NULL per declared column |
| NN-RE65 | ldc_finance.reconciliation_allocation · receipt_reconciliation_id, payment_allocation_id | NOT NULL per declared column |
| NN-RE68 | ldc_finance.distribution_budget_revision · expense_distribution_id, budget_revision_id | NOT NULL per declared column |
| NN-RE69 | ldc_finance.refund_authorized_share · refund_decision_id, reviewed_portion_id, authorized_share | NOT NULL per declared column |
| NN-RS05 | ldc_shared.privacy_request_asset · privacy_request_id, media_asset_id | NOT NULL per declared column |
| NN-RS08 | ldc_shared.disposition_posting · privacy_disposition_id, ledger_posting_id | NOT NULL per declared column |
| NN-RS09 | ldc_shared.disposition_mandate · privacy_disposition_id, presidential_mandate_id | NOT NULL per declared column |
| NN-RS10 | ldc_shared.disposition_audit · privacy_disposition_id, audit_event_id | NOT NULL per declared column |
| NN-S01 | ldc_shared.historical_actor · historical_actor_id, actor_kind, authority_description | NOT NULL per declared column |
| NN-S02 | ldc_shared.audit_event · audit_event_id, occurred_at, action, result, subject_description | NOT NULL per declared column |
| NN-S03 | ldc_shared.privacy_request · privacy_request_id, request_kind, received_at, requested_scope, case_standing | NOT NULL per declared column |
| NN-S04 | ldc_shared.privacy_disposition · privacy_disposition_id, information_class, decision_basis, action, decided_at, affected_scope, trigger_time, decider_actor_id, retention_policy_edition_id | NOT NULL per declared column |
| NN-S06 | ldc_shared.retention_policy_edition · retention_policy_edition_id, policy_version, purpose, information_class, trigger, duration_or_end_condition, authority_evidence, disposition_rule | NOT NULL per declared column |
| NN-S07 | ldc_shared.retention_hold · retention_hold_id, grounds, effective_from, review_due, privacy_disposition_id, authorizer_actor_id | NOT NULL per declared column |
| PK-A01 | ldc_identity.person · person_id | PRIMARY KEY and its index |
| PK-A02 | ldc_identity.account_identity · account_identity_id | PRIMARY KEY and its index |
| PK-A03 | ldc_identity.student_identity · student_identity_id | PRIMARY KEY and its index |
| PK-A04 | ldc_identity.academic_identifier_assignment · academic_identifier_assignment_id | PRIMARY KEY and its index |
| PK-A05 | ldc_identity.verification_request · verification_request_id | PRIMARY KEY and its index |
| PK-A06 | ldc_identity.verification_decision · verification_decision_id | PRIMARY KEY and its index |
| PK-A07 | ldc_identity.academic_program_edition · academic_program_edition_id | PRIMARY KEY and its index |
| PK-A08 | ldc_identity.academic_year · academic_year_id | PRIMARY KEY and its index |
| PK-A09 | ldc_identity.membership_identity · membership_identity_id | PRIMARY KEY and its index |
| PK-A10 | ldc_identity.membership_request · membership_request_id | PRIMARY KEY and its index |
| PK-A11 | ldc_identity.membership_decision · membership_decision_id | PRIMARY KEY and its index |
| PK-A12 | ldc_identity.annual_membership · annual_membership_id | PRIMARY KEY and its index |
| PK-A13 | ldc_identity.role · role_designation | PRIMARY KEY and its index |
| PK-A14 | ldc_identity.permission · permission_designation | PRIMARY KEY and its index |
| PK-A15 | ldc_identity.role_grant · role_grant_id | PRIMARY KEY and its index |
| PK-A16 | ldc_identity.presidential_mandate · presidential_mandate_id | PRIMARY KEY and its index |
| PK-A17 | ldc_identity.succession_request · succession_request_id | PRIMARY KEY and its index |
| PK-A18 | ldc_identity.succession_response · succession_response_id | PRIMARY KEY and its index |
| PK-A19 | ldc_identity.club_configuration_edition · club_configuration_edition_id | PRIMARY KEY and its index |
| PK-A20 | ldc_identity.calendar_interval · calendar_interval_id | PRIMARY KEY and its index |
| PK-A21 | ldc_identity.study_level_edition · study_level_edition_id | PRIMARY KEY and its index |
| PK-A22 | ldc_identity.identifier_rule_edition · identifier_rule_edition_id | PRIMARY KEY and its index |
| PK-A23 | ldc_identity.review_policy_edition · review_policy_edition_id | PRIMARY KEY and its index |
| PK-A24 | ldc_identity.mandate_authority_event · mandate_authority_event_id | PRIMARY KEY and its index |
| PK-B01 | ldc_event.event · event_id | PRIMARY KEY and its index |
| PK-B02 | ldc_event.event_category · event_category_id | PRIMARY KEY and its index |
| PK-B03 | ldc_event.event_translation · event_translation_id | PRIMARY KEY and its index |
| PK-B04 | ldc_event.event_schedule · event_schedule_id | PRIMARY KEY and its index |
| PK-B05 | ldc_event.itinerary_item · itinerary_item_id | PRIMARY KEY and its index |
| PK-B06 | ldc_event.admission_policy · admission_policy_id | PRIMARY KEY and its index |
| PK-B07 | ldc_event.event_requirement · event_requirement_id | PRIMARY KEY and its index |
| PK-B08 | ldc_event.event_registration · event_registration_id | PRIMARY KEY and its index |
| PK-B09 | ldc_event.seat_reservation · seat_reservation_id | PRIMARY KEY and its index |
| PK-B10 | ldc_event.waitlist_entry · waitlist_entry_id | PRIMARY KEY and its index |
| PK-B11 | ldc_event.ticket · ticket_id | PRIMARY KEY and its index |
| PK-B12 | ldc_event.attendance_record · attendance_record_id | PRIMARY KEY and its index |
| PK-B13 | ldc_event.attendance_correction · attendance_correction_id | PRIMARY KEY and its index |
| PK-B14 | ldc_event.event_feedback · event_feedback_id | PRIMARY KEY and its index |
| PK-B15 | ldc_event.event_certificate · event_certificate_id | PRIMARY KEY and its index |
| PK-B16 | ldc_event.feedback_eligibility_use · feedback_eligibility_use_id | PRIMARY KEY and its index |
| PK-B17 | ldc_event.event_publication · event_publication_id | PRIMARY KEY and its index |
| PK-B18 | ldc_event.event_publication_wording · event_publication_id, event_translation_id | PRIMARY KEY and its index |
| PK-B19 | ldc_event.certificate_status_event · certificate_status_event_id | PRIMARY KEY and its index |
| PK-C01 | ldc_comms.announcement · announcement_id | PRIMARY KEY and its index |
| PK-C02 | ldc_comms.announcement_edition · announcement_edition_id | PRIMARY KEY and its index |
| PK-C03 | ldc_comms.announcement_translation · announcement_translation_id | PRIMARY KEY and its index |
| PK-C04 | ldc_comms.audience_criterion · audience_criterion_id | PRIMARY KEY and its index |
| PK-C05 | ldc_comms.recipient_snapshot · recipient_snapshot_id | PRIMARY KEY and its index |
| PK-C06 | ldc_comms.announcement_read · announcement_read_id | PRIMARY KEY and its index |
| PK-C07 | ldc_comms.notification · notification_id | PRIMARY KEY and its index |
| PK-C08 | ldc_comms.notification_preference · notification_preference_id | PRIMARY KEY and its index |
| PK-C09 | ldc_comms.notification_template_edition · notification_template_edition_id | PRIMARY KEY and its index |
| PK-C10 | ldc_comms.notification_delivery · notification_delivery_id | PRIMARY KEY and its index |
| PK-C11 | ldc_comms.reminder_rule · reminder_rule_id | PRIMARY KEY and its index |
| PK-C12 | ldc_comms.reminder_occurrence · reminder_occurrence_id | PRIMARY KEY and its index |
| PK-C13 | ldc_comms.contact_conversation · contact_conversation_id | PRIMARY KEY and its index |
| PK-C14 | ldc_comms.correspondence_item · correspondence_item_id | PRIMARY KEY and its index |
| PK-C15 | ldc_comms.staff_read_progress · staff_read_progress_id | PRIMARY KEY and its index |
| PK-C16 | ldc_comms.correspondence_attempt · correspondence_attempt_id | PRIMARY KEY and its index |
| PK-C17 | ldc_comms.announcement_schedule_approval · announcement_schedule_approval_id | PRIMARY KEY and its index |
| PK-D01 | ldc_content.content_item · content_item_id | PRIMARY KEY and its index |
| PK-D02 | ldc_content.content_locale · content_locale_id | PRIMARY KEY and its index |
| PK-D03 | ldc_content.content_revision · content_revision_id | PRIMARY KEY and its index |
| PK-D05 | ldc_content.content_release · content_release_id | PRIMARY KEY and its index |
| PK-D06 | ldc_content.album_placement · album_placement_id | PRIMARY KEY and its index |
| PK-D07 | ldc_content.media_asset · media_asset_id | PRIMARY KEY and its index |
| PK-D08 | ldc_content.media_subject · media_subject_id | PRIMARY KEY and its index |
| PK-D09 | ldc_content.depiction · depiction_id | PRIMARY KEY and its index |
| PK-D10 | ldc_content.consent_grant · consent_grant_id | PRIMARY KEY and its index |
| PK-D11 | ldc_content.consent_withdrawal · consent_withdrawal_id | PRIMARY KEY and its index |
| PK-D12 | ldc_content.publication_review · publication_review_id | PRIMARY KEY and its index |
| PK-D13 | ldc_content.partner · partner_id | PRIMARY KEY and its index |
| PK-D14 | ldc_content.sponsorship · sponsorship_id | PRIMARY KEY and its index |
| PK-D15 | ldc_content.album_access_grant · album_access_grant_id | PRIMARY KEY and its index |
| PK-D16 | ldc_content.release_schedule_approval · release_schedule_approval_id | PRIMARY KEY and its index |
| PK-E01 | ldc_finance.financial_obligation · financial_obligation_id | PRIMARY KEY and its index |
| PK-E02 | ldc_finance.annual_fee_edition · annual_fee_edition_id | PRIMARY KEY and its index |
| PK-E03 | ldc_finance.payment_receipt · payment_receipt_id | PRIMARY KEY and its index |
| PK-E04 | ldc_finance.payment_allocation · payment_allocation_id | PRIMARY KEY and its index |
| PK-E05 | ldc_finance.payment_verification · payment_verification_id | PRIMARY KEY and its index |
| PK-E06 | ldc_finance.waiver_proposal · waiver_proposal_id | PRIMARY KEY and its index |
| PK-E07 | ldc_finance.waiver_decision · waiver_decision_id | PRIMARY KEY and its index |
| PK-E08 | ldc_finance.refund_review · refund_review_id | PRIMARY KEY and its index |
| PK-E09 | ldc_finance.refund_reviewed_portion · refund_reviewed_portion_id | PRIMARY KEY and its index |
| PK-E10 | ldc_finance.refund_decision · refund_decision_id | PRIMARY KEY and its index |
| PK-E11 | ldc_finance.refund_execution · refund_execution_id | PRIMARY KEY and its index |
| PK-E12 | ldc_finance.financial_movement · financial_movement_id | PRIMARY KEY and its index |
| PK-E13 | ldc_finance.financial_category · financial_category_id | PRIMARY KEY and its index |
| PK-E14 | ldc_finance.supporting_document · supporting_document_id | PRIMARY KEY and its index |
| PK-E15 | ldc_finance.posting_decision · posting_decision_id | PRIMARY KEY and its index |
| PK-E16 | ldc_finance.ledger_posting · ledger_posting_id | PRIMARY KEY and its index |
| PK-E17 | ldc_finance.financial_correction · financial_correction_id | PRIMARY KEY and its index |
| PK-E18 | ldc_finance.annual_budget · annual_budget_id | PRIMARY KEY and its index |
| PK-E19 | ldc_finance.category_allocation · category_allocation_id | PRIMARY KEY and its index |
| PK-E20 | ldc_finance.event_allocation · event_allocation_id | PRIMARY KEY and its index |
| PK-E21 | ldc_finance.budget_revision · budget_revision_id | PRIMARY KEY and its index |
| PK-E22 | ldc_finance.financial_commitment · financial_commitment_id | PRIMARY KEY and its index |
| PK-E23 | ldc_finance.expense_distribution · expense_distribution_id | PRIMARY KEY and its index |
| PK-E24 | ldc_finance.overrun_request · overrun_request_id | PRIMARY KEY and its index |
| PK-E25 | ldc_finance.overrun_decision · overrun_decision_id | PRIMARY KEY and its index |
| PK-E26 | ldc_finance.financial_statement · financial_statement_id | PRIMARY KEY and its index |
| PK-E27 | ldc_finance.report_export · report_export_id | PRIMARY KEY and its index |
| PK-E28 | ldc_finance.receipt_reconciliation · receipt_reconciliation_id | PRIMARY KEY and its index |
| PK-E29 | ldc_finance.receipt_fund_hold · receipt_fund_hold_id | PRIMARY KEY and its index |
| PK-E30 | ldc_finance.posting_budget_use · ledger_posting_id, expense_distribution_id | PRIMARY KEY and its index |
| PK-E31 | ldc_finance.refund_review_origin · refund_review_origin_id | PRIMARY KEY and its index |
| PK-I01 | ldc_ops.transactional_outbox · intent_id | PRIMARY KEY and its index |
| PK-I02 | ldc_ops.background_job · job_id | PRIMARY KEY and its index |
| PK-I03 | ldc_ops.job_attempt · attempt_id | PRIMARY KEY and its index |
| PK-I04 | ldc_ops.delivery_deduplication · receipt_id | PRIMARY KEY and its index |
| PK-I05 | ldc_ops.idempotency_record · record_id | PRIMARY KEY and its index |
| PK-I06 | ldc_ops.worker_lease · lease_id | PRIMARY KEY and its index |
| PK-I07 | ldc_ops.object_inventory · inventory_id | PRIMARY KEY and its index |
| PK-I08 | ldc_ops.export_job_link · export_job_link_id | PRIMARY KEY and its index |
| PK-I09 | ldc_ops.security_operation_record · record_id | PRIMARY KEY and its index |
| PK-RA09 | ldc_identity.verification_assignment · verification_request_id, academic_identifier_assignment_id | PRIMARY KEY and its index |
| PK-RA24 | ldc_identity.role_permission · role_designation, permission_designation, effective_from | PRIMARY KEY and its index |
| PK-RA35 | ldc_identity.program_edition_label · academic_program_edition_id, language_code | PRIMARY KEY and its index |
| PK-RC05 | ldc_comms.audience_role · audience_criterion_id, role_id | PRIMARY KEY and its index |
| PK-RC06 | ldc_comms.audience_event · audience_criterion_id, event_id | PRIMARY KEY and its index |
| PK-RC07 | ldc_comms.announcement_attachment · announcement_edition_id, media_asset_id | PRIMARY KEY and its index |
| PK-RC11 | ldc_comms.recipient_match · recipient_snapshot_id, audience_criterion_id | PRIMARY KEY and its index |
| PK-RC12 | ldc_comms.recipient_role_match · recipient_snapshot_id, role_grant_id, audience_criterion_id | PRIMARY KEY and its index |
| PK-RC13 | ldc_comms.recipient_event_match · recipient_snapshot_id, event_registration_id, audience_criterion_id | PRIMARY KEY and its index |
| PK-RD09 | ldc_content.release_wording · content_release_id, content_revision_id | PRIMARY KEY and its index |
| PK-RD11 | ldc_content.release_related_article · content_release_id, content_item_id | PRIMARY KEY and its index |
| PK-RD15 | ldc_content.release_embed · content_release_id, media_asset_id | PRIMARY KEY and its index |
| PK-RD19 | ldc_content.sponsorship_movement · sponsorship_id, financial_movement_id | PRIMARY KEY and its index |
| PK-RD25 | ldc_content.consent_asset_scope · consent_grant_id, media_asset_id | PRIMARY KEY and its index |
| PK-RD26 | ldc_content.consent_release_scope · consent_grant_id, content_release_id | PRIMARY KEY and its index |
| PK-RD28 | ldc_content.consent_evidence · consent_grant_id, media_asset_id | PRIMARY KEY and its index |
| PK-RE12 | ldc_finance.verification_allocation · payment_verification_id, payment_allocation_id | PRIMARY KEY and its index |
| PK-RE25 | ldc_finance.refund_execution_share · refund_execution_id, reviewed_portion_id | PRIMARY KEY and its index |
| PK-RE34 | ldc_finance.verification_document · payment_verification_id, supporting_document_id | PRIMARY KEY and its index |
| PK-RE59 | ldc_finance.statement_posting · financial_statement_id, ledger_posting_id | PRIMARY KEY and its index |
| PK-RE63 | ldc_finance.statement_public_summary · financial_statement_id, content_release_id | PRIMARY KEY and its index |
| PK-RE65 | ldc_finance.reconciliation_allocation · receipt_reconciliation_id, payment_allocation_id | PRIMARY KEY and its index |
| PK-RE68 | ldc_finance.distribution_budget_revision · expense_distribution_id, budget_revision_id | PRIMARY KEY and its index |
| PK-RE69 | ldc_finance.refund_authorized_share · refund_decision_id, reviewed_portion_id | PRIMARY KEY and its index |
| PK-RS05 | ldc_shared.privacy_request_asset · privacy_request_id, media_asset_id | PRIMARY KEY and its index |
| PK-RS08 | ldc_shared.disposition_posting · privacy_disposition_id, ledger_posting_id | PRIMARY KEY and its index |
| PK-RS09 | ldc_shared.disposition_mandate · privacy_disposition_id, presidential_mandate_id | PRIMARY KEY and its index |
| PK-RS10 | ldc_shared.disposition_audit · privacy_disposition_id, audit_event_id | PRIMARY KEY and its index |
| PK-S01 | ldc_shared.historical_actor · historical_actor_id | PRIMARY KEY and its index |
| PK-S02 | ldc_shared.audit_event · audit_event_id | PRIMARY KEY and its index |
| PK-S03 | ldc_shared.privacy_request · privacy_request_id | PRIMARY KEY and its index |
| PK-S04 | ldc_shared.privacy_disposition · privacy_disposition_id | PRIMARY KEY and its index |
| PK-S06 | ldc_shared.retention_policy_edition · retention_policy_edition_id | PRIMARY KEY and its index |
| PK-S07 | ldc_shared.retention_hold · retention_hold_id | PRIMARY KEY and its index |
| UK-A02-1 | ldc_identity.account_identity · provider_namespace, external_subject | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-A07-1 | ldc_identity.academic_program_edition · program_code, effective_from | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-A16-1 | ldc_identity.presidential_mandate · installed_by_request_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-B09-1 | ldc_event.seat_reservation · promoted_waitlist_entry_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-B12-1 | ldc_event.attendance_record · redeemed_ticket_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-C07-1 | ldc_comms.notification · reminder_occurrence_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-D08-1 | ldc_content.media_subject · person_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-E01-1 | ldc_finance.financial_obligation · annual_membership_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-E01-2 | ldc_finance.financial_obligation · event_registration_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-E08-1 | ldc_finance.refund_review · expired_reservation_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-E17-1 | ldc_finance.financial_correction · reversal_movement_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-E17-2 | ldc_finance.financial_correction · replacement_movement_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |
| UK-S01-1 | ldc_shared.historical_actor · person_id | Partial unique B-tree or ordinary unique with nulls distinct after equivalent predicate review |

## Business invariants

The [transaction design](transaction_design.md) covers what needs concurrency protection. Candidate range or partial-index predicates use only immutable expressions and local row facts. Role and parent checks use authorized state at the decisive instant. A path that can modify guard-controlled facts must use the same authorization and serialization contract. [Partial index documentation](https://www.postgresql.org/docs/17/indexes-partial.html) · [Range types](https://www.postgresql.org/docs/17/rangetypes.html)

| MLD constraint | Workflow or pending decision | Physical enforcement and gate |
| --- | --- | --- |
| LC-A01 | TX-01 TX-13 | Check current verified provider-scoped binding at each protected command. Use a paired presence check and the MLD's scoped uniqueness. Revocation coordinates through the same account boundary. |
| LC-A02 | TX-01 | Serialize assignment changes for the subject and approved equivalence class. A range exclusion is a candidate only when registrar-confirmed canonical equivalence is stable across rule editions. A conventional unique text index cannot enforce reuse or overlap. Bind comparison and activation to one captured edition. |
| LC-A03 | TX-01 TX-02 | Validate reference edition and scope on submission/decision. Preserve exact historically reviewed inputs and review binding. Apply authorized reviewer checks, including Q08. |
| LC-A04 | TX-01 TX-02 | Use a transaction guard on stable student identity. Check one pending request per approved scope and the membership identity/year through the reviewed request. An optional helper key or guard requires later evidence. Avoid a predicate dependent on a different row. |
| LC-A05 | TX-02 | Validate approved half-open windows and decision time against the actual year edition. Create term and fee assessment together. Distinguish the former-member gap. |
| LC-A06 | TX-03 | Check current grants, scope, eligibility, assurance and conflict. Preserve previous editions and audit. Role rows convey no usable authority alone. |
| LC-A07 | TX-03 | Serialize against a stable singleton club configuration guard and its affected current grant. Validate the installed intervals including early termination and no overlapping successor. Use a range exclusion later if effective boundaries can be expressed locally. Preserve failed case and suspend actions as required. |
| LC-B01 | TX-04 TX-08 | Verify event, schedule, priced terms and released wording scope together. A released pin is immutable at application-command boundary. |
| LC-B02 | TX-04 TX-05 TX-06 | Lock event for capacity and eligible priority, verify same-attempt held seat, add required obligation and check one live claim. Stable event and queue order win over worker pickup order. |
| LC-B03 | TX-04 TX-05 | Resolve finalization against expiry under one event/hold guard and the same relevant coverage records. Re-evaluate the trusted clock after lock acquisition. Equality expires. Never bypass FIFO through skip-locked on participant rows. |
| LC-B04 | TX-06 | Guard strict owner cutoff and designated operator, stop releases after whole cancellation and coordinate durable refund review and notice work. |
| LC-B05 | TX-07 | Check ticket ownership, registration and one live credential. Lock the registration for issue or redemption and protect one original attendance record. Ensure manual admission and QR use converge. |
| LC-B06 | TX-07 | Enforce one B16 consumption through its existing attendance uniqueness key. Create B14 within the same transaction, with separate identifier and no common provenance in logs, outbox or technical idempotency payloads. |
| LC-B07 | TX-07 | Serialize proof lifecycle within one qualifying attendance. Audit issues, disputes, revocation and reissue. Check same attendance for replacement plus no cycles. |
| LC-C01 | TX-08 | Require exact immutable edition and actual approval. Fence superseded work under an item or edition guard and recheck authorized assets. |
| LC-C02 | TX-08 | Evaluate original audiences against a consistent snapshot and persist all grounds once per recipient and edition. Existing compound references bind match evidence to the matching recipient tuple. |
| LC-C03 | TX-08 | Authorize each request under the original and current matching rule and every attached asset. A retained snapshot alone conveys no read rights. |
| LC-C04 | TX-05 TX-06 TX-08 | Persist unique logical notice occurrence and channel result. Recheck effective preference and current eligibility for optional work. Protect existing essential routes. |
| LC-C05 | TX-15 | Check same thread under a conversation guard and preserve ordered contact messages. Uncertain joins require authorized review. Q24 determines trusted provider evidence. |
| LC-D01 | TX-08 | Preserve same item and one variant per language of a release across selection. Check standalone revisions, acyclic history and restore provenance. |
| LC-D02 | TX-08 TX-12 | Revalidate release, album access, separately applicable consent and current storage clearance on every resource path. Trace withdrawn assets and derivatives to authorized follow-up. |
| LC-E01 | TX-02 TX-04 | Use a row-level exclusive-source check and branch-specific fee presence. Unique nonempty source, verify same owner and applicable pricing in the shared transaction. |
| LC-E02 | TX-09 | Guard original receipt, active allocations and affected obligations together. Preserve limits, held/applied and returned amounts with approved adjustments and repeat verification. |
| LC-E03 | TX-05 TX-09 | Recompute operational coverage from distinct effective verified portions and approved relief, scoped to the obligation. Use explicit independent approvals and check before any seat transition. |
| LC-E04 | TX-09 TX-10 | Guard every refund review, original allocated portion and decision. Check positive shares, eligible amounts, sum and remaining ceiling across reversals or repeat executions. Hold reviewed funds separately from actual return. |
| LC-E05 | TX-09 TX-10 TX-11 | Recheck verified roles, actual maker identity, independent actor and personal scope. Ineligible or absent approver leaves work blocked. Keep identity link scope protected. |
| LC-E06 | TX-10 TX-11 | Under actual source and relevant movement guards ensure at most one original recognition and effective reversal. Treat posted and reviewed versions as immutable and preserve compensating entries. |
| LC-E07 | TX-11 | Lock applicable budget roots, selected revisions and affected expenditure. Reconcile exact shares within hierarchy, reserve after clearance and convert or release once. |
| LC-E08 | TX-09 TX-10 TX-11 | Use exact numeric domain and purpose-specific signed or positive checks. Validate raw precision before coercion. Apply explicit half-even and preserve reviewed reconciliation. |
| LC-E09 | TX-14 | Freeze approved scope, local period bounds, separate economic date and distinct posting set at issue. Enforce proper cutoff and retain historical selection. |
| LC-S01 | TX-12 TX-13 | Check requester, approved purpose, scope, separation from live access and all applicable holds. Review irreversible actions and preserve protected accountability. |
| LC-S02 | TX-01 TX-03 TX-13 TX-15 | Gate external prerequisites where needed. Keep rules, authority and object/provider evidence configurable and versioned. Escalate ambiguous cases. |
| LC-S03 | TX-05 TX-08 TX-15 | Commit work intent with its business transition. Keep retries and leases reusable without duplication and late effects fenced. |
| LC-B08 | Q21 | Keep feedback editing and optional link preservation unavailable. No author relation or matching trace in the implemented detached branch. |
| LC-S04 | Q31 | Require confirmed policy and evidence for automatic disposition. Accept case/hold tracking under its authorization. |
| LC-S05 | Q33 | Choose no final anonymization method or field-level irreversible cleanup. Account revocation proceeds when separately authorized. |
| LC-E10 | Q41 | Retain exact reconciled approved final allocations. Defer the disputed automatically chosen residual recipient or adjustment order. |
| LC-E11 | Q50 | Retain unmatched residuals for controlled review. Returns require original matched allocation authority. No receipt-only payout. |

## Association-specific participation

Each association maps to the [logical representation](../logical/conceptual_to_logical_mapping.md). The physical action for its strengthened participation uses the same transaction and authorization boundary defined by its owner. The canonical source condition follows it into Task 006 negative testing. A diagram’s FK enforces row-level linkage and existence, while an approved business transition checks effective participation and authority.

| MLD condition | Physical representation | Owner | Retained condition |
| --- | --- | --- | --- |
| LC-RA01 | ldc_identity.account_identity · person_id · Foreign key | A | One live holder is required during access. Replacements and detachment must never expose prior access. |
| LC-RA02 | ldc_identity.student_identity · person_id · Foreign key | A | Student identity belongs to one stable person across number changes. A minimal retained actor need not have a student profile. |
| LC-RA03 | ldc_identity.academic_identifier_assignment · student_identity_id · Foreign key | A | A verified identity needs a current verified assignment. Exclude overlapping equivalent numbers for different people across rule versions and route ambiguity to authorized review. |
| LC-RA04 | ldc_identity.academic_identifier_assignment · authorized_actor_id · Foreign key | A | Each verified assignment preserves its authorized reviewer even after replacement. |
| LC-RA05 | ldc_identity.verification_request · student_identity_id · Foreign key | A | Keep historical submissions. Permit one pending verification per person and purpose with no membership prerequisite. |
| LC-RA06 | ldc_identity.verification_decision · verification_request_id · Foreign key | A | A closed board review preserves one outcome. Pending or withdrawn attempts can have none. Resubmit with a separate history. |
| LC-RA07 | ldc_identity.verification_decision · reviewer_actor_id · Foreign key | A | An authorized board verifier must act at decision time. No service approval. |
| LC-RA08 | ldc_identity.verification_request · program_edition_id · Foreign key | A | Preserve the applicable reviewed program edition alongside the level for each completed verification. An unreviewed or withdrawn submission can lack a finding. |
| LC-RA09 | ldc_identity.verification_assignment · verification_request_id + academic_identifier_assignment_id · Association relation | A | Trace assignments to the evidence actually examined, including changes. Apply the confirmed requirements for the purpose and policy edition. |
| LC-RA10 | ldc_identity.person · preferred_language_code · Controlled value | A | A person may select one display language. Absence leaves the English default. |
| LC-RA11 | ldc_identity.membership_identity · student_identity_id · Foreign key | A | First approved admission establishes a permanent club identity. Independent verification alone establishes none. |
| LC-RA12 | ldc_identity.membership_request · student_identity_id · Foreign key | A | One pending membership attempt per person, purpose and target year. Preserve withdrawals and refusals and allow fresh eligible attempts. |
| LC-RA13 | ldc_identity.membership_request · academic_year_id · Foreign key | A | Fix the target year and apply regular or qualifying late windows at submission. A timely request can be decided after close within that year. |
| LC-RA14 | ldc_identity.membership_decision · membership_request_id · Foreign key | A | Pending and withdrawn attempts need no decision. Keep at most one terminal outcome. A corrected resubmission is a new attempt. |
| LC-RA15 | ldc_identity.membership_decision · reviewer_actor_id · Foreign key | A | Record authorized board actor. Self-review restrictions await policy. |
| LC-RA16 | ldc_identity.annual_membership · membership_decision_id · Foreign key | A | Approval establishes one term for the same applicant, club identity and year. Begin at the later of approval and year start. Refusals confer no rights. |
| LC-RA17 | ldc_identity.annual_membership · membership_identity_id · Foreign key | A | First approval establishes the first annual term with the number. Keep this historical anchor even after lapse. |
| LC-RA18 | ldc_identity.annual_membership · membership_decision → membership_request.academic_year_id · Derived join | A | At most one annual membership for the same club identity in a year. Never infer a new term from payment. |
| LC-RA19 | ldc_identity.membership_request · renewing_membership_id · Foreign key | A | Renewals require the same prior identity even after a gap. Initial requests have none. Pending requests never extend standing. |
| LC-RA20 | ldc_identity.calendar_interval · academic_year_id · Foreign key | A | Calendar intervals lie within their year. Closure exceptions await review. |
| LC-RA21 | ldc_identity.club_configuration_edition · issuer_actor_id · Foreign key | A | Retain the authorized editor for each effective edition. Club settings do not confer permissions. |
| LC-RA22 | ldc_identity.role_grant · person_id · Foreign key | A | Concurrent roles are allowed. A specific grant applies only during its effective interval. |
| LC-RA23 | ldc_identity.role_grant · role_id · Foreign key | A | One grant selects one defined role. Reassignment preserves prior periods. |
| LC-RA24 | ldc_identity.role_permission · role_designation + permission_designation · Association relation | A | One role can confer several capabilities and roles can share them. Retain the applicable version through audit history. |
| LC-RA25 | ldc_identity.role_grant · grantor_actor_id · Foreign key | A | President alone grants management authority. Keep controlled bootstrap and transfer evidence for presidential authority. |
| LC-RA26 | ldc_identity.presidential_mandate · role_grant_id · Foreign key | A | One matching presidential grant per mandate. Suspend presidential operations on lost eligibility until authorized adjudication. No silent extension. |
| LC-RA27 | ldc_identity.succession_request · outgoing_mandate_id · Foreign key | A | Only the incumbent can propose a transfer. Preserve failed offers. Only one effective handover per outgoing term. |
| LC-RA28 | ldc_identity.succession_request · nominee_membership_id · Foreign key | A | Require the same verified active member at nomination, acceptance and installation. Invalidate stale or ineligible offers. |
| LC-RA29 | ldc_identity.succession_response · succession_request_id · Foreign key | A | Only the nominee can respond to exact dates and terms. Decline closes the proposal. Silence or failed MFA cannot fabricate acceptance. |
| LC-RA30 | ldc_identity.succession_response · responder_actor_id · Foreign key | A | Check candidate identity and required MFA evidence. A proxy cannot accept. |
| LC-RA31 | ldc_identity.presidential_mandate · installed_by_request_id · Foreign key | A | Install only after acceptance and revalidation of standing, authority and MFA. Retain failed requests. A vacancy blocks presidential operations until authorized recovery. No overlap. |
| LC-RA32 | ldc_identity.verification_request · study_level_edition_id · Foreign key | A | For each completed academic review preserve the level examined, including any later retired value. |
| LC-RA33 | ldc_identity.membership_request · program_edition_id · Foreign key | A | Freeze the applicable program edition for the submitted application or renewal. |
| LC-RA34 | ldc_identity.membership_request · study_level_edition_id · Foreign key | A | Keep the reviewed study level independently of the target club year. |
| LC-RA35 | ldc_identity.program_edition_label · academic_program_edition_id + language_code · Association relation | A | Keep the approved translated label per program edition and language. Do not require publication in every language. |
| LC-RA36 | ldc_shared.audit_event · succession_request_id · Foreign key | A | Attribute checks at nomination, acceptance and installation. Installation requires all three and the required MFA evidence. |
| LC-RB01 | ldc_event.event · event_category_id · Foreign key | B | Draft may lack category. Require valid classification on the published offer. |
| LC-RB02 | ldc_event.event_translation · event_id · Foreign key | B | A publication requires an approved display variant. Changes preserve earlier wording as needed. |
| LC-RB03 | ldc_event.event_translation · language_code · Controlled value | B | At most one current wording per language and event. Never fall back to a draft. |
| LC-RB04 | ldc_event.event_schedule · event_id · Foreign key | B | Draft may be incomplete. Exactly one applicable plan for an active offer. Retain superseded plans. |
| LC-RB05 | ldc_event.itinerary_item · event_schedule_id · Foreign key | B | Keep positions unambiguous inside the applicable plan. |
| LC-RB06 | ldc_event.admission_policy · event_id · Foreign key | B | Publish and admit only against an applicable policy. Preserve prior offers including quoted fees. |
| LC-RB07 | ldc_event.event_requirement · admission_policy_id · Foreign key | B | Retain instructions with the policy presented to participants. |
| LC-RB08 | ldc_event.event · cover_asset_id · Foreign key | B | Only cleared, appropriately published covers may appear. Prior versions remain subject to D review. |
| LC-RB09 | ldc_event.event · publisher_actor_id · Foreign key | B | Require an authorized board publisher or president on publication. Earlier releases remain attributable through audit. |
| LC-RB10 | ldc_event.event_registration · student_identity.person_id · Derived join | B | One stable student per attempt. History can include cancelled attempts. Never move it to a new holder of an academic number. |
| LC-RB11 | ldc_event.event_registration · event_id · Foreign key | B | One event per registration, at most one live seat or queue claim per person and event. Historical attempts remain. |
| LC-RB12 | ldc_event.event_registration · admission_policy_id · Foreign key | B | Use the event’s applicable policy and recheck on promotion or confirmation. Preserve original decision context. |
| LC-RB13 | ldc_event.event_registration · event_schedule_id · Foreign key | B | Match the event and preserve its governing schedule. Require completion strictly before the payment deadline. Recheck changed plans. |
| LC-RB14 | ldc_event.event_registration · student_identity_id · Foreign key | B | Require the verified identity of the same person for all three modes. Being verified does not grant member access. |
| LC-RB15 | ldc_event.event_registration · annual_membership_id · Foreign key | B | Require the relevant active term for member or dues modes. Verified-only events need no membership. E checks its annual charge for the dues mode. |
| LC-RB16 | ldc_event.seat_reservation · event_registration_id · Foreign key | B | One seat per allocated attempt, none while waiting. A hold and its confirmed continuation represent one seat. |
| LC-RB17 | ldc_event.waitlist_entry · event_registration_id · Foreign key | B | Full finite enabled queue only. Preserve durable order and skipped positions. Permitted reentry after withdrawal or expiry goes to the tail while open. One live claim. |
| LC-RB18 | ldc_event.seat_reservation · promoted_waitlist_entry_id · Foreign key | B | Recheck the earliest eligible waiter and allocate once for that registration. A paid promotion needs a positive window capped by the final admissible deadline. |
| LC-RB19 | ldc_event.ticket · event_registration_id · Foreign key | B | Confirmed registration only. One valid credential at most. Historical replacement multiplicity is provisional. |
| LC-RB20 | ldc_event.attendance_record · event_registration_id · Foreign key | B | Check-in requires confirmation. Manual and QR evidence converge on one original attendance record. |
| LC-RB21 | ldc_event.attendance_record · redeemed_ticket_id · Foreign key | B | A QR redemption requires a matching valid ticket. Manual fallback can omit the scan but exhausts admission rights. |
| LC-RB22 | ldc_event.attendance_record · observer_actor_id · Foreign key | B | Authorized event operator is required at admission. Preserve original operator. |
| LC-RB23 | ldc_event.attendance_correction · attendance_record_id · Foreign key | B | Each correction concerns one original finding. Preserve previous facts. Authority and repeat procedure provisional. |
| LC-RB24 | ldc_event.attendance_correction · correcting_actor_id · Foreign key | B | Retain the authorized human actor and reason with each change. |
| LC-RB25 | ldc_event.feedback_eligibility_use · attendance_record_id · Foreign key | B | One use at most per qualifying attendance. Verify confirmed presence and consume once with submission. Separate eligibility evidence from content without a response key. |
| LC-RB26 | ldc_event.event_certificate · attendance_record_id · Foreign key | B | Require confirmed presence at an enabled event. At most one effective certificate. Suspend during dispute, revoke confirmed losses and revalidate replacements independently of feedback. |
| LC-RB27 | ldc_event.event_certificate · rendition_asset_id · Foreign key | B | Retain a restricted rendition only as justified. Reproducible on-demand PDFs require current entitlement and the approved retention treatment. |
| LC-RB28 | ldc_event.event_feedback · event_id · Foreign key | B | A detached response concerns one event. No attendee, ticket, eligibility-use or identity reference is carried on the response. |
| LC-RB29 | ldc_event.event · cancellation_actor_id · Foreign key | B | Require the president or explicit event authority on whole-event cancellation. Retain grounds, time and terms. |
| LC-RB30 | ldc_event.event_registration · cancellation_actor_id · Foreign key | B | Record the authenticated owner before cutoff or the accountable event cancellation actor. Preserve the published terms. |
| LC-RB31 | ldc_event.event_certificate · replaced_certificate_id · Foreign key | B | The preceding issue must concern the same attendance. Revalidate before replacement, preserve history without cycles and allow at most one effective issue. |
| LC-RC01 | ldc_comms.announcement_edition · announcement_id · Foreign key | C | Create the first draft with its announcement. Copying creates a separate identity. |
| LC-RC02 | ldc_comms.announcement_translation · announcement_edition_id · Foreign key | C | Require approved wording before publication. Retain the exact released edition. |
| LC-RC03 | ldc_comms.announcement_translation · language_code · Controlled value | C | Keep one variant per language within the edition. |
| LC-RC04 | ldc_comms.audience_criterion · announcement_edition_id · Foreign key | C | Require at least one valid criterion at publication. Combine selections by union. A public marker is distinct from identified delivery targets. |
| LC-RC05 | ldc_comms.audience_role · audience_criterion_id + role_id · Association relation | C | A role criterion names one or more roles. Resolve dated assignments at release, never grant roles from selection. |
| LC-RC06 | ldc_comms.audience_event · audience_criterion_id + event_id · Association relation | C | An event criterion selects confirmed participants only. Exclude waiting, temporary and cancelled attempts. |
| LC-RC07 | ldc_comms.announcement_attachment · announcement_edition_id + media_asset_id · Association relation | C | Use approved images or PDFs only. Reauthorize against the parent and asset on every restricted request. |
| LC-RC08 | ldc_comms.announcement_edition · published_by_actor_id · Foreign key | C | Require president or authorized communications publisher at actual release. Preserve authority even for scheduled editions. |
| LC-RC09 | ldc_comms.recipient_snapshot · announcement_edition_id · Foreign key | C | Freeze each identified recipient once at actual publication. Public visibility requires cleared public content and assets without a visitor inventory. |
| LC-RC10 | ldc_comms.recipient_snapshot · person_id · Foreign key | C | One occurrence per release and selected person, even across several matching criteria. Minimize retained identifiers. |
| LC-RC11 | ldc_comms.recipient_match · recipient_snapshot_id + audience_criterion_id · Association relation | C | Preserve every matching criterion on that edition. Restricted reads require original inclusion and current qualification under at least one original match. Requalification is allowed. |
| LC-RC12 | ldc_comms.recipient_role_match · recipient_snapshot_id + role_grant_id · Association relation | C | For role-based selection cite qualifying dated grants, with multiple matches deduplicated. These are evidence only. |
| LC-RC13 | ldc_comms.recipient_event_match · recipient_snapshot_id + event_registration_id · Association relation | C | Participant matches cite confirmed registrations in selected events at release. Preserve past evidence independently of current authorization. |
| LC-RC14 | ldc_comms.announcement_read · announcement_edition_id · Foreign key | C | One personal current reading state per edition. Publication and current access still required. |
| LC-RC15 | ldc_comms.announcement_read · person_id · Foreign key | C | Only authenticated readers carry personal state. No reading is required from a public visitor. |
| LC-RC16 | ldc_comms.notification · recipient_snapshot_id · Foreign key | C | An individually targeted edition notice must match the snapshotted person. Public browsing needs none. |
| LC-RC17 | ldc_comms.notification · person_id · Foreign key | C | One identified recipient for an individual notice. Apply personal choices without weakening essential routes. |
| LC-RC18 | ldc_comms.notification · template_edition_id · Foreign key | C | Retain purpose and classification applicable at issue. Review changes before dispatch. |
| LC-RC19 | ldc_comms.notification_preference · person_id · Foreign key | C | Only the owner may set an optional preference. |
| LC-RC20 | ldc_comms.notification_preference · template_edition_id · Foreign key | C | At most one effective choice per person, purpose and channel. Essential routes cannot be suppressed. |
| LC-RC21 | ldc_comms.notification_delivery · notification_id · Foreign key | C | One logical outcome per intended channel. A queued notice need not have reached a provider. |
| LC-RC22 | ldc_comms.reminder_rule · event_schedule_id · Foreign key | C | Use configured defaults unless changed. Superseding a plan invalidates obsolete timing. |
| LC-RC23 | ldc_comms.reminder_occurrence · reminder_rule_id · Foreign key | C | Each reminder uses the applicable timing rule. Do not repeat a logical occurrence. |
| LC-RC24 | ldc_comms.reminder_occurrence · event_registration_id · Foreign key | C | Match the registration to the same event. Cancellation suppresses obsolete reminders. |
| LC-RC25 | ldc_comms.notification · reminder_occurrence_id · Foreign key | C | An eligible occurrence produces at most one logical notice, with separate channel outcomes. Suppressed reminders create none. |
| LC-RC26 | ldc_comms.notification · language_code · Controlled value | C | Resolve the safe locale when composing an individual message. |
| LC-RC27 | ldc_comms.notification · verification_decision_id · Foreign key | C | When triggered by a student decision, reference that committed outcome. No membership inference. |
| LC-RC28 | ldc_comms.notification · membership_decision_id · Foreign key | C | For membership notices use the reviewed decision for the relevant attempt. |
| LC-RC29 | ldc_comms.notification · payment_verification_id · Foreign key | C | Report verification without suggesting posting approval. No proof disclosure. |
| LC-RC30 | ldc_comms.notification · waiver_decision_id · Foreign key | C | Report the actual decision, including refusal. No income or authority is created. |
| LC-RC31 | ldc_comms.notification · event_registration_id · Foreign key | C | Confirmations, schedule changes and cancellations report the actual registration outcome at issue. |
| LC-RC32 | ldc_comms.notification · seat_reservation_id · Foreign key | C | Only a committed release can trigger the expiry notice. It does not promise repayment. |
| LC-RC33 | ldc_comms.notification · waitlist_entry_id · Foreign key | C | Publish promotion only after allocation to the intended waiter. |
| LC-RC34 | ldc_comms.notification · refund_review_id · Foreign key | C | Track successive updates as distinct occurrences. Never infer execution from review opening. |
| LC-RC35 | ldc_comms.correspondence_item · conversation_id · Foreign key | C | Keep the opening inquiry and ordered follow-ups within one stable conversation. Require trusted reply references and provider evidence or authorized manual review. |
| LC-RC36 | ldc_comms.correspondence_item · handler_actor_id · Foreign key | C | Outbound replies require authorized staff. Incoming public messages need no account. |
| LC-RC37 | ldc_comms.staff_read_progress · conversation_id · Foreign key | C | At most one progress position per staff reader and conversation, independent of handling status. |
| LC-RC38 | ldc_comms.staff_read_progress · reader_person_id · Foreign key | C | Use the same authorized reader even across grants. Losing authority blocks access irrespective of the old position. |
| LC-RC39 | ldc_comms.staff_read_progress · last_read_item_id · Foreign key | C | The item must belong to the conversation tracked through RC37. No position exists until an authorized read. |
| LC-RC40 | ldc_comms.correspondence_attempt · correspondence_item_id · Foreign key | C | Every outbound attempt concerns one message. An incoming match can remain pending without a message until trusted evidence or authorized manual resolution. |
| LC-RC41 | ldc_comms.correspondence_attempt · staff_actor_id · Foreign key | C | Attribute authorized manual resolution and outbound attempts. Record provider evidence separately from staff authority. |
| LC-RD01 | ldc_content.content_locale · content_item_id · Foreign key | D | At most one track per supported language for each item. Draft may initially lack wording. |
| LC-RD02 | ldc_content.content_locale · language_code · Controlled value | D | Keep language stable across edits. Direction follows the chosen variant. |
| LC-RD03 | ldc_content.content_revision · content_locale.content_item_id · Derived join | D | Keep original change history for each item. A release needs at least one recorded revision. |
| LC-RD04 | ldc_content.content_revision · localized_version_id · Co-located identities | D | One revision contains exactly one complete localized version for one track. Restoring prior wording creates a new attributed change. |
| LC-RD05 | ldc_content.content_revision · content_locale_id · Foreign key | D | One version is in one language track of the same item as its revision. |
| LC-RD06 | ldc_content.content_revision · restored_from_revision_id · Foreign key | D | A new revision may restore one earlier revision of that item. A prior revision may be restored repeatedly. Never create a cycle. |
| LC-RD07 | ldc_content.content_revision · editor_actor_id · Foreign key | D | Retain the authorized writer’s attribution for the recorded change. |
| LC-RD08 | ldc_content.content_release · content_item_id · Foreign key | D | A draft may lack a public release. Retain withdrawn and superseded releases. |
| LC-RD09 | ldc_content.release_wording · content_release_id + content_revision_id · Association relation | D | Pin approved same-item versions, at most one per language and at least one at publication. Replacing a scheduled selection invalidates obsolete work and requires renewed approval. |
| LC-RD10 | ldc_content.content_release · publisher_actor_id · Foreign key | D | President or authorized CMS editor required at publication. Validate authority again for scheduled material. |
| LC-RD11 | ldc_content.release_related_article · content_release_id + content_item_id · Association relation | D | Only article releases can select other articles. No self-link. Show authorized published targets only. |
| LC-RD12 | ldc_content.content_item · event_id · Foreign key | D | An optional event association confers no rights. Restricted albums require current explicit authorization independently of event access and individual consent. |
| LC-RD13 | ldc_content.album_placement · content_release_id · Foreign key | D | Only an album release can have placements. Cover must be one of its photos. Repair on removal. |
| LC-RD14 | ldc_content.album_placement · media_asset_id · Foreign key | D | Several placements may use the same approved photograph. Withdrawal review spans every use. |
| LC-RD15 | ldc_content.release_embed · content_release_id + media_asset_id · Association relation | D | Non-gallery uses include covers and logos. Check eligibility on each use. Never widen private purpose. |
| LC-RD16 | ldc_content.media_asset · source_asset_id · Foreign key | D | A derivative may have a source asset. Track each generated version and its restrictions without cycles. Composite editing is outside scope. |
| LC-RD17 | ldc_content.content_item · partner_id · Foreign key | D | Partner profile items identify one partner. An unpublished partner can exist without a public profile. |
| LC-RD18 | ldc_content.sponsorship · partner_id · Foreign key | D | A partner need not sponsor. Every arrangement identifies its contributor. |
| LC-RD19 | ldc_content.sponsorship_movement · sponsorship_id + financial_movement_id · Association relation | D | Only authorized links to existing financial effects. Optional in both directions. Grouping of associations remains provisional. No posting from a CMS action. |
| LC-RD20 | ldc_content.media_asset · supplier_actor_id · Foreign key | D | Retain appropriate attribution for staff uploads. System renditions can use service attribution. |
| LC-RD21 | ldc_content.media_subject · person_id · Foreign key | D | Use a protected person link only where justified. External or represented subjects need no login. Matching and detachment are provisional. |
| LC-RD22 | ldc_content.depiction · media_subject_id · Foreign key | D | Each appearance identifies one subject. Distinct subjects have separate review paths. |
| LC-RD23 | ldc_content.depiction · media_asset_id · Foreign key | D | A photograph may show several people. Other media may have no depicted subject. |
| LC-RD24 | ldc_content.consent_grant · media_subject_id · Foreign key | D | One grant concerns one individual. Evidence from a representative must establish scope and authority. |
| LC-RD25 | ldc_content.consent_asset_scope · consent_grant_id + media_asset_id · Association relation | D | A grant can cover several assets or an explicit publication scope. Check the correct subject, use, date and withdrawal on each publication. |
| LC-RD26 | ldc_content.consent_release_scope · consent_grant_id + content_release_id · Association relation | D | Use when a grant is bounded to named releases. Broad scope requires evidence and applicability review, never just album rights. |
| LC-RD27 | ldc_content.consent_withdrawal · consent_grant_id · Foreign key | D | Each withdrawal identifies the affected grant. Repeated or partial withdrawal scope is provisional. Preserve dates. |
| LC-RD28 | ldc_content.consent_evidence · consent_grant_id + media_asset_id · Association relation | D | Optional restricted proof document for an individual grant. Evidence is mandatory even if no separate proof file exists. |
| LC-RD29 | ldc_content.publication_review · consent_withdrawal_id · Foreign key | D | Open reviews for every affected publication or reference. No release in scope may mean no published use to review. |
| LC-RD30 | ldc_content.publication_review · reviewed_asset_id · Foreign key | D | Trace removed or restricted references and derivatives. Preserve necessary evidence after withdrawal. |
| LC-RD31 | ldc_content.publication_review · content_release_id · Foreign key | D | Bind each affected CMS use to its release. Other uses require review in their owning domain. |
| LC-RD32 | ldc_content.publication_review · replacement_asset_id · Foreign key | D | Only authorized, reviewed privacy treatment may yield a replacement. A removal requires no replacement. |
| LC-RD33 | ldc_content.publication_review · reviewer_actor_id · Foreign key | D | The authorized reviewer is required for final disposition. Preserve the actor and reason. |
| LC-RD34 | ldc_content.publication_review · privacy_request_id · Foreign key | D | A removal request may concern several uses. A withdrawal review may arise without a separate request. |
| LC-RE01 | ldc_finance.financial_obligation · annual_membership_id · Foreign key | E | Annual charges require their matching approved term. One original assessment per term. No event source on this kind. |
| LC-RE02 | ldc_finance.financial_obligation · event_registration_id · Foreign key | E | Paid allocated registrations require exactly one matching charge. Free or still queued attempts have none. Never duplicate the annual source. |
| LC-RE03 | ldc_finance.annual_fee_edition · academic_year_id · Foreign key | E | Set applicable annual terms before assessment. Retain each approved edition. |
| LC-RE04 | ldc_finance.financial_obligation · annual_fee_edition_id · Foreign key | E | Annual assessments reference their original rate for the same year. Never apply a later change retroactively. |
| LC-RE05 | ldc_finance.payment_receipt · payer_person_id · Foreign key | E | Every receipt identifies one student independently of mutable academic numbers. Preserve only justified historical links. |
| LC-RE06 | ldc_finance.payment_receipt · recorder_actor_id · Foreign key | E | Treasurer records the actual receipt. The recorder cannot approve their own posting. |
| LC-RE07 | ldc_finance.payment_allocation · payment_receipt_id · Foreign key | E | Zero or more portions are valid. Account for residual, reserved and returned money once. Effective allocations cannot exceed actual funds. |
| LC-RE08 | ldc_finance.payment_allocation · obligation_id · Foreign key | E | Match the same student, allow installments and cap routine credit at the remaining amount due. |
| LC-RE09 | ldc_finance.payment_allocation · adjusted_allocation_id · Foreign key | E | Retain each compensating adjustment against its original portion. Permit multiple attributable adjustments within the remaining balance. No cycles, repeated credit or reuse of returns. |
| LC-RE10 | ldc_finance.payment_allocation · attributed_actor_id · Foreign key | E | Treasury preserves instructions and attribution. Require independent authority for material redistribution and fresh verification on replacements. |
| LC-RE11 | ldc_finance.payment_verification · payment_receipt_id · Foreign key | E | Verify method, amount and evidence. Retain discrepancies and repeated checks, counting eligible funds once. |
| LC-RE12 | ldc_finance.verification_allocation · payment_verification_id + payment_allocation_id · Association relation | E | The check covers actual portions of that receipt. Only positively verified effective portions count. Reverify every replacement. |
| LC-RE13 | ldc_finance.payment_verification · verifier_actor_id · Foreign key | E | At execution the human verifier must hold treasury authority. Record outcome and time. |
| LC-RE14 | ldc_finance.waiver_proposal · obligation_id · Foreign key | E | Proposals target only the remaining obligation, whether annual or event. Pending terms reduce nothing. |
| LC-RE15 | ldc_finance.waiver_proposal · proposer_actor_id · Foreign key | E | Treasurer must preserve the proposal and justification. |
| LC-RE16 | ldc_finance.waiver_decision · waiver_proposal_id · Foreign key | E | Only a final approval contributes the proposed amount. A new proposal preserves prior outcomes. |
| LC-RE17 | ldc_finance.waiver_decision · decision_actor_id · Foreign key | E | Require a current independent president. Deny self-approval across all roles. |
| LC-RE18 | ldc_finance.refund_review · obligation_id · Foreign key | E | Review the affected obligation on applicable cancellation, expiry or late receipt. Reconcile new evidence into an existing applicable case without duplication. |
| LC-RE19 | ldc_finance.refund_review · expired_reservation_id · Foreign key | E | For unsatisfied expiry with funds require one linked case. Other grounds may have none. Validate same registration and source. |
| LC-RE20 | ldc_finance.refund_reviewed_portion · refund_review_id · Foreign key | E | Use only affected received portions, including pending verification. Require treasury reconciliation. Unmatched receipts cannot bypass original allocation evidence. |
| LC-RE21 | ldc_finance.refund_reviewed_portion · original_allocation_id · Foreign key | E | Preserve exact original portion. Never duplicate returns across reviews or include unrelated dues. |
| LC-RE22 | ldc_finance.refund_decision · refund_review_id · Foreign key | E | Permit successive documented decisions. A case can await decision. Prevent repeated authorization of the same refundable amount. |
| LC-RE23 | ldc_finance.refund_decision · authorizer_actor_id · Foreign key | E | Require an independent current president for each refund ruling. Preserve maker exclusions. Block action when eligible authority is absent. |
| LC-RE24 | ldc_finance.refund_execution · refund_decision_id · Foreign key | E | An affirmative decision permits multiple partial executions within remaining authority. Pauses and overdue escalation never create execution. |
| LC-RE25 | ldc_finance.refund_execution_share · refund_execution_id + reviewed_portion_id · Association relation | E | Trace each actual payout to one or more authorized reviewed shares. Shares sum exactly to that execution. Bound cumulative returns across cases. |
| LC-RE26 | ldc_finance.refund_execution · executor_actor_id · Foreign key | E | An authorized treasury executor distinct from the refund authorizer records time and evidence. Preserve independent posting approval. |
| LC-RE27 | ldc_finance.financial_movement · receipt_source_id · Foreign key | E | One original income source per receipt-backed proposal. Rejected submissions may remain. Only one original income effect may post for a receipt. |
| LC-RE28 | ldc_finance.financial_movement · refund_execution_source_id · Foreign key | E | Each refund posting cites the executed return. Prevent repeated posting of one execution, including after resubmission. |
| LC-RE29 | ldc_finance.financial_movement · originator_actor_id · Foreign key | E | Preserve maker through role changes, resubmission and identity detachment. Approver must differ. |
| LC-RE30 | ldc_finance.financial_movement · financial_category_id · Foreign key | E | A draft may lack final classification. Require appropriate category for submission and reconcile expense distributions under Q51. |
| LC-RE31 | ldc_finance.supporting_document · financial_movement_id · Foreign key | E | Expense requires cleared private proof before submission. Income evidence follows applicable policy. A document may initially support a receipt. |
| LC-RE32 | ldc_finance.supporting_document · payment_receipt_id · Foreign key | E | When used for a payment, evidence identifies the relevant receipt. Require at least a receipt or transaction owner, consistent if both. |
| LC-RE33 | ldc_finance.supporting_document · media_asset_id · Foreign key | E | Link the reviewed asset version under private purpose, independent of general library access. Preserve protected historical proof. |
| LC-RE34 | ldc_finance.verification_document · payment_verification_id + supporting_document_id · Association relation | E | Only relevant cleared evidence is usable. A manual check with no required file still records its basis. |
| LC-RE35 | ldc_finance.posting_decision · financial_movement_id · Foreign key | E | A pending submission may have none. Decisions bind exact submitted terms. Rejection preserves evidence. Reconsideration path is provisional. |
| LC-RE36 | ldc_finance.posting_decision · approver_actor_id · Foreign key | E | Independent president only. Review current authority and all originating conflicts. |
| LC-RE37 | ldc_finance.ledger_posting · posting_decision_id · Foreign key | E | Only approval permits one posting. No duplicate original effect across approvals. An approval can precede recognition. |
| LC-RE38 | ldc_finance.financial_correction · original_posting_id · Foreign key | E | One original posting per case. Prevent duplicate reversal of an already reversed effect. |
| LC-RE39 | ldc_finance.financial_correction · reversal_movement_id · Foreign key | E | A completed reversal requires a separately authorized opposite effect. Distinguish from return of cash. |
| LC-RE40 | ldc_finance.financial_correction · replacement_movement_id · Foreign key | E | The replacement is a different reviewed effect. A pending case may have neither effect. No correction cycles. |
| LC-RE41 | ldc_finance.financial_correction · opened_by_actor_id · Foreign key | E | Treasurer records justification and links, preserving independent approval of each effect. |
| LC-RE42 | ldc_finance.category_allocation · annual_budget_id · Foreign key | E | Annual plan can precede subdivision. Each child consumes part of its parent’s allocation. |
| LC-RE43 | ldc_finance.category_allocation · financial_category_id · Foreign key | E | One financial category per category allocation within the plan. Preserve effective versions. |
| LC-RE44 | ldc_finance.event_allocation · category_allocation_id · Foreign key | E | Each event allocation has one category parent. Never increase the annual plan by adding child limits. |
| LC-RE45 | ldc_finance.event_allocation · event_id · Foreign key | E | Several category allocations may fund the same event concurrently. Every event allocation retains one category parent. |
| LC-RE46 | ldc_finance.expense_distribution · movement_id · Foreign key | E | A controlled expense can have multiple authorized shares totaling exactly its amount. Preserve the approved breakdown and recheck material changes. |
| LC-RE47 | ldc_finance.expense_distribution · category_allocation_id · Foreign key | E | One category per share. Propagate the same amount to annual controls once. |
| LC-RE48 | ldc_finance.expense_distribution · event_allocation_id · Foreign key | E | An event share must match the category parent. Category-only shares need no event. Check all affected limits. |
| LC-RE49 | ldc_finance.financial_commitment · expense_distribution_id · Foreign key | E | Reserve the qualifying share on submission after clearance. Release on rejection or withdrawal and convert once at posting without overlapping spend. |
| LC-RE50 | ldc_finance.budget_revision · annual_budget_id · Foreign key | E | Every plan starts with a limit edition. One scope only per revision. Keep superseded editions. |
| LC-RE51 | ldc_finance.budget_revision · category_allocation_id · Foreign key | E | Each allocation starts with a category limit. Do not count subsequent edits as additional amounts. |
| LC-RE52 | ldc_finance.budget_revision · event_allocation_id · Foreign key | E | Each event allocation starts with a limit. Earlier editions remain evidence, never simultaneous additive limits. |
| LC-RE53 | ldc_finance.budget_revision · recorder_actor_id · Foreign key | E | Preserve authority and attribution of the edition. A revision cannot stand in for an overrun decision. |
| LC-RE54 | ldc_finance.overrun_request · budget_revision_id · Foreign key | E | Tie the request to the exact applicable revision and excess. Re-evaluate changed terms. |
| LC-RE55 | ldc_finance.overrun_request · financial_movement_id · Foreign key | E | Request concerns a specific planned or submitted expense. Independent checks may be needed for each exceeded scope. |
| LC-RE56 | ldc_finance.overrun_request · requester_actor_id · Foreign key | E | Preserve applicant identity for separation of duties. |
| LC-RE57 | ldc_finance.overrun_decision · overrun_request_id · Foreign key | E | A pending or refused request grants no excess. Only the covered amount and terms qualify. |
| LC-RE58 | ldc_finance.overrun_decision · approver_actor_id · Foreign key | E | Only an independent president can permit excess. Separate this ruling from posting approval. |
| LC-RE59 | ldc_finance.statement_posting · financial_statement_id + ledger_posting_id · Association relation | E | Select distinct official postings at cutoff by posting period, including corrections in their own periods. Keep economic dates separate and preserve issued scope. |
| LC-RE60 | ldc_finance.report_export · financial_statement_id · Foreign key | E | Several exports may use the same as-of statement. Retain each authorized request outcome. |
| LC-RE61 | ldc_finance.report_export · requester_actor_id · Foreign key | E | Verify scope again before access even after a successful export. |
| LC-RE62 | ldc_finance.report_export · artifact_asset_id · Foreign key | E | Generated files use private media policies. A pending, failed or streamed output may leave no retained asset. |
| LC-RE63 | ldc_finance.statement_public_summary · financial_statement_id + content_release_id · Association relation | E | Optional aggregate release only if enabled and separately reviewed. Never expose evidence or raw private totals. Grouping provisional. |
| LC-RE64 | ldc_finance.receipt_reconciliation · payment_receipt_id · Foreign key | E | Scope the reviewed amount to this actual receipt, even with zero allocated portions. Repeated findings never create money. |
| LC-RE65 | ldc_finance.reconciliation_allocation · receipt_reconciliation_id + payment_allocation_id · Association relation | E | Match the original receipt, debtor and correction chain. No portion is invented for a residual without a charge. |
| LC-RE66 | ldc_finance.receipt_reconciliation · reconciler_actor_id · Foreign key | E | Record the treasury reviewer and instructions. Require documented instructions before redistribution. |
| LC-RE67 | ldc_finance.receipt_reconciliation · redistribution_authorizer_id · Foreign key | E | Material redistribution requires independent authorization before applying any change. No authority for unmatched payouts follows. |
| LC-RE68 | ldc_finance.distribution_budget_revision · expense_distribution_id + budget_revision_id · Association relation | E | Preserve each applicable annual, category and event revision for the approved distribution. Recheck changes before consumption. |
| LC-RE69 | ldc_finance.refund_authorized_share · refund_decision_id + reviewed_portion_id · Association relation | E | Each positive decision authorizes specific examined shares in its own review. Refusals grant nothing. Revisions cannot duplicate prior authority. |
| LC-RE70 | ldc_shared.audit_event · refund_review_id · Foreign key | E | Preserve treasury reconciliation, evidence, pauses, review dates, resumptions and escalations. Identify the actor and affected case for each step. |
| LC-RS01 | ldc_shared.historical_actor · person_id · Foreign key | S | Where justified retain a protected minimal human link. Services have none. Detachment confers no login rights. Exact surviving fields require qualified confirmation. |
| LC-RS02 | ldc_shared.audit_event · historical_actor_id · Foreign key | S | Require attribution for known administrative and service actions. Unknown rejected attempts may lack an identified actor. |
| LC-RS03 | ldc_shared.privacy_request · account_identity_id · Foreign key | S | Verify the requester and record the account while needed for deletion. Preserve justified case continuity after detachment. No restored access. |
| LC-RS04 | ldc_shared.privacy_request · media_subject_id · Foreign key | S | Where a person requests photo removal, verify the subject or representation. No account required. |
| LC-RS05 | ldc_shared.privacy_request_asset · privacy_request_id + media_asset_id · Association relation | S | Removal requires media in scope once identified. A case may cover multiple uses. No deletion by mere reference. |
| LC-RS06 | ldc_shared.privacy_disposition · privacy_request_id · Foreign key | S | Each request can require several scoped actions. A routine scheduled disposition may have no individual request. Require evidence per affected class before closing a request. |
| LC-RS07 | ldc_shared.privacy_disposition · decider_actor_id · Foreign key | S | Retain authorized disposition actor. Minimize direct identifiers. |
| LC-RS08 | ldc_shared.disposition_posting · privacy_disposition_id + ledger_posting_id · Association relation | S | When necessary document the justified posting history retained for this disposition. Exact granularity provisional. |
| LC-RS09 | ldc_shared.disposition_mandate · privacy_disposition_id + presidential_mandate_id · Association relation | S | Where justified keep governance and term continuity after access ends. Exact granularity provisional. |
| LC-RS10 | ldc_shared.disposition_audit · privacy_disposition_id + audit_event_id · Association relation | S | Retain justified administrative and decision evidence only. Exact scope and exceptions require review. |
| LC-RS11 | ldc_shared.privacy_disposition · retention_policy_edition_id · Foreign key | S | The purpose, category, trigger and affected copies must match the justified policy edition. |
| LC-RS12 | ldc_shared.retention_hold · privacy_disposition_id · Foreign key | S | Only this justified scope is deferred. Reassess disposition on review or release of each applicable hold. |
| LC-RS13 | ldc_shared.retention_hold · authorizer_actor_id · Foreign key | S | Require documented authority, grounds and a review condition for each exception. |

## Foreign key supporting indexes

Referenced keys are already indexed by key enforcement. Verify lookup and deletion/recovery planning from the referencing direction separately, using the [index plan](index_and_query_plan.md). Where regulatory survival or identity detachment is provisional, preserve typed references and require authorized dispositions without blanket cascading changes.


## Explicit row checks

| Constraint | Table | Columns | Invariant |
| --- | --- | --- | --- |
| ck_a02_binding | ldc_identity.account_identity | provider_namespace external_subject | Both present or both absent. Active binding needs verified Auth evidence. |
| ck_a04_interval | ldc_identity.academic_identifier_assignment | valid_from valid_until | End is absent or strictly after start. Actual assignment overlap uses guarded transaction. |
| ck_a16_interval | ldc_identity.presidential_mandate | term_start term_end actual_end | Term end after start and an actual end, if present, within its lawful effective bound. Validate exceptions in TX-03. |
| ck_e01_origin | ldc_finance.financial_obligation | annual_membership_id event_registration_id annual_fee_edition_id | Exactly one source, with annual fee required for membership branch and absent on event branch. |
| ck_e21_scope | ldc_finance.budget_revision | annual_budget_id category_allocation_id event_allocation_id | Exactly one scope target. |
| ck_e26_period | ldc_finance.financial_statement | recognition_period_start next_recognition_period_start | Inclusive start and exclusive next start with start earlier. |
| ck_e29_amount | ldc_finance.receipt_fund_hold | amount | Positive exact DZD. Cross-hold conservation uses TX-09. |
| ck_re25_amount | ldc_finance.refund_execution_share | returned_share | Strictly positive exact DZD. |
| ck_re69_amount | ldc_finance.refund_authorized_share | authorized_share | Strictly positive exact DZD. |

## Enforcement responsibility and proposed executable object inventory

PK, FK, NOT NULL, UNIQUE and CHECK apply to the listed structural scopes. A partial unique index can enforce complete optional operands when the approved predicate is local. For composite temporal equality plus range overlaps, an exclusion constraint is optional after validating exact normalized scope and provider compatibility. Transactional commands coordinate cross-row conservation, lifecycle histories, eligibility and same-owner joins. FastAPI checks current actor, assurance and authorization. Jobs handle expiration, notifications and reconciliation with idempotent repeats. External evidence guards activation. The five provisional branches remain gated.

**Required custom database functions: zero. Required triggers: zero.** Consider one optional pure half-even helper upon confirmed calculation policy and two optional immutability guards for posted effects or pinned released records if command isolation needs defense in depth. Record candidate trigger timing and actor behavior in Task 006 before selection. Ordinary CHECKs cannot replace locks, actor checks, source review or historical protection. No executable trigger, function or policy is defined here.
