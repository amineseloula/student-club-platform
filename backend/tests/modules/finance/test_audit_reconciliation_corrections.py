"""Audit corrections, step 3: reconciliation, held funds, corrections and refund cases (E-A05, E-A08, E-A11).

Synthetic people only. Treasurer = subject 1 (records, allocates, verifies, reconciles, opens refund cases).
President = subject 4 (authorizes redistributions, decides refunds and postings). Subject 2 calls finance as
module A or B. Student 157 owns dues term 1357 (100.00 DZD) and seat hold 3217 (2000.00 DZD); student 160
owns seat hold 3220, which the test releases at expiry on module B's behalf.
"""

from decimal import Decimal
from uuid import uuid4

import pytest
import test_audit_money_safety as base
from conftest import fixture_id
from sqlalchemy import text
from test_audit_money_safety import (
    PRESIDENT,
    PROOF,
    TREASURER,
    allocate,
    code,
    dues_obligation,
    event_obligation,
    key,
    ok,
    posting,
    receipt,
    verify,
)

from app.modules.finance.schemas import CoverageQuery

pytestmark = pytest.mark.postgres

# The step 1 fixtures, shared by name: the HTTP client, module A/B caller and the fixture-role connection.
api, finance, catalog = base.api, base.finance, base.catalog


def coverage_of(kind, source, person):
    return CoverageQuery(source_kind=kind, source_id=fixture_id(source), person_id=fixture_id(person))


