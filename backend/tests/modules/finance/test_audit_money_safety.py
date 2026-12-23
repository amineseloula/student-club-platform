"""Audit corrections, step 1: money safety (E-A03, E-A04, E-A06, E-A07, E-A10).

Synthetic people only. Treasurer = subject 1 (records, allocates, verifies, opens refund reviews, pays out).
President = subject 4 (approves postings, overruns and refund decisions). Students 157-160 hold paid seats
3107-3110 on event 3001 (2000.00 DZD) and dues terms 1357-1360 (100.00 DZD).
"""

import asyncio
import os
from dataclasses import replace
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import httpx
import pytest
from conftest import fixture_id, verified
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.db.database import Database
from app.main import create_app
from app.modules.finance.schemas import Assessment
from app.modules.finance.service import FinanceService

pytestmark = pytest.mark.postgres

TREASURER, PRESIDENT = 1, 4
PROOF, WITHDRAWABLE = str(fixture_id(3301)), fixture_id(3303)


@pytest.fixture
async def api(target, provider):
    settings, _ = target
    app = create_app(
        settings.model_copy(update={"pool_size": 4, "io_timeout_seconds": 10}),
        auth_transport=provider.transport,
    )
    fastapi_app = app.app.app
    async with (
        fastapi_app.router.lifespan_context(fastapi_app),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite/api/v1/") as client,
    ):

        async def request(method, path, subject=None, **kwargs):
            headers = {"Authorization": f"Bearer {provider.state.token(subject)}"} if subject else {}
            return await client.request(method, path, headers=headers, **kwargs)

        yield request


