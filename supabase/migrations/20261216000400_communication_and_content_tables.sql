-- LDC Task 006B · communication and content tables
-- Private application schema. Run only after the explicitly approved target checks.
SET LOCAL search_path = pg_catalog;

-- L-C01 · A communication with its own editorial identity

CREATE TABLE ldc_comms.announcement (
    announcement_id uuid NOT NULL,
    created_at timestamptz NOT NULL,
    editorial_title text NOT NULL,
    CONSTRAINT pk_c01 PRIMARY KEY (announcement_id)
);

ALTER TABLE ldc_comms.announcement ENABLE ROW LEVEL SECURITY;

-- L-C02 · One version offered for immediate or scheduled publication

CREATE TABLE ldc_comms.announcement_edition (
    announcement_edition_id uuid NOT NULL,
    release_stage text NOT NULL,
    scheduled_for timestamptz,
    published_at timestamptz,
    archived_at timestamptz,
    pinned boolean NOT NULL,
    announcement_id uuid NOT NULL,
    published_by_actor_id uuid,
    CONSTRAINT pk_c02 PRIMARY KEY (announcement_edition_id)
);

ALTER TABLE ldc_comms.announcement_edition ENABLE ROW LEVEL SECURITY;

-- L-C03 · Localized wording of an announcement edition

CREATE TABLE ldc_comms.announcement_translation (
    announcement_translation_id uuid NOT NULL,
    subject text NOT NULL,
    message text NOT NULL,
    announcement_edition_id uuid NOT NULL,
    language_code ldc_shared.language_code NOT NULL,
    CONSTRAINT pk_c03 PRIMARY KEY (announcement_translation_id),
    CONSTRAINT ak_c03_1 UNIQUE (announcement_edition_id, language_code)
);

ALTER TABLE ldc_comms.announcement_translation ENABLE ROW LEVEL SECURITY;

-- L-C04 · Target criterion for one edition

CREATE TABLE ldc_comms.audience_criterion (
    audience_criterion_id uuid NOT NULL,
    audience_kind text NOT NULL,
    announcement_edition_id uuid NOT NULL,
    criterion_order bigint NOT NULL,
    CONSTRAINT pk_c04 PRIMARY KEY (audience_criterion_id),
    CONSTRAINT ak_c04_1 UNIQUE (announcement_edition_id, criterion_order)
);

ALTER TABLE ldc_comms.audience_criterion ENABLE ROW LEVEL SECURITY;

-- L-C05 · One identified recipient selected for an edition at publication

CREATE TABLE ldc_comms.recipient_snapshot (
    recipient_snapshot_id uuid NOT NULL,
    captured_at timestamptz NOT NULL,
    selection_basis text NOT NULL,
    announcement_edition_id uuid NOT NULL,
    person_id uuid NOT NULL,
    CONSTRAINT pk_c05 PRIMARY KEY (recipient_snapshot_id),
    CONSTRAINT ak_c05_1 UNIQUE (announcement_edition_id, person_id)
);

ALTER TABLE ldc_comms.recipient_snapshot ENABLE ROW LEVEL SECURITY;

-- L-C06 · Personal reading status for one accessible release

CREATE TABLE ldc_comms.announcement_read (
    announcement_read_id uuid NOT NULL,
    read boolean NOT NULL,
    changed_at timestamptz NOT NULL,
    announcement_edition_id uuid NOT NULL,
    person_id uuid NOT NULL,
    CONSTRAINT pk_c06 PRIMARY KEY (announcement_read_id),
    CONSTRAINT ak_c06_1 UNIQUE (announcement_edition_id, person_id)
);

ALTER TABLE ldc_comms.announcement_read ENABLE ROW LEVEL SECURITY;

-- L-C07 · An individual notice about a committed outcome

CREATE TABLE ldc_comms.notification (
    notification_id uuid NOT NULL,
    created_at timestamptz NOT NULL,
    outcome_description text NOT NULL,
    read boolean NOT NULL,
    read_changed_at timestamptz,
    recipient_snapshot_id uuid,
    person_id uuid NOT NULL,
    template_edition_id uuid NOT NULL,
    reminder_occurrence_id uuid,
    language_code ldc_shared.language_code NOT NULL,
    verification_decision_id uuid,
    membership_decision_id uuid,
    payment_verification_id uuid,
    waiver_decision_id uuid,
    event_registration_id uuid,
    seat_reservation_id uuid,
    waitlist_entry_id uuid,
    refund_review_id uuid,
    outcome_occurrence text NOT NULL,
    CONSTRAINT pk_c07 PRIMARY KEY (notification_id),
    CONSTRAINT ak_c07_1 UNIQUE (person_id, template_edition_id, outcome_occurrence)
);

