"""Audit round 5: one refund lifecycle for every portion and instant (E-A06, E-A08).

The fourth independent verification found a review reading 'paid' while an older portion still waited for
reauthorization, and a declined legacy case reopening after later evidence. These tests follow complete cases
through Package A's real approval and 020 bridge, and read the bridge's answer at earlier instants again after
every later event, to show that past answers never change. Synthetic people only. Treasurer = subject 1,
president = subject 4. Students 168 and 169 (subjects 68 and 69) become members during the tests.

Matrix covered here and in the round 3 and round 4 files: single and multiple portions; full and partial payout;
stale and replacement authorizations; evidence before and after the authorization; current decisions (legacy
decisions are rehearsed on an upgraded database, see the report); declines with and without money paid back;
verification after closure; history at earlier instants; final settlement and Package A coverage.
"""

from dataclasses import replace
from datetime import UTC, datetime
from uuid import UUID, uuid4

import pytest
import test_audit_money_safety as base
from conftest import fixture_id, verified
from sqlalchemy import text
from test_audit_money_safety import PRESIDENT, TREASURER, allocate, code, key, ok, receipt, reconcile, verify
from test_audit_round3_refund_authority_balances import application, authorize, pay

from app.modules.identity.service import IdentityService

pytestmark = pytest.mark.postgres

api, finance, catalog = base.api, base.finance, base.catalog
CURRENT_YEAR = fixture_id(904)


class Member:
    """A student approved through Package A, with the dues its approval assessed in Finance."""

    def __init__(self, api, target, catalog, subject):
        self.api, self.target, self.catalog, self.subject = api, target, catalog, subject
        self.person = fixture_id(100 + subject)
        self.instants = []

    async def join(self):
        request = await ok(await self.api("POST", "membership-requests", self.subject, json=application()))
        body = key() | {"outcome": "approved", "reason": "Synthetic board justification"}
        approved = await ok(
            await self.api("POST", f"membership-requests/{request['id']}/decisions", PRESIDENT, json=body)
        )
        self.term = approved["annual_membership_id"]
        debts = await ok(await self.api("GET", f"finance/people/{self.person}/obligations", TREASURER))
        [self.dues] = [d["id"] for d in debts["items"] if d["source_id"] == self.term]

    async def receipt(self, amount):
        body = receipt(self.person, amount, f"r-{uuid4().hex}")
        receipt_id = (await ok(await self.api("POST", "finance/receipts", TREASURER, json=body)))["id"]
        [allocation] = await allocate(self.api, receipt_id, (self.dues, amount))
        await verify(self.api, receipt_id, [allocation])
        return receipt_id, allocation

    async def standing(self):
        """Package A's participant contract: (active membership, dues satisfied)."""
        _, db = self.target
        identity = replace(verified(self.subject), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
        async with db.transaction() as conn:
            facts = await IdentityService(db, conn, identity, str(uuid4())).participant()
        return facts.active_membership, facts.dues_satisfied

    async def obligation(self):
        return await ok(await self.api("GET", f"finance/obligations/{self.dues}", TREASURER))

    async def mark(self):
        """Remember the database clock now, to ask the bridge about this instant again later."""
        async with self.catalog.connect() as conn:
            self.instants.append(await conn.scalar(text("SELECT clock_timestamp()")))

    async def history(self):
        """Package A's 020 bridge at every remembered instant: True, False, or None while on hold."""
        query = text("SELECT membership_contract_test.coverage(:term, :person, :year, :assessed, :instant)")
        async with self.catalog.connect() as conn:
            return [
                await conn.scalar(
                    query,
                    {
                        "term": UUID(self.term),
                        "person": self.person,
                        "year": CURRENT_YEAR,
                        "assessed": UUID(self.dues),
                        "instant": instant,
                    },
                )
                for instant in self.instants
            ]


async def case(api, review_id):
    return await ok(await api("GET", f"finance/refund-reviews/{review_id}", TREASURER))


async def test_an_older_portion_waiting_for_reauthorization_keeps_the_case_open(api, target, catalog):
    """Two portions. The newer decision is paid, then the older one goes stale: the case is not 'paid'."""
    member = Member(api, target, catalog, 68)
    await member.join()
    first, on_first = await member.receipt("50")
    second, on_second = await member.receipt("50")
    assert await member.standing() == (True, True)
    await member.mark()  # 0: settled, no refund case yet

    await reconcile(api, first, [on_first], "50")
    await reconcile(api, second, [on_second], "50")
    body = key() | {"obligation_id": member.dues, "cause": "other", "basis": "Synthetic double payment"}
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=body))
    portions = {p["allocation_id"]: p["id"] for p in review["portions"]}
    older, newer = portions[on_first], portions[on_second]
    path, decision = authorize(review["id"], older, "50")
    old = (await ok(await api("POST", path, PRESIDENT, json=decision)))["decisions"][-1]["id"]
    new = (await ok(await api("POST", path, PRESIDENT, json=authorize(review["id"], newer, "50")[1])))[
        "decisions"
    ][-1]["id"]
    await ok(await pay(api, new, newer, "50"))
    partly = await case(api, review["id"])
    assert (partly["status"], partly["open"]) == ("partially_paid", True)
    await member.mark()  # 1: one portion paid, the other still payable

    # New evidence on the first receipt makes the older, unpaid authorization unusable. The reproduction: the
    # review used to read 'paid' with open = true. Status and open now agree: it waits for a new decision.
    await verify(api, first, [on_first])
    await reconcile(api, first, [on_first], "50")
    waiting = await case(api, review["id"])
    assert (waiting["status"], waiting["open"]) == ("reauthorization_needed", True)
    released = {d["id"]: d["released"] for d in waiting["decisions"]}
    assert (released[old], released[new]) == ("50.00", "0.00")
    stuck = await pay(api, old, older, "50")
    assert stuck.status_code == 409 and code(stuck) == "unreconciled_funds"
    assert await member.standing() == (True, None)
    await member.mark()  # 2: waiting for reauthorization

    # The replacement for the older portion is paid: the case closes.
    fresh = await ok(await api("POST", path, PRESIDENT, json=authorize(review["id"], older, "50")[1]))
    closed = await ok(await pay(api, fresh["decisions"][-1]["id"], older, "50"))
    assert (closed["status"], closed["open"], closed["returned"]) == ("paid", False, "100.00")
    shown = await member.obligation()
    assert (shown["returned"], shown["outstanding"], shown["coverage_status"]) == (
        "100.00",
        "100.00",
        "unsatisfied",
    )
    assert await member.standing() == (True, False)
    await member.mark()  # 3: closed, dues open again

    # Verification after closure changes nothing about the closed case or its past.
    before = await member.history()
    await verify(api, second, [on_second])
    after_check = await case(api, review["id"])
    assert (after_check["status"], after_check["open"]) == ("paid", False)
    await member.mark()  # 4: after the late verification
    assert before == [True, None, None, False]
    assert (await member.history())[:4] == before

    # A fresh payment settles the dues; every earlier answer stays as it was.
    await member.receipt("100")
    assert await member.standing() == (True, True)
    await member.mark()  # 5: settled again
    assert await member.history() == [True, None, None, False, False, True]


