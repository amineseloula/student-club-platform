"""Finance E2: treasury verification and the A/B coverage contract (AT-FIN-003/006, BR-FIN-001).

Uses finance-only student 153 (token subject 53): annual term 1353 and event registration 3103.
"""

import os
from dataclasses import replace
from datetime import UTC, datetime, timedelta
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

TREASURER, STUDENT = 1, 53
PERSON, OTHER = fixture_id(153), fixture_id(151)
DUES, EVENT = fixture_id(1353), fixture_id(3103)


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


def verification(finding, allocation_ids, **extra):
    return {
        "idempotency_key": str(uuid4()),
        "finding": finding,
        "evidence_assessment": "Synthetic cash count matches the receipt",
        "allocation_ids": [str(item) for item in allocation_ids],
    } | extra


async def test_verification_drives_coverage_without_posting(api, finance, catalog):
    dues = await finance(
        "assess_obligation", Assessment(source_kind="annual_dues", source_id=DUES, person_id=PERSON)
    )
    event = await finance(
        "assess_obligation",
        Assessment(source_kind="event", source_id=EVENT, person_id=PERSON, quoted_amount="2000"),
    )
    dues_query = CoverageQuery(source_kind="annual_dues", source_id=DUES, person_id=PERSON)
    event_query = CoverageQuery(source_kind="event", source_id=EVENT, person_id=PERSON)

    # AT-FIN-006: one 2100 receipt split 100 and 2000.
    body = {
        "idempotency_key": str(uuid4()),
        "payer_person_id": str(PERSON),
        "amount": "2100.00",
        "received_at": (datetime.now(UTC) - timedelta(minutes=5)).isoformat(),
        "method": "bank_transfer",
        "reference": f"synthetic-transfer-{uuid4().hex[:12]}",
    }
    paid = (await api("POST", "finance/receipts", TREASURER, json=body)).json()
    split = await api(
        "POST",
        f"finance/receipts/{paid['id']}/allocations",
        TREASURER,
        json={
            "idempotency_key": str(uuid4()),
            "allocations": [
                {"obligation_id": str(dues.id), "amount": "100"},
                {"obligation_id": str(event.id), "amount": "2000"},
            ],
        },
    )
    allocation_ids = [part["id"] for part in split.json()["allocations"]]

    # Allocated but unverified money gives no coverage (BR-FIN-001).
    before = await finance("coverage", event_query)
    assert (before.status, before.verified, before.remaining) == (
        "unsatisfied",
        Decimal("0.00"),
        Decimal("2000.00"),
    )
    assert (await api("GET", "me", STUDENT)).json()["dues_satisfied"] is False

    path = f"finance/receipts/{paid['id']}/verifications"
    # The verifier must have reviewed the exact current distribution.
    stale = await api("POST", path, TREASURER, json=verification("verified", allocation_ids[:1]))
    assert stale.status_code == 409
    # A rejection needs a reason, and a rejected receipt still gives no coverage.
    assert (
        await api("POST", path, TREASURER, json=verification("rejected", allocation_ids))
    ).status_code == 422
    rejected = await api(
        "POST",
        path,
        TREASURER,
        json=verification("rejected", allocation_ids, discrepancy_reason="Amount differs"),
    )
    assert rejected.status_code == 200 and rejected.json()["verification"] == "rejected"
    assert (await finance("coverage", dues_query)).status == "unsatisfied"

    # A later verified finding covers both obligations exactly. Posting is not required.
    body = verification("verified", allocation_ids)
    accepted = await api("POST", path, TREASURER, json=body)
    assert accepted.status_code == 200 and accepted.json()["verification"] == "verified"
    for query, assessed in ((dues_query, "100.00"), (event_query, "2000.00")):
        result = await finance("coverage", query)
        assert result.status == "satisfied"
        assert result.assessed == result.verified + result.approved_relief + result.remaining
        assert (result.assessed, result.remaining) == (Decimal(assessed), Decimal("0.00"))
    assert (await api("GET", "me", STUDENT)).json()["dues_satisfied"] is True
    view = (await api("GET", f"finance/obligations/{event.id}", TREASURER)).json()
    assert (view["verified"], view["coverage_status"]) == ("2000.00", "satisfied")

    # A retry adds no second verification or notification.
    version = (await finance("coverage", event_query)).source_version
    assert (await api("POST", path, TREASURER, json=body)).status_code == 200
    assert (await finance("coverage", event_query)).source_version == version
    async with catalog.connect() as conn:
        outbox = text("""
            SELECT count(*) FROM ldc_ops.transactional_outbox
            WHERE producer_module = 'finance' AND event_kind = 'payment.verified'
              AND protected_payload::jsonb->>'resource_id' = :receipt
        """)
        assert await conn.scalar(outbox, {"receipt": paid["id"]}) == 1


async def test_coverage_scope_and_verifier_independence(api, finance):
    await finance(
        "assess_obligation", Assessment(source_kind="annual_dues", source_id=DUES, person_id=PERSON)
    )
    # The wrong student never sees amounts; a source with no obligation is unavailable.
    assert (
        await finance("coverage", CoverageQuery(source_kind="annual_dues", source_id=DUES, person_id=OTHER))
    ).model_dump(exclude_none=True) == {"status": "denied"}
    missing = CoverageQuery(source_kind="event", source_id=uuid4(), person_id=PERSON)
    assert (await finance("coverage", missing)).model_dump(exclude_none=True) == {"status": "unavailable"}

    # Fixture receipt 2001 belongs to the treasurer: nobody verifies their own payment.
    own = await api(
        "POST",
        f"finance/receipts/{fixture_id(2001)}/verifications",
        TREASURER,
        json=verification("verified", [fixture_id(2101)]),
    )
    assert own.status_code == 403
    # Without the verify permission, or without MFA, verification is denied.
    path = f"finance/receipts/{fixture_id(2001)}/verifications"
    assert (await api("POST", path, 2, json=verification("verified", []))).status_code == 403
    no_mfa = await api("POST", path, TREASURER, claims={"aal": "aal1"}, json=verification("verified", []))
    assert no_mfa.status_code == 403
    unknown = await api(
        "POST", f"finance/receipts/{uuid4()}/verifications", TREASURER, json=verification("verified", [])
    )
    assert unknown.status_code == 404
