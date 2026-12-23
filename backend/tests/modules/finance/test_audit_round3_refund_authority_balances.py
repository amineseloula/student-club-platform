"""Audit round 3: findings from the second independent verification of PR 70 (E-A05, E-A06).

Each test first reproduces the defect the verification found, then follows the money to its final state.
Synthetic people only. Treasurer = subject 1 (records, allocates, verifies, reconciles, pays refunds).
President = subject 4 (decides refunds and waivers, and approves memberships). Students 161 and 162 own dues
terms 1361 and 1362 (100.00 DZD). Student 166 (subject 66) becomes a member through Package A's real approval.
"""

import asyncio
from dataclasses import replace
from datetime import UTC, datetime
from uuid import uuid4

import pytest
import test_audit_money_safety as base
from conftest import fixture_id, verified
from sqlalchemy import text
from test_audit_money_safety import (
    PRESIDENT,
    TREASURER,
    allocate,
    code,
    dues_obligation,
    key,
    ok,
    receipt,
    reconcile,
    verify,
)

from app.modules.identity.service import IdentityService

pytestmark = pytest.mark.postgres

# The step 1 fixtures, shared by name: the HTTP client, module A/B caller and the fixture-role connection.
api, finance, catalog = base.api, base.finance, base.catalog
APPLICANT = 66
CURRENT_YEAR = fixture_id(904)


async def paid_reviewed_dues(api, finance, n):
    """Dues of 100.00 paid by one verified, reconciled receipt, then opened for a refund review."""
    dues = await dues_obligation(finance, n)
    paid = await ok(
        await api(
            "POST",
            "finance/receipts",
            TREASURER,
            json=receipt(fixture_id(150 + n), "100", f"r-{uuid4().hex}"),
        )
    )
    [allocation] = await allocate(api, paid["id"], (dues, "100"))
    await verify(api, paid["id"], [allocation])
    await reconcile(api, paid["id"], [allocation], "100")
    body = key() | {"obligation_id": dues, "cause": "other", "basis": "Synthetic duplicate payment"}
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=body))
    [portion] = review["portions"]
    return dues, paid["id"], allocation, review["id"], portion["id"]


def authorize(review_id, portion, amount):
    path = f"finance/refund-reviews/{review_id}/decisions"
    shares = [{"portion_id": portion, "amount": amount}]
    return path, key() | {"decision": "authorized", "reason": "Synthetic refund", "shares": shares}


def payout(portion, amount):
    return key() | {
        "shares": [{"portion_id": portion, "amount": amount}],
        "method": "cash",
        "payout_evidence": "Synthetic signed slip",
        "returned_at": datetime.now(UTC).isoformat(),
    }


async def pay(api, decision_id, portion, amount):
    return await api(
        "POST", f"finance/refund-decisions/{decision_id}/executions", TREASURER, json=payout(portion, amount)
    )


async def newer_evidence(api, receipt_id, allocation):
    """Treasury re-checks the receipt and records a new reconciliation: older decisions become unusable."""
    await verify(api, receipt_id, [allocation])
    await reconcile(api, receipt_id, [allocation], "100")


async def released_audits(catalog, decision_id):
    async with catalog.connect() as conn:
        return await conn.scalar(
            text("""
                SELECT count(*) FROM ldc_shared.audit_event
                WHERE action = 'finance.refund.authority_released' AND subject_description::jsonb->>'id' = :id
            """),
            {"id": decision_id},
        )


