from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request

from app.core.errors import forbidden
from app.dependencies.auth import AuthenticatedIdentity, CurrentActor, IdentityConnection
from app.modules.finance.schemas import (
    AllocationRequest,
    Obligation,
    OwnObligation,
    Receipt,
    ReceiptCreate,
    VerificationRequest,
)
from app.modules.finance.service import (
    ALLOCATE_PERMISSION,
    RECORD_PERMISSION,
    VERIFY_PERMISSION,
    FinanceService,
)
from app.security.authorization import Actor
from app.shared.values import Page, PageWindow

router = APIRouter(tags=["finance"])


def finance_service(
    request: Request, connection: IdentityConnection, identity: AuthenticatedIdentity
) -> FinanceService:
    return FinanceService(request.app.state.database, connection, identity, request.state.request_id)


def recorder(current: CurrentActor) -> Actor:
    current.require_mfa()
    current.require_permission(*RECORD_PERMISSION)
    return current


def allocator(current: CurrentActor) -> Actor:
    current.require_mfa()
    current.require_permission(*ALLOCATE_PERMISSION)
    return current


def verifier(current: CurrentActor) -> Actor:
    current.require_mfa()
    current.require_permission(*VERIFY_PERMISSION)
    return current


def finance_staff(current: CurrentActor) -> Actor:
    """Any finance permission may read receipts and obligations. The SQL interface checks it again."""
    current.require_mfa()
    held = {(grant.permission, grant.operation, grant.scope) for grant in current.facts.grants}
    if not current.facts.student_verified or not held & {
        RECORD_PERMISSION,
        ALLOCATE_PERMISSION,
        VERIFY_PERMISSION,
    }:
        raise forbidden()
    return current


Service = Annotated[FinanceService, Depends(finance_service)]
Window = Annotated[PageWindow, Query()]
Recorder = Annotated[Actor, Depends(recorder)]
Allocator = Annotated[Actor, Depends(allocator)]
Verifier = Annotated[Actor, Depends(verifier)]
Staff = Annotated[Actor, Depends(finance_staff)]


def page_result(items: list, window: PageWindow) -> dict:
    shown = items[: window.limit]
    if len(items) > window.limit:
        return {"items": shown, "next_before": shown[-1]["assessed_at"], "next_id": shown[-1]["id"]}
    return {"items": shown}


@router.post("/finance/receipts", response_model=Receipt)
async def record_receipt(body: ReceiptCreate, service: Service, _actor: Recorder):
    return await service.command("record_receipt", body.model_dump(mode="json"))


@router.get("/finance/receipts/{receipt_id}", response_model=Receipt)
async def receipt(receipt_id: UUID, service: Service, _actor: Staff):
    return await service.command("receipt", {"receipt_id": str(receipt_id)})


@router.post("/finance/receipts/{receipt_id}/allocations", response_model=Receipt)
async def allocate_receipt(receipt_id: UUID, body: AllocationRequest, service: Service, _actor: Allocator):
    return await service.command(
        "allocate_receipt", body.model_dump(mode="json") | {"receipt_id": str(receipt_id)}
    )


@router.post("/finance/receipts/{receipt_id}/verifications", response_model=Receipt)
async def verify_receipt(receipt_id: UUID, body: VerificationRequest, service: Service, _actor: Verifier):
    return await service.command(
        "verify_receipt", body.model_dump(mode="json") | {"receipt_id": str(receipt_id)}
    )


@router.get("/finance/obligations/{obligation_id}", response_model=Obligation)
async def obligation(obligation_id: UUID, service: Service, _actor: Staff):
    return await service.command("obligation", {"obligation_id": str(obligation_id)})


@router.get("/finance/people/{person_id}/obligations", response_model=Page[Obligation])
async def person_obligations(person_id: UUID, window: Window, service: Service, _actor: Staff):
    items = await service.obligations_of(person_id, window.model_dump(mode="json"))
    return page_result(items, window)


@router.get("/me/financial-obligations", response_model=Page[OwnObligation])
async def my_obligations(window: Window, service: Service):
    items = await service.command("my_obligations", window.model_dump(mode="json"))
    return page_result(items, window)
