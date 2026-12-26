"""Strict Pydantic schemas for Package D (CMS, releases, galleries, consent, media, profile image)."""

from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field

from app.shared.values import Language

ContentKind = Literal["section", "article", "news", "faq", "album", "partner_presentation"]
Visibility = Literal["public", "members", "restricted"]
MediaPurpose = Literal[
    "profile",
    "event_media",
    "site_media",
    "announcement_files",
    "gallery_private",
    "finance_proof",
    "certificate",
    "report_exports",
]
MediaKind = Literal["image", "document"]
ScanOutcome = Literal["clean", "rejected", "unavailable"]
ReviewDisposition = Literal["pending", "removed", "replaced", "retained_with_basis"]


class ContentItemUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    content_item_id: UUID | None = None
    content_kind: ContentKind
    slug: str = Field(min_length=2, max_length=120, pattern=r"^[a-z0-9][a-z0-9-]*$")
    section_purpose: str | None = Field(default=None, max_length=120)
    event_id: UUID | None = None
    partner_id: UUID | None = None


class ContentItemRef(BaseModel):
    content_item_id: UUID
    slug: str | None = None
    content_kind: str


class RevisionCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    language: Language
    title: str = Field(min_length=1, max_length=240)
    body: str | None = Field(default=None, max_length=40000)
    summary: str | None = Field(default=None, max_length=1000)
    display_caption: str | None = Field(default=None, max_length=400)
    change_summary: str | None = Field(default=None, max_length=400)


class RevisionRestore(BaseModel):
    model_config = ConfigDict(extra="forbid")
    restoration_note: str = Field(min_length=3, max_length=400)
    change_summary: str | None = Field(default=None, max_length=400)


class RevisionRef(BaseModel):
    content_revision_id: UUID
    content_locale_id: UUID | None = None
    language: Language | None = None
    version_number: int
    title: str
    restored_from_revision_id: UUID | None = None


class RevisionSummary(BaseModel):
    content_revision_id: UUID
    language: Language
    version_number: int
    title: str
    recorded_at: datetime
    restored_from_revision_id: UUID | None = None


class ReleaseCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    revision_ids: list[UUID] = Field(min_length=1, max_length=3)
    related_article_ids: list[UUID] = Field(default_factory=list, max_length=20)
    embed_asset_ids: list[UUID] = Field(default_factory=list, max_length=20)
    featured: bool = False
    visibility: Visibility = "public"


class ReleaseSchedule(BaseModel):
    model_config = ConfigDict(extra="forbid")
    scheduled_for: AwareDatetime


class ReleaseRef(BaseModel):
    content_release_id: UUID
    stage: str
    scheduled_for: datetime | None = None
    published_at: datetime | None = None
    archived_at: datetime | None = None


class ScheduleApprovalRef(BaseModel):
    release_schedule_approval_id: UUID
    content_release_id: UUID
    approved_at: datetime


class RelatedArticleRef(BaseModel):
    content_item_id: UUID
    slug: str | None = None
    content_kind: str


class EmbeddedAssetRef(BaseModel):
    media_asset_id: UUID
    media_kind: str
    mime_type: str


class PublishedContentFragment(BaseModel):
    content_item_id: UUID
    slug: str | None = None
    content_kind: str
    section_purpose: str | None = None
    release_id: UUID
    featured: bool
    published_at: datetime | None = None
    language: Language
    direction: Literal["ltr", "rtl"]
    title: str
    summary: str | None = None
    body: str | None = None
    display_caption: str | None = None
    related_articles: list[RelatedArticleRef] = Field(default_factory=list)
    embeds: list[EmbeddedAssetRef] = Field(default_factory=list)


class PartnerUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    partner_id: UUID | None = None
    recognized_name: str = Field(min_length=1, max_length=200)
    relationship_description: str | None = Field(default=None, max_length=2000)
    partner_standing: Literal["active", "inactive", "archived"] = "active"


class SponsorshipUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    sponsorship_id: UUID | None = None
    contribution_description: str = Field(min_length=1, max_length=1000)
    starts_on: date | None = None
    ends_on: date | None = None


class SponsorshipPublic(BaseModel):
    sponsorship_id: UUID
    contribution_description: str
    starts_on: date | None = None
    ends_on: date | None = None
    authorized_movement_refs: list[UUID] = Field(default_factory=list)