async def test_stale_full_authority_can_be_authorized_again(api, finance, catalog):
    """E-A06: an authorization made unusable by newer evidence no longer strands the whole portion."""
    _, receipt_id, allocation, review_id, portion = await paid_reviewed_dues(api, finance, 11)
    path, body = authorize(review_id, portion, "100")
    stale = (await ok(await api("POST", path, PRESIDENT, json=body)))["decisions"][0]["id"]

    await newer_evidence(api, receipt_id, allocation)
    # The old decision can no longer pay (round 2 behavior, kept).
    refused = await pay(api, stale, portion, "100")
    assert refused.status_code == 409 and code(refused) == "unreconciled_funds"
    review = await ok(await api("GET", f"finance/refund-reviews/{review_id}", TREASURER))
    assert review["status"] == "reauthorization_needed"
    assert (review["portions"][0]["committed"], review["portions"][0]["available"]) == ("0.00", "100.00")
    assert (review["decisions"][0]["current"], review["decisions"][0]["released"]) == (False, "100.00")

    # The reproduction: a fresh decision for the full portion used to fail with refund_exceeded. Two fresh
    # decisions race for the released 100.00; exactly one wins, and the release is recorded once.
    racing = await asyncio.gather(
        api("POST", path, PRESIDENT, json=authorize(review_id, portion, "100")[1]),
        api("POST", path, PRESIDENT, json=authorize(review_id, portion, "100")[1]),
    )
    assert sorted(r.status_code for r in racing) == [200, 409]
    assert {code(r) for r in racing if r.status_code == 409} == {"refund_exceeded"}
    assert await released_audits(catalog, stale) == 1
    fresh = next(r for r in racing if r.status_code == 200).json()["decisions"][-1]
    assert (fresh["current"], fresh["released"], fresh["authorized_amount"]) == (True, "0.00", "100.00")

    # The fresh decision pays; the old one still cannot, and nothing more can be authorized.
    paid = await ok(await pay(api, fresh["id"], portion, "100"))
    assert (paid["status"], paid["returned"]) == ("paid", "100.00")
    assert (await pay(api, stale, portion, "1")).status_code == 409
    more = await api("POST", path, PRESIDENT, json=authorize(review_id, portion, "1")[1])
    assert more.status_code == 409 and code(more) == "refund_exceeded"
    # The old decision is kept exactly as it was decided, with no execution.
    kept = paid["decisions"][0]
    assert (kept["id"], kept["authorized_amount"], kept["executions"]) == (stale, "100.00", [])
    assert await released_audits(catalog, stale) == 1


async def test_stale_partial_authority_releases_only_the_unpaid_part(api, finance):
    """E-A06: after a partial payout, newer evidence releases only what the old decision had not paid."""
    dues, receipt_id, allocation, review_id, portion = await paid_reviewed_dues(api, finance, 12)
    path, body = authorize(review_id, portion, "100")
    stale = (await ok(await api("POST", path, PRESIDENT, json=body)))["decisions"][0]["id"]
    await ok(await pay(api, stale, portion, "40"))

    await newer_evidence(api, receipt_id, allocation)
    refused = await pay(api, stale, portion, "60")
    assert refused.status_code == 409 and code(refused) == "unreconciled_funds"
    review = await ok(await api("GET", f"finance/refund-reviews/{review_id}", TREASURER))
    assert review["status"] == "reauthorization_needed"
    assert (review["portions"][0]["committed"], review["portions"][0]["available"]) == ("40.00", "60.00")
    assert review["decisions"][0]["released"] == "60.00"

    # The 40.00 already paid stays counted: 61.00 is too much, 60.00 is allowed and paid.
    too_much = await api("POST", path, PRESIDENT, json=authorize(review_id, portion, "61")[1])
    assert too_much.status_code == 409 and code(too_much) == "refund_exceeded"
    fresh = await ok(await api("POST", path, PRESIDENT, json=authorize(review_id, portion, "60")[1]))
    paid = await ok(await pay(api, fresh["decisions"][-1]["id"], portion, "60"))
    assert (paid["status"], paid["returned"], paid["portions"][0]["available"]) == ("paid", "100.00", "0.00")
    assert [len(d["executions"]) for d in paid["decisions"]] == [1, 1]

    # Everything was paid back, so the balance and coverage both show the full debt open again.
    shown = await ok(await api("GET", f"finance/obligations/{dues}", TREASURER))
    assert (shown["allocated"], shown["returned"], shown["outstanding"]) == ("100.00", "100.00", "100.00")
    assert shown["coverage_status"] != "satisfied"


def application():
    return {
        "idempotency_key": str(uuid4()),
        "year_id": str(CURRENT_YEAR),
        "kind": "initial",
        "program_id": str(fixture_id(902)),
        "study_level_id": str(fixture_id(903)),
        "academic_statement": "Synthetic academic statement",
        "policy_edition_id": str(fixture_id(3500)),
        "terms_version": "synthetic-v1",
        "accept_terms": True,
    }