async def test_holds_and_compensating_allocation_corrections(api, finance):
    """E-A05: held money is disjoint, unmatched returns stay closed, and corrections are compensating."""
    dues, event = await dues_obligation(finance, 7), await event_obligation(finance, 7)
    paid = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(157), "1700", f"r-{uuid4().hex}")
        )
    )
    await allocate(api, paid["id"], (dues, "100"), (event, "1500"))
    # Both rows share one instant, so pick each allocation by its obligation, not by list order.
    split = await ok(await api("GET", f"finance/receipts/{paid['id']}", TREASURER))
    by_debt = {row["obligation_id"]: row["id"] for row in split["allocations"]}
    on_dues, on_event = by_debt[dues], by_debt[event]
    await verify(api, paid["id"], [on_dues, on_event])

    # The 100.00 left on the receipt is held for review: it cannot be allocated until the hold is released.
    reconcile = f"finance/receipts/{paid['id']}/reconciliations"
    held = await ok(
        await api(
            "POST", reconcile, TREASURER, json=key() | {"fund_status": "reserved_for_review", "amount": "100"}
        )
    )
    view = await ok(await api("GET", f"finance/receipts/{paid['id']}", TREASURER))
    assert (view["unallocated"], view["held"], view["available"]) == ("100.00", "100.00", "0.00")
    blocked = await api(
        "POST",
        f"finance/receipts/{paid['id']}/allocations",
        TREASURER,
        json=key() | {"allocations": [{"obligation_id": event, "amount": "50"}]},
    )
    assert blocked.status_code == 409 and code(blocked) == "receipt_exceeded"
    # Q50: returning wholly unmatched money has no approved procedure, so it stays closed.
    returned = await api(
        "POST", reconcile, TREASURER, json=key() | {"fund_status": "returned", "amount": "100"}
    )
    assert returned.status_code == 409 and code(returned) == "policy_pending"
    release = f"finance/fund-holds/{held['holds'][0]['id']}/releases"
    released = await ok(
        await api("POST", release, TREASURER, json=key() | {"reason": "Synthetic check done"})
    )
    assert released["holds"][0]["released_at"] is not None
    again = await api("POST", release, TREASURER, json=key() | {"reason": "Synthetic second release"})
    assert again.status_code == 409
    assert (await ok(await api("GET", f"finance/receipts/{paid['id']}", TREASURER)))["available"] == "100.00"

    # Moving the dues credit needs a reconciliation with instructions and an independent authorization.
    correct = f"finance/allocations/{on_dues}/corrections"
    fix = {
        "reason": "Synthetic: the payer meant the event",
        "replacement": {"obligation_id": event, "amount": "100"},
    }
    assert code(
        await api("POST", correct, TREASURER, json=key() | fix | {"reconciliation_id": held["id"]})
    ) == ("unreconciled_funds")
    examined = await ok(
        await api(
            "POST",
            reconcile,
            TREASURER,
            json=key()
            | {
                "fund_status": "allocated",
                "amount": "100",
                "allocation_ids": [on_dues],
                "instructions": "Move the dues credit to the event debt",
            },
        )
    )
    basis = fix | {"reconciliation_id": examined["id"]}
    assert code(await api("POST", correct, TREASURER, json=key() | basis)) == "unreconciled_funds"
    authorize = f"finance/reconciliations/{examined['id']}/authorizations"
    authorized = await ok(
        await api("POST", authorize, PRESIDENT, json=key() | {"evidence": "Synthetic payer statement"})
    )
    assert authorized["authorized"] is True
    assert (await api("POST", authorize, PRESIDENT, json=key() | {"evidence": "Twice"})).status_code == 409

    corrected = await ok(await api("POST", correct, TREASURER, json=key() | basis))
    rows = {row["id"]: row for row in corrected["allocations"]}
    reversal = next(row for row in rows.values() if row["kind"] == "reversal")
    replacement = next(row for row in rows.values() if row["kind"] == "replacement")
    # The original stays as it was; the reversal and the replacement both point at it.
    assert rows[on_dues]["kind"] == "original" and rows[on_dues]["live"] is False
    assert reversal["adjusts"] == on_dues and replacement["adjusts"] == on_dues
    assert (replacement["obligation_id"], replacement["amount"], replacement["live"]) == (
        event,
        "100.00",
        True,
    )
    # The receipt is conserved: 1500 + 100 allocated, 100 still unallocated.
    assert (corrected["allocated"], corrected["unallocated"]) == ("1600.00", "100.00")
    assert (await api("POST", correct, TREASURER, json=key() | basis)).status_code == 409

    # The dues debt lost its credit at once; the replacement counts only after a new verification.
    dues_cover = await finance("coverage", coverage_of("annual_dues", 1357, 157))
    event_cover = await finance("coverage", coverage_of("event", 3107, 157))
    assert (dues_cover.status, dues_cover.verified) == ("unsatisfied", Decimal("0.00"))
    assert (event_cover.status, event_cover.verified) == ("unsatisfied", Decimal("1500.00"))
    stale = await api(
        "POST",
        f"finance/receipts/{paid['id']}/verifications",
        TREASURER,
        json=key()
        | {"finding": "verified", "evidence_assessment": "Synthetic", "allocation_ids": [on_dues, on_event]},
    )
    assert stale.status_code == 409
    await verify(api, paid["id"], [on_event, replacement["id"]])
    event_cover = await finance("coverage", coverage_of("event", 3107, 157))
    assert (event_cover.verified, event_cover.remaining) == (Decimal("1600.00"), Decimal("400.00"))


async def test_expiry_case_takes_later_money_and_resolves(api, finance, catalog):
    """E-A08: one expiry case per seat takes money paid later, and coverage is unknown only while it is open."""
    event = await event_obligation(finance, 10)
    first = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "800", f"r-{uuid4().hex}")
        )
    )
    await verify(api, first["id"], await allocate(api, first["id"], (event, "800")))
    query = coverage_of("event", 3110, 160)
    assert (await finance("coverage", query)).status == "unsatisfied"

    # Module B releases the unpaid seat at expiry; finance opens the single case for that seat.
    async with catalog.begin() as conn:
        await conn.execute(
            text(
                "UPDATE ldc_event.seat_reservation SET released_at = now(), release_basis = 'expired' "
                "WHERE seat_reservation_id = :id"
            ),
            {"id": fixture_id(3220)},
        )
    case = {
        "obligation_id": event,
        "cause": "expiry",
        "basis": "Synthetic expiry",
        "expired_reservation_id": str(fixture_id(3220)),
    }
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=key() | case))
    assert (review["amount_under_review"], review["evidence_version"], review["open"]) == ("800.00", 1, True)
    assert (await finance("coverage", query)).status == "unavailable"

    # A late payment for the same debt joins the same undecided case as a new evidence version.
    late = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "500", f"r-{uuid4().hex}")
        )
    )
    await verify(api, late["id"], await allocate(api, late["id"], (event, "500")))
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=key() | case))
    assert (review["amount_under_review"], review["evidence_version"]) == ("1300.00", 2)
    assert len(review["portions"]) == 2
    replay = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=key() | case))
    assert (replay["id"], replay["evidence_version"]) == (review["id"], 2)

    # Once decided, the case is resolved and coverage is known again, from the evidence at that instant.
    decision = key() | {"decision": "declined", "reason": "Synthetic: the student keeps the seat credit"}
    decided = await ok(
        await api("POST", f"finance/refund-reviews/{review['id']}/decisions", PRESIDENT, json=decision)
    )
    assert decided["open"] is False
    resolved = await finance("coverage", query)
    assert (resolved.status, resolved.verified, resolved.remaining) == (
        "unsatisfied",
        Decimal("1300.00"),
        Decimal("700.00"),
    )
    # Money arriving after the decision waits for the approved Q49/Q52 rules; nothing is added silently.
    later = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "100", f"r-{uuid4().hex}")
        )
    )
    await allocate(api, later["id"], (event, "100"))
    pending = await api("POST", "finance/refund-reviews", TREASURER, json=key() | case)
    assert pending.status_code == 409 and code(pending) == "policy_pending"