class PartnerPublic(BaseModel):
    partner_id: UUID
    recognized_name: str
    relationship_description: str | None = None
    partner_standing: str
    sponsorships: list[SponsorshipPublic] = Field(default_factory=list)


class AlbumPlacementItem(BaseModel):
    model_config = ConfigDict(extra="forbid")
    media_asset_id: UUID
    display_order: int = Field(ge=1)
    is_cover: bool = False
    caption: str | None = Field(default=None, max_length=400)


class AlbumPlacementsSet(BaseModel):
    model_config = ConfigDict(extra="forbid")
    placements: list[AlbumPlacementItem] = Field(max_length=100)


class AlbumAccessGrantCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    person_id: UUID
    starts_at: AwareDatetime | None = None
    ends_at: AwareDatetime | None = None
    authority_evidence: str = Field(min_length=3, max_length=400)


class AlbumItemRef(BaseModel):
    album_placement_id: UUID
    display_order: int
    is_cover: bool
    caption: str | None = None
    media_asset_id: UUID
    media_kind: str
    mime_type: str


class AlbumReadResponse(BaseModel):
    content_release_id: UUID
    content_item_id: UUID
    visibility: str
    items: list[AlbumItemRef] = Field(default_factory=list)


class MediaAssetUploadRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    purpose: MediaPurpose
    media_kind: MediaKind = "image"
    declared_mime: Literal["image/png", "image/jpeg", "application/pdf"]
    content_base64: str = Field(min_length=4, max_length=10_000_000)
    classification: Literal["public", "restricted", "private"] = "private"
    retention_policy_ref: str | None = Field(default=None, max_length=120)


class MediaAssetRef(BaseModel):
    media_asset_id: UUID
    clearance: str
    storage_bucket: str


class MediaScanRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    scan_status: ScanOutcome
    reason: str | None = Field(default=None, max_length=300)


class MediaReleaseRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    approval_ref: str = Field(min_length=2, max_length=120)


class MediaAccessRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    purpose: MediaPurpose
    ttl_seconds: int = Field(default=30, ge=1, le=60)


class MediaAccessHandleResponse(BaseModel):
    media_asset_id: UUID
    handle: str
    expires_in_seconds: int


class MediaCleanupRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    retention_allows: bool = False


class MediaSubjectUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    media_subject_id: UUID | None = None
    protected_designation: str = Field(min_length=1, max_length=120)
    representation_basis: str | None = Field(default=None, max_length=240)
    person_id: UUID | None = None


class DepictionCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    media_subject_id: UUID
    identification_basis: str = Field(min_length=3, max_length=240)


class ConsentGrantCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    media_subject_id: UUID
    evidence_description: str = Field(min_length=3, max_length=400)
    authorized_purpose: str = Field(min_length=2, max_length=120)
    publication_scope: str | None = Field(default=None, max_length=240)
    valid_until: AwareDatetime | None = None
    asset_ids: list[UUID] = Field(default_factory=list, max_length=50)
    release_ids: list[UUID] = Field(default_factory=list, max_length=50)
    evidence_asset_ids: list[UUID] = Field(default_factory=list, max_length=10)


class ConsentWithdrawRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    affected_scope: str = Field(default="all", min_length=2, max_length=120)
    evidence_description: str = Field(min_length=3, max_length=400)


class PublicationReviewResolve(BaseModel):
    model_config = ConfigDict(extra="forbid")
    disposition: ReviewDisposition
    residual_exposure: str | None = Field(default=None, max_length=500)
    replacement_asset_id: UUID | None = None


class ProfileImageSet(BaseModel):
    model_config = ConfigDict(extra="forbid")
    media_asset_id: UUID
    expected_assignment_id: UUID | None = None
    visibility: Literal["members", "public", "private"] = "members"
    change_reason: str | None = Field(default=None, max_length=240)


class ProfileImageAssignmentRef(BaseModel):
    profile_image_assignment_id: UUID
    media_asset_id: UUID
    replacement_of_id: UUID | None = None
    visibility: str | None = None
    effective_from: datetime


class AssetReferenceCheckRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    expected_purpose: MediaPurpose


class AssetReferenceCheckResponse(BaseModel):
    media_asset_id: UUID
    expected_purpose: MediaPurpose
    authorized: bool
