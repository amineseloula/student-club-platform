from typing import Annotated, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, Field

from app.modules.identity.schemas import Command, Evidence
from app.modules.identity.service import EffectivePermission
from app.shared.values import PageWindow


class GovernanceCommand(Command):
    idempotency_key: UUID


class GovernanceReason(GovernanceCommand):
    reason: Evidence


class RoleAssignment(GovernanceReason):
    person_id: UUID
    role_id: Annotated[str, Field(min_length=1, max_length=100)]
    starts_at: AwareDatetime | None = None
    ends_at: AwareDatetime | None = None


class RoleCatalogEntry(BaseModel):
    id: str
    title: str
    privileged: bool
    delegable: bool
    permissions: list[EffectivePermission]


class PermissionCatalogEntry(EffectivePermission):
    name: str


class RoleHistoryWindow(PageWindow):
    person_id: UUID | None = None
    grantor_ref: UUID | None = None
    role_id: Annotated[str, Field(min_length=1, max_length=100)] | None = None
    granted_from: AwareDatetime | None = None
    granted_until: AwareDatetime | None = None


class RoleGrant(BaseModel):
    id: UUID
    person_id: UUID
    role_id: str
    starts_at: AwareDatetime
    ends_at: AwareDatetime | None
    granted_at: AwareDatetime
    grantor_ref: UUID
    issuing_mandate_id: UUID | None
    revoked_at: AwareDatetime | None
    revoked_by_ref: UUID | None
    revocation_reason: str | None
    status: Literal["revoked", "expired", "scheduled", "within_dates"]


class HandoverDates(GovernanceCommand):
    starts_at: AwareDatetime
    ends_at: AwareDatetime
    offer_expires: AwareDatetime


class SuccessionNomination(HandoverDates):
    nominee_person_id: UUID
    reason: Evidence


class SuccessionAcceptance(HandoverDates):
    response: Literal["accept"]


class SuccessionRefusal(GovernanceReason):
    response: Literal["decline"]


SuccessionResponse = Annotated[SuccessionAcceptance | SuccessionRefusal, Field(discriminator="response")]


class SuccessionCase(BaseModel):
    id: UUID
    outgoing_mandate_id: UUID
    nominee_person_id: UUID
    proposed_at: AwareDatetime
    starts_at: AwareDatetime
    ends_at: AwareDatetime
    offer_expires: AwareDatetime | None
    outcome_at: AwareDatetime | None
    closure_evidence: str | None
    responded_at: AwareDatetime | None
    confirmed_at: AwareDatetime | None
    incoming_mandate_id: UUID | None
    status: Literal["pending", "accepted", "declined", "invalidated", "expired", "installed"]


class PresidentialMandate(BaseModel):
    id: UUID
    person_id: UUID
    role_grant_id: UUID
    starts_at: AwareDatetime
    ends_at: AwareDatetime
    installed_at: AwareDatetime | None
    actual_end: AwareDatetime | None
    installed_by_request_id: UUID | None
    status: Literal["effective", "ended", "scheduled", "unavailable"]


class PublicLeader(BaseModel):
    title: str
    display_name: str
    starts_at: AwareDatetime
    ends_at: AwareDatetime
