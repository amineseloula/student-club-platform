"""Audit corrections, step 2: callers, read scope, fee editions and holds (E-A01, E-A02, E-A09, E-A17).

Synthetic people only. Treasurer = subject 1 (finance.fees, finance.read). President = subject 4 (finance.read).
Subject 2 holds only the synthetic module-caller capability finance.assess. Student 157 (subject 57) is also a
finance clerk with finance.record only. Students 158-160 (subjects 58-60) own registrations 3120-3122 on event
3005: no hold, an overdue hold, and a live hold quoted 1500 while the current price is 1800.
"""

from dataclasses import replace
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import httpx
import pytest
from conftest import fixture_id, verified

from app.core.errors import ApiError
from app.db.database import Database
from app.main import create_app
from app.modules.finance.schemas import Assessment, CoverageQuery
from app.modules.finance.service import FinanceService

pytestmark = pytest.mark.postgres

TREASURER, PRESIDENT, CALLER, CLERK = 1, 4, 2, 57
YEAR = fixture_id(904)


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
    """Call the module contract as a given principal (the student, or the module-caller capability)."""
    settings, _ = target
    db = Database(settings.model_copy(update={"pool_size": 2}))

    async def call(subject, method, model):
        identity = replace(verified(subject), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
        async with db.transaction() as conn:
            return await getattr(FinanceService(db, conn, identity, str(uuid4())), method)(model)

    try:
        yield call
    finally:
        await db.close()


def key() -> dict:
    return {"idempotency_key": str(uuid4())}


def code(response) -> str:
    return response.json()["error"]["code"]


async def ok(response):
    assert response.status_code == 200, response.text
    return response.json()


def event(n, quote):
    return Assessment(
        source_kind="event",
        source_id=fixture_id(3112 + n),
        person_id=fixture_id(150 + n),
        quoted_amount=quote,
    )


async def test_assessment_and_coverage_need_the_owner_or_a_module_caller(finance):
    """E-A09: generic assessment and coverage are not ordinary actions of other users or staff."""
    own = event(10, "1500")
    # Another student, and finance staff, cannot assess or read the coverage of someone else's source.
    for subject in (57, TREASURER, PRESIDENT):
        with pytest.raises(ApiError) as denied:
            await finance(subject, "assess_obligation", own)
        assert denied.value.status == 403
    # The student's own registration transaction can, and so can the dedicated module caller.
    first = await finance(60, "assess_obligation", own)
    assert (await finance(CALLER, "assess_obligation", own)).id == first.id

    query = CoverageQuery(source_kind="event", source_id=fixture_id(3122), person_id=fixture_id(160))
    assert (await finance(60, "coverage", query)).status == "unsatisfied"
    for subject in (57, TREASURER):
        with pytest.raises(ApiError) as denied:
            await finance(subject, "coverage", query)
        assert denied.value.status == 403


async def test_event_debts_need_a_live_hold_with_its_frozen_quote(finance):
    """E-A02: no hold, an overdue hold, or the current price instead of the held quote assesses nothing."""
    with pytest.raises(ApiError) as missing:
        await finance(58, "assess_obligation", event(8, "1800"))
    assert (missing.value.status, missing.value.code) == (409, "hold_required")
    with pytest.raises(ApiError) as overdue:
        await finance(59, "assess_obligation", event(9, "1500"))
    assert overdue.value.code == "hold_required"
    # The held quote (1500) is the debt, not today's price (1800).
    with pytest.raises(ApiError) as repriced:
        await finance(60, "assess_obligation", event(10, "1800"))
    assert repriced.value.code == "conflict"
    debt = await finance(60, "assess_obligation", event(10, "1500"))
    assert debt.assessed == "1500.00"


async def test_expiry_review_needs_its_own_released_seat(api, finance):
    """E-A02: an expiry case comes from the obligation's own seat, checked before any replay."""
    debt = await finance(CALLER, "assess_obligation", event(10, "1500"))
    base = {"obligation_id": str(debt.id), "cause": "expiry", "basis": "Synthetic expiry"}
    # Expiry without B's released seat is refused.
    assert (await api("POST", "finance/refund-reviews", TREASURER, json=key() | base)).status_code == 422
    # Student 154's released seat cannot be used to obtain or replay a case for another obligation.
    foreign = base | {"expired_reservation_id": str(fixture_id(3201))}
    assert (await api("POST", "finance/refund-reviews", TREASURER, json=key() | foreign)).status_code == 422
    # A live (unreleased) seat is not an expiry either.
    live = base | {"expired_reservation_id": str(fixture_id(3223))}
    assert (await api("POST", "finance/refund-reviews", TREASURER, json=key() | live)).status_code == 422


async def test_club_totals_need_an_explicit_read_scope(api):
    """E-A17: a narrow write grant does not reveal club-wide totals or plans."""
    assert (await api("GET", "finance/ledger/totals", CLERK)).status_code == 403
    assert (await api("GET", "finance/budgets", CLERK)).status_code == 403
    assert (await api("GET", f"finance/budgets/{uuid4()}", CLERK)).status_code == 403
    # The clerk's own write scope still works, and read holders still see totals.
    assert (await api("GET", "finance/categories", CLERK)).status_code == 200
    assert (await api("GET", "finance/ledger/totals", PRESIDENT)).status_code == 200
    assert (await api("GET", "finance/budgets", TREASURER)).status_code == 200


async def test_fee_editions_are_dated_and_never_overlap(api, finance):
    """E-A01: governed fee editions; earlier charges keep their amount."""
    listed = await ok(
        await api("GET", "finance/fee-editions", TREASURER, params={"academic_year_id": str(YEAR)})
    )
    current = next(e for e in listed if e["id"] == str(fixture_id(905)))
    assert (current["amount"], current["effective_until"]) == ("100.00", None)
    assert current["assessments"] >= 1

    start = datetime.now(UTC) + timedelta(days=30)

    def edition(amount, begins, ends=None):
        body = key() | {
            "academic_year_id": str(YEAR),
            "amount": amount,
            "effective_from": begins.isoformat(),
            "reason": "Synthetic fee decision",
        }
        return body | ({"effective_until": ends.isoformat()} if ends else {})

    # The open edition 905 overlaps any later start until it is closed.
    assert (
        await api("POST", "finance/fee-editions", TREASURER, json=edition("150", start))
    ).status_code == 409
    # Editions never start in the past, and only fee managers create them.
    past = await api(
        "POST", "finance/fee-editions", TREASURER, json=edition("150", start - timedelta(days=60))
    )
    assert past.status_code == 422
    assert (
        await api("POST", "finance/fee-editions", PRESIDENT, json=edition("150", start))
    ).status_code == 403

    # Rollover: close 905 at the new start, then add the next edition. A retry replays; a second close conflicts.
    close = key() | {"effective_until": start.isoformat(), "reason": "Synthetic rollover"}
    path = f"finance/fee-editions/{fixture_id(905)}/closures"
    closed = await ok(await api("POST", path, TREASURER, json=close))
    assert closed["effective_until"] is not None
    assert (await ok(await api("POST", path, TREASURER, json=close)))["id"] == closed["id"]
    again = key() | {"effective_until": (start + timedelta(days=1)).isoformat(), "reason": "x"}
    assert (await api("POST", path, TREASURER, json=again)).status_code == 409
    body = edition("150", start, start + timedelta(days=200))
    created = await ok(await api("POST", "finance/fee-editions", TREASURER, json=body))
    assert (created["amount"], created["assessments"]) == ("150.00", 0)
    assert (await ok(await api("POST", "finance/fee-editions", TREASURER, json=body)))["id"] == created["id"]
    # An overlapping second edition in the same year is refused.
    overlap = edition("175", start + timedelta(days=10))
    assert (await api("POST", "finance/fee-editions", TREASURER, json=overlap)).status_code == 409

    # Historical balances keep their edition: an existing dues debt still reads 100.00.
    dues = Assessment(source_kind="annual_dues", source_id=fixture_id(1301), person_id=fixture_id(101))
    assert (await finance(CALLER, "assess_obligation", dues)).assessed == "100.00"