async def standing(target):
    """Package A's participant contract, which reads Finance coverage through the 020 bridge."""
    _, db = target
    identity = replace(verified(APPLICANT), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    async with db.transaction() as conn:
        facts = await IdentityService(db, conn, identity, str(uuid4())).participant()
    return facts.active_membership, facts.dues_satisfied


async def test_returned_dues_can_be_paid_or_waived_again(api, target):
    """E-A05: after a return, balance, payment limit, waiver limit and membership coverage agree."""
    person = fixture_id(166)
    request = await ok(await api("POST", "membership-requests", APPLICANT, json=application()))
    approval = key() | {"outcome": "approved", "reason": "Synthetic board justification"}
    approved = await ok(
        await api("POST", f"membership-requests/{request['id']}/decisions", PRESIDENT, json=approval)
    )
    debts = await ok(await api("GET", f"finance/people/{person}/obligations", TREASURER))
    [dues] = [d["id"] for d in debts["items"] if d["source_id"] == approved["annual_membership_id"]]
    assert await standing(target) == (True, False)

    async def new_receipt(amount):
        body = receipt(person, amount, f"r-{uuid4().hex}")
        return (await ok(await api("POST", "finance/receipts", TREASURER, json=body)))["id"]

    first, second = await new_receipt("50"), await new_receipt("50")
    [on_first] = await allocate(api, first, (dues, "50"))
    [on_second] = await allocate(api, second, (dues, "50"))
    await verify(api, first, [on_first])
    await verify(api, second, [on_second])
    assert await standing(target) == (True, True)

    # The first 50.00 is reconciled, authorized, paid back, and its verification is then rejected.
    await reconcile(api, first, [on_first], "50")
    body = key() | {"obligation_id": dues, "cause": "other", "basis": "Synthetic overpayment"}
    review = await ok(await api("POST", "finance/refund-reviews", TREASURER, json=body))
    portion = next(p["id"] for p in review["portions"] if p["allocation_id"] == on_first)
    path, decision = authorize(review["id"], portion, "50")
    decided = await ok(await api("POST", path, PRESIDENT, json=decision))
    await ok(await pay(api, decided["decisions"][0]["id"], portion, "50"))
    await verify(api, first, [on_first], "rejected")

    # Membership stays active and dues are unsatisfied; every balance now says 50.00 is still due.
    assert await standing(target) == (True, False)
    staff = await ok(await api("GET", f"finance/obligations/{dues}", TREASURER))
    assert (staff["allocated"], staff["returned"], staff["verified"], staff["outstanding"]) == (
        "100.00",
        "50.00",
        "50.00",
        "50.00",
    )
    [own] = [
        o
        for o in (await ok(await api("GET", "me/financial-obligations", APPLICANT)))["items"]
        if o["id"] == dues
    ]
    assert (own["returned"], own["outstanding"]) == ("50.00", "50.00")

    # Returned money is never allocated again, and nothing above what is due is accepted.
    reused = await api(
        "POST",
        f"finance/receipts/{first}/allocations",
        TREASURER,
        json=key() | {"allocations": [{"obligation_id": dues, "amount": "50"}]},
    )
    assert reused.status_code == 409 and code(reused) == "receipt_exceeded"
    third = await new_receipt("60")
    over = await api(
        "POST",
        f"finance/receipts/{third}/allocations",
        TREASURER,
        json=key() | {"allocations": [{"obligation_id": dues, "amount": "60"}]},
    )
    assert over.status_code == 409 and code(over) == "obligation_exceeded"

    # The reproduction, waiver side: relief for the 50.00 still due used to fail with relief_exceeded.
    waivers = f"finance/obligations/{dues}/waiver-proposals"
    proposal = await ok(
        await api(
            "POST", waivers, TREASURER, json=key() | {"amount": "50", "justification": "Synthetic hardship"}
        )
    )
    rejected = key() | {"decision": "rejected", "reason": "Synthetic: the student will pay"}
    await ok(
        await api("POST", f"finance/waiver-proposals/{proposal['id']}/decisions", PRESIDENT, json=rejected)
    )

    # The reproduction, payment side: a new 50.00 used to fail with obligation_exceeded. It now settles the dues.
    [on_third] = await allocate(api, third, (dues, "50"))
    await verify(api, third, [on_third])
    assert await standing(target) == (True, True)
    settled = await ok(await api("GET", f"finance/obligations/{dues}", TREASURER))
    assert (settled["verified"], settled["outstanding"], settled["coverage_status"]) == (
        "100.00",
        "0.00",
        "satisfied",
    )
    # Settled dues accept no further relief or payment.
    extra = await api("POST", waivers, TREASURER, json=key() | {"amount": "1", "justification": "Synthetic"})
    assert extra.status_code == 409 and code(extra) == "relief_exceeded"
    fourth = await new_receipt("1")
    late = await api(
        "POST",
        f"finance/receipts/{fourth}/allocations",
        TREASURER,
        json=key() | {"allocations": [{"obligation_id": dues, "amount": "1"}]},
    )
    assert late.status_code == 409 and code(late) == "obligation_exceeded"