ALTER TABLE ldc_comms.notification ENABLE ROW LEVEL SECURITY;

-- L-C08 · A person’s channel choice for an optional notice class

CREATE TABLE ldc_comms.notification_preference (
    notification_preference_id uuid NOT NULL,
    channel text NOT NULL,
    optional_delivery_enabled boolean NOT NULL,
    changed_at timestamptz NOT NULL,
    person_id uuid NOT NULL,
    template_edition_id uuid NOT NULL,
    CONSTRAINT pk_c08 PRIMARY KEY (notification_preference_id)
);

ALTER TABLE ldc_comms.notification_preference ENABLE ROW LEVEL SECURITY;

-- L-C09 · Versioned communication purpose and wording

CREATE TABLE ldc_comms.notification_template_edition (
    notification_template_edition_id uuid NOT NULL,
    purpose text NOT NULL,
    essential boolean NOT NULL,
    effective_from timestamptz NOT NULL,
    wording_guidance text NOT NULL,
    CONSTRAINT pk_c09 PRIMARY KEY (notification_template_edition_id),
    CONSTRAINT ak_c09_1 UNIQUE (purpose, effective_from)
);

ALTER TABLE ldc_comms.notification_template_edition ENABLE ROW LEVEL SECURITY;

-- L-C10 · Business outcome for one notice and channel

CREATE TABLE ldc_comms.notification_delivery (
    notification_delivery_id uuid NOT NULL,
    channel text NOT NULL,
    delivery_outcome text NOT NULL,
    submitted_at timestamptz,
    outcome_time timestamptz,
    notification_id uuid NOT NULL,
    CONSTRAINT pk_c10 PRIMARY KEY (notification_delivery_id),
    CONSTRAINT ak_c10_1 UNIQUE (notification_id, channel)
);

ALTER TABLE ldc_comms.notification_delivery ENABLE ROW LEVEL SECURITY;

-- L-C11 · An offset chosen for a scheduled event

CREATE TABLE ldc_comms.reminder_rule (
    reminder_rule_id uuid NOT NULL,
    advance_interval bigint NOT NULL,
    enabled boolean NOT NULL,
    event_schedule_id uuid NOT NULL,
    CONSTRAINT pk_c11 PRIMARY KEY (reminder_rule_id)
);

ALTER TABLE ldc_comms.reminder_rule ENABLE ROW LEVEL SECURITY;

-- L-C12 · One intended reminder for a participant under a rule

CREATE TABLE ldc_comms.reminder_occurrence (
    reminder_occurrence_id uuid NOT NULL,
    reminder_standing text NOT NULL,
    reminder_rule_id uuid NOT NULL,
    event_registration_id uuid NOT NULL,
    CONSTRAINT pk_c12 PRIMARY KEY (reminder_occurrence_id),
    CONSTRAINT ak_c12_1 UNIQUE (reminder_rule_id, event_registration_id)
);

ALTER TABLE ldc_comms.reminder_occurrence ENABLE ROW LEVEL SECURITY;

-- L-C13 · A public inquiry and its staff handling history

CREATE TABLE ldc_comms.contact_conversation (
    contact_conversation_id uuid NOT NULL,
    opened_at timestamptz NOT NULL,
    subject text NOT NULL,
    contact_name text NOT NULL,
    reply_address text NOT NULL,
    handling_stage text NOT NULL,
    consent_indication boolean,
    CONSTRAINT pk_c13 PRIMARY KEY (contact_conversation_id)
);

ALTER TABLE ldc_comms.contact_conversation ENABLE ROW LEVEL SECURITY;

-- L-C14 · One inbound, outbound or follow-up message

CREATE TABLE ldc_comms.correspondence_item (
    correspondence_item_id uuid NOT NULL,
    direction text NOT NULL,
    message text NOT NULL,
    recorded_at timestamptz NOT NULL,
    delivery_finding text,
    external_correspondent text,
    message_order bigint NOT NULL,
    conversation_id uuid NOT NULL,
    handler_actor_id uuid,
    CONSTRAINT pk_c14 PRIMARY KEY (correspondence_item_id),
    CONSTRAINT ak_c14_1 UNIQUE (conversation_id, message_order)
);

