"""Finance E3: waivers, refunds and posting (AT-FIN-007/008/009/010/011/018, BR-FIN-003/004/008).

Synthetic people only. Treasurer = subject 1 (person 101), president = subject 4 (person 104).
Student 154 (subject 54): dues 1354, event 3104 with expired seat 3201 (refund review).
Student 155 (subject 55): dues 1355, event 3105 (waivers).
Student 156 (subject 56): dues 1356, event 3106 (posting and correction).
"""

import asyncio
import os
from dataclasses import replace
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from uuid import uuid4

import httpx
import pytest
from conftest import fixture_id, verified
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.db.database import Database
from app.main import create_app
from app.modules.finance.schemas import Assessment, CoverageQuery
from app.modules.finance.service import FinanceService

pytestmark = pytest.mark.postgres

TREASURER, PRESIDENT, STUDENT_2 = 1, 4, 2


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

        async def request(method, path, subject=None, *, claims=None, **kwargs):
            headers = (
                {"Authorization": f"Bearer {provider.state.token(subject, extra=claims)}"} if subject else {}
            )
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
            service = FinanceService(db, conn, identity, str(uuid4()))
            return await getattr(service, method)(model)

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


async def outbox_count(catalog, kind, resource):
    async with catalog.connect() as conn:
        query = text("""
            SELECT count(*) FROM ldc_ops.transactional_outbox
            WHERE producer_module = 'finance' AND event_kind = :kind
              AND protected_payload::jsonb->>'resource_id' = :resource
        """)
        return await conn.scalar(query, {"kind": kind, "resource": str(resource)})


async def paid_and_verified(api, person, amount, parts):
    """Treasurer records one receipt, allocates it and verifies the exact distribution.

    Returns the receipt id and {obligation_id: allocation_id}.
    """
    receipt = await api(
        "POST",
        "finance/receipts",
        TREASURER,
        json=key()
        | {
            "payer_person_id": str(person),
            "amount": amount,
            "received_at": (datetime.now(UTC) - timedelta(minutes=5)).isoformat(),
            "method": "cash",
            "reference": f"synthetic-cash-{uuid4().hex[:12]}",
        },
    )
    receipt_id = receipt.json()["id"]
    allocation_ids = {}
    if parts:
        split = await api(
            "POST",
            f"finance/receipts/{receipt_id}/allocations",
            TREASURER,
            json=key()
            | {"allocations": [{"obligation_id": str(ob), "amount": value} for ob, value in parts]},
        )
        assert split.status_code == 200, split.text
        allocation_ids = {part["obligation_id"]: part["id"] for part in split.json()["allocations"]}
    checked = await api(
        "POST",
        f"finance/receipts/{receipt_id}/verifications",
        TREASURER,
        json=key()
        | {
            "finding": "verified",
            "evidence_assessment": "Synthetic cash count matches",
            "allocation_ids": list(allocation_ids.values()),
        },
    )
    assert checked.status_code == 200, checked.text
    return receipt_id, allocation_ids


async def totals(api):
    result = await api("GET", "finance/ledger/totals", TREASURER)
    assert result.status_code == 200, result.text
    return result.json()


