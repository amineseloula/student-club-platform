from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request

from app.dependencies.auth import AuthenticatedIdentity, IdentityConnection, required_permission
from app.modules.identity.schemas import (
    BoardVerificationCase,
    Enrollment,
    IdentifierAssignment,
    Profile,
    ProfileUpdate,
    VerificationCase,
    VerificationDecision,
    VerificationOptions,
    VerificationSubmission,
)
from app.modules.identity.service import REVIEW_PERMISSION, IdentityContract, IdentityService
from app.security.authorization import Actor
from app.shared.values import Language, Page, PageWindow

router = APIRouter(tags=["identity"])


def identity_service(
    request: Request, connection: IdentityConnection, identity: AuthenticatedIdentity
) -> IdentityService:
    return IdentityService(request.app.state.database, connection, identity, request.state.request_id)


Service = Annotated[IdentityService, Depends(identity_service)]
Window = Annotated[PageWindow, Query()]
Reviewer = Annotated[Actor, Depends(required_permission(*REVIEW_PERMISSION))]


def page_result(items: list, window: PageWindow, timestamp_field: str) -> dict:
    shown = items[: window.limit]
    if len(items) > window.limit:
        return {"items": shown, "next_before": shown[-1][timestamp_field], "next_id": shown[-1]["id"]}
    return {"items": shown}


@router.post("/me/onboarding", response_model=IdentityContract)
async def onboard(service: Service, body: Enrollment | None = None):
    return service.project(await service.command("onboard", body.model_dump() if body else None))


@router.get("/me/account", response_model=IdentityContract)
async def account(service: Service):
    return await service.current()


@router.get("/me/profile", response_model=Profile)
async def profile(service: Service):
    return await service.command("profile")


@router.patch("/me/profile", response_model=Profile)
async def update_profile(body: ProfileUpdate, service: Service):
    return await service.command("update_profile", body.model_dump(mode="json", exclude_unset=True))


@router.get("/me/student-identifiers", response_model=Page[IdentifierAssignment])
async def identifier_history(window: Window, service: Service):
    items = await service.command("identifiers", window.model_dump(mode="json"))
    return page_result(items, window, "valid_from")


@router.get("/verification-requests/options", response_model=VerificationOptions)
async def verification_options(service: Service, language: Language = "en"):
    return await service.command("options", {"language": language})


@router.get("/verification-requests", response_model=Page[VerificationCase])
async def verification_history(window: Window, service: Service):
    items = await service.command("history", window.model_dump(mode="json"))
    return page_result(items, window, "submitted_at")


@router.post("/verification-requests", response_model=VerificationCase)
async def submit_verification(body: VerificationSubmission, service: Service):
    return await service.command("submit", body.model_dump(mode="json"))


@router.get("/verification-requests/review-queue", response_model=Page[BoardVerificationCase])
async def verification_queue(window: Window, service: Service, reviewer: Reviewer):
    reviewer.require_mfa()
    items = await service.command("review_queue", window.model_dump(mode="json"))
    return page_result(items, window, "submitted_at")


@router.post("/verification-requests/{case_id}/decisions", response_model=BoardVerificationCase)
async def decide_verification(
    case_id: UUID, body: VerificationDecision, service: Service, reviewer: Reviewer
):
    reviewer.require_mfa()
    return await service.command("decide", body.model_dump(mode="json") | {"case_id": str(case_id)})


@router.post("/verification-requests/{case_id}/withdrawals", response_model=VerificationCase)
async def withdraw_verification(case_id: UUID, service: Service):
    return await service.command("withdraw", {"case_id": str(case_id)})
