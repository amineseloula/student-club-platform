"""Finance request and response shapes. Amounts travel as exact DZD strings, never floats."""

from datetime import date, datetime
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID

from pydantic import (
    AfterValidator,
    AwareDatetime,
    BaseModel,
    ConfigDict,
    Field,
    StringConstraints,
    model_validator,
)

from app.shared.values import PageWindow, dzd


def positive_dzd(value: str) -> str:
    # dzd() rejects more than two decimals; the guarded SQL checks the same rule again.
    if dzd(value) <= 0:
        raise ValueError("A positive DZD amount is required")
    return value


Money = Annotated[
    str,
    StringConstraints(pattern=r"^(0|[1-9][0-9]{0,15})([.][0-9]{1,2})?$"),
    AfterValidator(positive_dzd),
]
Reference = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200, pattern=r"^[^\x00]+$")
]
Note = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000, pattern=r"^[^\x00]+$")
]


class Command(BaseModel):
    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)


class ReceiptCreate(Command):
    idempotency_key: UUID
    payer_person_id: UUID
    amount: Money
    received_at: AwareDatetime
    method: Literal["cash", "bank_transfer", "other_manual"]
    reference: Reference
    # Audit E-A03: a second cash or manual payment that looks identical needs a stated reason.
    distinct_payment_reason: Note | None = None


class AllocationPart(Command):
    obligation_id: UUID
    amount: Money


class AllocationRequest(Command):
    idempotency_key: UUID
    allocations: list[AllocationPart] = Field(min_length=1, max_length=20)


class Assessment(Command):
    """Sent by module A (annual dues) or B (paid event hold) inside their own transaction."""

    source_kind: Literal["annual_dues", "event"]
    source_id: UUID
    person_id: UUID
    quoted_amount: Money | None = None


class VerificationRequest(Command):
    """The treasurer's finding on one receipt and the exact allocations that were checked."""

    idempotency_key: UUID
    finding: Literal["verified", "rejected"]
    evidence_assessment: Annotated[
        str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000, pattern=r"^[^\x00]+$")
    ]
    discrepancy_reason: (
        Annotated[
            str,
            StringConstraints(strip_whitespace=True, min_length=1, max_length=2000, pattern=r"^[^\x00]+$"),
        ]
        | None
    ) = None
    allocation_ids: list[UUID] = Field(max_length=50)

    @model_validator(mode="after")
    def rejection_has_reason(self) -> "VerificationRequest":
        if self.finding == "rejected" and self.discrepancy_reason is None:
            raise ValueError("A rejected verification needs a discrepancy reason")
        return self


class CoverageQuery(Command):
    """Sent by module A or B: which source, and the person they resolved as its owner."""

    source_kind: Literal["annual_dues", "event"]
    source_id: UUID
    person_id: UUID


class Coverage(BaseModel):
    """E -> A/B contract. 'denied' and 'unavailable' carry no amounts."""

    status: Literal["satisfied", "unsatisfied", "denied", "unavailable"]
    obligation_id: UUID | None = None
    source_version: int | None = None
    as_of: datetime | None = None
    assessed: Decimal | None = None
    verified: Decimal | None = None
    approved_relief: Decimal | None = None
    remaining: Decimal | None = None
    # Audit E-A05/E-A08: money paid back by a refund no longer counts towards the debt.
    returned: Decimal | None = None


class Allocation(BaseModel):
    id: UUID
    obligation_id: UUID
    amount: str
    assigned_at: datetime
    standing: str
    # Audit E-A05: originals are never edited. A correction adds a 'reversal' row that cancels the original
    # and, optionally, a 'replacement' row. Only 'live' rows count.
    kind: Literal["original", "reversal", "replacement"] = "original"
    adjusts: UUID | None = None
    correction_reason: str | None = None
    live: bool = True
    # Round 2: money paid back by refunds from this allocation (exact DZD).
    returned: str = "0.00"


class Receipt(BaseModel):
    id: UUID
    payer_person_id: UUID
    amount: str
    received_at: datetime
    method: str
    reference: str
    recorded_at: datetime
    allocated: str
    unallocated: str
    verification: str | None
    allocations: list[Allocation]
    # Audit E-A05: held, allocated and available money never overlap.
    held: str = "0.00"
    available: str | None = None
    # Round 2: money paid back from this receipt, kept apart from what is allocated.
    returned: str = "0.00"
    reconciliations: list["Reconciliation"] = []


class Obligation(BaseModel):
    id: UUID
    source_kind: Literal["annual_dues", "event"]
    source_id: UUID
    person_id: UUID
    assessed: str
    assessed_at: datetime
    allocated: str
    # Audit round 3 (E-A05): money paid back from these allocations; outstanding is net of it.
    returned: str = "0.00"
    verified: str | None
    approved_relief: str
    outstanding: str
    coverage_status: Literal["satisfied", "unsatisfied", "unavailable"]


class OwnObligation(BaseModel):
    """A student's own view: amounts only, no receipt or staff detail (FR-FIN-003)."""

    id: UUID
    source_kind: Literal["annual_dues", "event"]
    source_id: UUID
    assessed: str
    assessed_at: datetime
    allocated: str
    returned: str = "0.00"
    verified: str | None
    approved_relief: str
    outstanding: str
    coverage_status: Literal["satisfied", "unsatisfied", "unavailable"]


# --- E3: waivers (FR-FIN-010) ---------------------------------------------------------------------


class WaiverProposalCreate(Command):
    """The treasurer asks for partial or full relief of one debt, with a reason."""

    idempotency_key: UUID
    amount: Money
    justification: Note


class WaiverDecisionCreate(Command):
    """An independent president approves or rejects one proposal."""

    idempotency_key: UUID
    decision: Literal["approved", "rejected"]
    reason: Note | None = None

    @model_validator(mode="after")
    def rejection_has_reason(self) -> "WaiverDecisionCreate":
        if self.decision == "rejected" and self.reason is None:
            raise ValueError("A rejected waiver needs a reason")
        return self


class Waiver(BaseModel):
    id: UUID
    obligation_id: UUID
    amount: str
    justification: str
    proposed_at: datetime
    status: Literal["pending", "approved", "rejected"]
    decided_at: datetime | None
    reason: str | None


# --- E3: refunds (FR-FIN-011/018) -----------------------------------------------------------------


class ReviewedPortionRequest(Command):
    allocation_id: UUID
    amount: Money


class RefundReviewCreate(Command):
    """Opens one review. Module B passes the released reservation when a part-paid seat expires.

    Without portions, every unreviewed DZD of the obligation's allocations is reviewed.
    """

    idempotency_key: UUID
    obligation_id: UUID
    cause: Literal["expiry", "cancellation", "late_payment", "other"]
    basis: Note
    expired_reservation_id: UUID | None = None
    portions: list[ReviewedPortionRequest] | None = Field(default=None, min_length=1, max_length=50)

    @model_validator(mode="after")
    def reservation_means_expiry(self) -> "RefundReviewCreate":
        if self.expired_reservation_id is not None and self.cause != "expiry":
            raise ValueError("Only an expiry review names a released reservation")
        return self


class ShareRequest(Command):
    portion_id: UUID
    amount: Money


class RefundDecisionCreate(Command):
    """The independent president authorizes amounts against reviewed portions, or declines."""

    idempotency_key: UUID
    decision: Literal["authorized", "declined"]
    reason: Note
    shares: list[ShareRequest] = Field(default_factory=list, max_length=50)

    @model_validator(mode="after")
    def shares_match_decision(self) -> "RefundDecisionCreate":
        if (self.decision == "authorized") != bool(self.shares):
            raise ValueError("Only an authorization lists shares, and it needs at least one")
        return self


class RefundExecutionCreate(Command):
    """A distinct treasury executor records money actually given back, possibly in parts."""

    idempotency_key: UUID
    shares: list[ShareRequest] = Field(min_length=1, max_length=50)
    method: Literal["cash", "bank_transfer", "other_manual"]
    payout_evidence: Note
    returned_at: AwareDatetime


class RefundPortion(BaseModel):
    id: UUID
    allocation_id: UUID
    amount: str
    verified: bool
    authorized: str
    returned: str
    # Audit E-A06 (round 2): the current treasury reconciliation this money stands on; none means it cannot
    # be authorized or paid back yet.
    reconciliation_id: UUID | None = None
    # Audit round 3 (E-A06): authority still held (paid back plus usable unpaid) and what may be authorized.
    committed: str = "0.00"
    available: str = "0.00"


class RefundExecution(BaseModel):
    id: UUID
    amount: str
    returned_at: datetime
    method: str
    movement_id: UUID


class RefundDecision(BaseModel):
    id: UUID
    decision: Literal["authorized", "declined"]
    authorized_amount: str | None
    reason: str
    decided_at: datetime
    executions: list[RefundExecution]
    # Audit round 3 (E-A06): newer treasury evidence makes an authorization unusable; its unpaid part is released.
    current: bool = False
    released: str = "0.00"


class RefundReview(BaseModel):
    id: UUID
    obligation_id: UUID
    cause: str
    basis: str
    expired_reservation_id: UUID | None
    opened_at: datetime
    amount_under_review: str
    authorized: str
    returned: str
    status: Literal[
        "under_review", "declined", "authorized", "partially_paid", "paid", "reauthorization_needed"
    ]
    # Audit E-A08: later money joins the same undecided case; each addition is a new evidence version.
    evidence_version: int = 1
    open: bool = True
    portions: list[RefundPortion]
    decisions: list[RefundDecision]


class RefundReviewQuery(PageWindow):
    obligation_id: UUID | None = None


# --- E3: posting and corrections (FR-FIN-007/008/009) ---------------------------------------------


class MovementCreate(Command):
    """Submit one verified receipt as income for independent posting approval."""

    idempotency_key: UUID
    receipt_id: UUID
    description: Note


class PostingDecisionCreate(Command):
    """The independent president approves or rejects exactly the version that was reviewed."""

    idempotency_key: UUID
    expected_version: int = Field(ge=1)
    decision: Literal["approved", "rejected"]
    basis: Note


class Movement(BaseModel):
    id: UUID
    direction: Literal["income", "expense"]
    nature: Literal["original", "refund", "reversal", "replacement"]
    amount: str
    description: str
    effective_date: date
    version: int
    submitted_at: datetime | None
    receipt_id: UUID | None
    refund_execution_id: UUID | None
    correction_id: UUID | None
    status: Literal["submitted", "approved", "rejected"]
    basis: str | None
    decided_at: datetime | None
    discrepancy: str | None
    posting_id: UUID | None
    posted_at: datetime | None
    accounting_date: date | None


class CorrectionCreate(Command):
    """Reverse one posted effect, optionally replacing it with the corrected amount."""

    idempotency_key: UUID
    reason: Note
    replacement_amount: Money | None = None


class Correction(BaseModel):
    id: UUID
    original_posting_id: UUID
    reason: str
    opened_at: datetime
    reversal: Movement
    replacement: Movement | None


class LedgerQuery(BaseModel):
    """Accounting-date period [from_date, to_date). Either end may be open."""

    model_config = ConfigDict(extra="forbid")
    from_date: date | None = None
    to_date: date | None = None

    @model_validator(mode="after")
    def ordered(self) -> "LedgerQuery":
        if self.from_date and self.to_date and self.to_date <= self.from_date:
            raise ValueError("The period end must be after its start")
        return self


class LedgerTotals(BaseModel):
    """Official totals from approved ledger postings only (allocations never add income)."""

    from_date: date | None = Field(validation_alias="from")
    to_date: date | None = Field(validation_alias="to")
    income: str
    expense: str
    net: str
    postings: int


# --- E4: budgets (FR-FIN-012) ----------------------------------------------------------------------

Label = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=120, pattern=r"^[^\x00]+$")
]


class CategoryCreate(Command):
    idempotency_key: UUID
    label: Label
    income_proof_required: bool


class Category(BaseModel):
    id: UUID
    label: str
    income_proof_required: bool
    active_from: date | None
    retired_on: date | None


class BudgetCreate(Command):
    """An annual plan with its first limit. Plans never overlap."""

    idempotency_key: UUID
    designation: Label
    period_start: date
    period_end: date
    limit: Money
    reason: Note

    @model_validator(mode="after")
    def ordered(self) -> "BudgetCreate":
        if self.period_end <= self.period_start:
            raise ValueError("The plan must end after it starts")
        return self


