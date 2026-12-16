-- LDC Task 006B · foreign keys
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

ALTER TABLE ldc_identity.account_identity ADD CONSTRAINT fk_a02_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.student_identity ADD CONSTRAINT fk_a03_1 FOREIGN KEY (declared_study_level_id) REFERENCES ldc_identity.study_level_edition (study_level_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.student_identity ADD CONSTRAINT fk_a03_2 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.academic_identifier_assignment ADD CONSTRAINT fk_a04_1 FOREIGN KEY (identifier_rule_edition_id) REFERENCES ldc_identity.identifier_rule_edition (identifier_rule_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.academic_identifier_assignment ADD CONSTRAINT fk_a04_2 FOREIGN KEY (student_identity_id) REFERENCES ldc_identity.student_identity (student_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.academic_identifier_assignment ADD CONSTRAINT fk_a04_3 FOREIGN KEY (authorized_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_request ADD CONSTRAINT fk_a05_1 FOREIGN KEY (review_policy_edition_id) REFERENCES ldc_identity.review_policy_edition (review_policy_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_request ADD CONSTRAINT fk_a05_2 FOREIGN KEY (student_identity_id) REFERENCES ldc_identity.student_identity (student_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_request ADD CONSTRAINT fk_a05_3 FOREIGN KEY (program_edition_id) REFERENCES ldc_identity.academic_program_edition (academic_program_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_request ADD CONSTRAINT fk_a05_4 FOREIGN KEY (study_level_edition_id) REFERENCES ldc_identity.study_level_edition (study_level_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_decision ADD CONSTRAINT fk_a06_1 FOREIGN KEY (verification_request_id) REFERENCES ldc_identity.verification_request (verification_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_decision ADD CONSTRAINT fk_a06_2 FOREIGN KEY (reviewer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_identity ADD CONSTRAINT fk_a09_1 FOREIGN KEY (student_identity_id) REFERENCES ldc_identity.student_identity (student_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_1 FOREIGN KEY (review_policy_edition_id) REFERENCES ldc_identity.review_policy_edition (review_policy_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_2 FOREIGN KEY (student_identity_id) REFERENCES ldc_identity.student_identity (student_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_3 FOREIGN KEY (academic_year_id) REFERENCES ldc_identity.academic_year (academic_year_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_4 FOREIGN KEY (renewing_membership_id) REFERENCES ldc_identity.membership_identity (membership_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_5 FOREIGN KEY (program_edition_id) REFERENCES ldc_identity.academic_program_edition (academic_program_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_request ADD CONSTRAINT fk_a10_6 FOREIGN KEY (study_level_edition_id) REFERENCES ldc_identity.study_level_edition (study_level_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_decision ADD CONSTRAINT fk_a11_1 FOREIGN KEY (membership_request_id) REFERENCES ldc_identity.membership_request (membership_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.membership_decision ADD CONSTRAINT fk_a11_2 FOREIGN KEY (reviewer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.annual_membership ADD CONSTRAINT fk_a12_1 FOREIGN KEY (membership_decision_id) REFERENCES ldc_identity.membership_decision (membership_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.annual_membership ADD CONSTRAINT fk_a12_2 FOREIGN KEY (membership_identity_id) REFERENCES ldc_identity.membership_identity (membership_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.role_grant ADD CONSTRAINT fk_a15_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.role_grant ADD CONSTRAINT fk_a15_2 FOREIGN KEY (role_id) REFERENCES ldc_identity.role (role_designation) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.role_grant ADD CONSTRAINT fk_a15_3 FOREIGN KEY (grantor_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.presidential_mandate ADD CONSTRAINT fk_a16_1 FOREIGN KEY (role_grant_id) REFERENCES ldc_identity.role_grant (role_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.presidential_mandate ADD CONSTRAINT fk_a16_2 FOREIGN KEY (installed_by_request_id) REFERENCES ldc_identity.succession_request (succession_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.succession_request ADD CONSTRAINT fk_a17_1 FOREIGN KEY (outgoing_mandate_id) REFERENCES ldc_identity.presidential_mandate (presidential_mandate_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.succession_request ADD CONSTRAINT fk_a17_2 FOREIGN KEY (nominee_membership_id) REFERENCES ldc_identity.membership_identity (membership_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.succession_response ADD CONSTRAINT fk_a18_1 FOREIGN KEY (succession_request_id) REFERENCES ldc_identity.succession_request (succession_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.succession_response ADD CONSTRAINT fk_a18_2 FOREIGN KEY (responder_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.club_configuration_edition ADD CONSTRAINT fk_a19_1 FOREIGN KEY (issuer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.calendar_interval ADD CONSTRAINT fk_a20_1 FOREIGN KEY (academic_year_id) REFERENCES ldc_identity.academic_year (academic_year_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event ADD CONSTRAINT fk_b01_1 FOREIGN KEY (event_category_id) REFERENCES ldc_event.event_category (event_category_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event ADD CONSTRAINT fk_b01_2 FOREIGN KEY (cover_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event ADD CONSTRAINT fk_b01_3 FOREIGN KEY (publisher_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event ADD CONSTRAINT fk_b01_4 FOREIGN KEY (cancellation_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_translation ADD CONSTRAINT fk_b03_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_schedule ADD CONSTRAINT fk_b04_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.itinerary_item ADD CONSTRAINT fk_b05_1 FOREIGN KEY (event_schedule_id) REFERENCES ldc_event.event_schedule (event_schedule_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.admission_policy ADD CONSTRAINT fk_b06_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_requirement ADD CONSTRAINT fk_b07_1 FOREIGN KEY (admission_policy_id) REFERENCES ldc_event.admission_policy (admission_policy_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_2 FOREIGN KEY (admission_policy_id) REFERENCES ldc_event.admission_policy (admission_policy_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_3 FOREIGN KEY (event_schedule_id) REFERENCES ldc_event.event_schedule (event_schedule_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_4 FOREIGN KEY (student_identity_id) REFERENCES ldc_identity.student_identity (student_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_5 FOREIGN KEY (annual_membership_id) REFERENCES ldc_identity.annual_membership (annual_membership_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_registration ADD CONSTRAINT fk_b08_6 FOREIGN KEY (cancellation_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.seat_reservation ADD CONSTRAINT fk_b09_1 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.seat_reservation ADD CONSTRAINT fk_b09_2 FOREIGN KEY (promoted_waitlist_entry_id) REFERENCES ldc_event.waitlist_entry (waitlist_entry_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.waitlist_entry ADD CONSTRAINT fk_b10_1 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.ticket ADD CONSTRAINT fk_b11_1 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.attendance_record ADD CONSTRAINT fk_b12_1 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.attendance_record ADD CONSTRAINT fk_b12_2 FOREIGN KEY (redeemed_ticket_id) REFERENCES ldc_event.ticket (ticket_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.attendance_record ADD CONSTRAINT fk_b12_3 FOREIGN KEY (observer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.attendance_correction ADD CONSTRAINT fk_b13_1 FOREIGN KEY (attendance_record_id) REFERENCES ldc_event.attendance_record (attendance_record_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.attendance_correction ADD CONSTRAINT fk_b13_2 FOREIGN KEY (correcting_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_feedback ADD CONSTRAINT fk_b14_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_certificate ADD CONSTRAINT fk_b15_1 FOREIGN KEY (attendance_record_id) REFERENCES ldc_event.attendance_record (attendance_record_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_certificate ADD CONSTRAINT fk_b15_2 FOREIGN KEY (rendition_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_certificate ADD CONSTRAINT fk_b15_3 FOREIGN KEY (replaced_certificate_id) REFERENCES ldc_event.event_certificate (event_certificate_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.feedback_eligibility_use ADD CONSTRAINT fk_b16_1 FOREIGN KEY (attendance_record_id) REFERENCES ldc_event.attendance_record (attendance_record_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_edition ADD CONSTRAINT fk_c02_1 FOREIGN KEY (announcement_id) REFERENCES ldc_comms.announcement (announcement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_edition ADD CONSTRAINT fk_c02_2 FOREIGN KEY (published_by_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_translation ADD CONSTRAINT fk_c03_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.audience_criterion ADD CONSTRAINT fk_c04_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_snapshot ADD CONSTRAINT fk_c05_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_snapshot ADD CONSTRAINT fk_c05_2 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_read ADD CONSTRAINT fk_c06_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_read ADD CONSTRAINT fk_c06_2 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_1 FOREIGN KEY (recipient_snapshot_id) REFERENCES ldc_comms.recipient_snapshot (recipient_snapshot_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_2 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_3 FOREIGN KEY (template_edition_id) REFERENCES ldc_comms.notification_template_edition (notification_template_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_4 FOREIGN KEY (reminder_occurrence_id) REFERENCES ldc_comms.reminder_occurrence (reminder_occurrence_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_5 FOREIGN KEY (verification_decision_id) REFERENCES ldc_identity.verification_decision (verification_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_6 FOREIGN KEY (membership_decision_id) REFERENCES ldc_identity.membership_decision (membership_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_7 FOREIGN KEY (payment_verification_id) REFERENCES ldc_finance.payment_verification (payment_verification_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_8 FOREIGN KEY (waiver_decision_id) REFERENCES ldc_finance.waiver_decision (waiver_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_9 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_10 FOREIGN KEY (seat_reservation_id) REFERENCES ldc_event.seat_reservation (seat_reservation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_11 FOREIGN KEY (waitlist_entry_id) REFERENCES ldc_event.waitlist_entry (waitlist_entry_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification ADD CONSTRAINT fk_c07_12 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification_preference ADD CONSTRAINT fk_c08_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification_preference ADD CONSTRAINT fk_c08_2 FOREIGN KEY (template_edition_id) REFERENCES ldc_comms.notification_template_edition (notification_template_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.notification_delivery ADD CONSTRAINT fk_c10_1 FOREIGN KEY (notification_id) REFERENCES ldc_comms.notification (notification_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.reminder_rule ADD CONSTRAINT fk_c11_1 FOREIGN KEY (event_schedule_id) REFERENCES ldc_event.event_schedule (event_schedule_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.reminder_occurrence ADD CONSTRAINT fk_c12_1 FOREIGN KEY (reminder_rule_id) REFERENCES ldc_comms.reminder_rule (reminder_rule_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.reminder_occurrence ADD CONSTRAINT fk_c12_2 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.correspondence_item ADD CONSTRAINT fk_c14_1 FOREIGN KEY (conversation_id) REFERENCES ldc_comms.contact_conversation (contact_conversation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.correspondence_item ADD CONSTRAINT fk_c14_2 FOREIGN KEY (handler_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.staff_read_progress ADD CONSTRAINT fk_c15_1 FOREIGN KEY (conversation_id) REFERENCES ldc_comms.contact_conversation (contact_conversation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.staff_read_progress ADD CONSTRAINT fk_c15_2 FOREIGN KEY (reader_person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.staff_read_progress ADD CONSTRAINT fk_c15_3 FOREIGN KEY (last_read_item_id) REFERENCES ldc_comms.correspondence_item (correspondence_item_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.correspondence_attempt ADD CONSTRAINT fk_c16_1 FOREIGN KEY (correspondence_item_id) REFERENCES ldc_comms.correspondence_item (correspondence_item_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.correspondence_attempt ADD CONSTRAINT fk_c16_2 FOREIGN KEY (staff_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_item ADD CONSTRAINT fk_d01_1 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_item ADD CONSTRAINT fk_d01_2 FOREIGN KEY (partner_id) REFERENCES ldc_content.partner (partner_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_locale ADD CONSTRAINT fk_d02_1 FOREIGN KEY (content_item_id) REFERENCES ldc_content.content_item (content_item_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_revision ADD CONSTRAINT fk_d03_1 FOREIGN KEY (content_locale_id) REFERENCES ldc_content.content_revision (content_revision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_revision ADD CONSTRAINT fk_d03_2 FOREIGN KEY (restored_from_revision_id) REFERENCES ldc_content.content_revision (content_revision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_revision ADD CONSTRAINT fk_d03_3 FOREIGN KEY (editor_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_release ADD CONSTRAINT fk_d05_1 FOREIGN KEY (content_item_id) REFERENCES ldc_content.content_item (content_item_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.content_release ADD CONSTRAINT fk_d05_2 FOREIGN KEY (publisher_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.album_placement ADD CONSTRAINT fk_d06_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.album_placement ADD CONSTRAINT fk_d06_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.media_asset ADD CONSTRAINT fk_d07_1 FOREIGN KEY (source_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.media_asset ADD CONSTRAINT fk_d07_2 FOREIGN KEY (supplier_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.media_subject ADD CONSTRAINT fk_d08_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.depiction ADD CONSTRAINT fk_d09_1 FOREIGN KEY (media_subject_id) REFERENCES ldc_content.media_subject (media_subject_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.depiction ADD CONSTRAINT fk_d09_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_grant ADD CONSTRAINT fk_d10_1 FOREIGN KEY (media_subject_id) REFERENCES ldc_content.media_subject (media_subject_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_withdrawal ADD CONSTRAINT fk_d11_1 FOREIGN KEY (consent_grant_id) REFERENCES ldc_content.consent_grant (consent_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_1 FOREIGN KEY (consent_withdrawal_id) REFERENCES ldc_content.consent_withdrawal (consent_withdrawal_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_2 FOREIGN KEY (reviewed_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_3 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_4 FOREIGN KEY (replacement_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_5 FOREIGN KEY (reviewer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.publication_review ADD CONSTRAINT fk_d12_6 FOREIGN KEY (privacy_request_id) REFERENCES ldc_shared.privacy_request (privacy_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.sponsorship ADD CONSTRAINT fk_d14_1 FOREIGN KEY (partner_id) REFERENCES ldc_content.partner (partner_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_obligation ADD CONSTRAINT fk_e01_1 FOREIGN KEY (annual_membership_id) REFERENCES ldc_identity.annual_membership (annual_membership_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_obligation ADD CONSTRAINT fk_e01_2 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_obligation ADD CONSTRAINT fk_e01_3 FOREIGN KEY (annual_fee_edition_id) REFERENCES ldc_finance.annual_fee_edition (annual_fee_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.annual_fee_edition ADD CONSTRAINT fk_e02_1 FOREIGN KEY (academic_year_id) REFERENCES ldc_identity.academic_year (academic_year_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_receipt ADD CONSTRAINT fk_e03_1 FOREIGN KEY (payer_person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_receipt ADD CONSTRAINT fk_e03_2 FOREIGN KEY (recorder_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT fk_e04_1 FOREIGN KEY (payment_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT fk_e04_2 FOREIGN KEY (obligation_id) REFERENCES ldc_finance.financial_obligation (financial_obligation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT fk_e04_3 FOREIGN KEY (adjusted_allocation_id) REFERENCES ldc_finance.payment_allocation (payment_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_allocation ADD CONSTRAINT fk_e04_4 FOREIGN KEY (attributed_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_verification ADD CONSTRAINT fk_e05_1 FOREIGN KEY (payment_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.payment_verification ADD CONSTRAINT fk_e05_2 FOREIGN KEY (verifier_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.waiver_proposal ADD CONSTRAINT fk_e06_1 FOREIGN KEY (obligation_id) REFERENCES ldc_finance.financial_obligation (financial_obligation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.waiver_proposal ADD CONSTRAINT fk_e06_2 FOREIGN KEY (proposer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.waiver_decision ADD CONSTRAINT fk_e07_1 FOREIGN KEY (waiver_proposal_id) REFERENCES ldc_finance.waiver_proposal (waiver_proposal_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.waiver_decision ADD CONSTRAINT fk_e07_2 FOREIGN KEY (decision_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review ADD CONSTRAINT fk_e08_1 FOREIGN KEY (obligation_id) REFERENCES ldc_finance.financial_obligation (financial_obligation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review ADD CONSTRAINT fk_e08_2 FOREIGN KEY (expired_reservation_id) REFERENCES ldc_event.seat_reservation (seat_reservation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_reviewed_portion ADD CONSTRAINT fk_e09_1 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_reviewed_portion ADD CONSTRAINT fk_e09_2 FOREIGN KEY (original_allocation_id) REFERENCES ldc_finance.payment_allocation (payment_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_decision ADD CONSTRAINT fk_e10_1 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_decision ADD CONSTRAINT fk_e10_2 FOREIGN KEY (authorizer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_execution ADD CONSTRAINT fk_e11_1 FOREIGN KEY (refund_decision_id) REFERENCES ldc_finance.refund_decision (refund_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_execution ADD CONSTRAINT fk_e11_2 FOREIGN KEY (executor_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT fk_e12_1 FOREIGN KEY (receipt_source_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT fk_e12_2 FOREIGN KEY (refund_execution_source_id) REFERENCES ldc_finance.refund_execution (refund_execution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT fk_e12_3 FOREIGN KEY (originator_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT fk_e12_4 FOREIGN KEY (financial_category_id) REFERENCES ldc_finance.financial_category (financial_category_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.supporting_document ADD CONSTRAINT fk_e14_1 FOREIGN KEY (financial_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.supporting_document ADD CONSTRAINT fk_e14_2 FOREIGN KEY (payment_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.supporting_document ADD CONSTRAINT fk_e14_3 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.posting_decision ADD CONSTRAINT fk_e15_1 FOREIGN KEY (financial_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.posting_decision ADD CONSTRAINT fk_e15_2 FOREIGN KEY (approver_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.ledger_posting ADD CONSTRAINT fk_e16_1 FOREIGN KEY (posting_decision_id) REFERENCES ldc_finance.posting_decision (posting_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_correction ADD CONSTRAINT fk_e17_1 FOREIGN KEY (original_posting_id) REFERENCES ldc_finance.ledger_posting (ledger_posting_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_correction ADD CONSTRAINT fk_e17_2 FOREIGN KEY (reversal_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_correction ADD CONSTRAINT fk_e17_3 FOREIGN KEY (replacement_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_correction ADD CONSTRAINT fk_e17_4 FOREIGN KEY (opened_by_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.category_allocation ADD CONSTRAINT fk_e19_1 FOREIGN KEY (annual_budget_id) REFERENCES ldc_finance.annual_budget (annual_budget_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.category_allocation ADD CONSTRAINT fk_e19_2 FOREIGN KEY (financial_category_id) REFERENCES ldc_finance.financial_category (financial_category_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.event_allocation ADD CONSTRAINT fk_e20_1 FOREIGN KEY (category_allocation_id) REFERENCES ldc_finance.category_allocation (category_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.event_allocation ADD CONSTRAINT fk_e20_2 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT fk_e21_1 FOREIGN KEY (annual_budget_id) REFERENCES ldc_finance.annual_budget (annual_budget_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT fk_e21_2 FOREIGN KEY (category_allocation_id) REFERENCES ldc_finance.category_allocation (category_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT fk_e21_3 FOREIGN KEY (event_allocation_id) REFERENCES ldc_finance.event_allocation (event_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.budget_revision ADD CONSTRAINT fk_e21_4 FOREIGN KEY (recorder_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_commitment ADD CONSTRAINT fk_e22_1 FOREIGN KEY (expense_distribution_id) REFERENCES ldc_finance.expense_distribution (expense_distribution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.expense_distribution ADD CONSTRAINT fk_e23_1 FOREIGN KEY (movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.expense_distribution ADD CONSTRAINT fk_e23_2 FOREIGN KEY (category_allocation_id) REFERENCES ldc_finance.category_allocation (category_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.expense_distribution ADD CONSTRAINT fk_e23_3 FOREIGN KEY (event_allocation_id) REFERENCES ldc_finance.event_allocation (event_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.overrun_request ADD CONSTRAINT fk_e24_1 FOREIGN KEY (budget_revision_id) REFERENCES ldc_finance.budget_revision (budget_revision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.overrun_request ADD CONSTRAINT fk_e24_2 FOREIGN KEY (financial_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.overrun_request ADD CONSTRAINT fk_e24_3 FOREIGN KEY (requester_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.overrun_decision ADD CONSTRAINT fk_e25_1 FOREIGN KEY (overrun_request_id) REFERENCES ldc_finance.overrun_request (overrun_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.overrun_decision ADD CONSTRAINT fk_e25_2 FOREIGN KEY (approver_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.report_export ADD CONSTRAINT fk_e27_1 FOREIGN KEY (financial_statement_id) REFERENCES ldc_finance.financial_statement (financial_statement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.report_export ADD CONSTRAINT fk_e27_2 FOREIGN KEY (requester_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.report_export ADD CONSTRAINT fk_e27_3 FOREIGN KEY (artifact_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_reconciliation ADD CONSTRAINT fk_e28_1 FOREIGN KEY (payment_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_reconciliation ADD CONSTRAINT fk_e28_2 FOREIGN KEY (reconciler_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_reconciliation ADD CONSTRAINT fk_e28_3 FOREIGN KEY (redistribution_authorizer_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.historical_actor ADD CONSTRAINT fk_s01_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.audit_event ADD CONSTRAINT fk_s02_1 FOREIGN KEY (historical_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.audit_event ADD CONSTRAINT fk_s02_2 FOREIGN KEY (succession_request_id) REFERENCES ldc_identity.succession_request (succession_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.audit_event ADD CONSTRAINT fk_s02_3 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_request ADD CONSTRAINT fk_s03_1 FOREIGN KEY (account_identity_id) REFERENCES ldc_identity.account_identity (account_identity_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_request ADD CONSTRAINT fk_s03_2 FOREIGN KEY (media_subject_id) REFERENCES ldc_content.media_subject (media_subject_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_disposition ADD CONSTRAINT fk_s04_1 FOREIGN KEY (privacy_request_id) REFERENCES ldc_shared.privacy_request (privacy_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_disposition ADD CONSTRAINT fk_s04_2 FOREIGN KEY (decider_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_disposition ADD CONSTRAINT fk_s04_3 FOREIGN KEY (retention_policy_edition_id) REFERENCES ldc_shared.retention_policy_edition (retention_policy_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.retention_hold ADD CONSTRAINT fk_s07_1 FOREIGN KEY (privacy_disposition_id) REFERENCES ldc_shared.privacy_disposition (privacy_disposition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.retention_hold ADD CONSTRAINT fk_s07_2 FOREIGN KEY (authorizer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.mandate_authority_event ADD CONSTRAINT fk_a24_1 FOREIGN KEY (mandate_id) REFERENCES ldc_identity.presidential_mandate (presidential_mandate_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.mandate_authority_event ADD CONSTRAINT fk_a24_2 FOREIGN KEY (succession_request_id) REFERENCES ldc_identity.succession_request (succession_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.mandate_authority_event ADD CONSTRAINT fk_a24_3 FOREIGN KEY (audit_event_id) REFERENCES ldc_shared.audit_event (audit_event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.mandate_authority_event ADD CONSTRAINT fk_a24_4 FOREIGN KEY (approver_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_publication ADD CONSTRAINT fk_b17_1 FOREIGN KEY (event_schedule_id) REFERENCES ldc_event.event_schedule (event_schedule_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_publication ADD CONSTRAINT fk_b17_2 FOREIGN KEY (admission_policy_id) REFERENCES ldc_event.admission_policy (admission_policy_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_publication ADD CONSTRAINT fk_b17_3 FOREIGN KEY (publisher_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_publication_wording ADD CONSTRAINT fk_b18_1 FOREIGN KEY (event_publication_id) REFERENCES ldc_event.event_publication (event_publication_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.event_publication_wording ADD CONSTRAINT fk_b18_2 FOREIGN KEY (event_translation_id) REFERENCES ldc_event.event_translation (event_translation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.album_access_grant ADD CONSTRAINT fk_d15_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.album_access_grant ADD CONSTRAINT fk_d15_2 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.album_access_grant ADD CONSTRAINT fk_d15_3 FOREIGN KEY (issuer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_fund_hold ADD CONSTRAINT fk_e29_1 FOREIGN KEY (reconciliation_id) REFERENCES ldc_finance.receipt_reconciliation (receipt_reconciliation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_fund_hold ADD CONSTRAINT fk_e29_2 FOREIGN KEY (payment_allocation_id) REFERENCES ldc_finance.payment_allocation (payment_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_fund_hold ADD CONSTRAINT fk_e29_3 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_schedule_approval ADD CONSTRAINT fk_d16_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_schedule_approval ADD CONSTRAINT fk_d16_2 FOREIGN KEY (approver_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_schedule_approval ADD CONSTRAINT fk_c17_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_schedule_approval ADD CONSTRAINT fk_c17_2 FOREIGN KEY (approver_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.certificate_status_event ADD CONSTRAINT fk_b19_1 FOREIGN KEY (event_certificate_id) REFERENCES ldc_event.event_certificate (event_certificate_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.certificate_status_event ADD CONSTRAINT fk_b19_2 FOREIGN KEY (attendance_correction_id) REFERENCES ldc_event.attendance_correction (attendance_correction_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_event.certificate_status_event ADD CONSTRAINT fk_b19_3 FOREIGN KEY (decider_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.posting_budget_use ADD CONSTRAINT fk_e30_1 FOREIGN KEY (ledger_posting_id) REFERENCES ldc_finance.ledger_posting (ledger_posting_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.posting_budget_use ADD CONSTRAINT fk_e30_2 FOREIGN KEY (expense_distribution_id) REFERENCES ldc_finance.expense_distribution (expense_distribution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review_origin ADD CONSTRAINT fk_e31_1 FOREIGN KEY (refund_review_id) REFERENCES ldc_finance.refund_review (refund_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review_origin ADD CONSTRAINT fk_e31_2 FOREIGN KEY (cancelled_event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review_origin ADD CONSTRAINT fk_e31_3 FOREIGN KEY (cancelled_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_review_origin ADD CONSTRAINT fk_e31_4 FOREIGN KEY (late_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_assignment ADD CONSTRAINT fk_ra09_1 FOREIGN KEY (verification_request_id) REFERENCES ldc_identity.verification_request (verification_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.verification_assignment ADD CONSTRAINT fk_ra09_2 FOREIGN KEY (academic_identifier_assignment_id) REFERENCES ldc_identity.academic_identifier_assignment (academic_identifier_assignment_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.role_permission ADD CONSTRAINT fk_ra24_1 FOREIGN KEY (role_designation) REFERENCES ldc_identity.role (role_designation) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.role_permission ADD CONSTRAINT fk_ra24_2 FOREIGN KEY (permission_designation) REFERENCES ldc_identity.permission (permission_designation) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.audience_role ADD CONSTRAINT fk_rc05_1 FOREIGN KEY (audience_criterion_id) REFERENCES ldc_comms.audience_criterion (audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.audience_role ADD CONSTRAINT fk_rc05_2 FOREIGN KEY (role_id) REFERENCES ldc_identity.role (role_designation) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.audience_event ADD CONSTRAINT fk_rc06_1 FOREIGN KEY (audience_criterion_id) REFERENCES ldc_comms.audience_criterion (audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.audience_event ADD CONSTRAINT fk_rc06_2 FOREIGN KEY (event_id) REFERENCES ldc_event.event (event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_attachment ADD CONSTRAINT fk_rc07_1 FOREIGN KEY (announcement_edition_id) REFERENCES ldc_comms.announcement_edition (announcement_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.announcement_attachment ADD CONSTRAINT fk_rc07_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_match ADD CONSTRAINT fk_rc11_1 FOREIGN KEY (recipient_snapshot_id) REFERENCES ldc_comms.recipient_snapshot (recipient_snapshot_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_match ADD CONSTRAINT fk_rc11_2 FOREIGN KEY (audience_criterion_id) REFERENCES ldc_comms.audience_criterion (audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_role_match ADD CONSTRAINT fk_rc12_1 FOREIGN KEY (recipient_snapshot_id) REFERENCES ldc_comms.recipient_snapshot (recipient_snapshot_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_role_match ADD CONSTRAINT fk_rc12_2 FOREIGN KEY (role_grant_id) REFERENCES ldc_identity.role_grant (role_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_role_match ADD CONSTRAINT fk_rc12_3 FOREIGN KEY (audience_criterion_id) REFERENCES ldc_comms.audience_criterion (audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_role_match ADD CONSTRAINT fk_rc12_4 FOREIGN KEY (recipient_snapshot_id, audience_criterion_id) REFERENCES ldc_comms.recipient_match (recipient_snapshot_id, audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_event_match ADD CONSTRAINT fk_rc13_1 FOREIGN KEY (recipient_snapshot_id) REFERENCES ldc_comms.recipient_snapshot (recipient_snapshot_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_event_match ADD CONSTRAINT fk_rc13_2 FOREIGN KEY (event_registration_id) REFERENCES ldc_event.event_registration (event_registration_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_event_match ADD CONSTRAINT fk_rc13_3 FOREIGN KEY (audience_criterion_id) REFERENCES ldc_comms.audience_criterion (audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_comms.recipient_event_match ADD CONSTRAINT fk_rc13_4 FOREIGN KEY (recipient_snapshot_id, audience_criterion_id) REFERENCES ldc_comms.recipient_match (recipient_snapshot_id, audience_criterion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_wording ADD CONSTRAINT fk_rd09_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_wording ADD CONSTRAINT fk_rd09_2 FOREIGN KEY (content_revision_id) REFERENCES ldc_content.content_revision (content_revision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_related_article ADD CONSTRAINT fk_rd11_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_related_article ADD CONSTRAINT fk_rd11_2 FOREIGN KEY (content_item_id) REFERENCES ldc_content.content_item (content_item_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_embed ADD CONSTRAINT fk_rd15_1 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.release_embed ADD CONSTRAINT fk_rd15_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.sponsorship_movement ADD CONSTRAINT fk_rd19_1 FOREIGN KEY (sponsorship_id) REFERENCES ldc_content.sponsorship (sponsorship_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.sponsorship_movement ADD CONSTRAINT fk_rd19_2 FOREIGN KEY (financial_movement_id) REFERENCES ldc_finance.financial_movement (financial_movement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_asset_scope ADD CONSTRAINT fk_rd25_1 FOREIGN KEY (consent_grant_id) REFERENCES ldc_content.consent_grant (consent_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_asset_scope ADD CONSTRAINT fk_rd25_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_release_scope ADD CONSTRAINT fk_rd26_1 FOREIGN KEY (consent_grant_id) REFERENCES ldc_content.consent_grant (consent_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_release_scope ADD CONSTRAINT fk_rd26_2 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_evidence ADD CONSTRAINT fk_rd28_1 FOREIGN KEY (consent_grant_id) REFERENCES ldc_content.consent_grant (consent_grant_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.consent_evidence ADD CONSTRAINT fk_rd28_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.verification_allocation ADD CONSTRAINT fk_re12_1 FOREIGN KEY (payment_verification_id) REFERENCES ldc_finance.payment_verification (payment_verification_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.verification_allocation ADD CONSTRAINT fk_re12_2 FOREIGN KEY (payment_allocation_id) REFERENCES ldc_finance.payment_allocation (payment_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_execution_share ADD CONSTRAINT fk_re25_1 FOREIGN KEY (refund_execution_id) REFERENCES ldc_finance.refund_execution (refund_execution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_execution_share ADD CONSTRAINT fk_re25_2 FOREIGN KEY (reviewed_portion_id) REFERENCES ldc_finance.refund_reviewed_portion (refund_reviewed_portion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.verification_document ADD CONSTRAINT fk_re34_1 FOREIGN KEY (payment_verification_id) REFERENCES ldc_finance.payment_verification (payment_verification_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.verification_document ADD CONSTRAINT fk_re34_2 FOREIGN KEY (supporting_document_id) REFERENCES ldc_finance.supporting_document (supporting_document_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.statement_posting ADD CONSTRAINT fk_re59_1 FOREIGN KEY (financial_statement_id) REFERENCES ldc_finance.financial_statement (financial_statement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.statement_posting ADD CONSTRAINT fk_re59_2 FOREIGN KEY (ledger_posting_id) REFERENCES ldc_finance.ledger_posting (ledger_posting_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.statement_public_summary ADD CONSTRAINT fk_re63_1 FOREIGN KEY (financial_statement_id) REFERENCES ldc_finance.financial_statement (financial_statement_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.statement_public_summary ADD CONSTRAINT fk_re63_2 FOREIGN KEY (content_release_id) REFERENCES ldc_content.content_release (content_release_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_request_asset ADD CONSTRAINT fk_rs05_1 FOREIGN KEY (privacy_request_id) REFERENCES ldc_shared.privacy_request (privacy_request_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.privacy_request_asset ADD CONSTRAINT fk_rs05_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_posting ADD CONSTRAINT fk_rs08_1 FOREIGN KEY (privacy_disposition_id) REFERENCES ldc_shared.privacy_disposition (privacy_disposition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_posting ADD CONSTRAINT fk_rs08_2 FOREIGN KEY (ledger_posting_id) REFERENCES ldc_finance.ledger_posting (ledger_posting_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_mandate ADD CONSTRAINT fk_rs09_1 FOREIGN KEY (privacy_disposition_id) REFERENCES ldc_shared.privacy_disposition (privacy_disposition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_mandate ADD CONSTRAINT fk_rs09_2 FOREIGN KEY (presidential_mandate_id) REFERENCES ldc_identity.presidential_mandate (presidential_mandate_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_audit ADD CONSTRAINT fk_rs10_1 FOREIGN KEY (privacy_disposition_id) REFERENCES ldc_shared.privacy_disposition (privacy_disposition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_shared.disposition_audit ADD CONSTRAINT fk_rs10_2 FOREIGN KEY (audit_event_id) REFERENCES ldc_shared.audit_event (audit_event_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_identity.program_edition_label ADD CONSTRAINT fk_ra35_1 FOREIGN KEY (academic_program_edition_id) REFERENCES ldc_identity.academic_program_edition (academic_program_edition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.reconciliation_allocation ADD CONSTRAINT fk_re65_1 FOREIGN KEY (receipt_reconciliation_id) REFERENCES ldc_finance.receipt_reconciliation (receipt_reconciliation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.reconciliation_allocation ADD CONSTRAINT fk_re65_2 FOREIGN KEY (payment_allocation_id) REFERENCES ldc_finance.payment_allocation (payment_allocation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.distribution_budget_revision ADD CONSTRAINT fk_re68_1 FOREIGN KEY (expense_distribution_id) REFERENCES ldc_finance.expense_distribution (expense_distribution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.distribution_budget_revision ADD CONSTRAINT fk_re68_2 FOREIGN KEY (budget_revision_id) REFERENCES ldc_finance.budget_revision (budget_revision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_authorized_share ADD CONSTRAINT fk_re69_1 FOREIGN KEY (refund_decision_id) REFERENCES ldc_finance.refund_decision (refund_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.refund_authorized_share ADD CONSTRAINT fk_re69_2 FOREIGN KEY (reviewed_portion_id) REFERENCES ldc_finance.refund_reviewed_portion (refund_reviewed_portion_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.background_job ADD CONSTRAINT fk_i02_1 FOREIGN KEY (intent_id) REFERENCES ldc_ops.transactional_outbox (intent_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.job_attempt ADD CONSTRAINT fk_i03_1 FOREIGN KEY (job_id) REFERENCES ldc_ops.background_job (job_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.delivery_deduplication ADD CONSTRAINT fk_i04_1 FOREIGN KEY (delivery_id) REFERENCES ldc_comms.notification_delivery (notification_delivery_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.worker_lease ADD CONSTRAINT fk_i06_1 FOREIGN KEY (job_id) REFERENCES ldc_ops.background_job (job_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.export_job_link ADD CONSTRAINT fk_i08_1 FOREIGN KEY (report_export_id) REFERENCES ldc_finance.report_export (report_export_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_ops.export_job_link ADD CONSTRAINT fk_i08_2 FOREIGN KEY (job_id) REFERENCES ldc_ops.background_job (job_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT fk_e32_1 FOREIGN KEY (payment_receipt_id) REFERENCES ldc_finance.payment_receipt (payment_receipt_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT fk_e32_2 FOREIGN KEY (verification_id) REFERENCES ldc_finance.payment_verification (payment_verification_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT fk_e32_3 FOREIGN KEY (reconciliation_id) REFERENCES ldc_finance.receipt_reconciliation (receipt_reconciliation_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT fk_e32_4 FOREIGN KEY (refundable_hold_id) REFERENCES ldc_finance.receipt_fund_hold (receipt_fund_hold_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_review ADD CONSTRAINT fk_e32_5 FOREIGN KEY (reviewer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_decision ADD CONSTRAINT fk_e33_1 FOREIGN KEY (return_review_id) REFERENCES ldc_finance.receipt_only_return_review (return_review_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_decision ADD CONSTRAINT fk_e33_2 FOREIGN KEY (authorizer_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_execution ADD CONSTRAINT fk_e34_1 FOREIGN KEY (return_decision_id) REFERENCES ldc_finance.receipt_only_return_decision (return_decision_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.receipt_only_return_execution ADD CONSTRAINT fk_e34_2 FOREIGN KEY (executor_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT fk_d17_1 FOREIGN KEY (person_id) REFERENCES ldc_identity.person (person_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT fk_d17_2 FOREIGN KEY (media_asset_id) REFERENCES ldc_content.media_asset (media_asset_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT fk_d17_3 FOREIGN KEY (uploader_actor_id) REFERENCES ldc_shared.historical_actor (historical_actor_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT fk_d17_4 FOREIGN KEY (replacement_of_id) REFERENCES ldc_content.profile_image_assignment (profile_image_assignment_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_content.profile_image_assignment ADD CONSTRAINT fk_d17_5 FOREIGN KEY (privacy_disposition_id) REFERENCES ldc_shared.privacy_disposition (privacy_disposition_id) ON UPDATE NO ACTION ON DELETE NO ACTION;

ALTER TABLE ldc_finance.financial_movement ADD CONSTRAINT fk_e12_5 FOREIGN KEY (receipt_only_return_execution_source_id) REFERENCES ldc_finance.receipt_only_return_execution (return_execution_id) ON UPDATE NO ACTION ON DELETE NO ACTION;
