from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request

from app.core.errors import forbidden
from app.dependencies.auth import AuthenticatedIdentity, CurrentActor, IdentityConnection
from app.modules.finance.schemas import (
    AllocationRequest,
    Correction,
    CorrectionCreate,
    LedgerQuery,
    LedgerTotals,
    Movement,
    MovementCreate,
    Obligation,
    OwnObligation,
    PostingDecisionCreate,
    Receipt,
    ReceiptCreate,
    RefundDecisionCreate,
    RefundExecutionCreate,
    RefundReview,
    RefundReviewCreate,
    RefundReviewQuery,
    VerificationRequest,
    Waiver,
    WaiverDecisionCreate,
    WaiverProposalCreate,
)
from app.modules.finance.service import (
    ALLOCATE_PERMISSION,
    RECORD_PERMISSION,
    REFUND_EXECUTE_PERMISSION,
    REFUND_REVIEW_PERMISSION,
    STAFF_PERMISSIONS,
    VALIDATE_PERMISSION,
    VERIFY_PERMISSION,
    WAIVE_PERMISSION,
    FinanceService,
)
from app.security.authorization import Actor
from app.shared.values import Page, PageWindow

router = APIRouter(tags=["finance"])


def finance_service(
    request: Request, connection: IdentityConnection, identity: AuthenticatedIdentity
) -> FinanceService:
    return FinanceService(request.app.state.database, connection, identity, request.state.request_id)


def requires(permission: tuple[str, str, str]):
    """A dependency that needs MFA and one finance permission. The SQL interface checks both again."""

    def check(current: CurrentActor) -> Actor:
        current.require_mfa()
        current.require_permission(*permission)
        return current

    return check


def finance_staff(current: CurrentActor) -> Actor:
    """Any finance permission may read finance records. The SQL interface checks it again."""
    current.require_mfa()
    held = {(grant.permission, grant.operation, grant.scope) for grant in current.facts.grants}
    if not current.facts.student_verified or not held & STAFF_PERMISSIONS:
        raise forbidden()
    return current


Service = Annotated[FinanceService, Depends(finance_service)]
Window = Annotated[PageWindow, Query()]
Recorder = Annotated[Actor, Depends(requires(RECORD_PERMISSION))]
Allocator = Annotated[Actor, Depends(requires(ALLOCATE_PERMISSION))]
Verifier = Annotated[Actor, Depends(requires(VERIFY_PERMISSION))]
Proposer = Annotated[Actor, Depends(requires(WAIVE_PERMISSION))]
Validator = Annotated[Actor, Depends(requires(VALIDATE_PERMISSION))]
Reviewer = Annotated[Actor, Depends(requires(REFUND_REVIEW_PERMISSION))]
Executor = Annotated[Actor, Depends(requires(REFUND_EXECUTE_PERMISSION))]
Staff = Annotated[Actor, Depends(finance_staff)]


def page_result(items: list, window: PageWindow, key: str = "assessed_at") -> dict:
    shown = items[: window.limit]
    if len(items) > window.limit:
        return {"items": shown, "next_before": shown[-1][key], "next_id": shown[-1]["id"]}
    return {"items": shown}


# --- E1/E2: receipts, allocations, verification and obligations --------------------------------------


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


# --- E3: waivers ---------------------------------------------------------------------------------------


@router.post("/finance/obligations/{obligation_id}/waiver-proposals", response_model=Waiver)
async def propose_waiver(obligation_id: UUID, body: WaiverProposalCreate, service: Service, _actor: Proposer):
    return await service.command(
        "propose_waiver", body.model_dump(mode="json") | {"obligation_id": str(obligation_id)}
    )


@router.get("/finance/waiver-proposals/{proposal_id}", response_model=Waiver)
async def waiver(proposal_id: UUID, service: Service, _actor: Staff):
    return await service.command("waiver", {"proposal_id": str(proposal_id)})


@router.post("/finance/waiver-proposals/{proposal_id}/decisions", response_model=Waiver)
async def decide_waiver(proposal_id: UUID, body: WaiverDecisionCreate, service: Service, _actor: Validator):
    return await service.command(
        "decide_waiver", body.model_dump(mode="json") | {"proposal_id": str(proposal_id)}
    )


# --- E3: refund reviews, decisions and payouts -------------------------------------------------------


@router.post("/finance/refund-reviews", response_model=RefundReview)
async def open_refund_review(body: RefundReviewCreate, service: Service, _actor: Reviewer):
    return await service.command("open_refund_review", body.model_dump(mode="json", exclude_none=True))


@router.get("/finance/refund-reviews", response_model=Page[RefundReview])
async def refund_reviews(query: Annotated[RefundReviewQuery, Query()], service: Service, _actor: Staff):
    items = await service.command("refund_reviews", query.model_dump(mode="json", exclude_none=True))
    return page_result(items, query, key="opened_at")


@router.get("/finance/refund-reviews/{review_id}", response_model=RefundReview)
async def refund_review(review_id: UUID, service: Service, _actor: Staff):
    return await service.command("refund_review", {"review_id": str(review_id)})


@router.post("/finance/refund-reviews/{review_id}/decisions", response_model=RefundReview)
async def decide_refund(review_id: UUID, body: RefundDecisionCreate, service: Service, _actor: Validator):
    return await service.command(
        "decide_refund", body.model_dump(mode="json") | {"review_id": str(review_id)}
    )


@router.post("/finance/refund-decisions/{decision_id}/executions", response_model=RefundReview)
async def execute_refund(decision_id: UUID, body: RefundExecutionCreate, service: Service, _actor: Executor):
    return await service.command(
        "execute_refund", body.model_dump(mode="json") | {"decision_id": str(decision_id)}
    )


# --- E3: movements, posting decisions, corrections and official totals -------------------------------


@router.post("/finance/movements", response_model=Movement)
async def submit_movement(body: MovementCreate, service: Service, _actor: Recorder):
    return await service.command("submit_movement", body.model_dump(mode="json"))


@router.get("/finance/movements/{movement_id}", response_model=Movement)
async def movement(movement_id: UUID, service: Service, _actor: Staff):
    return await service.command("movement", {"movement_id": str(movement_id)})


@router.post("/finance/movements/{movement_id}/posting-decisions", response_model=Movement)
async def decide_posting(movement_id: UUID, body: PostingDecisionCreate, service: Service, _actor: Validator):
    return await service.command(
        "decide_posting", body.model_dump(mode="json") | {"movement_id": str(movement_id)}
    )


@router.post("/finance/postings/{posting_id}/corrections", response_model=Correction)
async def open_correction(posting_id: UUID, body: CorrectionCreate, service: Service, _actor: Recorder):
    return await service.command(
        "open_correction", body.model_dump(mode="json", exclude_none=True) | {"posting_id": str(posting_id)}
    )


@router.get("/finance/corrections/{correction_id}", response_model=Correction)
async def correction(correction_id: UUID, service: Service, _actor: Staff):
    return await service.command("correction", {"correction_id": str(correction_id)})


@router.get("/finance/ledger/totals", response_model=LedgerTotals)
async def ledger_totals(query: Annotated[LedgerQuery, Query()], service: Service, _actor: Staff):
    period = query.model_dump(mode="json", exclude_none=True)
    body = {"from": period.get("from_date"), "to": period.get("to_date")}
    return await service.command("ledger_totals", {key: value for key, value in body.items() if value})