@pytest.fixture
async def finance(target):
    """Module A or B calling finance inside its own transaction."""
    settings, _ = target
    db = Database(settings.model_copy(update={"pool_size": 2}))

    async def call(method, model):
        identity = replace(verified(2), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
        async with db.transaction() as conn:
            return await getattr(FinanceService(db, conn, identity, str(uuid4())), method)(model)

    try:
        yield call
    finally:
        await db.close()


@pytest.fixture
async def catalog(target):
    engine = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        yield engine
    finally:
        await engine.dispose()


def key() -> dict:
    return {"idempotency_key": str(uuid4())}


def code(response) -> str:
    return response.json()["error"]["code"]


async def ok(response):
    assert response.status_code == 200, response.text
    return response.json()


def receipt(person, amount, reference, method="cash", **extra):
    return (
        key()
        | {
            "payer_person_id": str(person),
            "amount": amount,
            "received_at": (datetime.now(UTC) - timedelta(minutes=5)).isoformat(),
            "method": method,
            "reference": reference,
        }
        | extra
    )


async def event_obligation(finance, n):
    model = Assessment(
        source_kind="event",
        source_id=fixture_id(3100 + n),
        person_id=fixture_id(150 + n),
        quoted_amount="2000",
    )
    return str((await finance("assess_obligation", model)).id)


async def dues_obligation(finance, n):
    model = Assessment(
        source_kind="annual_dues", source_id=fixture_id(1350 + n), person_id=fixture_id(150 + n)
    )
    return str((await finance("assess_obligation", model)).id)


async def allocate(api, receipt_id, *parts):
    body = key() | {"allocations": [{"obligation_id": ob, "amount": amount} for ob, amount in parts]}
    result = await ok(await api("POST", f"finance/receipts/{receipt_id}/allocations", TREASURER, json=body))
    return [part["id"] for part in result["allocations"]]


async def verify(api, receipt_id, allocation_ids, finding="verified"):
    body = key() | {
        "finding": finding,
        "evidence_assessment": "Synthetic cash count",
        "allocation_ids": allocation_ids,
    }
    if finding != "verified":
        body["discrepancy_reason"] = "Synthetic mismatch found later"
    return await ok(await api("POST", f"finance/receipts/{receipt_id}/verifications", TREASURER, json=body))


def posting(outcome, version=1):
    return key() | {"expected_version": version, "decision": outcome, "basis": "Synthetic review"}


async def test_duplicate_economic_receipts_are_refused(api):
    """E-A03: a second retry key cannot record the same actual payment again."""
    person = fixture_id(157)
    reference = f"TRX-{uuid4().hex[:10]}"
    first_body = receipt(person, "500", reference, method="bank_transfer")
    first = await ok(await api("POST", "finance/receipts", TREASURER, json=first_body))
    # A retry with the same key still returns the original receipt.
    assert (await ok(await api("POST", "finance/receipts", TREASURER, json=first_body)))["id"] == first["id"]

    # The same bank reference with other spacing or case, another amount or another day is the same transfer.
    spaced = " ".join(reference.lower())
    twice = await api(
        "POST", "finance/receipts", TREASURER, json=receipt(person, "700", spaced, "bank_transfer")
    )
    assert twice.status_code == 409 and code(twice) == "duplicate_receipt"
    # A bank reference cannot be declared "different".
    excuse = receipt(person, "500", reference, "bank_transfer", distinct_payment_reason="Second payment")
    assert (await api("POST", "finance/receipts", TREASURER, json=excuse)).status_code == 422

    # Two racing recorders of one transfer: exactly one receipt is stored.
    racing_reference = f"TRX-{uuid4().hex[:10]}"
    racing = await asyncio.gather(
        *[
            api(
                "POST",
                "finance/receipts",
                TREASURER,
                json=receipt(person, "300", racing_reference, "bank_transfer"),
            )
            for _ in range(2)
        ]
    )
    assert sorted(r.status_code for r in racing) == [200, 409]

    # Cash: same payer, amount, reference and local day is a duplicate unless staff state why it differs.
    cash_reference = f"slip-{uuid4().hex[:8]}"
    await ok(await api("POST", "finance/receipts", TREASURER, json=receipt(person, "100", cash_reference)))
    again = await api("POST", "finance/receipts", TREASURER, json=receipt(person, "100", cash_reference))
    assert again.status_code == 409 and code(again) == "duplicate_receipt"
    declared = receipt(person, "100", cash_reference, distinct_payment_reason="Two separate slips handed in")
    await ok(await api("POST", "finance/receipts", TREASURER, json=declared))
    # A different amount is a different payment.
    await ok(await api("POST", "finance/receipts", TREASURER, json=receipt(person, "101", cash_reference)))


async def test_posting_rechecks_current_verification(api, finance):
    """E-A04: a later negative finding or a changed allocation set blocks recognition."""
    event = await event_obligation(finance, 8)
    dues = await dues_obligation(finance, 8)
    paid = await ok(
        await api(
            "POST",
            "finance/receipts",
            TREASURER,
            json=receipt(fixture_id(158), "2100", f"r-{uuid4().hex[:8]}"),
        )
    )
    first = await allocate(api, paid["id"], (event, "2000"))
    await verify(api, paid["id"], first)
    submit = {"receipt_id": paid["id"], "description": "Synthetic event income"}
    movement = await ok(await api("POST", "finance/movements", TREASURER, json=key() | submit))
    path = f"finance/movements/{movement['id']}/posting-decisions"

    # The remaining 100 is allocated after the verification: the reviewed distribution no longer holds.
    await allocate(api, paid["id"], (dues, "100"))
    changed = await api("POST", path, PRESIDENT, json=posting("approved"))
    assert changed.status_code == 409 and code(changed) == "verification_changed"

    # A later negative finding also blocks it, and a fresh positive review does not revive the old submission.
    every = [
        a["id"]
        for a in (await ok(await api("GET", f"finance/receipts/{paid['id']}", TREASURER)))["allocations"]
    ]
    await verify(api, paid["id"], every, "rejected")
    assert code(await api("POST", path, PRESIDENT, json=posting("approved"))) == "verification_changed"
    await verify(api, paid["id"], every)
    assert code(await api("POST", path, PRESIDENT, json=posting("approved"))) == "verification_changed"

    # Rejecting is still possible; a resubmission bound to the current review posts once.
    assert (await api("POST", path, PRESIDENT, json=posting("rejected"))).status_code == 200
    second = await ok(await api("POST", "finance/movements", TREASURER, json=key() | submit))
    second_path = f"finance/movements/{second['id']}/posting-decisions"
    posted = await ok(await api("POST", second_path, PRESIDENT, json=posting("approved", 2)))
    assert posted["posting_id"]


async def reconcile(api, receipt_id, allocation_ids, amount):
    """The treasury records which allocated money this is (D037), the basis of any refund."""
    body = key() | {
        "fund_status": "allocated",
        "amount": amount,
        "allocation_ids": allocation_ids,
        "instructions": "Synthetic: matched to the named debts",
    }
    return await ok(await api("POST", f"finance/receipts/{receipt_id}/reconciliations", TREASURER, json=body))


async def test_refunds_need_reconciled_money(api, finance):
    """E-A06: authorization and payout need a current, recorded treasury reconciliation, not verification alone."""
    event = await event_obligation(finance, 9)
    paid = await ok(
        await api(
            "POST",
            "finance/receipts",
            TREASURER,
            json=receipt(fixture_id(159), "800", f"r-{uuid4().hex[:8]}"),
        )
    )
    allocations = await allocate(api, paid["id"], (event, "800"))

    # Opening a review of unverified money is allowed: looking at a case moves nothing.
    review = await ok(
        await api(
            "POST",
            "finance/refund-reviews",
            TREASURER,
            json=key() | {"obligation_id": event, "cause": "cancellation", "basis": "Synthetic cancellation"},
        )
    )
    portion = review["portions"][0]["id"]
    assert (review["portions"][0]["verified"], review["portions"][0]["reconciliation_id"]) == (False, None)
    decide = f"finance/refund-reviews/{review['id']}/decisions"
    body = {
        "decision": "authorized",
        "reason": "Synthetic terms",
        "shares": [{"portion_id": portion, "amount": "500"}],
    }
    blocked = await api("POST", decide, PRESIDENT, json=key() | body)
    assert blocked.status_code == 409 and code(blocked) == "unreconciled_funds"
    # Declining needs no reconciled money.
    assert (
        await api("POST", decide, PRESIDENT, json=key() | {"decision": "declined", "reason": "x"})
    ).status_code == 200

    # Round 2: verified money that the treasury has not reconciled is still refused (the original defect).
    await verify(api, paid["id"], allocations)
    unreconciled = await api("POST", decide, PRESIDENT, json=key() | body)
    assert unreconciled.status_code == 409 and code(unreconciled) == "unreconciled_funds"

    # With a recorded reconciliation of this allocation, the review can be authorized.
    basis = await reconcile(api, paid["id"], allocations, "800")
    shown = await ok(await api("GET", f"finance/refund-reviews/{review['id']}", TREASURER))
    assert shown["portions"][0]["reconciliation_id"] == basis["id"]
    decided = await ok(await api("POST", decide, PRESIDENT, json=key() | body))
    decision_id = next(d["id"] for d in decided["decisions"] if d["decision"] == "authorized")

    # A later negative finding blocks the payout, even though the authorization exists.
    await verify(api, paid["id"], allocations, "rejected")
    payout = key() | {
        "shares": [{"portion_id": portion, "amount": "500"}],
        "method": "cash",
        "payout_evidence": "Synthetic signed slip",
        "returned_at": datetime.now(UTC).isoformat(),
    }
    pay = f"finance/refund-decisions/{decision_id}/executions"
    stopped = await api("POST", pay, TREASURER, json=payout)
    assert stopped.status_code == 409 and code(stopped) == "unreconciled_funds"
    # Verifying again is not enough: the reconciliation is older than the newest verification.
    await verify(api, paid["id"], allocations)
    stale = await api("POST", pay, TREASURER, json=key() | payout)
    assert stale.status_code == 409 and code(stale) == "unreconciled_funds"
    # A new reconciliation is evidence the authorizer never saw, so the old decision still cannot be paid.
    await reconcile(api, paid["id"], allocations, "800")
    unseen = await api("POST", pay, TREASURER, json=key() | payout)
    assert unseen.status_code == 409 and code(unseen) == "unreconciled_funds"
    # A new decision on the current evidence (within the 300 still unauthorized) can be paid.
    again = body | {"shares": [{"portion_id": portion, "amount": "300"}]}
    renewed = await ok(await api("POST", decide, PRESIDENT, json=key() | again))
    renewed_id = [d["id"] for d in renewed["decisions"] if d["decision"] == "authorized"][-1]
    # The money goes back after the new decision, so the payout time is after it too.
    payout_300 = payout | {
        "shares": [{"portion_id": portion, "amount": "300"}],
        "returned_at": datetime.now(UTC).isoformat(),
    }
    paid_back = await api(
        "POST", f"finance/refund-decisions/{renewed_id}/executions", TREASURER, json=key() | payout_300
    )
    assert paid_back.status_code == 200, paid_back.text


async def test_budget_reductions_and_posting_rechecks(api, catalog):
    """E-A07 and E-A10: withdrawn proof and stale or unsafe limit edits are refused."""
    label = {"label": f"Synthetic audit {uuid4().hex[:8]}", "income_proof_required": False}
    category = (await ok(await api("POST", "finance/categories", TREASURER, json=key() | label)))["id"]
    plan = key() | {
        "designation": "Synthetic plan 2034",
        "period_start": "2034-01-01",
        "period_end": "2034-12-31",
        "limit": "10000",
        "reason": "Synthetic plan",
    }
    budget = await ok(await api("POST", "finance/budgets", TREASURER, json=plan))
    split = key() | {"category_id": category, "purpose": "Synthetic", "limit": "1000", "reason": "Synthetic"}
    budget = await ok(
        await api("POST", f"finance/budget-levels/{budget['id']}/allocations", TREASURER, json=split)
    )
    level = budget["categories"][0]["id"]

    def expense(amount, proof=PROOF):
        return key() | {
            "description": "Synthetic purchase",
            "amount": amount,
            "effective_date": "2034-03-10",
            "proof_asset_id": proof,
            "shares": [{"category_allocation_id": level, "amount": amount}],
        }

    spent = await ok(await api("POST", "finance/expenses", TREASURER, json=expense("600")))
    revise = f"finance/budget-levels/{level}/revisions"

    def revision(limit, expected=None):
        extra = {} if expected is None else {"expected_revisions": expected}
        return key() | {"limit": limit, "reason": "Synthetic revision"} | extra

    # Round 2 (E-A10): an edit that does not say which revision it saw is refused, so it cannot skip the check.
    blind = await api("POST", revise, TREASURER, json=revision("700"))
    assert blind.status_code == 422
    # E-A10: a reduction below the 600 already reserved is refused; a reduction above it is allowed.
    below = await api("POST", revise, TREASURER, json=revision("599", expected=1))
    assert below.status_code == 409 and code(below) == "budget_exceeded"
    await ok(await api("POST", revise, TREASURER, json=revision("700", expected=1)))
    # An edit made from an outdated view (it saw one revision, there are two now) is a conflict.
    assert (await api("POST", revise, TREASURER, json=revision("800", expected=1))).status_code == 409
    await ok(await api("POST", revise, TREASURER, json=revision("800", expected=2)))
    # After posting, the 600 is spent: the limit still cannot drop below it.
    await ok(
        await api(
            "POST", f"finance/movements/{spent['id']}/posting-decisions", PRESIDENT, json=posting("approved")
        )
    )
    assert code(await api("POST", revise, TREASURER, json=revision("550", expected=3))) == "budget_exceeded"

    # E-A07: D withdraws the proof after submission; posting is refused until a cleared proof exists.
    withdrawn = await ok(
        await api("POST", "finance/expenses", TREASURER, json=expense("100", str(WITHDRAWABLE)))
    )
    async with catalog.begin() as conn:
        await conn.execute(
            text("UPDATE ldc_content.media_asset SET withdrawn_at = now() WHERE media_asset_id = :id"),
            {"id": WITHDRAWABLE},
        )
    path = f"finance/movements/{withdrawn['id']}/posting-decisions"
    refused = await api("POST", path, PRESIDENT, json=posting("approved"))
    assert refused.status_code == 422 and code(refused) == "proof_required"
    assert (await api("POST", path, PRESIDENT, json=posting("rejected"))).status_code == 200