async def test_waivers_need_independent_approval(api, finance, catalog):
    person = fixture_id(155)
    event = await finance(
        "assess_obligation",
        Assessment(source_kind="event", source_id=fixture_id(3105), person_id=person, quoted_amount="2000"),
    )
    query = CoverageQuery(source_kind="event", source_id=fixture_id(3105), person_id=person)
    await paid_and_verified(api, person, "1500", [(event.id, "1500")])
    assert (await finance("coverage", query)).remaining == 500

    path = f"finance/obligations/{event.id}/waiver-proposals"
    proposal = {"amount": "500", "justification": "Synthetic hardship case"}
    # Relief never exceeds what is still due, counting pending proposals (D037).
    too_much = await api("POST", path, TREASURER, json=key() | proposal | {"amount": "600"})
    assert too_much.status_code == 409 and too_much.json()["error"]["code"] == "relief_exceeded"
    first = await api("POST", path, TREASURER, json=key() | proposal)
    assert first.status_code == 200 and first.json()["status"] == "pending"
    assert (await api("POST", path, TREASURER, json=key() | proposal | {"amount": "1"})).status_code == 409

    # AT-FIN-010: a pending waiver leaves 500 due.
    assert (await finance("coverage", query)).remaining == 500
    decide = f"finance/waiver-proposals/{first.json()['id']}/decisions"
    # The treasurer cannot decide; a rejection needs a reason.
    assert (await api("POST", decide, TREASURER, json=key() | {"decision": "approved"})).status_code == 403
    assert (await api("POST", decide, PRESIDENT, json=key() | {"decision": "rejected"})).status_code == 422
    rejected = await api(
        "POST", decide, PRESIDENT, json=key() | {"decision": "rejected", "reason": "Missing evidence"}
    )
    assert rejected.status_code == 200 and rejected.json()["status"] == "rejected"
    assert (await finance("coverage", query)).remaining == 500
    # One decision per proposal.
    assert (await api("POST", decide, PRESIDENT, json=key() | {"decision": "approved"})).status_code == 409

    # Approval covers the shortfall without increasing verified money (no cash).
    second = (await api("POST", path, TREASURER, json=key() | proposal)).json()
    body = key() | {"decision": "approved"}
    approved = await api("POST", f"finance/waiver-proposals/{second['id']}/decisions", PRESIDENT, json=body)
    assert approved.status_code == 200 and approved.json()["status"] == "approved"
    covered = await finance("coverage", query)
    assert (covered.status, covered.verified, covered.approved_relief) == ("satisfied", 1500, 500)
    # A replay changes nothing and does not notify twice.
    again = await api("POST", f"finance/waiver-proposals/{second['id']}/decisions", PRESIDENT, json=body)
    assert again.status_code == 200
    assert await outbox_count(catalog, "waiver.decided", event.id) == 2

    # A full approved dues waiver needs no cash.
    dues = await finance(
        "assess_obligation",
        Assessment(source_kind="annual_dues", source_id=fixture_id(1356), person_id=fixture_id(156)),
    )
    assert (await api("GET", "me", 56)).json()["dues_satisfied"] is False
    full = await api(
        "POST",
        f"finance/obligations/{dues.id}/waiver-proposals",
        TREASURER,
        json=key() | {"amount": "100", "justification": "Synthetic full relief"},
    )
    await api(
        "POST",
        f"finance/waiver-proposals/{full.json()['id']}/decisions",
        PRESIDENT,
        json=key() | {"decision": "approved", "reason": "Approved by the board"},
    )
    assert (await api("GET", "me", 56)).json()["dues_satisfied"] is True


async def test_waiver_maker_checker_and_beneficiary(api, finance):
    dues = await finance(
        "assess_obligation",
        Assessment(source_kind="annual_dues", source_id=fixture_id(1355), person_id=fixture_id(155)),
    )
    # The president may propose, but never approves their own proposal.
    own = await api(
        "POST",
        f"finance/obligations/{dues.id}/waiver-proposals",
        PRESIDENT,
        json=key() | {"amount": "40", "justification": "Synthetic"},
    )
    assert own.status_code == 200
    decide = f"finance/waiver-proposals/{own.json()['id']}/decisions"
    assert (await api("POST", decide, PRESIDENT, json=key() | {"decision": "approved"})).status_code == 403
    assert (await api("GET", f"finance/waiver-proposals/{own.json()['id']}", TREASURER)).json()["status"] == (
        "pending"
    )
    # Nobody proposes relief of their own debt (obligation 1901 belongs to the treasurer).
    mine = await api(
        "POST",
        f"finance/obligations/{fixture_id(1901)}/waiver-proposals",
        TREASURER,
        json=key() | {"amount": "1", "justification": "Synthetic"},
    )
    assert mine.status_code == 403
    # Students and AAL1 sessions cannot propose.
    path = f"finance/obligations/{dues.id}/waiver-proposals"
    body = {"amount": "1", "justification": "Synthetic"}
    assert (await api("POST", path, STUDENT_2, json=key() | body)).status_code == 403
    assert (await api("POST", path, TREASURER, claims={"aal": "aal1"}, json=key() | body)).status_code == 403
    assert (await api("POST", path, TREASURER, json=key() | body | {"amount": "1.001"})).status_code == 422