async def test_evidence_before_authorization_then_a_decline_after_partial_payout(api, target, catalog):
    """One portion. Evidence first, then authorization, 30.00 paid, newer evidence, decline: closed, 30.00 owed."""
    member = Member(api, target, catalog, 69)
    await member.join()
    paid, on_paid = await member.receipt("100")
    await member.mark()  # 0: settled

    # Reconciled, then verified again before any decision: the reconciliation is no longer current, so no
    # authorization is possible until a newer one is recorded.
    await reconcile(api, paid, [on_paid], "100")
    await verify(api, paid, [on_paid])
    body = key() | {"obligation_id": member.dues, "cause": "other", "basis": "Synthetic overpayment"}
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=body))
    [portion] = [p["id"] for p in review["portions"]]
    path, decision = authorize(review["id"], portion, "100")
    early = await api("POST", path, PRESIDENT, json=decision)
    assert early.status_code == 409 and code(early) == "unreconciled_funds"
    await reconcile(api, paid, [on_paid], "100")
    decided = await ok(await api("POST", path, PRESIDENT, json=authorize(review["id"], portion, "100")[1]))
    stale = decided["decisions"][-1]["id"]
    await ok(await pay(api, stale, portion, "30"))
    await member.mark()  # 1: partly paid, still payable

    await verify(api, paid, [on_paid])
    await reconcile(api, paid, [on_paid], "100")
    waiting = await case(api, review["id"])
    assert (waiting["status"], waiting["open"], waiting["portions"][0]["available"]) == (
        "reauthorization_needed",
        True,
        "70.00",
    )
    await member.mark()  # 2: waiting

    # The board declines the rest: the case closes as paid for the 30.00 that left, and 30.00 is owed again.
    decline = key() | {"decision": "declined", "reason": "Synthetic: no further refund is due"}
    closed = await ok(await api("POST", path, PRESIDENT, json=decline))
    assert (closed["status"], closed["open"], closed["returned"]) == ("paid", False, "30.00")
    shown = await member.obligation()
    assert (shown["returned"], shown["verified"], shown["outstanding"]) == ("30.00", "70.00", "30.00")
    assert await member.standing() == (True, False)
    await member.mark()  # 3: closed by the decline

    # A later verification never reopens the declined case, and the old decision still cannot pay.
    before = await member.history()
    await verify(api, paid, [on_paid])
    late = await case(api, review["id"])
    assert (late["status"], late["open"]) == ("paid", False)
    refused = await pay(api, stale, portion, "70")
    assert refused.status_code == 409 and code(refused) == "unreconciled_funds"
    assert before == [True, None, None, False]
    assert await member.history() == before

    # Settlement restores coverage; the past stays as it was.
    await member.receipt("30")
    assert await member.standing() == (True, True)
    await member.mark()  # 4: settled again
    assert await member.history() == [True, None, None, False, True]
