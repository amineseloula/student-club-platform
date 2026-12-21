"""Audit round 2, step A: findings from the independent verification of PR 70 (E-A01, E-A05/E-A08, E-A11).

Each test first reproduces the defect the verification found, then shows the corrected behavior.
Synthetic people only. Treasurer = subject 1 (records, allocates, verifies, reconciles, pays refunds, manages
fees). President = subject 4 (decides refunds and postings). Student 160 owns dues term 1360 (100.00 DZD).
Academic year 906 is a synthetic future year used only by the fee race.
"""

import asyncio
from datetime import UTC, datetime, timedelta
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
    key,
    ok,
    posting,
    receipt,
    reconcile,
    verify,
)

from app.core.errors import ApiError
from app.modules.finance.schemas import Assessment, CoverageQuery

pytestmark = pytest.mark.postgres

# The step 1 fixtures, shared by name: the HTTP client, module A/B caller and the fixture-role connection.
api, finance, catalog = base.api, base.finance, base.catalog
RACE_YEAR = fixture_id(906)


async def test_a_return_reduces_only_its_own_allocation(api, finance):
    """E-A05/E-A08: paying back one receipt never consumes another receipt's verified credit."""
    dues = await dues_obligation(finance, 10)
    first = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "50", f"r-{uuid4().hex}")
        )
    )
    second = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "50", f"r-{uuid4().hex}")
        )
    )
    [on_first] = await allocate(api, first["id"], (dues, "50"))
    [on_second] = await allocate(api, second["id"], (dues, "50"))
    await verify(api, first["id"], [on_first])
    await verify(api, second["id"], [on_second])
    query = CoverageQuery(source_kind="annual_dues", source_id=fixture_id(1360), person_id=fixture_id(160))
    assert (await finance("coverage", query)).status == "satisfied"

    # The first receipt's 50.00 is reconciled, authorized and paid back.
    await reconcile(api, first["id"], [on_first], "50")
    review = await ok(
        await api(
            "POST",
            "finance/refund-reviews",
            TREASURER,
            json=key() | {"obligation_id": dues, "cause": "other", "basis": "Synthetic overpayment"},
        )
    )
    portion = next(p["id"] for p in review["portions"] if p["allocation_id"] == on_first)
    shares = [{"portion_id": portion, "amount": "50"}]
    decided = await ok(
        await api(
            "POST",
            f"finance/refund-reviews/{review['id']}/decisions",
            PRESIDENT,
            json=key() | {"decision": "authorized", "reason": "Synthetic overpayment", "shares": shares},
        )
    )
    payout = key() | {
        "shares": shares,
        "method": "cash",
        "payout_evidence": "Synthetic signed slip",
        "returned_at": datetime.now(UTC).isoformat(),
    }
    await ok(
        await api(
            "POST",
            f"finance/refund-decisions/{decided['decisions'][0]['id']}/executions",
            TREASURER,
            json=payout,
        )
    )
    paid_back = await finance("coverage", query)
    assert (paid_back.verified, paid_back.returned, paid_back.remaining) == (
        Decimal("50.00"),
        Decimal("50.00"),
        Decimal("50.00"),
    )

    # The receipt shows its returned money apart from what is allocated.
    shown = await ok(await api("GET", f"finance/receipts/{first['id']}", TREASURER))
    assert (shown["allocated"], shown["returned"], shown["allocations"][0]["returned"]) == (
        "50.00",
        "50.00",
        "50.00",
    )
    assert (await ok(await api("GET", f"finance/receipts/{second['id']}", TREASURER)))["returned"] == "0.00"

    # The verification's reproduction: rejecting the first receipt used to drop coverage from 50.00 to 0.00,
    # because the obligation-wide return was taken from the second receipt's credit. It stays 50.00 now.
    await verify(api, first["id"], [on_first], "rejected")
    after = await finance("coverage", query)
    assert (after.verified, after.remaining) == (Decimal("50.00"), Decimal("50.00"))