ALTER TABLE ldc_comms.correspondence_item ENABLE ROW LEVEL SECURITY;

-- L-C15 · One authorized reader’s position in one contact thread

CREATE TABLE ldc_comms.staff_read_progress (
    staff_read_progress_id uuid NOT NULL,
    updated_at timestamptz NOT NULL,
    conversation_id uuid NOT NULL,
    reader_person_id uuid NOT NULL,
    last_read_item_id uuid NOT NULL,
    CONSTRAINT pk_c15 PRIMARY KEY (staff_read_progress_id),
    CONSTRAINT ak_c15_1 UNIQUE (conversation_id, reader_person_id)
);

ALTER TABLE ldc_comms.staff_read_progress ENABLE ROW LEVEL SECURITY;

-- L-C16 · One outbound attempt or incoming matching assessment

CREATE TABLE ldc_comms.correspondence_attempt (
    correspondence_attempt_id uuid NOT NULL,
    attempt_time timestamptz NOT NULL,
    direction text NOT NULL,
    correlation_evidence text,
    outcome text NOT NULL,
    correspondence_item_id uuid,
    staff_actor_id uuid,
    provider_namespace text,
    external_message_ref text,
    CONSTRAINT pk_c16 PRIMARY KEY (correspondence_attempt_id)
);

ALTER TABLE ldc_comms.correspondence_attempt ENABLE ROW LEVEL SECURITY;

-- L-C17 · Bind scheduling authority to an immutable edition and its audience

CREATE TABLE ldc_comms.announcement_schedule_approval (
    announcement_schedule_approval_id uuid NOT NULL,
    announcement_edition_id uuid NOT NULL,
    approver_actor_id uuid NOT NULL,
    approved_at timestamptz NOT NULL,
    invalidated_at timestamptz,
    scheduled_for timestamptz NOT NULL,
    CONSTRAINT pk_c17 PRIMARY KEY (announcement_schedule_approval_id),
    CONSTRAINT ak_c17_1 UNIQUE (announcement_edition_id, approved_at)
);

ALTER TABLE ldc_comms.announcement_schedule_approval ENABLE ROW LEVEL SECURITY;

-- L-RC05 · Preserve audience selection selects role role.

CREATE TABLE ldc_comms.audience_role (
    audience_criterion_id uuid NOT NULL,
    role_id text NOT NULL,
    CONSTRAINT pk_rc05 PRIMARY KEY (audience_criterion_id, role_id)
);

ALTER TABLE ldc_comms.audience_role ENABLE ROW LEVEL SECURITY;

-- L-RC06 · Preserve audience selection selects event event.

CREATE TABLE ldc_comms.audience_event (
    audience_criterion_id uuid NOT NULL,
    event_id uuid NOT NULL,
    CONSTRAINT pk_rc06 PRIMARY KEY (audience_criterion_id, event_id)
);

ALTER TABLE ldc_comms.audience_event ENABLE ROW LEVEL SECURITY;

-- L-RC07 · Preserve announcement edition attaches media asset.

CREATE TABLE ldc_comms.announcement_attachment (
    announcement_edition_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_rc07 PRIMARY KEY (announcement_edition_id, media_asset_id)
);

ALTER TABLE ldc_comms.announcement_attachment ENABLE ROW LEVEL SECURITY;

-- L-RC11 · Preserve recipient snapshot matched via audience selection.

CREATE TABLE ldc_comms.recipient_match (
    recipient_snapshot_id uuid NOT NULL,
    audience_criterion_id uuid NOT NULL,
    CONSTRAINT pk_rc11 PRIMARY KEY (recipient_snapshot_id, audience_criterion_id)
);

ALTER TABLE ldc_comms.recipient_match ENABLE ROW LEVEL SECURITY;

-- L-RC12 · Preserve recipient snapshot matched grant role assignment.

CREATE TABLE ldc_comms.recipient_role_match (
    recipient_snapshot_id uuid NOT NULL,
    role_grant_id uuid NOT NULL,
    audience_criterion_id uuid NOT NULL,
    CONSTRAINT pk_rc12 PRIMARY KEY (recipient_snapshot_id, role_grant_id, audience_criterion_id)
);

