from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Query, Request
from sqlalchemy import text

from app.modules.identity.governance_schemas import (
    GovernanceCommand,
    GovernanceReason,
    HandoverDates,
    PermissionCatalogEntry,
    PresidentialMandate,
    PublicLeader,
    RoleAssignment,
    RoleCatalogEntry,
    RoleGrant,
    RoleHistoryWindow,
    SuccessionCase,
    SuccessionNomination,
    SuccessionResponse,
)
from app.modules.identity.router import Service, Window, page_result
from app.shared.values import Page

router = APIRouter(tags=["governance"])


@router.get("/governance/roles", response_model=list[RoleCatalogEntry])
async def roles(service: Service):
    return await service.command("governance.catalog")


@router.get("/governance/permissions", response_model=list[PermissionCatalogEntry])
async def permissions(service: Service):
    return await service.command("governance.permissions")


@router.get("/me/governance/role-grants", response_model=Page[RoleGrant])
async def my_roles(window: Window, service: Service):
    items = await service.command("governance.my_roles", window.model_dump(mode="json"))
    return page_result(items, window, "granted_at")


@router.get("/role-grants", response_model=Page[RoleGrant])
async def role_history(window: Annotated[RoleHistoryWindow, Query()], service: Service):
    items = await service.command("governance.role_history", window.model_dump(mode="json"))
    return page_result(items, window, "granted_at")


@router.post("/role-grants", response_model=RoleGrant)
async def assign_role(body: RoleAssignment, service: Service):
    return await service.command("governance.grant", body.model_dump(mode="json"))


@router.post("/role-grants/{grant_id}/revocations", response_model=RoleGrant)
async def revoke_role(grant_id: UUID, body: GovernanceReason, service: Service):
    return await service.command(
        "governance.revoke", body.model_dump(mode="json") | {"grant_id": str(grant_id)}
    )


@router.get("/governance/mandates", response_model=Page[PresidentialMandate])
async def mandate_history(window: Window, service: Service):
    items = await service.command("governance.mandates", window.model_dump(mode="json"))
    return page_result(items, window, "starts_at")


@router.get("/succession-requests/{request_id}", response_model=SuccessionCase)
async def succession(request_id: UUID, service: Service):
    return await service.command("governance.succession", {"request_id": str(request_id)})


@router.post("/succession-requests", response_model=SuccessionCase)
async def nominate(body: SuccessionNomination, service: Service):
    return await service.command("governance.nominate", body.model_dump(mode="json"))


@router.post("/succession-requests/{request_id}/responses", response_model=SuccessionCase)
async def respond(request_id: UUID, body: SuccessionResponse, service: Service):
    return await service.command(
        "governance.respond", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.post("/succession-requests/{request_id}/handover-confirmations", response_model=SuccessionCase)
async def confirm_handover(request_id: UUID, body: HandoverDates, service: Service):
    return await service.command(
        "governance.confirm", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.post("/succession-requests/{request_id}/installations", response_model=SuccessionCase)
async def install(request_id: UUID, body: HandoverDates, service: Service):
    return await service.command(
        "governance.install", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.post("/succession-requests/{request_id}/status-checks", response_model=SuccessionCase)
async def check(request_id: UUID, body: GovernanceCommand, service: Service):
    return await service.command(
        "governance.check", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.get("/leadership", response_model=list[PublicLeader])
async def public_leadership(request: Request):
    async with request.app.state.database.transaction() as connection:
        return await connection.scalar(text("SELECT ldc_identity_api.public_leadership()"))
