from uuid import UUID

from fastapi import APIRouter

from app.modules.identity.lifecycle_schemas import (
    AccountLifecycleStatus,
    AccountTransition,
    AccountTransitionRequest,
    OwnPrivacyCase,
    PrivacyDecision,
    PrivacySubmission,
    PrivacyWithdrawal,
    StaffPrivacyCase,
)
from app.modules.identity.router import Service, Window, page_result
from app.shared.values import Page

router = APIRouter(tags=["account lifecycle and privacy"])


@router.get("/accounts/{account_id}/lifecycle", response_model=AccountLifecycleStatus)
async def account_lifecycle(account_id: UUID, service: Service):
    return await service.command("lifecycle.status", {"account_id": str(account_id)})


@router.get("/accounts/{account_id}/lifecycle/transitions", response_model=Page[AccountTransition])
async def account_history(account_id: UUID, window: Window, service: Service):
    items = await service.command(
        "lifecycle.history", window.model_dump(mode="json") | {"account_id": str(account_id)}
    )
    return page_result(items, window, "decided_at")


@router.post("/accounts/{account_id}/lifecycle/transitions", response_model=AccountTransition)
async def transition_account(account_id: UUID, body: AccountTransitionRequest, service: Service):
    return await service.command(
        "lifecycle.transition", body.model_dump(mode="json") | {"account_id": str(account_id)}
    )


@router.post("/me/privacy-requests", response_model=OwnPrivacyCase)
async def submit_privacy_request(body: PrivacySubmission, service: Service):
    return await service.command("privacy.submit", body.model_dump(mode="json"))


@router.get("/me/privacy-requests", response_model=Page[OwnPrivacyCase])
async def privacy_history(window: Window, service: Service):
    items = await service.command("privacy.history", window.model_dump(mode="json"))
    return page_result(items, window, "received_at")


@router.get("/me/privacy-requests/{request_id}", response_model=OwnPrivacyCase)
async def own_privacy_case(request_id: UUID, service: Service):
    return await service.command("privacy.detail", {"request_id": str(request_id)})


@router.post("/me/privacy-requests/{request_id}/withdrawals", response_model=OwnPrivacyCase)
async def withdraw_privacy_request(request_id: UUID, body: PrivacyWithdrawal, service: Service):
    return await service.command(
        "privacy.withdraw", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.get("/privacy-requests", response_model=Page[StaffPrivacyCase])
async def privacy_queue(window: Window, service: Service):
    items = await service.command("privacy.queue", window.model_dump(mode="json"))
    return page_result(items, window, "received_at")


@router.get("/privacy-requests/{request_id}", response_model=StaffPrivacyCase)
async def staff_privacy_case(request_id: UUID, service: Service):
    return await service.command("privacy.review", {"request_id": str(request_id)})


@router.post("/privacy-requests/{request_id}/decisions", response_model=StaffPrivacyCase)
async def decide_privacy_request(request_id: UUID, body: PrivacyDecision, service: Service):
    return await service.command(
        "privacy.decide", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )
