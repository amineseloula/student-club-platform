"""Finance request and response shapes. Amounts travel as exact DZD strings, never floats."""

from datetime import datetime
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

from app.shared.values import dzd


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


class Command(BaseModel):
    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)


class ReceiptCreate(Command):
    idempotency_key: UUID
    payer_person_id: UUID
    amount: Money
    received_at: AwareDatetime
    method: Literal["cash", "bank_transfer", "other_manual"]
    reference: Reference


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


class Allocation(BaseModel):
    id: UUID
    obligation_id: UUID
    amount: str
    assigned_at: datetime
    standing: str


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


class Obligation(BaseModel):
    id: UUID
    source_kind: Literal["annual_dues", "event"]
    source_id: UUID
    person_id: UUID
    assessed: str
    assessed_at: datetime
    allocated: str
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
    verified: str | None
    approved_relief: str
    outstanding: str
    coverage_status: Literal["satisfied", "unsatisfied", "unavailable"]
