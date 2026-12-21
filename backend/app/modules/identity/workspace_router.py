"""Scoped discovery and administrative projections for Package A."""

from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response
from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, StringConstraints, model_validator

from app.dependencies.auth import privileged_mfa
from app.modules.identity.governance_schemas import SuccessionCase
from app.modules.identity.membership_schemas import MembershipYear
from app.modules.identity.router import Service, Window, page_result
from app.shared.values import Page, PageWindow

router = APIRouter(tags=["identity workspaces"], dependencies=[Depends(privileged_mfa)])


class RefWindow(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    limit: Annotated[int, Field(ge=1, le=100)] = 20
    after: UUID | None = None


class RefPage[Item](BaseModel):
    items: list[Item]
    next_after: UUID | None = None


class DirectoryQuery(RefWindow):
    purpose: Literal["members", "accounts", "role", "nomination"] = "members"
    search: Annotated[str, StringConstraints(strip_whitespace=True, min_length=2, max_length=120)] | None = (
        None
    )
    standing: Literal["active", "suspended", "revoked"] | None = None
    active_membership: bool | None = None


class DirectoryEntry(BaseModel):
    id: UUID
    display_name: str | None
    account_id: UUID | None
    standing: str
    permanent_number: str | None
    active_membership: bool


class DiscoveredOffer(SuccessionCase):
    closure_evidence: str | None = Field(default=None, exclude=True)
    outgoing_person_id: UUID
    outgoing_name: str | None
    nominee_name: str | None
    current_operator: bool


class AuditQuery(PageWindow):
    actor_id: UUID | None = None
    from_at: AwareDatetime | None = None
    until_at: AwareDatetime | None = None
    action: Annotated[str, StringConstraints(pattern=r"^[a-z0-9._]{1,100}$")] | None = None
    resource: Annotated[str, StringConstraints(pattern=r"^[a-z_]{1,60}$")] | None = None

    @model_validator(mode="after")
    def ordered_period(self):
        if self.from_at and self.until_at and self.from_at >= self.until_at:
            raise ValueError("The end of the period must follow its start.")
        return self


class AuditEntry(BaseModel):
    id: UUID
    occurred_at: AwareDatetime
    action: str
    result: str
    actor_id: UUID | None
    resource: str | None
    resource_id: UUID | None
    reason: str | None = None


class MembershipPolicy(BaseModel):
    id: UUID
    edition: str
    version: str
    evidence_rules: str | None
    confirmed_at: AwareDatetime
    requires_additional_evidence: bool


class ClubSettings(BaseModel):
    revision: UUID | None
    club_name: str | None
    effective_from: AwareDatetime | None


class ClubSettingsUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    idempotency_key: UUID
    expected_revision: UUID | None
    club_name: Annotated[str, StringConstraints(min_length=1, max_length=120, pattern=r"^[^\x00-\x1f\x7f]+$")]


class CalendarTerm(BaseModel):
    id: UUID
    label: str
    starts_on: date
    ends_on: date


class TermInput(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    idempotency_key: UUID
    expected_revision: Annotated[int, Field(ge=1)]
    label: Annotated[str, StringConstraints(min_length=1, max_length=120)]
    starts_on: date
    ends_on: date


def ref_page(items: list, limit: int) -> dict:
    return {"items": items[:limit], "next_after": items[limit - 1]["id"] if len(items) > limit else None}


@router.get("/club-settings", response_model=ClubSettings)
async def club_settings(service: Service):
    return await service.command("workspace.club")


@router.put("/club-settings", response_model=ClubSettings)
async def update_club_settings(body: ClubSettingsUpdate, service: Service):
    return await service.command("workspace.club.save", body.model_dump(mode="json"))


@router.get("/membership-directory", response_model=RefPage[DirectoryEntry])
async def directory(query: Annotated[DirectoryQuery, Query()], service: Service):
    items = await service.command("workspace.directory", query.model_dump(mode="json"))
    return ref_page(items, query.limit)


@router.get("/me/governance/succession-offers", response_model=Page[DiscoveredOffer])
async def succession_offers(window: Window, service: Service):
    items = await service.command("workspace.succession", window.model_dump(mode="json"))
    return page_result(items, window, "proposed_at")


@router.get("/governance/audit", response_model=Page[AuditEntry])
async def audit(query: Annotated[AuditQuery, Query()], service: Service):
    items = await service.command("workspace.audit", query.model_dump(mode="json"))
    return page_result(items, query, "occurred_at")


@router.get("/governance/audit/export", response_model=Page[AuditEntry])
async def audit_export(query: Annotated[AuditQuery, Query()], service: Service, response: Response):
    items = await service.command("workspace.audit.export", query.model_dump(mode="json"))
    response.headers["Cache-Control"] = "no-store"
    response.headers["Content-Disposition"] = 'attachment; filename="governance-audit.json"'
    response.headers["X-Content-Type-Options"] = "nosniff"
    return page_result(items, query.model_copy(update={"limit": 500}), "occurred_at")


@router.get("/membership-policy-editions", response_model=RefPage[MembershipPolicy])
async def membership_policies(window: Annotated[RefWindow, Query()], service: Service):
    items = await service.command("workspace.policies", window.model_dump(mode="json"))
    return ref_page(items, window.limit)


@router.get("/membership-years/{year_id}/calendar-terms", response_model=RefPage[CalendarTerm])
async def calendar_terms(year_id: UUID, window: Annotated[RefWindow, Query()], service: Service):
    items = await service.command(
        "workspace.terms", window.model_dump(mode="json") | {"year_id": str(year_id)}
    )
    return ref_page(items, window.limit)


@router.post("/membership-years/{year_id}/calendar-terms", response_model=MembershipYear)
async def add_calendar_term(year_id: UUID, body: TermInput, service: Service):
    return await service.command(
        "workspace.term.save", body.model_dump(mode="json") | {"year_id": str(year_id)}
    )


@router.put("/membership-years/{year_id}/calendar-terms/{term_id}", response_model=MembershipYear)
async def update_calendar_term(year_id: UUID, term_id: UUID, body: TermInput, service: Service):
    return await service.command(
        "workspace.term.save",
        body.model_dump(mode="json") | {"year_id": str(year_id), "term_id": str(term_id)},
    )