class AllocationCreate(Command):
    """Under a plan, name a category; under a category allocation, name an event."""

    idempotency_key: UUID
    category_id: UUID | None = None
    event_id: UUID | None = None
    purpose: Note
    limit: Money
    reason: Note

    @model_validator(mode="after")
    def one_child(self) -> "AllocationCreate":
        if (self.category_id is None) == (self.event_id is None):
            raise ValueError("Give exactly one of category_id or event_id")
        return self


class RevisionCreate(Command):
    idempotency_key: UUID
    limit: Money
    reason: Note
    # Audit E-A10: the revision count the editor saw; a newer revision makes this edit a conflict.
    # Round 2: required, so a stale client cannot skip the check by leaving it out.
    expected_revisions: int = Field(ge=1, le=999999)


class LevelAmounts(BaseModel):
    """Allocated limit, limits handed to children, reserved, spent and still available (exact DZD)."""

    limit: str
    revisions: int
    distributed: str
    undistributed: str
    committed: str
    posted: str
    available: str


class EventBudget(LevelAmounts):
    id: UUID
    event_id: UUID
    purpose: str


class CategoryBudget(LevelAmounts):
    id: UUID
    category_id: UUID
    label: str
    purpose: str
    events: list[EventBudget]


class Budget(LevelAmounts):
    id: UUID
    designation: str
    period_start: date
    period_end: date
    standing: str
    categories: list[CategoryBudget]


# --- E4: expenses and overruns (FR-FIN-005/013) ----------------------------------------------------


class ExpenseShare(Command):
    category_allocation_id: UUID
    event_allocation_id: UUID | None = None
    amount: Money


class ExpenseCreate(Command):
    """An expense split exactly across budget levels, with cleared proof from module D."""

    idempotency_key: UUID
    description: Note
    amount: Money
    effective_date: date
    proof_asset_id: UUID
    shares: list[ExpenseShare] = Field(min_length=1, max_length=20)
    overrun_justification: Note | None = None
    # Audit E-A11: the replacement of a corrected budgeted expense names its correction.
    correction_id: UUID | None = None

    @model_validator(mode="after")
    def balanced(self) -> "ExpenseCreate":
        if sum(dzd(share.amount) for share in self.shares) != dzd(self.amount):
            raise ValueError("The shares must add up to the expense amount exactly")
        return self


class OverrunDecisionCreate(Command):
    idempotency_key: UUID
    decision: Literal["approved", "rejected"]
    basis: Note


class ExpenseShareView(BaseModel):
    id: UUID
    category_allocation_id: UUID
    event_allocation_id: UUID | None
    amount: str


class Overrun(BaseModel):
    id: UUID
    level_id: UUID
    excess: str
    justification: str
    status: Literal["pending", "approved", "rejected"]
    stale: bool


class Expense(Movement):
    proof_attached: bool
    shares: list[ExpenseShareView]
    overruns: list[Overrun]


# --- E4: statements and exports (FR-FIN-014/015) ---------------------------------------------------


class StatementCreate(Command):
    """Monthly statements start on the 1st. Annual statements cover twelve months from from_date."""

    idempotency_key: UUID
    period_kind: Literal["monthly", "annual"]
    from_date: date

    @model_validator(mode="after")
    def month_start(self) -> "StatementCreate":
        if self.period_kind == "monthly" and self.from_date.day != 1:
            raise ValueError("A monthly statement starts on the first day of a month")
        return self


class CountAmount(BaseModel):
    count: int
    amount: str


class StatementLine(BaseModel):
    posting_id: UUID
    posted_at: datetime
    accounting_date: date
    effective_date: date
    direction: str
    nature: str
    amount: str
    description: str


class BudgetUse(BaseModel):
    category_allocation_id: UUID
    event_allocation_id: UUID | None
    label: str
    posted: str