async def test_refund_review_decision_and_partial_payouts(api, finance, catalog):
    person = fixture_id(154)
    dues = await finance(
        "assess_obligation",
        Assessment(source_kind="annual_dues", source_id=fixture_id(1354), person_id=person),
    )
    event = await finance(
        "assess_obligation",
        Assessment(source_kind="event", source_id=fixture_id(3104), person_id=person, quoted_amount="2000"),
    )
    # A mixed receipt: 100 for dues and 800 towards the 2000 hold.
    receipt_id, allocations = await paid_and_verified(
        api, person, "900", [(dues.id, "100"), (event.id, "800")]
    )
    before = await totals(api)

    # AT-FIN-018: expiry of the part-paid hold opens one 800 review, whatever the number of retries.
    expiry = {
        "obligation_id": str(event.id),
        "cause": "expiry",
        "basis": "Payment deadline passed",
        "expired_reservation_id": str(fixture_id(3201)),
    }
    assert (await api("POST", "finance/refund-reviews", PRESIDENT, json=key() | expiry)).status_code == 403
    opened = await api("POST", "finance/refund-reviews", TREASURER, json=key() | expiry)
    assert opened.status_code == 200, opened.text
    review = opened.json()
    assert (review["status"], review["amount_under_review"]) == ("under_review", "800.00")
    assert [(p["allocation_id"], p["verified"]) for p in review["portions"]] == [
        (allocations[str(event.id)], True)
    ]
    repeat = await api("POST", "finance/refund-reviews", TREASURER, json=key() | expiry)
    assert repeat.json()["id"] == review["id"]
    listed = await api("GET", "finance/refund-reviews", TREASURER, params={"obligation_id": str(event.id)})
    assert [item["id"] for item in listed.json()["items"]] == [review["id"]]
    # The case blocks automatic event coverage; the unrelated dues portion is untouched.
    event_query = CoverageQuery(source_kind="event", source_id=fixture_id(3104), person_id=person)
    dues_query = CoverageQuery(source_kind="annual_dues", source_id=fixture_id(1354), person_id=person)
    assert (await finance("coverage", event_query)).status == "unavailable"
    assert (await finance("coverage", dues_query)).status == "satisfied"
    assert await outbox_count(catalog, "refund_review.opened", event.id) == 1
    # The same money cannot be reviewed twice.
    again = await api(
        "POST",
        "finance/refund-reviews",
        TREASURER,
        json=key() | {"obligation_id": str(event.id), "cause": "other", "basis": "Duplicate attempt"},
    )
    assert again.status_code == 409 and again.json()["error"]["code"] == "nothing_to_review"

    portion = review["portions"][0]["id"]
    decide = f"finance/refund-reviews/{review['id']}/decisions"

    def shares(amount):
        return [{"portion_id": portion, "amount": amount}]

    # Audit round 2 (E-A06): the treasury records which allocated money this is before any refund decision.
    reconciled = await api(
        "POST",
        f"finance/receipts/{receipt_id}/reconciliations",
        TREASURER,
        json=key()
        | {
            "fund_status": "allocated",
            "amount": "900",
            "allocation_ids": list(allocations.values()),
            "instructions": "Synthetic: dues and event share as recorded",
        },
    )
    assert reconciled.status_code == 200, reconciled.text

    # The reviewer cannot authorize, and nobody authorizes more than the reviewed portion.
    body = {"decision": "authorized", "reason": "Synthetic terms allow a return"}
    assert (
        await api("POST", decide, TREASURER, json=key() | body | {"shares": shares("600")})
    ).status_code == 403
    excess = await api("POST", decide, PRESIDENT, json=key() | body | {"shares": shares("801")})
    assert excess.status_code == 409 and excess.json()["error"]["code"] == "refund_exceeded"
    decided = await api("POST", decide, PRESIDENT, json=key() | body | {"shares": shares("600")})
    assert decided.status_code == 200 and decided.json()["status"] == "authorized"
    decision_id = decided.json()["decisions"][0]["id"]

    # A review or decision alone moves no money and posts nothing.
    assert (await totals(api)) == before

    pay = f"finance/refund-decisions/{decision_id}/executions"

    def payout(amount):
        return key() | {
            "shares": shares(amount),
            "method": "cash",
            "payout_evidence": "Synthetic signed slip",
            "returned_at": datetime.now(UTC).isoformat(),
        }

    # The authorizer never executes, even with the payout permission.
    assert (await api("POST", pay, PRESIDENT, json=payout("400"))).status_code == 403
    # AT-FIN-011: approve 600 of 800, execute 400 then 200 and reject an additional 1.
    first = await api("POST", pay, TREASURER, json=payout("400"))
    assert first.status_code == 200 and first.json()["status"] == "partially_paid"
    assert (await api("POST", pay, TREASURER, json=payout("200"))).json()["status"] == "paid"
    over = await api("POST", pay, TREASURER, json=payout("1"))
    assert over.status_code == 409 and over.json()["error"]["code"] == "refund_exceeded"

    # A later decision is allowed only within the remaining 200.
    assert (
        await api("POST", decide, PRESIDENT, json=key() | body | {"shares": shares("201")})
    ).status_code == 409
    later = await api("POST", decide, PRESIDENT, json=key() | body | {"shares": shares("200")})
    later_id = later.json()["decisions"][1]["id"]
    # Two racing payouts of 150 against 200 authorized: exactly one succeeds.
    later_pay = f"finance/refund-decisions/{later_id}/executions"
    racing = await asyncio.gather(
        api("POST", later_pay, TREASURER, json=payout("150")),
        api("POST", later_pay, TREASURER, json=payout("150")),
    )
    assert sorted(result.status_code for result in racing) == [200, 409]
    final = (await api("GET", f"finance/refund-reviews/{review['id']}", TREASURER)).json()
    assert (final["authorized"], final["returned"], final["status"]) == ("800.00", "750.00", "partially_paid")

    # Each payout waits for independent posting approval; it then counts once as expense.
    movement = final["decisions"][0]["executions"][0]["movement_id"]
    pending = (await api("GET", f"finance/movements/{movement}", TREASURER)).json()
    assert (pending["status"], pending["nature"], pending["amount"]) == ("submitted", "refund", "400.00")
    assert (await totals(api)) == before
    approve = key() | {"expected_version": 1, "decision": "approved", "basis": "Payout slip checked"}
    posted = await api("POST", f"finance/movements/{movement}/posting-decisions", PRESIDENT, json=approve)
    assert posted.status_code == 200 and posted.json()["status"] == "approved"
    after = await totals(api)
    assert Decimal(after["expense"]) - Decimal(before["expense"]) == 400
    assert await outbox_count(catalog, "refund.executed", review["id"]) == 3


