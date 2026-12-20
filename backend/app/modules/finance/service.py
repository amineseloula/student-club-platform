"""Access to the guarded finance commands (ldc_finance_api.command) in the caller's transaction."""

import json
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden, unavailable
from app.db.database import Database
from app.modules.finance.schemas import (
    Assessment,
    Coverage,
    CoverageQuery,
    Obligation,
    RefundReview,
    RefundReviewCreate,
)
from app.security.authentication import VerifiedIdentity
from app.shared.operations import Operations

RECORD_PERMISSION = ("finance.record", "record", "payment_receipt")
ALLOCATE_PERMISSION = ("finance.allocate", "allocate", "payment_receipt")
VERIFY_PERMISSION = ("finance.verify", "verify", "payment_receipt")
WAIVE_PERMISSION = ("finance.waive", "propose", "waiver_proposal")
VALIDATE_PERMISSION = ("finance.validate", "validate", "finance_decision")
REFUND_REVIEW_PERMISSION = ("finance.refund_review", "review", "refund_review")
REFUND_EXECUTE_PERMISSION = ("finance.refund_execute", "execute", "refund_execution")
BUDGET_PERMISSION = ("finance.budget", "manage", "budget")
READ_PERMISSION = ("finance.read", "read", "finance_report")
EXPORT_PERMISSION = ("finance.export", "export", "finance_report")
# Audit E-A01: dated annual fee editions.
FEES_PERMISSION = ("finance.fees", "manage", "fee_edition")
STAFF_PERMISSIONS = frozenset(
    {
        RECORD_PERMISSION,
        ALLOCATE_PERMISSION,
        VERIFY_PERMISSION,
        WAIVE_PERMISSION,
        VALIDATE_PERMISSION,
        REFUND_REVIEW_PERMISSION,
        REFUND_EXECUTE_PERMISSION,
        BUDGET_PERMISSION,
        READ_PERMISSION,
        EXPORT_PERMISSION,
        FEES_PERMISSION,
    }
)

COMMAND = text("""
    SELECT ldc_finance_api.command(CAST(:identity AS jsonb), :operation,
                                   CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")

ERRORS = {
    "not_found": (404, "The financial record could not be found."),
    "conflict": (409, "The record has changed or is not in the required state. Reload before trying again."),
    "different_student": (409, "A receipt can only pay obligations of the same student."),
    "receipt_exceeded": (409, "The allocations are larger than the unallocated part of the receipt."),
    "obligation_exceeded": (409, "An allocation is larger than the amount still due."),
    "relief_exceeded": (409, "The relief is larger than the amount still due."),
    "refund_exceeded": (409, "The amount is larger than what remains to review, authorize or return."),
    "nothing_to_review": (409, "No received money remains to review for this obligation."),
    "budget_exceeded": (409, "This goes over a budget limit. An overrun needs a justification and approval."),
    "overrun_unapproved": (409, "Every budget overrun must be approved against the current limit first."),
    "proof_required": (422, "A cleared finance proof document is required."),
    "duplicate_receipt": (409, "This payment is already recorded. A different cash payment needs a reason."),
    "verification_changed": (409, "The payment verification changed since submission. Submit it again."),
    "unreconciled_funds": (
        409,
        "Only verified money, or money reconciled with authorized instructions, can be refunded or moved.",
    ),
    "hold_required": (409, "An event debt needs a live seat hold with an open payment window."),
    "policy_pending": (409, "This step waits for a finance policy that is not approved yet."),
    "invalid_input": (422, "The supplied information is invalid."),
}


class FinanceService:
    def __init__(
        self, database: Database, connection: AsyncConnection, identity: VerifiedIdentity, correlation: str
    ):
        self.database = database
        self.connection = connection
        self.identity = identity
        self.correlation = correlation

    async def command(self, operation: str, body: dict | None = None):
        proof = await self.database.actor_parameters(self.connection, self.identity, operation=operation)
        result = await Operations.execute(
            self.connection,
            COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}),
                "correlation": self.correlation,
            },
        )
        if isinstance(result, dict) and "error" in result:
            code = result["error"]
            if code == "forbidden":
                raise forbidden()
            if code not in ERRORS:
                raise unavailable()
            status, message = ERRORS[code]
            raise ApiError(status, code, message)
        return result

    async def assess_obligation(self, request: Assessment) -> Obligation:
        """For modules A and B only: create or replay the one obligation of a source, in their transaction.

        Finance derives the amount from the source owner's rows. A replay returns the original debt.
        A changed event quote raises 409, and a person who does not own the source raises 403.
        """
        result = await self.command("assess_obligation", request.model_dump(mode="json"))
        return Obligation.model_validate(result)

    async def coverage(self, query: CoverageQuery) -> Coverage:
        """For modules A and B: is this source's debt paid, as of now? Use it in the same transaction
        as the seat or membership decision. Only treasury-verified money and approved relief count;
        posting approval is not needed. A and B still make their own eligibility decision.
        """
        return Coverage.model_validate(await self.command("coverage", query.model_dump(mode="json")))

    async def obligations_of(self, person_id: UUID, window: dict) -> list[dict]:
        return await self.command("person_obligations", window | {"person_id": str(person_id)})

    async def open_refund_review(self, request: RefundReviewCreate) -> RefundReview:
        """For module B: in the same transaction that releases an expired or cancelled seat, open the one
        refund review for the money received. Repeating it for the same reservation returns the same
        review. It never pays anything: review, decision and payout stay separate human steps.
        """
        result = await self.command("open_refund_review", request.model_dump(mode="json"))
        return RefundReview.model_validate(result)