ALTER TABLE ldc_comms.recipient_role_match ENABLE ROW LEVEL SECURITY;

-- L-RC13 · Preserve recipient snapshot matched participation registration.

CREATE TABLE ldc_comms.recipient_event_match (
    recipient_snapshot_id uuid NOT NULL,
    event_registration_id uuid NOT NULL,
    audience_criterion_id uuid NOT NULL,
    CONSTRAINT pk_rc13 PRIMARY KEY (recipient_snapshot_id, event_registration_id, audience_criterion_id)
);

ALTER TABLE ldc_comms.recipient_event_match ENABLE ROW LEVEL SECURITY;

-- L-D01 · Persistent identity of an article, fixed section, album or partner presentation

CREATE TABLE ldc_content.content_item (
    content_item_id uuid NOT NULL,
    content_kind text NOT NULL,
    created_at timestamptz NOT NULL,
    section_purpose text,
    event_id uuid,
    partner_id uuid,
    CONSTRAINT pk_d01 PRIMARY KEY (content_item_id)
);

ALTER TABLE ldc_content.content_item ENABLE ROW LEVEL SECURITY;

-- L-D02 · One language track of an editorial item

CREATE TABLE ldc_content.content_locale (
    content_locale_id uuid NOT NULL,
    first_prepared_at timestamptz NOT NULL,
    content_item_id uuid NOT NULL,
    language_code ldc_shared.language_code NOT NULL,
    CONSTRAINT pk_d02 PRIMARY KEY (content_locale_id),
    CONSTRAINT ak_d02_1 UNIQUE (content_item_id, language_code)
);

ALTER TABLE ldc_content.content_locale ENABLE ROW LEVEL SECURITY;

-- L-D03 · Preserved editorial change affecting localized content

CREATE TABLE ldc_content.content_revision (
    content_revision_id uuid NOT NULL,
    recorded_at timestamptz NOT NULL,
    change_summary text,
    restoration_note text,
    localized_version_id uuid NOT NULL,
    title text NOT NULL,
    body text,
    summary text,
    display_caption text,
    content_locale_id uuid NOT NULL,
    restored_from_revision_id uuid,
    editor_actor_id uuid NOT NULL,
    CONSTRAINT pk_d03 PRIMARY KEY (content_revision_id),
    CONSTRAINT ak_d03_1 UNIQUE (localized_version_id)
);

ALTER TABLE ldc_content.content_revision ENABLE ROW LEVEL SECURITY;

-- L-D05 · Publication choice of specific approved wording and presentation

CREATE TABLE ldc_content.content_release (
    content_release_id uuid NOT NULL,
    stage text NOT NULL,
    scheduled_for timestamptz,
    published_at timestamptz,
    archived_at timestamptz,
    featured boolean NOT NULL,
    visibility text NOT NULL,
    content_item_id uuid NOT NULL,
    publisher_actor_id uuid,
    CONSTRAINT pk_d05 PRIMARY KEY (content_release_id)
);

ALTER TABLE ldc_content.content_release ENABLE ROW LEVEL SECURITY;

-- L-D06 · Use of a photo within a particular gallery edition

CREATE TABLE ldc_content.album_placement (
    album_placement_id uuid NOT NULL,
    display_order bigint NOT NULL,
    is_cover boolean NOT NULL,
    caption text,
    content_release_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_d06 PRIMARY KEY (album_placement_id),
    CONSTRAINT ak_d06_1 UNIQUE (content_release_id, display_order)
);

ALTER TABLE ldc_content.album_placement ENABLE ROW LEVEL SECURITY;

-- L-D07 · One reusable, identifiable version of a media or document object

CREATE TABLE ldc_content.media_asset (
    media_asset_id uuid NOT NULL,
    purpose text NOT NULL,
    media_kind text NOT NULL,
    measured_size bigint NOT NULL,
    classification text NOT NULL,
    clearance text NOT NULL,
    approval_standing text NOT NULL,
    submitted_at timestamptz NOT NULL,
    withdrawn_at timestamptz,
    soft_deleted_at timestamptz,
    purged_at timestamptz,
    source_asset_id uuid,
    supplier_actor_id uuid,
    object_version_ref text,
    CONSTRAINT pk_d07 PRIMARY KEY (media_asset_id)
);