async def test_posting_once_rejection_and_correction(api, finance, catalog):
    person = fixture_id(156)
    event = await finance(
        "assess_obligation",
        Assessment(source_kind="event", source_id=fixture_id(3106), person_id=person, quoted_amount="2000"),
    )
    query = CoverageQuery(source_kind="event", source_id=fixture_id(3106), person_id=person)
    receipt, _ = await paid_and_verified(api, person, "3000", [(event.id, "2000")])
    before = await totals(api)

    submit = {"receipt_id": receipt, "description": "Synthetic event income"}
    body = key() | submit
    created = await api("POST", "finance/movements", TREASURER, json=body)
    assert created.status_code == 200, created.text
    movement = created.json()
    assert (movement["status"], movement["version"], movement["amount"]) == ("submitted", 1, "3000.00")
    # A replay returns the same submission; a second live submission conflicts.
    assert (await api("POST", "finance/movements", TREASURER, json=body)).json()["id"] == movement["id"]
    assert (await api("POST", "finance/movements", TREASURER, json=key() | submit)).status_code == 409

    decide = f"finance/movements/{movement['id']}/posting-decisions"

    def decision(outcome, version=1):
        return key() | {"expected_version": version, "decision": outcome, "basis": "Synthetic review"}

    assert (await api("POST", decide, TREASURER, json=decision("approved"))).status_code == 403
    assert (await api("POST", decide, PRESIDENT, json=decision("approved", 2))).status_code == 409

    # AT-FIN-007: rejecting the posting of a satisfied booking keeps verification and coverage,
    # opens a discrepancy and adds no ledger credit.
    rejected = await api("POST", decide, PRESIDENT, json=decision("rejected"))
    assert (rejected.json()["status"], rejected.json()["discrepancy"]) == ("rejected", "open")
    assert (await finance("coverage", query)).status == "satisfied"
    assert (await api("GET", f"finance/receipts/{receipt}", TREASURER)).json()["verification"] == "verified"
    assert (await totals(api)) == before
    assert (await api("POST", decide, PRESIDENT, json=decision("approved"))).status_code == 409

    # AT-FIN-008: a corrected resubmission posts once; 3000 with a 2000 allocation adds exactly 3000.
    second = (await api("POST", "finance/movements", TREASURER, json=key() | submit)).json()
    assert second["version"] == 2
    approve = decision("approved", 2)
    path = f"finance/movements/{second['id']}/posting-decisions"
    posted = await api("POST", path, PRESIDENT, json=approve)
    assert posted.status_code == 200 and posted.json()["posting_id"]
    assert (await api("POST", path, PRESIDENT, json=approve)).status_code == 200
    assert (await api("POST", path, PRESIDENT, json=decision("approved", 2))).status_code == 409
    after_post = await totals(api)
    assert Decimal(after_post["income"]) - Decimal(before["income"]) == 3000
    assert after_post["postings"] - before["postings"] == 1
    assert await outbox_count(catalog, "ledger.posted", second["id"]) == 1

    # The president holds finance.record in the fixture, but never approves their own submission.
    small, _ = await paid_and_verified(api, person, "50", [])
    own = await api(
        "POST", "finance/movements", PRESIDENT, json=key() | {"receipt_id": small, "description": "x"}
    )
    assert own.status_code == 200
    own_path = f"finance/movements/{own.json()['id']}/posting-decisions"
    assert (await api("POST", own_path, PRESIDENT, json=decision("approved"))).status_code == 403

    # AT-FIN-009: no edits. A correction reverses the original and replaces it with 2900.
    posting = posted.json()["posting_id"]
    fix = key() | {"reason": "Counted 100 too much", "replacement_amount": "2900"}
    correction = await api("POST", f"finance/postings/{posting}/corrections", TREASURER, json=fix)
    assert correction.status_code == 200, correction.text
    chain = correction.json()
    assert (chain["reversal"]["nature"], chain["reversal"]["amount"]) == ("reversal", "3000.00")
    assert (chain["replacement"]["nature"], chain["replacement"]["amount"]) == ("replacement", "2900.00")
    assert chain["reversal"]["effective_date"] == second["effective_date"]
    duplicate = key() | {"reason": "Again"}
    assert (
        await api("POST", f"finance/postings/{posting}/corrections", TREASURER, json=duplicate)
    ).status_code == 409
    # The replacement waits for its reversal, so an incomplete correction never double counts.
    replace_path = f"finance/movements/{chain['replacement']['id']}/posting-decisions"
    reverse_path = f"finance/movements/{chain['reversal']['id']}/posting-decisions"
    assert (await api("POST", replace_path, PRESIDENT, json=decision("approved"))).status_code == 409
    assert (await api("POST", reverse_path, PRESIDENT, json=decision("approved"))).status_code == 200
    assert Decimal((await totals(api))["income"]) == Decimal(before["income"])
    assert (await api("POST", replace_path, PRESIDENT, json=decision("approved"))).status_code == 200
    final = await totals(api)
    assert Decimal(final["income"]) - Decimal(before["income"]) == 2900
    # The original survives unchanged and the chain is traversable.
    original = (await api("GET", f"finance/movements/{second['id']}", TREASURER)).json()
    assert (original["status"], original["amount"], original["posting_id"]) == (
        "approved",
        "3000.00",
        posting,
    )
    stored = (await api("GET", f"finance/corrections/{chain['id']}", TREASURER)).json()
    assert stored["original_posting_id"] == posting and stored["replacement"]["status"] == "approved"
    # Periods are [from, to): yesterday's period excludes today's postings.
    today = date.fromisoformat(original["accounting_date"])
    yesterday = await api(
        "GET",
        "finance/ledger/totals",
        TREASURER,
        params={"from_date": (today - timedelta(days=1)).isoformat(), "to_date": today.isoformat()},
    )
    assert yesterday.status_code == 200 and yesterday.json()["postings"] == 0

    # Ledger facts cannot be edited or deleted by the finance owner or the application runtime.
    async with catalog.connect() as conn:
        for table in ("ledger_posting", "posting_decision", "financial_movement", "financial_correction"):
            for role, right in (
                ("ldc_finance_owner", "UPDATE"),
                ("ldc_finance_owner", "DELETE"),
                ("ldc_app_runtime", "INSERT"),
            ):
                allowed = await conn.scalar(
                    text("SELECT has_table_privilege(:role, :table, :right)"),
                    {"role": role, "table": f"ldc_finance.{table}", "right": right},
                )
                assert allowed is False, (role, table, right)
