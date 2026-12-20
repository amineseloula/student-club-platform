"""Versioned reference-only contracts for future business modules."""

from enum import StrEnum
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, model_validator


class EventName(StrEnum):
    STUDENT_VERIFICATION_DECIDED = "student_verification.decided"
    MEMBERSHIP_APPROVED = "membership.approved"
    MEMBERSHIP_RENEWED = "membership.renewed"
    MEMBERSHIP_REJECTED = "membership.rejected"
    ROLE_ASSIGNED = "role.assigned"
    ROLE_REVOKED = "role.revoked"
    SUCCESSION_INSTALLED = "succession.installed"
    SUCCESSION_CLOSED = "succession.closed"
    ACCOUNT_SUSPENDED = "account.suspended"
    ACCOUNT_REACTIVATED = "account.reactivated"
    ACCOUNT_REVOKED = "account.revoked"
    PRIVACY_REQUEST_SUBMITTED = "privacy_request.submitted"
    PRIVACY_REQUEST_WITHDRAWN = "privacy_request.withdrawn"
    PRIVACY_REQUEST_DECIDED = "privacy_request.decided"
    REGISTRATION_CONFIRMED = "registration.confirmed"
    RESERVATION_EXPIRED = "reservation.expired"
    PAYMENT_VERIFIED = "payment.verified"
    WAIVER_APPROVED = "waiver.approved"
    ANNOUNCEMENT_PUBLISHED = "announcement.published"
    CERTIFICATE_ISSUED = "certificate.issued"


OWNERS = {
    EventName.STUDENT_VERIFICATION_DECIDED: "identity",
    EventName.MEMBERSHIP_APPROVED: "identity",
    EventName.MEMBERSHIP_RENEWED: "identity",
    EventName.MEMBERSHIP_REJECTED: "identity",
    EventName.ROLE_ASSIGNED: "identity",
    EventName.ROLE_REVOKED: "identity",
    EventName.SUCCESSION_INSTALLED: "identity",
    EventName.SUCCESSION_CLOSED: "identity",
    EventName.ACCOUNT_SUSPENDED: "identity",
    EventName.ACCOUNT_REACTIVATED: "identity",
    EventName.ACCOUNT_REVOKED: "identity",
    EventName.PRIVACY_REQUEST_SUBMITTED: "identity",
    EventName.PRIVACY_REQUEST_WITHDRAWN: "identity",
    EventName.PRIVACY_REQUEST_DECIDED: "identity",
    EventName.REGISTRATION_CONFIRMED: "events",
    EventName.RESERVATION_EXPIRED: "events",
    EventName.PAYMENT_VERIFIED: "finance",
    EventName.WAIVER_APPROVED: "finance",
    EventName.ANNOUNCEMENT_PUBLISHED: "communications",
    EventName.CERTIFICATE_ISSUED: "events",
}


class DomainEventV1(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    version: Literal[1] = 1
    kind: EventName
    producer: Literal["identity", "events", "finance", "communications"]
    effect_id: UUID
    resource_id: UUID
    occurred_at: AwareDatetime
    correlation_id: UUID

    @model_validator(mode="after")
    def owning_module(self) -> "DomainEventV1":
        if self.producer != OWNERS[self.kind]:
            raise ValueError("The event must be emitted by its owning module")
        return self