async def test_conflicting_fee_closures_cannot_both_succeed(api, catalog):
    """E-A01: two closures racing on one open edition: exactly one succeeds and only it is recorded."""
    begins = datetime.now(UTC) + timedelta(days=1)
    edition = key() | {
        "academic_year_id": str(RACE_YEAR),
        "amount": "120",
        "effective_from": begins.isoformat(),
        "reason": "Synthetic fee decision",
    }
    created = await ok(await api("POST", "finance/fee-editions", TREASURER, json=edition))
    path = f"finance/fee-editions/{created['id']}/closures"
    earlier = key() | {"effective_until": (begins + timedelta(days=10)).isoformat(), "reason": "Synthetic A"}
    later = key() | {"effective_until": (begins + timedelta(days=20)).isoformat(), "reason": "Synthetic B"}

    # Hold the year lock so both requests read the edition while it is still open, then let them through.
    async with catalog.connect() as gate:
        await gate.execute(text("BEGIN"))
        await gate.execute(
            text("SELECT pg_advisory_xact_lock(1511, hashtext(:year))"), {"year": str(RACE_YEAR)}
        )
        racing = [
            asyncio.create_task(api("POST", path, TREASURER, json=earlier)),
            asyncio.create_task(api("POST", path, TREASURER, json=later)),
        ]
        for _ in range(100):
            waiting = await gate.scalar(
                text("SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND NOT granted")
            )
            if waiting >= 2:
                break
            await asyncio.sleep(0.05)
        assert waiting >= 2
        await gate.execute(text("COMMIT"))
        results = await asyncio.gather(*racing)

    assert sorted(r.status_code for r in results) == [200, 409]
    winner, loser = (0, 1) if results[0].status_code == 200 else (1, 0)
    chosen = (earlier, later)[winner]
    closed = results[winner].json()
    assert datetime.fromisoformat(closed["effective_until"]) == datetime.fromisoformat(
        chosen["effective_until"]
    )
    # The losing request left no completed record: its retry is refused again, not replayed as a success.
    retry = await api("POST", path, TREASURER, json=(earlier, later)[loser])
    assert retry.status_code == 409 and code(retry) == "conflict"
    # The winner's retry still replays its own result.
    replay = await ok(await api("POST", path, TREASURER, json=chosen))
    assert replay["effective_until"] == closed["effective_until"]


async def test_a_rejected_replacement_can_be_resubmitted(api):
    """E-A11: a rejected replacement frees its correction for one new replacement; a pending one does not."""
    label = {"label": f"Synthetic retry {uuid4().hex[:8]}", "income_proof_required": False}
    category = (await ok(await api("POST", "finance/categories", TREASURER, json=key() | label)))["id"]
    plan = key() | {
        "designation": "Synthetic plan 2036",
        "period_start": "2036-01-01",
        "period_end": "2036-12-31",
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
                "effective_date": "2036-04-02",
                "proof_asset_id": PROOF,
                "shares": [{"category_allocation_id": level, "amount": amount}],
            }
            | extra
        )

    async def decide(movement_id, outcome):
        path = f"finance/movements/{movement_id}/posting-decisions"
        return await ok(await api("POST", path, PRESIDENT, json=posting(outcome)))

    original = await ok(await api("POST", "finance/expenses", TREASURER, json=expense("500")))
    posted = await decide(original["id"], "approved")
    fix = key() | {"reason": "Synthetic: wrong amount on the invoice"}
    correction = await ok(
        await api("POST", f"finance/postings/{posted['posting_id']}/corrections", TREASURER, json=fix)
    )
    chain = await ok(await api("GET", f"finance/corrections/{correction['id']}", TREASURER))
    await decide(chain["reversal"]["id"], "approved")

    first = await ok(
        await api("POST", "finance/expenses", TREASURER, json=expense("450", correction_id=correction["id"]))
    )
    # While the first replacement waits for review, the slot stays taken.
    pending = await api(
        "POST", "finance/expenses", TREASURER, json=expense("440", correction_id=correction["id"])
    )
    assert pending.status_code == 409
    # The reproduction: once that replacement was rejected, the correction could never be completed.
    await decide(first["id"], "rejected")
    second = await ok(
        await api("POST", "finance/expenses", TREASURER, json=expense("440", correction_id=correction["id"]))
    )
    assert (second["nature"], second["correction_id"]) == ("replacement", correction["id"])
    chain = await ok(await api("GET", f"finance/corrections/{correction['id']}", TREASURER))
    assert chain["replacement"]["id"] == second["id"]
    # The rejected movement and its rejection are kept as they were.
    kept = await ok(await api("GET", f"finance/expenses/{first['id']}", TREASURER))
    assert kept["status"] == "rejected"
    # The resubmission is again the only replacement, and it posts after its reversal.
    third = await api(
        "POST", "finance/expenses", TREASURER, json=expense("430", correction_id=correction["id"])
    )
    assert third.status_code == 409
    assert (await decide(second["id"], "approved"))["status"] == "approved"


async def test_an_event_debt_needs_a_hold_with_a_deadline(finance):
    """E-A02: a live hold with no payment deadline assesses nothing (the predicate used to accept it)."""
    model = Assessment(
        source_kind="event", source_id=fixture_id(3123), person_id=fixture_id(157), quoted_amount="1500"
    )
    with pytest.raises(ApiError) as refused:
        await finance("assess_obligation", model)
    assert (refused.value.status, refused.value.code) == (409, "hold_required")
