"""Pydantic schemas for Package B: Events & Reservations."""

from datetime import datetime
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator, model_validator

from app.shared.values import Language, dzd


class CategoryCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    category_label: str = Field(min_length=1, max_length=120)


class EventCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")
    event_id: UUID | None = None
    category_id: UUID | None = None
    cover_asset_id: UUID | None = None
    language: Language = "en"
    title: str | None = Field(default=None, min_length=1, max_length=200)
    description: str | None = Field(default=None, max_length=8000)


class TranslationUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    language: Language = "en"
    title: str = Field(min_length=1, max_length=200)
    description: str | None = Field(default=None, max_length=8000)


class ItineraryItemInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    position: int | None = Field(default=None, ge=1)
    stage_description: str = Field(min_length=1, max_length=500)
    meeting_place: str | None = Field(default=None, max_length=250)
    planned_time: AwareDatetime | None = None


class ScheduleUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    start: AwareDatetime
    finish: AwareDatetime
    location: str = Field(min_length=1, max_length=250)
    registration_opens: AwareDatetime | None = None
    registration_closes: AwareDatetime
    cancellation_cutoff: AwareDatetime
    payment_deadline_rule: str | None = Field(default=None, max_length=250)
    latest_admissible_payment: AwareDatetime | None = None
    promotion_window: int | None = Field(default=None, ge=0)
    itinerary: list[ItineraryItemInput] = Field(default_factory=list, max_length=50)

    @model_validator(mode="after")
    def validate_times(self) -> "ScheduleUpsert":
        if self.finish <= self.start:
            raise ValueError("finish must be after start")
        if self.registration_closes > self.start:
            raise ValueError("registration_closes must not be after start")
        if self.cancellation_cutoff > self.start:
            raise ValueError("cancellation_cutoff must not be after start")
        if self.registration_opens is not None and self.registration_opens >= self.registration_closes:
            raise ValueError("registration_opens must be before registration_closes")
        return self


class RequirementInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    instruction: str = Field(min_length=1, max_length=500)
    requirement_kind: str = Field(default="prerequisite", min_length=1, max_length=60)


class AdmissionPolicyUpsert(BaseModel):
    model_config = ConfigDict(extra="forbid")
    eligibility: Literal["verified_student", "active_member", "active_member_dues_satisfied"] = (
        "verified_student"
    )
    capacity_mode: Literal["finite", "unlimited"] = "finite"
    seat_limit: int | None = Field(default=None, ge=1)
    waiting_enabled: bool = True
    price: str = "0.00"
    certificate_enabled: bool = False
    cancellation_terms: str | None = Field(default=None, max_length=2000)
    reentry_permitted: bool = True
    requirements: list[RequirementInput] = Field(default_factory=list, max_length=30)

    @field_validator("price")
    @classmethod
    def check_price(cls, value: str) -> str:
        parsed = dzd(value)
        if parsed < Decimal("0.00"):
            raise ValueError("price cannot be negative")
        return format(parsed, ".2f")

    @model_validator(mode="after")
    def check_capacity(self) -> "AdmissionPolicyUpsert":
        if self.capacity_mode == "finite" and self.seat_limit is None:
            raise ValueError("seat_limit is required for finite capacity")
        if self.capacity_mode == "unlimited" and self.seat_limit is not None:
            raise ValueError("seat_limit must be omitted for unlimited capacity")
        return self


class PublishRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    schedule_id: UUID | None = None
    policy_id: UUID | None = None


class CancelEventRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    reason: str = Field(min_length=1, max_length=1000)


class RegisterRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    as_of: AwareDatetime | None = None


class ConfirmRegistrationRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    as_of: AwareDatetime | None = None


class CancelRegistrationRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    reason: str | None = Field(default=None, max_length=500)
    as_of: AwareDatetime | None = None


class AttendanceRecordRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    method: Literal["qr", "manual"]
    credential_reference: str | None = Field(default=None, min_length=1, max_length=128)
    registration_id: UUID | None = None
    manual_reason: str | None = Field(default=None, min_length=1, max_length=500)
    as_of: AwareDatetime | None = None

    @model_validator(mode="after")
    def validate_method(self) -> "AttendanceRecordRequest":
        if self.method == "qr" and not self.credential_reference:
            raise ValueError("credential_reference is required for QR attendance")
        if self.method == "manual" and (not self.registration_id or not self.manual_reason):
            raise ValueError("registration_id and manual_reason are required for manual attendance")
        return self


class AttendanceCorrectionRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    attendance_id: UUID
    revised_finding: Literal["present", "absent", "revoked"]
    reason: str = Field(min_length=1, max_length=500)


class FeedbackSubmitRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    rating: int | None = Field(default=None, ge=1, le=5)
    recommendation: bool | None = None
    comment: str | None = Field(default=None, max_length=2000)


class CertificateIssueRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    registration_id: UUID
    issue_basis: str | None = Field(default=None, max_length=250)
    rendition_asset_id: UUID | None = None


class CertificateStatusUpdateRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    outcome: Literal["suspended", "cleared", "revoked"]
    reason: str = Field(min_length=1, max_length=500)


class PublicEventSummary(BaseModel):
    event_id: UUID
    publication_id: UUID
    standing: str
    published_at: datetime | None = None
    cancelled_at: datetime | None = None
    category_id: UUID | None = None
    category_label: str | None = None
    cover_asset_id: UUID | None = None
    language: Language
    direction: Literal["ltr", "rtl"]
    title: str
    description: str | None = None
    start: datetime
    finish: datetime
    location: str
    registration_opens: datetime | None = None
    registration_closes: datetime
    cancellation_cutoff: datetime
    eligibility: str
    capacity_mode: str
    seat_limit: int | None = None
    reserved_seats: int
    available_seats: int | None = None
    waiting_enabled: bool
    price: str
    certificate_enabled: bool
