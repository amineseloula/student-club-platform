"""Strict Pydantic v1 schemas for Communication & Notifications."""

from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator, model_validator

from app.shared.values import Language, Page

Channel = Literal["in_app", "email"]
ReleaseStage = Literal["draft", "scheduled", "published", "archived"]
AudienceKind = Literal["public", "verified_student", "active_member", "role", "event_participants"]
HandlingStage = Literal["open", "in_progress", "awaiting_reply", "resolved", "closed"]
Direction = Literal["ltr", "rtl"]
ProducerSourceKind = Literal[
    "verification_decision",
    "membership_decision",
    "payment_verification",
    "waiver_decision",
    "refund_review",
    "event_registration",
    "seat_reservation",
    "waitlist_entry",
]


class TranslationInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    language: Language
    subject: str = Field(min_length=1, max_length=200)
    message: str = Field(min_length=1, max_length=10_000)


class LocalizedContent(BaseModel):
    language: Language
    direction: Direction
    subject: str
    message: str


class AudienceCriterionInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    kind: AudienceKind
    roles: list[str] = Field(default_factory=list, max_length=32)
    events: list[UUID] = Field(default_factory=list, max_length=32)

    @model_validator(mode="after")
    def validate_targets(self) -> "AudienceCriterionInput":
        if self.kind == "role" and not self.roles:
            raise ValueError("Role criterion requires at least one role")
        if self.kind == "event_participants" and not self.events:
            raise ValueError("Event criterion requires at least one event")
        if self.kind not in ("role", "event_participants") and (self.roles or self.events):
            raise ValueError("Targets are only valid for role or event criteria")
        return self


class AnnouncementCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: UUID
    editorial_title: str = Field(min_length=1, max_length=200)
    pinned: bool = False
    translations: list[TranslationInput] = Field(min_length=1, max_length=3)
    criteria: list[AudienceCriterionInput] = Field(min_length=1, max_length=16)
    attachments: list[UUID] = Field(default_factory=list, max_length=10)

    @field_validator("translations")
    @classmethod
    def unique_languages(cls, items: list[TranslationInput]) -> list[TranslationInput]:
        seen = {item.language for item in items}
        if len(seen) != len(items):
            raise ValueError("At most one translation per language is allowed")
        return items


class AnnouncementRevise(BaseModel):
    model_config = ConfigDict(extra="forbid")
    editorial_title: str | None = Field(default=None, min_length=1, max_length=200)
    pinned: bool | None = None
    translations: list[TranslationInput] | None = Field(default=None, max_length=3)
    replace_translations: bool = False
    criteria: list[AudienceCriterionInput] | None = Field(default=None, max_length=16)
    attachments: list[UUID] | None = Field(default=None, max_length=10)


class AnnouncementCopy(BaseModel):
    model_config = ConfigDict(extra="forbid")
    editorial_title: str | None = Field(default=None, min_length=1, max_length=200)


class AnnouncementPin(BaseModel):
    model_config = ConfigDict(extra="forbid")
    pinned: bool


