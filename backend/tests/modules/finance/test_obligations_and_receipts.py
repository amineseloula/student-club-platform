"""Finance E1 against the guarded SQL interface on real PostgreSQL (AT-FIN-001/002/004/017).

Synthetic actors: subject 1 is the fixture treasurer (person 101), subject 2 a verified student
without finance permissions, subjects 51-53 finance-only students (persons 151-153).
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

from app.core.errors import ApiError
from app.db.database import Database
from app.main import create_app
from app.modules.finance.schemas import Assessment
from app.modules.finance.service import FinanceService

pytestmark = pytest.mark.postgres

TREASURER, STUDENT_A, STUDENT_B = 1, 51, 52
PERSON_A, PERSON_B, PERSON_C = fixture_id(151), fixture_id(152), fixture_id(153)
DUES_A, DUES_B = fixture_id(1351), fixture_id(1352)
EVENT_A, EVENT_B_CANCELLED = fixture_id(3101), fixture_id(3102)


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
    """Call FinanceService directly, as module A or B would inside its own transaction."""
    settings, _ = target
    db = Database(settings.model_copy(update={"pool_size": 4}))

    async def assess(subject, **body):
        identity = replace(verified(subject), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
        async with db.transaction() as conn:
            return await FinanceService(db, conn, identity, str(uuid4())).assess_obligation(
                Assessment(**body)
            )

    try:
        yield assess
    finally:
        await db.close()


@pytest.fixture
async def catalog(target):
    engine = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        yield engine
    finally:
        await engine.dispose()


def receipt(payer, amount, **extra):
    return {
        "idempotency_key": str(uuid4()),
        "payer_person_id": str(payer),
        "amount": amount,
        "received_at": (datetime.now(UTC) - timedelta(minutes=5)).isoformat(),
        "method": "cash",
        # Distinct payments carry distinct references (audit E-A03 rejects economic duplicates).
        "reference": f"synthetic-receipt-{uuid4().hex[:12]}",
    } | extra


def allocation(*parts):
    return {
        "idempotency_key": str(uuid4()),
        "allocations": [{"obligation_id": str(obligation), "amount": amount} for obligation, amount in parts],
    }


async def test_assessment_creates_one_obligation_per_source(finance, catalog):
    # AT-FIN-001: concurrent and repeated dues assessment create one 100.00 DZD charge.
    results = await asyncio.gather(
        *(finance(2, source_kind="annual_dues", source_id=DUES_A, person_id=PERSON_A) for _ in range(6))
    )
    assert len({result.id for result in results}) == 1
    dues = results[0]
    assert (dues.assessed, dues.outstanding, dues.person_id) == ("100.00", "100.00", PERSON_A)
    async with catalog.connect() as conn:
        count = text(
            "SELECT count(*) FROM ldc_finance.financial_obligation WHERE annual_membership_id = :term"
        )
        assert await conn.scalar(count, {"term": DUES_A}) == 1

    # The source belongs to another person: denied.
    with pytest.raises(ApiError) as wrong_person:
        await finance(2, source_kind="annual_dues", source_id=DUES_A, person_id=PERSON_B)
    assert wrong_person.value.status == 403

    # AT-FIN-002: an event quote is recorded once; a changed quote conflicts.
    event = await finance(
        2, source_kind="event", source_id=EVENT_A, person_id=PERSON_A, quoted_amount="2000.00"
    )
    assert (event.source_kind, event.assessed) == ("event", "2000.00")
    replay = await finance(
        2, source_kind="event", source_id=EVENT_A, person_id=PERSON_A, quoted_amount="2000"
    )
    assert replay.id == event.id
    for quote in ("1999.99", "2000.01"):
        with pytest.raises(ApiError) as changed:
            await finance(2, source_kind="event", source_id=EVENT_A, person_id=PERSON_A, quoted_amount=quote)
        assert changed.value.status == 409
    with pytest.raises(ApiError) as cancelled:
        await finance(
            2, source_kind="event", source_id=EVENT_B_CANCELLED, person_id=PERSON_B, quoted_amount="2000"
        )
    assert cancelled.value.status == 404


async def test_receipt_recording_is_exact_idempotent_and_staff_only(api, catalog):
    body = receipt(PERSON_B, "3000.00")
    first = await api("POST", "finance/receipts", TREASURER, json=body)
    assert first.status_code == 200, first.text
    data = first.json()
    assert (data["amount"], data["allocated"], data["unallocated"]) == ("3000.00", "0.00", "3000.00")
    assert data["verification"] is None and data["allocations"] == []

    # AT-FIN-004: a retry with the same key returns the same receipt, never a second one.
    again = await api("POST", "finance/receipts", TREASURER, json=body)
    assert again.json()["id"] == data["id"]
    changed = await api("POST", "finance/receipts", TREASURER, json=body | {"amount": "3001"})
    assert changed.status_code == 409
    async with catalog.connect() as conn:
        count = text("SELECT count(*) FROM ldc_finance.payment_receipt WHERE payment_receipt_id = :id")
        assert await conn.scalar(count, {"id": data["id"]}) == 1

    # An unsolicited payment may stay wholly unallocated.
    unsolicited = await api("POST", "finance/receipts", TREASURER, json=receipt(PERSON_C, "100"))
    assert unsolicited.status_code == 200 and unsolicited.json()["unallocated"] == "100.00"

    for invalid in ("1.001", "0", "-5", "1e3", "12,50"):
        response = await api("POST", "finance/receipts", TREASURER, json=receipt(PERSON_B, invalid))
        assert response.status_code == 422, invalid
    future = receipt(PERSON_B, "5", received_at=(datetime.now(UTC) + timedelta(days=1)).isoformat())
    assert (await api("POST", "finance/receipts", TREASURER, json=future)).status_code == 422
    unknown = await api("POST", "finance/receipts", TREASURER, json=receipt(uuid4(), "5"))
    assert unknown.status_code == 404

    # Nobody records their own payment; other students, non-MFA sessions and anonymous callers are denied.
    own = await api("POST", "finance/receipts", TREASURER, json=receipt(fixture_id(101), "5"))
    assert own.status_code == 403
    assert (await api("POST", "finance/receipts", 2, json=receipt(PERSON_B, "5"))).status_code == 403
    assert (await api("POST", "finance/receipts", STUDENT_A, json=receipt(PERSON_B, "5"))).status_code == 403
    no_mfa = await api(
        "POST", "finance/receipts", TREASURER, claims={"aal": "aal1"}, json=receipt(PERSON_B, "5")
    )
    assert no_mfa.status_code == 403
    assert (await api("POST", "finance/receipts", json=receipt(PERSON_B, "5"))).status_code == 401
    assert (await api("GET", f"finance/receipts/{data['id']}", STUDENT_B)).status_code == 403
    assert (await api("GET", f"finance/receipts/{uuid4()}", TREASURER)).status_code == 404


async def test_allocation_splits_one_receipt_within_both_limits(api, finance):
    dues = await finance(2, source_kind="annual_dues", source_id=DUES_A, person_id=PERSON_A)
    event = await finance(
        2, source_kind="event", source_id=EVENT_A, person_id=PERSON_A, quoted_amount="2000.00"
    )
    other = await finance(2, source_kind="annual_dues", source_id=DUES_B, person_id=PERSON_B)

    # AT-FIN-017: 3100 split into 100 dues and 2000 event leaves 1000 unallocated.
    paid = (await api("POST", "finance/receipts", TREASURER, json=receipt(PERSON_A, "3100.00"))).json()
    path = f"finance/receipts/{paid['id']}/allocations"
    body = allocation((dues.id, "100"), (event.id, "2000.00"))
    split = await api("POST", path, TREASURER, json=body)
    assert split.status_code == 200, split.text
    assert (split.json()["allocated"], split.json()["unallocated"]) == ("2100.00", "1000.00")
    assert {part["standing"] for part in split.json()["allocations"]} == {"effective"}
    # A retry with the same key adds nothing.
    assert (await api("POST", path, TREASURER, json=body)).json()["allocated"] == "2100.00"

    # Routine credit is capped at what is still due; cross-student credit is refused.
    over = await api("POST", path, TREASURER, json=allocation((dues.id, "0.01")))
    assert over.status_code == 409 and over.json()["error"]["code"] == "obligation_exceeded"
    foreign = await api("POST", path, TREASURER, json=allocation((other.id, "1")))
    assert foreign.status_code == 409 and foreign.json()["error"]["code"] == "different_student"
    duplicate = allocation((other.id, "1"))
    duplicate["allocations"].append(duplicate["allocations"][0])
    assert (await api("POST", path, TREASURER, json=duplicate)).status_code == 422
    missing = await api("POST", path, TREASURER, json=allocation((uuid4(), "1")))
    assert missing.status_code == 404

    # Allocation is not verification: no coverage yet (E2), so dues stay unsatisfied.
    assert (await api("GET", "me", STUDENT_A)).json()["dues_satisfied"] is False
    staff_view = (await api("GET", f"finance/obligations/{dues.id}", TREASURER)).json()
    assert (staff_view["allocated"], staff_view["outstanding"]) == ("100.00", "0.00")
    assert (await api("POST", path, 2, json=allocation((dues.id, "1")))).status_code == 403


async def test_receipt_limit_and_concurrent_allocations(api, finance):
    dues = await finance(2, source_kind="annual_dues", source_id=DUES_B, person_id=PERSON_B)
    small = (await api("POST", "finance/receipts", TREASURER, json=receipt(PERSON_B, "10"))).json()
    exceeded = await api(
        "POST", f"finance/receipts/{small['id']}/allocations", TREASURER, json=allocation((dues.id, "20"))
    )
    assert exceeded.status_code == 409 and exceeded.json()["error"]["code"] == "receipt_exceeded"

    # Two receipts race for the same 100.00 debt with 60 each: exactly one allocation wins.
    receipts = [
        (await api("POST", "finance/receipts", TREASURER, json=receipt(PERSON_B, "60"))).json()
        for _ in range(2)
    ]
    responses = await asyncio.gather(
        *(
            api(
                "POST",
                f"finance/receipts/{item['id']}/allocations",
                TREASURER,
                json=allocation((dues.id, "60")),
            )
            for item in receipts
        )
    )
    assert sorted(response.status_code for response in responses) == [200, 409]
    view = (await api("GET", f"finance/obligations/{dues.id}", TREASURER)).json()
    assert (view["allocated"], view["outstanding"]) == ("60.00", "40.00")


async def test_students_see_only_their_own_obligations(api, finance):
    await finance(2, source_kind="annual_dues", source_id=DUES_A, person_id=PERSON_A)
    await finance(2, source_kind="event", source_id=EVENT_A, person_id=PERSON_A, quoted_amount="2000")
    await finance(2, source_kind="annual_dues", source_id=DUES_B, person_id=PERSON_B)

    own = await api("GET", "me/financial-obligations", STUDENT_A)
    assert own.status_code == 200
    items = own.json()["items"]
    assert {item["source_id"] for item in items} == {str(DUES_A), str(EVENT_A)}
    assert all("person_id" not in item for item in items)
    first = await api("GET", "me/financial-obligations", STUDENT_A, params={"limit": 1})
    page = first.json()
    assert len(page["items"]) == 1 and page["next_id"] == page["items"][0]["id"]
    second = await api(
        "GET",
        "me/financial-obligations",
        STUDENT_A,
        params={"limit": 1, "before": page["next_before"], "before_id": page["next_id"]},
    )
    assert second.json()["items"][0]["id"] != page["items"][0]["id"] and second.json()["next_id"] is None
    assert {
        item["source_id"]
        for item in (await api("GET", "me/financial-obligations", STUDENT_B)).json()["items"]
    } == {str(DUES_B)}

    staff = await api("GET", f"finance/people/{PERSON_A}/obligations", TREASURER)
    assert staff.status_code == 200 and len(staff.json()["items"]) == 2
    assert (await api("GET", f"finance/people/{PERSON_A}/obligations", STUDENT_B)).status_code == 403
