"""Audit round 4: finding from the third independent verification of PR 70 (E-A06, E-A08).

A refund case paid in full through a replacement authorization used to stay open forever, so coverage stayed
'unavailable' and Package A reported dues_satisfied = null even after the student paid again. Synthetic people
only. Treasurer = subject 1, president = subject 4. Student 167 (subject 67) becomes a member through Package A's
real approval. Student 163 owns dues term 1363 (100.00 DZD).
"""

from dataclasses import replace
from datetime import UTC, datetime
from uuid import uuid4

import pytest
import test_audit_money_safety as base
from conftest import fixture_id, verified
from test_audit_money_safety import PRESIDENT, TREASURER, allocate, key, ok, receipt, reconcile, verify
from test_audit_round3_refund_authority_balances import application, authorize, paid_reviewed_dues, pay

from app.modules.identity.service import IdentityService

pytestmark = pytest.mark.postgres

api, finance, catalog = base.api, base.finance, base.catalog
APPLICANT = 67


async def standing(target):
    """Package A's participant contract, which reads Finance coverage through the 020 bridge."""
    _, db = target
    identity = replace(verified(APPLICANT), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    async with db.transaction() as conn:
        facts = await IdentityService(db, conn, identity, str(uuid4())).participant()
    return facts.active_membership, facts.dues_satisfied


async def test_a_replaced_refund_closes_its_case_and_settlement_restores_coverage(api, target):
    """E-A06/E-A08: waiting for reauthorization keeps the case open; a fully paid replacement closes it."""
    person = fixture_id(167)
    request = await ok(await api("POST", "membership-requests", APPLICANT, json=application()))
    approval = key() | {"outcome": "approved", "reason": "Synthetic board justification"}
    approved = await ok(
        await api("POST", f"membership-requests/{request['id']}/decisions", PRESIDENT, json=approval)
    )
    debts = await ok(await api("GET", f"finance/people/{person}/obligations", TREASURER))
    [dues] = [d["id"] for d in debts["items"] if d["source_id"] == approved["annual_membership_id"]]

    async def new_receipt(amount):
        body = receipt(person, amount, f"r-{uuid4().hex}")
        return (await ok(await api("POST", "finance/receipts", TREASURER, json=body)))["id"]

    async def obligation():
        return await ok(await api("GET", f"finance/obligations/{dues}", TREASURER))

    async def case(review_id):
        return await ok(await api("GET", f"finance/refund-reviews/{review_id}", TREASURER))

    first, second = await new_receipt("50"), await new_receipt("50")
    [on_first] = await allocate(api, first, (dues, "50"))
    [on_second] = await allocate(api, second, (dues, "50"))
    await verify(api, first, [on_first])
    await verify(api, second, [on_second])
    assert await standing(target) == (True, True)

    # A 50.00 refund of the first receipt is authorized and 20.00 of it is paid.
    await reconcile(api, first, [on_first], "50")
    body = key() | {"obligation_id": dues, "cause": "other", "basis": "Synthetic overpayment"}
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=body))
    portion = next(p["id"] for p in review["portions"] if p["allocation_id"] == on_first)
    path, decision = authorize(review["id"], portion, "50")
    stale = (await ok(await api("POST", path, PRESIDENT, json=decision)))["decisions"][0]["id"]
    await ok(await pay(api, stale, portion, "20"))

    # Newer evidence makes the remaining 30.00 unusable. The case waits for a new decision: it stays open, and
    # coverage stays on hold, because the student's refund is not finished.
    await verify(api, first, [on_first])
    await reconcile(api, first, [on_first], "50")
    waiting = await case(review["id"])
    assert (waiting["status"], waiting["open"]) == ("reauthorization_needed", True)
    assert (await obligation())["coverage_status"] == "unavailable"
    assert await standing(target) == (True, None)

    # The reproduction: the replacement pays the last 30.00, and the case used to stay open (80.00 authorized
    # in total against 50.00 paid). It closes now, and the old decision and both payouts are kept.
    fresh = await ok(await api("POST", path, PRESIDENT, json=authorize(review["id"], portion, "30")[1]))
    closed = await ok(await pay(api, fresh["decisions"][-1]["id"], portion, "30"))
    assert (closed["status"], closed["open"], closed["returned"]) == ("paid", False, "50.00")
    assert [(d["authorized_amount"], len(d["executions"])) for d in closed["decisions"]] == [
        ("50.00", 1),
        ("30.00", 1),
    ]

    # Coverage reports the reopened 50.00, and Package A sees unsatisfied dues, not an unknown answer.
    reopened = await obligation()
    assert (
        reopened["returned"],
        reopened["verified"],
        reopened["outstanding"],
        reopened["coverage_status"],
    ) == (
        "50.00",
        "50.00",
        "50.00",
        "unsatisfied",
    )
    assert await standing(target) == (True, False)

    # A fresh verified payment settles the dues: coverage is satisfied and Package A says dues are satisfied.
    third = await new_receipt("50")
    [on_third] = await allocate(api, third, (dues, "50"))
    await verify(api, third, [on_third])
    settled = await obligation()
    assert (settled["verified"], settled["outstanding"], settled["coverage_status"]) == (
        "100.00",
        "0.00",
        "satisfied",
    )
    assert await standing(target) == (True, True)


async def test_a_decline_after_stale_authority_closes_the_case(api, finance):
    """E-A06/E-A08: the board may also decline instead of authorizing again; that closes the case unpaid."""
    dues, receipt_id, allocation, review_id, portion = await paid_reviewed_dues(api, finance, 13)
    path, body = authorize(review_id, portion, "100")
    await ok(await api("POST", path, PRESIDENT, json=body))
    await verify(api, receipt_id, [allocation])
    await reconcile(api, receipt_id, [allocation], "100")
    waiting = await ok(await api("GET", f"finance/refund-reviews/{review_id}", TREASURER))
    assert (waiting["status"], waiting["open"]) == ("reauthorization_needed", True)

    decline = key() | {"decision": "declined", "reason": "Synthetic: the payment was not a duplicate"}
    closed = await ok(await api("POST", path, PRESIDENT, json=decline))
    assert (closed["status"], closed["open"], closed["returned"]) == ("declined", False, "0.00")
    # Nothing was paid back, so the verified payment covers the dues again.
    shown = await ok(await api("GET", f"finance/obligations/{dues}", TREASURER))
    assert (shown["outstanding"], shown["coverage_status"]) == ("0.00", "satisfied")
