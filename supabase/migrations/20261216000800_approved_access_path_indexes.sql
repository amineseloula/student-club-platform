-- LDC Task 006B · approved access path indexes
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

CREATE INDEX idx_01 ON ldc_identity.academic_identifier_assignment (comparison_value, valid_from, academic_identifier_assignment_id);

CREATE INDEX idx_02 ON ldc_identity.academic_identifier_assignment (student_identity_id, valid_from, academic_identifier_assignment_id);

CREATE INDEX idx_03 ON ldc_identity.verification_request (student_identity_id, verification_purpose, submitted_at, verification_request_id);

CREATE INDEX idx_04 ON ldc_identity.membership_request (student_identity_id, academic_year_id, request_kind, submitted_at, membership_request_id);

CREATE INDEX idx_05 ON ldc_identity.role_grant (person_id, starts_at, role_grant_id);

CREATE INDEX idx_06 ON ldc_event.event_registration (event_id, registration_standing, event_registration_id);

CREATE INDEX idx_07 ON ldc_event.event_registration (student_identity_id, event_id, event_registration_id);

CREATE INDEX idx_08 ON ldc_event.seat_reservation (payment_due, seat_reservation_id);

CREATE INDEX idx_10 ON ldc_comms.announcement_edition (scheduled_for, announcement_edition_id);

CREATE INDEX idx_11 ON ldc_comms.recipient_snapshot (person_id, announcement_edition_id);

CREATE INDEX idx_12 ON ldc_comms.contact_conversation (handling_stage, opened_at, contact_conversation_id);

CREATE INDEX idx_13 ON ldc_content.content_release (content_item_id, published_at, content_release_id);

CREATE INDEX idx_14 ON ldc_content.depiction (media_subject_id, media_asset_id);

CREATE INDEX idx_15 ON ldc_content.media_asset (source_asset_id, media_asset_id);

CREATE INDEX idx_16 ON ldc_finance.payment_allocation (obligation_id, assigned_at, payment_allocation_id);

CREATE INDEX idx_17 ON ldc_finance.payment_allocation (payment_receipt_id, assigned_at, payment_allocation_id);

CREATE INDEX idx_18 ON ldc_finance.refund_reviewed_portion (original_allocation_id, refund_review_id, refund_reviewed_portion_id);

CREATE INDEX idx_19 ON ldc_finance.ledger_posting (posted_at, ledger_posting_id);

CREATE INDEX idx_20 ON ldc_finance.expense_distribution (category_allocation_id, attributed_at, expense_distribution_id);

CREATE INDEX idx_21 ON ldc_shared.privacy_disposition (review_due, privacy_disposition_id);

CREATE INDEX idx_22 ON ldc_ops.background_job (state, eligible_at, job_id);

CREATE INDEX idx_24 ON ldc_identity.annual_membership (membership_identity_id, effective_from, annual_membership_id);

CREATE INDEX idx_25 ON ldc_event.event (publication_standing, published_at, event_id);

CREATE INDEX idx_27 ON ldc_comms.notification (person_id, created_at, notification_id);

CREATE INDEX idx_28 ON ldc_comms.notification (person_id, created_at, notification_id) WHERE read IS FALSE;

CREATE INDEX idx_29 ON ldc_content.content_release (scheduled_for, content_release_id);

CREATE INDEX idx_31 ON ldc_finance.refund_review (obligation_id, opened_at, refund_review_id);

CREATE INDEX idx_32 ON ldc_shared.audit_event (historical_actor_id, occurred_at, audit_event_id);

CREATE INDEX idx_33 ON ldc_finance.financial_commitment (expense_distribution_id, reserved_at, financial_commitment_id);