async def test_replacement_expense_names_its_correction(api):
    """E-A11: the replacement of a corrected budgeted expense is linked to its correction, once."""
    label = {"label": f"Synthetic fix {uuid4().hex[:8]}", "income_proof_required": False}
    category = (await ok(await api("POST", "finance/categories", TREASURER, json=key() | label)))["id"]
    plan = key() | {
        "designation": "Synthetic plan 2035",
        "period_start": "2035-01-01",
        "period_end": "2035-12-31",
        "limit": "10000",
        "reason": "Synthetic plan",
    }
    budget = await ok(await api("POST", "finance/budgets", TREASURER, json=plan))
    split = key() | {"category_id": category, "purpose": "Synthetic", "limit": "2000", "reason": "Synthetic"}
    budget = await ok(
        await api("POST", f"finance/budget-levels/{budget['id']}/allocations", TREASURER, json=split)
    )
    level = budget["categories"][0]["id"]

    def expense(amount, **extra):
        return (
            key()
            | {
                "description": "Synthetic purchase",
                "amount": amount,
                "effective_date": "2035-04-02",
                "proof_asset_id": PROOF,
                "shares": [{"category_allocation_id": level, "amount": amount}],
            }
            | extra
        )

    async def post(movement_id):
        path = f"finance/movements/{movement_id}/posting-decisions"
        return await ok(await api("POST", path, PRESIDENT, json=posting("approved")))

    original = await ok(await api("POST", "finance/expenses", TREASURER, json=expense("500")))
    posted = await post(original["id"])
    # A replacement cannot name a correction that does not exist.
    missing = await api(
        "POST", "finance/expenses", TREASURER, json=expense("450", correction_id=str(uuid4()))
    )
    assert missing.status_code == 404
    fix = key() | {"reason": "Synthetic: wrong amount on the invoice"}
    correction = await ok(
        await api("POST", f"finance/postings/{posted['posting_id']}/corrections", TREASURER, json=fix)
    )
    replacement = await ok(
        await api("POST", "finance/expenses", TREASURER, json=expense("450", correction_id=correction["id"]))
    )
    assert (replacement["nature"], replacement["correction_id"]) == ("replacement", correction["id"])
    chain = await ok(await api("GET", f"finance/corrections/{correction['id']}", TREASURER))
    assert chain["replacement"]["id"] == replacement["id"]
    assert chain["reversal"]["id"] and chain["original_posting_id"] == posted["posting_id"]
    # One replacement per correction.
    second = await api(
        "POST", "finance/expenses", TREASURER, json=expense("440", correction_id=correction["id"])
    )
    assert second.status_code == 409
    # The replacement still posts only after its reversal.
    path = f"finance/movements/{replacement['id']}/posting-decisions"
    early = await api("POST", path, PRESIDENT, json=posting("approved"))
    assert early.status_code == 409
    await post(chain["reversal"]["id"])
    assert (await post(replacement["id"]))["status"] == "approved"