class AnnouncementScheduleApprove(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: UUID
    scheduled_for: AwareDatetime


class AnnouncementPublish(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: UUID


class AnnouncementReadUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    read: bool = True


class AnnouncementSummary(BaseModel):
    edition_id: UUID
    announcement_id: UUID
    release_stage: ReleaseStage
    published_at: datetime | None = None
    pinned: bool
    is_public: bool
    content: LocalizedContent | None = None
    attachments: list[UUID] = Field(default_factory=list)
    read: bool | None = None


class AnnouncementDraftResult(BaseModel):
    announcement_id: UUID | None = None
    edition_id: UUID
    release_stage: ReleaseStage
    replayed: bool = False


class AnnouncementScheduleResult(BaseModel):
    approval_id: UUID
    edition_id: UUID | None = None
    job_id: UUID | None = None
    scheduled_for: datetime | None = None
    release_stage: ReleaseStage = "scheduled"
    replayed: bool = False


class AnnouncementPublishResult(BaseModel):
    edition_id: UUID
    announcement_id: UUID | None = None
    release_stage: ReleaseStage
    published_at: datetime | None = None
    is_public: bool | None = None
    recipient_count: int | None = None
    replayed: bool = False


class AttachmentAccessResult(BaseModel):
    edition_id: UUID
    asset_id: UUID
    authorized: bool
    storage_mode: Literal["synthetic"] = "synthetic"


class ReadStateResult(BaseModel):
    edition_id: UUID
    read: bool


class StaffAnnouncementItem(BaseModel):
    revision_number: int
    announcement_id: UUID
    editorial_title: str
    created_at: datetime
    edition_id: UUID
    release_stage: ReleaseStage
    scheduled_for: datetime | None = None
    published_at: datetime | None = None
    archived_at: datetime | None = None
    pinned: bool
    is_public: bool
    content: LocalizedContent | None = None
    recipient_count: int = 0


class StaffCriterionOut(BaseModel):
    criterion_id: UUID
    kind: AudienceKind
    order: int
    roles: list[str] = Field(default_factory=list)
    events: list[UUID] = Field(default_factory=list)


class StaffAnnouncementDetail(BaseModel):
    announcement_id: UUID
    editorial_title: str
    created_at: datetime
    edition_id: UUID
    release_stage: ReleaseStage
    scheduled_for: datetime | None = None
    published_at: datetime | None = None
    archived_at: datetime | None = None
    pinned: bool
    translations: list[LocalizedContent] = Field(default_factory=list)
    criteria: list[StaffCriterionOut] = Field(default_factory=list)
    attachments: list[UUID] = Field(default_factory=list)
    recipient_count: int = 0


class PreferenceEntry(BaseModel):
    template_edition_id: UUID
    purpose: str
    essential: bool
    wording_guidance: str
    channel: Channel
    enabled: bool
    updated_at: datetime | None = None


class PreferenceUpdateItem(BaseModel):
    model_config = ConfigDict(extra="forbid")
    template_edition_id: UUID
    channel: Channel
    enabled: bool
    expected_updated_at: AwareDatetime | None = None


class PreferencesUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    preferences: list[PreferenceUpdateItem] = Field(min_length=1, max_length=64)


class NoticeContent(BaseModel):
    language: Language
    direction: Direction
    code: str
    text: str


class DeliveryStatus(BaseModel):
    delivery_id: UUID
    channel: Channel
    outcome: str
    submitted_at: datetime | None = None
    outcome_time: datetime | None = None


class NotificationItem(BaseModel):
    notification_id: UUID
    created_at: datetime
    read: bool
    read_changed_at: datetime | None = None
    language_code: Language
    outcome_description: str
    purpose: str
    essential: bool
    content: NoticeContent
    reference: dict[str, UUID] = Field(default_factory=dict)
    deliveries: list[DeliveryStatus] = Field(default_factory=list)


class NotificationPage(Page[NotificationItem]):
    unread_count: int


class NotificationReadUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    read: bool = True


class NotificationReadResult(BaseModel):
    notification_id: UUID
    read: bool
    unread_count: int


class NotificationReadAllResult(BaseModel):
    marked_count: int
    unread_count: int


class ProducerNoticeRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    source_kind: ProducerSourceKind
    source_id: UUID
    channels: list[Channel] = Field(default_factory=lambda: ["in_app", "email"], min_length=1, max_length=2)
    registration_revision: str | None = Field(default=None, max_length=160)
    occurrence_suffix: str | None = Field(default=None, max_length=64)


class ProducerNoticeResult(BaseModel):
    registration_revision: str | None = None
    notification_id: UUID
    outcome: str
    replayed: bool
    deliveries: list[dict] = Field(default_factory=list)


class ReminderRulesConfigure(BaseModel):
    model_config = ConfigDict(extra="forbid")
    offsets_seconds: list[int] | None = Field(default=None, min_length=1, max_length=10)
    enabled: bool = True

    @field_validator("offsets_seconds")
    @classmethod
    def check_offsets(cls, values: list[int] | None) -> list[int] | None:
        if values is not None and any(v <= 0 or v > 2_592_000 for v in values):
            raise ValueError("Reminder offsets must be positive and at most 30 days")
        return values


class ReminderRulesResult(BaseModel):
    event_schedule_id: UUID
    rules: list[dict] = Field(default_factory=list)


class ReminderStageResult(BaseModel):
    event_schedule_id: UUID
    staged: int
    reason: str | None = None


class ReminderInvalidateResult(BaseModel):
    invalidated: int


class ContactInquiryCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: str = Field(min_length=8, max_length=128)
    name: str = Field(min_length=1, max_length=120)
    reply_address: str = Field(min_length=3, max_length=254)
    subject: str = Field(min_length=1, max_length=200)
    message: str = Field(min_length=1, max_length=4000)
    consent: Literal[True]


class ContactInquiryAck(BaseModel):
    reference: UUID
    status: Literal["received"]
    replayed: bool


class StaffConversationSummary(BaseModel):
    conversation_id: UUID
    opened_at: datetime
    subject: str
    contact_name: str
    handling_stage: HandlingStage
    consent_indication: bool | None = None
    latest_message_order: int | None = None
    my_last_read_order: int | None = None
    my_last_read_item_id: UUID | None = None
    my_unread_count: int = 0


class TransportAttemptOut(BaseModel):
    number: int
    started_at: datetime
    finished_at: datetime | None = None
    outcome: str


class CorrespondenceAttemptOut(BaseModel):
    legacy_outcome: str | None = None
    resolver_actor_id: UUID | None = None
    attempt_id: UUID
    attempt_time: datetime
    direction: str
    outcome: str
    provider_namespace: str | None = None
    external_message_ref: str | None = None
    resolved_at: datetime | None = None
    resolution_note: str | None = None
    transport_attempts: list[TransportAttemptOut] = Field(default_factory=list)


class CorrespondenceItemOut(BaseModel):
    external_correspondent: str | None = None
    item_id: UUID
    direction: Literal["inbound", "outbound"]
    message: str
    recorded_at: datetime
    delivery_finding: str | None = None
    message_order: int
    handler_actor_id: UUID | None = None
    attempts: list[CorrespondenceAttemptOut] = Field(default_factory=list)


class StaffConversationDetail(BaseModel):
    conversation_id: UUID
    opened_at: datetime
    subject: str
    contact_name: str
    reply_address: str
    handling_stage: HandlingStage
    consent_indication: bool | None = None
    my_read_progress: dict | None = None
    items: list[CorrespondenceItemOut] = Field(default_factory=list)


class StaffReadProgressUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    last_read_item_id: UUID


class ConversationStatusUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    handling_stage: HandlingStage
    expected_stage: HandlingStage | None = None


class StaffReplyCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    idempotency_key: UUID
    message: str = Field(min_length=1, max_length=4000)
    expected_stage: HandlingStage | None = None


class StaffReplyResult(BaseModel):
    conversation_id: UUID | None = None
    item_id: UUID
    attempt_id: UUID | None = None
    job_id: UUID | None = None
    message_order: int | None = None
    status: Literal["queued"]
    replayed: bool


class InboundEvidenceCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    provider_namespace: str = Field(min_length=1, max_length=128)
    external_message_ref: str = Field(min_length=1, max_length=256)
    in_reply_to_ref: str | None = Field(default=None, max_length=256)
    conversation_id: UUID | None = None
    correlation_evidence: str = Field(default="", max_length=512)
    external_correspondent: str | None = Field(default=None, max_length=254)
    message: str = Field(min_length=1, max_length=4000)


class ManualReviewItem(BaseModel):
    sender: str | None = None
    attempt_id: UUID
    attempt_time: datetime
    provider_namespace: str | None = None
    external_message_ref: str | None = None
    correlation_evidence: str | None = None
    message: str | None = None
    in_reply_to_ref: str | None = None
    conversation_id: UUID | None = None
    outcome: str


class ManualReviewResolve(BaseModel):
    model_config = ConfigDict(extra="forbid")
    resolution: Literal["attach", "dismiss"] = "attach"
    conversation_id: UUID | None = None
    message: str | None = Field(default=None, min_length=1, max_length=4000)

    @model_validator(mode="after")
    def require_target_when_attaching(self) -> "ManualReviewResolve":
        if self.resolution == "attach" and self.conversation_id is None:
            raise ValueError("Attaching requires a target conversation")
        return self