class Statement(BaseModel):
    id: UUID
    period_kind: Literal["monthly", "annual"]
    from_date: date
    through_date: date
    scope: str
    as_of: datetime
    issued_at: datetime
    recognition_start: datetime
    next_recognition_start: datetime
    income: str
    expense: str
    net: str
    postings: int
    lines: list[StatementLine]
    pending: CountAmount
    rejected: CountAmount
    approved_relief: str
    verified_collections: str
    budget_use: list[BudgetUse]
    # Audit E-A12: how each operational figure is scoped; all are rebuilt from facts dated at or before as_of.
    measure_scope: dict[str, str] | None = None
    # Round 2 (E-S02): when the figures were frozen. 'issued' = at issuance; 'upgrade' = a statement issued
    # before migration 026, frozen once when that migration ran.
    frozen_at: datetime | None = None
    snapshot_basis: Literal["issued", "upgrade"] | None = None


class StatementSummary(BaseModel):
    id: UUID
    period_kind: str
    from_date: date
    through_date: date
    issued_at: datetime


class ExportCreate(Command):
    idempotency_key: UUID
    format: Literal["pdf", "xlsx"]


class Export(BaseModel):
    id: UUID
    statement_id: UUID
    format: Literal["pdf", "xlsx"]
    # Audit E-A13: 'requested' until a rendition succeeds ('available') or fails ('failed').
    outcome: str
    requested_at: datetime
    produced_at: datetime | None


# --- Audit E-A01: annual fee editions --------------------------------------------------------------


class FeeEditionCreate(Command):
    """A dated dues amount for one academic year. It starts now or later and overlaps no other edition."""

    idempotency_key: UUID
    academic_year_id: UUID
    amount: Money
    effective_from: AwareDatetime
    effective_until: AwareDatetime | None = None
    reason: Note

    @model_validator(mode="after")
    def ordered(self) -> "FeeEditionCreate":
        if self.effective_until is not None and self.effective_until <= self.effective_from:
            raise ValueError("The edition must end after it starts")
        return self


class FeeEditionClose(Command):
    idempotency_key: UUID
    effective_until: AwareDatetime
    reason: Note


class FeeEditionQuery(BaseModel):
    model_config = ConfigDict(extra="forbid")
    academic_year_id: UUID | None = None


class FeeEdition(BaseModel):
    id: UUID
    academic_year_id: UUID
    amount: str
    effective_from: datetime
    effective_until: datetime | None
    assessments: int


# --- Audit E-A05: treasury reconciliation, held funds and allocation corrections -----------------------


class ReconciliationCreate(Command):
    """The treasurer's reconciliation of one receipt (D037).

    'allocated' examines live allocations (their exact total) and is the basis for a redistribution.
    'reserved_for_review' holds unallocated money. 'available' records checked unallocated money.
    'returned' is refused until the Q50 procedure for unmatched money is approved.
    """

    idempotency_key: UUID
    fund_status: Literal["available", "reserved_for_review", "allocated", "returned"]
    amount: Money
    instructions: Note | None = None
    allocation_ids: list[UUID] = Field(default=[], max_length=50)

    @model_validator(mode="after")
    def examined(self) -> "ReconciliationCreate":
        if (self.fund_status == "allocated") != bool(self.allocation_ids):
            raise ValueError("Only an 'allocated' reconciliation names allocations, and it must name some")
        return self


class HoldRelease(Command):
    idempotency_key: UUID
    reason: Note


class RedistributionAuthorization(Command):
    """Independent authorization of a redistribution: not the reconciler and not the payer."""

    idempotency_key: UUID
    evidence: Note


class ReplacementPart(Command):
    obligation_id: UUID
    amount: Money


class AllocationCorrection(Command):
    """A compensating correction of one live allocation, based on an authorized reconciliation."""

    idempotency_key: UUID
    reconciliation_id: UUID
    reason: Note
    replacement: ReplacementPart | None = None


class FundHold(BaseModel):
    id: UUID
    amount: str
    held_at: datetime
    released_at: datetime | None
    release_reason: str | None


class Reconciliation(BaseModel):
    id: UUID
    receipt_id: UUID
    fund_status: str
    amount: str
    reviewed_at: datetime
    instructions: str | None
    authorized: bool
    authorization_evidence: str | None
    allocation_ids: list[UUID]
    holds: list[FundHold]


Receipt.model_rebuild()