ALTER TABLE ldc_content.media_asset ENABLE ROW LEVEL SECURITY;

-- L-D08 · An identifiable or appropriately represented person concerned by media

CREATE TABLE ldc_content.media_subject (
    media_subject_id uuid NOT NULL,
    protected_designation text NOT NULL,
    representation_basis text,
    person_id uuid,
    CONSTRAINT pk_d08 PRIMARY KEY (media_subject_id)
);

ALTER TABLE ldc_content.media_subject ENABLE ROW LEVEL SECURITY;

-- L-D09 · One subject’s appearance in one asset

CREATE TABLE ldc_content.depiction (
    depiction_id uuid NOT NULL,
    identified_at timestamptz NOT NULL,
    identification_basis text NOT NULL,
    media_subject_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_d09 PRIMARY KEY (depiction_id),
    CONSTRAINT ak_d09_1 UNIQUE (media_asset_id, media_subject_id)
);

ALTER TABLE ldc_content.depiction ENABLE ROW LEVEL SECURITY;

-- L-D10 · Individual evidence of permission for defined media uses

CREATE TABLE ldc_content.consent_grant (
    consent_grant_id uuid NOT NULL,
    granted_at timestamptz NOT NULL,
    evidence_description text NOT NULL,
    authorized_purpose text NOT NULL,
    publication_scope text,
    valid_until timestamptz,
    media_subject_id uuid NOT NULL,
    CONSTRAINT pk_d10 PRIMARY KEY (consent_grant_id)
);

ALTER TABLE ldc_content.consent_grant ENABLE ROW LEVEL SECURITY;

-- L-D11 · A dated withdrawal of some or all consented use

CREATE TABLE ldc_content.consent_withdrawal (
    consent_withdrawal_id uuid NOT NULL,
    withdrawn_at timestamptz NOT NULL,
    affected_scope text NOT NULL,
    evidence_description text NOT NULL,
    consent_grant_id uuid NOT NULL,
    CONSTRAINT pk_d11 PRIMARY KEY (consent_withdrawal_id)
);

ALTER TABLE ldc_content.consent_withdrawal ENABLE ROW LEVEL SECURITY;

-- L-D12 · Assessment of a media use after withdrawal or a removal request

CREATE TABLE ldc_content.publication_review (
    publication_review_id uuid NOT NULL,
    opened_at timestamptz NOT NULL,
    affected_use text NOT NULL,
    disposition text NOT NULL,
    action_time timestamptz,
    residual_exposure text,
    consent_withdrawal_id uuid,
    reviewed_asset_id uuid NOT NULL,
    content_release_id uuid,
    replacement_asset_id uuid,
    reviewer_actor_id uuid,
    privacy_request_id uuid,
    CONSTRAINT pk_d12 PRIMARY KEY (publication_review_id)
);

ALTER TABLE ldc_content.publication_review ENABLE ROW LEVEL SECURITY;

-- L-D13 · Organization or individual acknowledged by the club

CREATE TABLE ldc_content.partner (
    partner_id uuid NOT NULL,
    recognized_name text NOT NULL,
    relationship_description text,
    partner_standing text NOT NULL,
    CONSTRAINT pk_d13 PRIMARY KEY (partner_id)
);

ALTER TABLE ldc_content.partner ENABLE ROW LEVEL SECURITY;

-- L-D14 · A specific contribution arrangement with a partner

CREATE TABLE ldc_content.sponsorship (
    sponsorship_id uuid NOT NULL,
    contribution_description text NOT NULL,
    starts_on date,
    ends_on date,
    partner_id uuid NOT NULL,
    CONSTRAINT pk_d14 PRIMARY KEY (sponsorship_id)
);

ALTER TABLE ldc_content.sponsorship ENABLE ROW LEVEL SECURITY;

-- L-D15 · Evidence of explicit, current permission to a restricted album release

CREATE TABLE ldc_content.album_access_grant (
    album_access_grant_id uuid NOT NULL,
    content_release_id uuid NOT NULL,
    person_id uuid NOT NULL,
    issuer_actor_id uuid NOT NULL,
    starts_at timestamptz NOT NULL,
    ends_at timestamptz,
    revoked_at timestamptz,
    authority_evidence text NOT NULL,
    CONSTRAINT pk_d15 PRIMARY KEY (album_access_grant_id),
    CONSTRAINT ak_d15_1 UNIQUE (content_release_id, person_id, starts_at)
);

