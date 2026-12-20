from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request, Response

from app.core.errors import error_response, forbidden, unavailable
from app.dependencies.auth import AuthenticatedIdentity, CurrentActor, IdentityConnection
from app.modules.finance.exports import render_pdf, render_xlsx
from app.modules.finance.schemas import (
    AllocationCorrection,
    AllocationCreate,
    AllocationRequest,
    Budget,
    BudgetCreate,
    Category,
    CategoryCreate,
    Correction,
    CorrectionCreate,
    Expense,
    ExpenseCreate,
    Export,
    ExportCreate,
    FeeEdition,
    FeeEditionClose,
    FeeEditionCreate,
    FeeEditionQuery,
    HoldRelease,
    LedgerQuery,
    LedgerTotals,
    Movement,
    MovementCreate,
    Obligation,
    OverrunDecisionCreate,
    OwnObligation,
    PostingDecisionCreate,
    Receipt,
    ReceiptCreate,
    Reconciliation,
    ReconciliationCreate,
    RedistributionAuthorization,
    RefundDecisionCreate,
    RefundExecutionCreate,
    RefundReview,
    RefundReviewCreate,
    RefundReviewQuery,
    RevisionCreate,
    Statement,
    StatementCreate,
    StatementSummary,
    VerificationRequest,
    Waiver,
    WaiverDecisionCreate,
    WaiverProposalCreate,
)
from app.modules.finance.service import (
    ALLOCATE_PERMISSION,
    BUDGET_PERMISSION,
    EXPORT_PERMISSION,
    FEES_PERMISSION,
    READ_PERMISSION,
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


def requires_any(*permissions: tuple[str, str, str]):
    """A dependency that needs MFA and at least one of these finance permissions (checked again in SQL)."""

    def check(current: CurrentActor) -> Actor:
        current.require_mfa()
        held = {(grant.permission, grant.operation, grant.scope) for grant in current.facts.grants}
        if not current.facts.student_verified or not held & set(permissions):
            raise forbidden()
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
Planner = Annotated[Actor, Depends(requires(BUDGET_PERMISSION))]
Reader = Annotated[Actor, Depends(requires(READ_PERMISSION))]
Exporter = Annotated[Actor, Depends(requires(EXPORT_PERMISSION))]
Staff = Annotated[Actor, Depends(finance_staff)]
# Audit E-A17: club-wide plans need finance.read or finance.budget; official totals need finance.read.
PlanReader = Annotated[Actor, Depends(requires_any(READ_PERMISSION, BUDGET_PERMISSION))]
FeeManager = Annotated[Actor, Depends(requires(FEES_PERMISSION))]
FeeReader = Annotated[Actor, Depends(requires_any(FEES_PERMISSION, READ_PERMISSION))]
ReconciliationReader = Annotated[
    Actor, Depends(requires_any(VERIFY_PERMISSION, ALLOCATE_PERMISSION, VALIDATE_PERMISSION, READ_PERMISSION))
]


def page_result(items: list, window: PageWindow, key: str = "assessed_at") -> dict:
    shown = items[: window.limit]
    if len(items) > window.limit:
        return {"items": shown, "next_before": shown[-1][key], "next_id": shown[-1]["id"]}
    return {"items": shown}


# --- E1/E2: receipts, allocations, verification and obligations --------------------------------------


@router.post("/finance/receipts", response_model=Receipt)
async def record_receipt(body: ReceiptCreate, service: Service, _actor: Recorder):
    return await service.command("record_receipt", body.model_dump(mode="json", exclude_none=True))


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
async def ledger_totals(query: Annotated[LedgerQuery, Query()], service: Service, _actor: Reader):
    period = query.model_dump(mode="json", exclude_none=True)
    body = {"from": period.get("from_date"), "to": period.get("to_date")}
    return await service.command("ledger_totals", {key: value for key, value in body.items() if value})


# --- E4: categories, budgets and limits ----------------------------------------------------------------


@router.get("/finance/categories", response_model=list[Category])
async def categories(service: Service, _actor: Staff):
    return await service.command("categories")


@router.post("/finance/categories", response_model=Category)
async def create_category(body: CategoryCreate, service: Service, _actor: Planner):
    return await service.command("create_category", body.model_dump(mode="json"))


@router.get("/finance/budgets", response_model=list[Budget])
async def budgets(service: Service, _actor: PlanReader):
    return await service.command("budgets")


@router.post("/finance/budgets", response_model=Budget)
async def create_budget(body: BudgetCreate, service: Service, _actor: Planner):
    return await service.command("create_budget", body.model_dump(mode="json"))


@router.get("/finance/budgets/{budget_id}", response_model=Budget)
async def budget(budget_id: UUID, service: Service, _actor: PlanReader):
    return await service.command("budget", {"budget_id": str(budget_id)})


@router.post("/finance/budget-levels/{parent_id}/allocations", response_model=Budget)
async def allocate_budget(parent_id: UUID, body: AllocationCreate, service: Service, _actor: Planner):
    return await service.command(
        "allocate_budget", body.model_dump(mode="json", exclude_none=True) | {"parent_id": str(parent_id)}
    )


@router.post("/finance/budget-levels/{level_id}/revisions", response_model=Budget)
async def revise_budget(level_id: UUID, body: RevisionCreate, service: Service, _actor: Planner):
    return await service.command(
        "revise_budget", body.model_dump(mode="json", exclude_none=True) | {"level_id": str(level_id)}
    )


# --- E4: expenses and overruns -------------------------------------------------------------------------


@router.post("/finance/expenses", response_model=Expense)
async def submit_expense(body: ExpenseCreate, service: Service, _actor: Recorder):
    return await service.command("submit_expense", body.model_dump(mode="json", exclude_none=True))


@router.get("/finance/expenses/{movement_id}", response_model=Expense)
async def expense(movement_id: UUID, service: Service, _actor: Staff):
    return await service.command("expense", {"movement_id": str(movement_id)})


@router.post("/finance/overruns/{overrun_id}/decisions", response_model=Expense)
async def decide_overrun(overrun_id: UUID, body: OverrunDecisionCreate, service: Service, _actor: Validator):
    return await service.command(
        "decide_overrun", body.model_dump(mode="json") | {"overrun_id": str(overrun_id)}
    )


# --- E4: statements and exports ------------------------------------------------------------------------


@router.post("/finance/statements", response_model=Statement)
async def issue_statement(body: StatementCreate, service: Service, _actor: Reader):
    return await service.command("issue_statement", body.model_dump(mode="json"))


@router.get("/finance/statements", response_model=list[StatementSummary])
async def statements(service: Service, _actor: Reader):
    return await service.command("statements")


@router.get("/finance/statements/{statement_id}", response_model=Statement)
async def statement(statement_id: UUID, service: Service, _actor: Reader):
    return await service.command("statement", {"statement_id": str(statement_id)})


@router.post("/finance/statements/{statement_id}/exports", response_model=Export)
async def request_export(statement_id: UUID, body: ExportCreate, service: Service, _actor: Exporter):
    return await service.command(
        "request_export", body.model_dump(mode="json") | {"statement_id": str(statement_id)}
    )


EXPORT_TYPES = {
    "pdf": ("application/pdf", render_pdf),
    "xlsx": ("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", render_xlsx),
}


@router.get("/finance/exports/{export_id}/file", response_class=Response)
async def export_file(export_id: UUID, request: Request, service: Service, _actor: Exporter):
    """Access is checked again at every download; a user who lost finance.export gets nothing.

    Audit E-A13: the export becomes 'available' only after a rendition succeeds. A failed rendition is
    recorded as 'failed' and answered with 503 without raising, so the request transaction keeps that record.
    """
    target = {"export_id": str(export_id)}
    result = await service.command("export_file", target)
    media_type, render = EXPORT_TYPES[result["export"]["format"]]
    try:
        content = render(result["statement"])
    except (KeyError, ValueError, ArithmeticError, UnicodeError):
        await service.command("complete_export", target | {"outcome": "failed"})
        return error_response(request, unavailable())
    await service.command("complete_export", target | {"outcome": "available"})
    name = f"ldc-statement-{result['statement']['from_date']}.{result['export']['format']}"
    return Response(
        content,
        media_type=media_type,
        headers={
            "Content-Disposition": f'attachment; filename="{name}"',
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


# --- Audit E-A01: annual fee editions --------------------------------------------------------------


@router.get("/finance/fee-editions", response_model=list[FeeEdition])
async def fee_editions(query: Annotated[FeeEditionQuery, Query()], service: Service, _actor: FeeReader):
    return await service.command("fee_editions", query.model_dump(mode="json", exclude_none=True))


@router.post("/finance/fee-editions", response_model=FeeEdition)
async def create_fee_edition(body: FeeEditionCreate, service: Service, _actor: FeeManager):
    return await service.command("create_fee_edition", body.model_dump(mode="json", exclude_none=True))


@router.post("/finance/fee-editions/{edition_id}/closures", response_model=FeeEdition)
async def close_fee_edition(edition_id: UUID, body: FeeEditionClose, service: Service, _actor: FeeManager):
    return await service.command(
        "close_fee_edition", body.model_dump(mode="json") | {"fee_edition_id": str(edition_id)}
    )


# --- Audit E-A05: treasury reconciliation, held funds and allocation corrections -----------------------


@router.post("/finance/receipts/{receipt_id}/reconciliations", response_model=Reconciliation)
async def reconcile_receipt(receipt_id: UUID, body: ReconciliationCreate, service: Service, _actor: Verifier):
    return await service.command(
        "reconcile_receipt", body.model_dump(mode="json", exclude_none=True) | {"receipt_id": str(receipt_id)}
    )


@router.get("/finance/reconciliations/{reconciliation_id}", response_model=Reconciliation)
async def reconciliation(reconciliation_id: UUID, service: Service, _actor: ReconciliationReader):
    return await service.command("reconciliation", {"reconciliation_id": str(reconciliation_id)})


@router.post("/finance/reconciliations/{reconciliation_id}/authorizations", response_model=Reconciliation)
async def authorize_redistribution(
    reconciliation_id: UUID, body: RedistributionAuthorization, service: Service, _actor: Validator
):
    return await service.command(
        "authorize_redistribution",
        body.model_dump(mode="json") | {"reconciliation_id": str(reconciliation_id)},
    )


@router.post("/finance/fund-holds/{hold_id}/releases", response_model=Reconciliation)
async def release_fund_hold(hold_id: UUID, body: HoldRelease, service: Service, _actor: Verifier):
    return await service.command(
        "release_fund_hold", body.model_dump(mode="json") | {"hold_id": str(hold_id)}
    )


@router.post("/finance/allocations/{allocation_id}/corrections", response_model=Receipt)
async def correct_allocation(
    allocation_id: UUID, body: AllocationCorrection, service: Service, _actor: Allocator
):
    return await service.command(
        "correct_allocation",
        body.model_dump(mode="json", exclude_none=True) | {"allocation_id": str(allocation_id)},
    )