ALTER TABLE ldc_content.album_access_grant ENABLE ROW LEVEL SECURITY;

-- L-D16 · Bind approval and execution to an immutable release selection

CREATE TABLE ldc_content.release_schedule_approval (
    release_schedule_approval_id uuid NOT NULL,
    content_release_id uuid NOT NULL,
    approver_actor_id uuid NOT NULL,
    approved_at timestamptz NOT NULL,
    invalidated_at timestamptz,
    scheduled_for timestamptz NOT NULL,
    CONSTRAINT pk_d16 PRIMARY KEY (release_schedule_approval_id),
    CONSTRAINT ak_d16_1 UNIQUE (content_release_id, approved_at)
);

ALTER TABLE ldc_content.release_schedule_approval ENABLE ROW LEVEL SECURITY;

-- L-D17 · Cleared profile media reference and replacement history

CREATE TABLE ldc_content.profile_image_assignment (
    profile_image_assignment_id uuid NOT NULL,
    person_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    uploader_actor_id uuid NOT NULL,
    purpose text NOT NULL,
    visibility text NOT NULL,
    effective_from timestamptz NOT NULL,
    authorized_at timestamptz NOT NULL,
    ended_at timestamptz,
    replacement_of_id uuid,
    change_reason text,
    privacy_disposition_id uuid,
    CONSTRAINT pk_d17 PRIMARY KEY (profile_image_assignment_id)
);

ALTER TABLE ldc_content.profile_image_assignment ENABLE ROW LEVEL SECURITY;

-- L-RD09 · Preserve content release selects wording localized version.

CREATE TABLE ldc_content.release_wording (
    content_release_id uuid NOT NULL,
    content_revision_id uuid NOT NULL,
    CONSTRAINT pk_rd09 PRIMARY KEY (content_release_id, content_revision_id)
);

ALTER TABLE ldc_content.release_wording ENABLE ROW LEVEL SECURITY;

-- L-RD11 · Preserve content release relates article content item.

CREATE TABLE ldc_content.release_related_article (
    content_release_id uuid NOT NULL,
    content_item_id uuid NOT NULL,
    CONSTRAINT pk_rd11 PRIMARY KEY (content_release_id, content_item_id)
);

ALTER TABLE ldc_content.release_related_article ENABLE ROW LEVEL SECURITY;

-- L-RD15 · Preserve content release embeds media asset.

CREATE TABLE ldc_content.release_embed (
    content_release_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_rd15 PRIMARY KEY (content_release_id, media_asset_id)
);

ALTER TABLE ldc_content.release_embed ENABLE ROW LEVEL SECURITY;

-- L-RD19 · Preserve sponsorship acknowledges support financial transaction.

CREATE TABLE ldc_content.sponsorship_movement (
    sponsorship_id uuid NOT NULL,
    financial_movement_id uuid NOT NULL,
    CONSTRAINT pk_rd19 PRIMARY KEY (sponsorship_id, financial_movement_id)
);

ALTER TABLE ldc_content.sponsorship_movement ENABLE ROW LEVEL SECURITY;

-- L-RD25 · Preserve consent grant covers asset media asset.

CREATE TABLE ldc_content.consent_asset_scope (
    consent_grant_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_rd25 PRIMARY KEY (consent_grant_id, media_asset_id)
);

ALTER TABLE ldc_content.consent_asset_scope ENABLE ROW LEVEL SECURITY;

-- L-RD26 · Preserve consent grant covers release content release.

CREATE TABLE ldc_content.consent_release_scope (
    consent_grant_id uuid NOT NULL,
    content_release_id uuid NOT NULL,
    CONSTRAINT pk_rd26 PRIMARY KEY (consent_grant_id, content_release_id)
);

ALTER TABLE ldc_content.consent_release_scope ENABLE ROW LEVEL SECURITY;

-- L-RD28 · Preserve consent grant supported by media asset.

CREATE TABLE ldc_content.consent_evidence (
    consent_grant_id uuid NOT NULL,
    media_asset_id uuid NOT NULL,
    CONSTRAINT pk_rd28 PRIMARY KEY (consent_grant_id, media_asset_id)
);

ALTER TABLE ldc_content.consent_evidence ENABLE ROW LEVEL SECURITY;
