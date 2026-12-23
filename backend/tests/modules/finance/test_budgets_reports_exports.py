"""Finance E4: budgets, expenses, statements and exports (AT-FIN-012/013/014/015).

Synthetic people only. Treasurer = subject 1 (finance.budget, finance.record, finance.read, finance.export).
President = subject 4 (finance.validate, finance.read, but not finance.export). Subject 2 has no finance rights.
Each test uses its own plan year, because plans never overlap and the database is shared.
"""

import asyncio
import io
import zipfile
from decimal import Decimal
from uuid import uuid4

import httpx
import pytest
from conftest import fixture_id

from app.main import create_app

pytestmark = pytest.mark.postgres

TREASURER, PRESIDENT, STUDENT_2 = 1, 4, 2
PROOF, QUARANTINED = str(fixture_id(3301)), str(fixture_id(3302))
EVENT_A, EVENT_B = str(fixture_id(3001)), str(fixture_id(3004))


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


def key() -> dict:
    return {"idempotency_key": str(uuid4())}


def code(response) -> str:
    return response.json()["error"]["code"]


async def ok(response):
    assert response.status_code == 200, response.text
    return response.json()


async def category(api, name):
    body = key() | {"label": f"Synthetic {name} {uuid4().hex[:8]}", "income_proof_required": False}
    return (await ok(await api("POST", "finance/categories", TREASURER, json=body)))["id"]


async def plan(api, year, limit):
    body = key() | {
        "designation": f"Synthetic plan {year}",
        "period_start": f"{year}-01-01",
        "period_end": f"{year}-12-31",
        "limit": limit,
        "reason": "Synthetic annual plan",
    }
    return await ok(await api("POST", "finance/budgets", TREASURER, json=body))


async def allocate(api, parent, limit, *, category_id=None, event_id=None):
    child = {"category_id": category_id} if category_id else {"event_id": event_id}
    body = key() | child | {"purpose": "Synthetic purpose", "limit": limit, "reason": "Synthetic split"}
    return await api("POST", f"finance/budget-levels/{parent}/allocations", TREASURER, json=body)


def level(budget, category_id, event_id=None):
    found = next(c for c in budget["categories"] if c["category_id"] == category_id)
    return found if event_id is None else next(e for e in found["events"] if e["event_id"] == event_id)


async def revise(api, level_id, limit, expected=1):
    # Round 2 (E-A10): every edit names the revision count it was made from.
    body = key() | {"limit": limit, "reason": "Synthetic revision", "expected_revisions": expected}
    return await api("POST", f"finance/budget-levels/{level_id}/revisions", TREASURER, json=body)


def expense(year, amount, shares, **extra):
    return (
        key()
        | {
            "description": "Synthetic purchase",
            "amount": amount,
            "effective_date": f"{year}-03-10",
            "proof_asset_id": PROOF,
            "shares": [
                {"category_allocation_id": c, "amount": a} | ({"event_allocation_id": e} if e else {})
                for c, e, a in shares
            ],
        }
        | extra
    )


def posting(outcome, version=1):
    return key() | {"expected_version": version, "decision": outcome, "basis": "Synthetic review"}


async def decide(api, movement_id, outcome, version=1):
    path = f"finance/movements/{movement_id}/posting-decisions"
    return await api("POST", path, PRESIDENT, json=posting(outcome, version))


async def test_budget_hierarchy_and_revisions(api):
    """AT-FIN-012: 500,000 split 250k/150k/100k; one event funded by two categories."""
    activities, logistics, outreach = [
        await category(api, n) for n in ("activities", "logistics", "outreach")
    ]
    budget = await plan(api, 2031, "500000")
    assert (budget["limit"], budget["available"], budget["revisions"]) == ("500000.00", "500000.00", 1)

    for cat, value in ((activities, "250000"), (logistics, "150000"), (outreach, "100000")):
        budget = await ok(await allocate(api, budget["id"], value, category_id=cat))
    assert (budget["distributed"], budget["undistributed"]) == ("500000.00", "0.00")
    # The plan is full: one more dinar for a category is refused.
    other = await category(api, "spare")
    refused = await allocate(api, budget["id"], "1", category_id=other)
    assert refused.status_code == 409 and code(refused) == "budget_exceeded"

    first = level(budget, activities)["id"]
    budget = await ok(await allocate(api, first, "80000", event_id=EVENT_A))
    budget = await ok(await allocate(api, first, "70000", event_id=EVENT_B))
    second = level(budget, logistics)["id"]
    budget = await ok(await allocate(api, second, "50000", event_id=EVENT_A))
    head = level(budget, activities)
    assert (head["limit"], head["distributed"], head["undistributed"]) == (
        "250000.00",
        "150000.00",
        "100000.00",
    )
    assert budget["limit"] == "500000.00"
    # The same event under the same category twice is a conflict; a child above its parent is refused.
    twice = await allocate(api, first, "1", event_id=EVENT_A)
    assert twice.status_code == 409
    large = await allocate(api, level(budget, outreach)["id"], "100001", event_id=EVENT_A)
    assert large.status_code == 409 and code(large) == "budget_exceeded"
    assert (await allocate(api, budget["id"], "1", event_id=EVENT_A)).status_code == 422

    # A revision adds a new edition; earlier splits stay, and it never drops below what was handed down.
    assert (await revise(api, first, "149999")).status_code == 409
    budget = await ok(await revise(api, first, "200000"))
    head = level(budget, activities)
    assert (head["limit"], head["revisions"], head["undistributed"]) == ("200000.00", 2, "50000.00")
    assert {e["event_id"] for e in head["events"]} == {EVENT_A, EVENT_B}
    assert level(budget, logistics, EVENT_A)["limit"] == "50000.00"
    assert (budget["limit"], budget["undistributed"]) == ("500000.00", "50000.00")

    listed = await ok(await api("GET", "finance/budgets", PRESIDENT))
    assert budget["id"] in {b["id"] for b in listed}
    # Overlapping plans and non-staff readers are refused.
    assert (
        await api(
            "POST",
            "finance/budgets",
            TREASURER,
            json=key()
            | {
                "designation": "Overlap",
                "period_start": "2031-06-01",
                "period_end": "2032-05-31",
                "limit": "1",
                "reason": "Synthetic overlap",
            },
        )
    ).status_code == 409
    assert (await api("GET", "finance/budgets", STUDENT_2)).status_code == 403
    assert (
        await api(
            "POST",
            "finance/budgets",
            PRESIDENT,
            json=key()
            | {
                "designation": "Other",
                "period_start": "2040-01-01",
                "period_end": "2040-12-31",
                "limit": "1",
                "reason": "Synthetic",
            },
        )
    ).status_code == 403


async def test_expenses_overruns_and_posting(api):
    """AT-FIN-013: limits hold under races, overruns need approval, spend is consumed once."""
    gear, travel = await category(api, "gear"), await category(api, "travel")
    budget = await plan(api, 2032, "100000")
    budget = await ok(await allocate(api, budget["id"], "60000", category_id=gear))
    budget = await ok(await allocate(api, budget["id"], "20000", category_id=travel))
    gear_id, travel_id = level(budget, gear)["id"], level(budget, travel)["id"]
    budget = await ok(await allocate(api, gear_id, "1000", event_id=EVENT_A))
    event_id = level(budget, gear, EVENT_A)["id"]

    async def event_level():
        return level(await ok(await api("GET", f"finance/budgets/{budget['id']}", TREASURER)), gear, EVENT_A)

    # Two racing charges of 700 against a 1000 event allocation: exactly one fits.
    racing = await asyncio.gather(
        *[
            api(
                "POST", "finance/expenses", TREASURER, json=expense(2032, "700", [(gear_id, event_id, "700")])
            )
            for _ in range(2)
        ]
    )
    assert sorted(r.status_code for r in racing) == [200, 409]
    loser = next(r for r in racing if r.status_code == 409)
    assert code(loser) == "budget_exceeded"
    winner = next(r for r in racing if r.status_code == 200).json()
    assert (winner["status"], winner["proof_attached"], winner["overruns"]) == ("submitted", True, [])
    assert ((await event_level())["committed"], (await event_level())["available"]) == ("700.00", "300.00")

    # Rejection releases the reservation.
    assert (await decide(api, winner["id"], "rejected")).status_code == 200
    assert ((await event_level())["committed"], (await event_level())["available"]) == ("0.00", "1000.00")

    # Posting consumes the spend once, even if the approval is replayed.
    spend = await ok(
        await api(
            "POST", "finance/expenses", TREASURER, json=expense(2032, "700", [(gear_id, event_id, "700")])
        )
    )
    approval = posting("approved")
    path = f"finance/movements/{spend['id']}/posting-decisions"
    assert (await api("POST", path, PRESIDENT, json=approval)).status_code == 200
    assert (await api("POST", path, PRESIDENT, json=approval)).status_code == 200
    now = await event_level()
    assert (now["committed"], now["posted"], now["available"]) == ("0.00", "700.00", "300.00")

    # Above the limit without a justification: refused. With one: an overrun request per breached level.
    assert (
        code(
            await api(
                "POST", "finance/expenses", TREASURER, json=expense(2032, "500", [(gear_id, event_id, "500")])
            )
        )
        == "budget_exceeded"
    )
    over = await ok(
        await api(
            "POST",
            "finance/expenses",
            TREASURER,
            json=expense(
                2032, "500", [(gear_id, event_id, "500")], overrun_justification="Synthetic urgent repair"
            ),
        )
    )
    assert [(o["level_id"], o["excess"], o["status"]) for o in over["overruns"]] == [
        (event_id, "200.00", "pending")
    ]
    blocked = await decide(api, over["id"], "approved")
    assert blocked.status_code == 409 and code(blocked) == "overrun_unapproved"
    overrun = f"finance/overruns/{over['overruns'][0]['id']}/decisions"
    choice = key() | {"decision": "approved", "basis": "Synthetic approval"}
    assert (await api("POST", overrun, TREASURER, json=choice)).status_code == 403
    cleared = await ok(await api("POST", overrun, PRESIDENT, json=choice))
    assert (cleared["overruns"][0]["status"], cleared["overruns"][0]["stale"]) == ("approved", False)
    assert (
        await api("POST", overrun, PRESIDENT, json=key() | {"decision": "rejected", "basis": "x"})
    ).status_code == 409

    # A later revision of that level makes the approval stale, so posting is blocked again.
    assert (await revise(api, event_id, "1100")).status_code == 200
    stale = await ok(await api("GET", f"finance/expenses/{over['id']}", TREASURER))
    assert stale["overruns"][0]["stale"] is True
    assert code(await decide(api, over["id"], "approved")) == "overrun_unapproved"
    assert (await decide(api, over["id"], "rejected")).status_code == 200

    # 12,000 split as 9,000 + 3,000 across two categories posts exactly once to each.
    split = await ok(
        await api(
            "POST",
            "finance/expenses",
            TREASURER,
            json=expense(2032, "12000", [(gear_id, None, "9000"), (travel_id, None, "3000")]),
        )
    )
    assert sorted(s["amount"] for s in split["shares"]) == ["3000.00", "9000.00"]
    assert (await decide(api, split["id"], "approved")).status_code == 200
    final = await ok(await api("GET", f"finance/budgets/{budget['id']}", TREASURER))
    assert level(final, gear)["posted"] == "9700.00"
    assert level(final, travel)["posted"] == "3000.00"
    assert (final["posted"], final["committed"]) == ("12700.00", "0.00")

    # Wrong parent, unbalanced shares, a date outside the plan and quarantined proof are refused.
    wrong = await api(
        "POST", "finance/expenses", TREASURER, json=expense(2032, "10", [(travel_id, event_id, "10")])
    )
    assert wrong.status_code == 422
    unbalanced = expense(2032, "10", [(gear_id, None, "9")])
    assert (await api("POST", "finance/expenses", TREASURER, json=unbalanced)).status_code == 422
    outside = expense(2032, "10", [(gear_id, None, "10")]) | {"effective_date": "2033-01-05"}
    assert (await api("POST", "finance/expenses", TREASURER, json=outside)).status_code == 422
    hidden = expense(2032, "10", [(gear_id, None, "10")]) | {"proof_asset_id": QUARANTINED}
    quarantined = await api("POST", "finance/expenses", TREASURER, json=hidden)
    assert quarantined.status_code == 422 and code(quarantined) == "proof_required"
    assert (
        await api("POST", "finance/expenses", STUDENT_2, json=expense(2032, "1", [(gear_id, None, "1")]))
    ).status_code == 403


async def issue(api, kind, start):
    body = key() | {"period_kind": kind, "from_date": start}
    return await ok(await api("POST", "finance/statements", TREASURER, json=body))


async def test_statements_follow_algiers_boundaries(api):
    """AT-FIN-014: 23:59:59 on 28 February belongs to February; 00:00 on 1 March to March."""
    february = await issue(api, "monthly", "2026-02-01")
    assert (february["from_date"], february["through_date"]) == ("2026-02-01", "2026-02-28")
    assert [line["posting_id"] for line in february["lines"]] == [str(fixture_id(3405))]
    assert (february["income"], february["expense"], february["net"], february["postings"]) == (
        "111.00",
        "0.00",
        "111.00",
        1,
    )

    march = await issue(api, "monthly", "2026-03-01")
    assert [line["posting_id"] for line in march["lines"]] == [str(fixture_id(3406))]
    assert march["income"] == "222.00"

    year = await issue(api, "annual", "2026-01-01")
    assert year["through_date"] == "2026-12-31"
    assert {str(fixture_id(3405)), str(fixture_id(3406))} <= {line["posting_id"] for line in year["lines"]}
    assert Decimal(year["income"]) - Decimal(year["expense"]) == Decimal(year["net"])

    again = await ok(await api("GET", f"finance/statements/{february['id']}", PRESIDENT))
    assert again["lines"] == february["lines"]
    listed = await ok(await api("GET", "finance/statements", TREASURER))
    assert february["id"] in {s["id"] for s in listed}
    assert (
        await api(
            "POST",
            "finance/statements",
            TREASURER,
            json=key() | {"period_kind": "monthly", "from_date": "2026-02-02"},
        )
    ).status_code == 422
    assert (await api("GET", "finance/statements", STUDENT_2)).status_code == 403


async def test_exports_match_and_neutralize_formulas(api):
    """AT-FIN-015: PDF and XLSX carry the statement totals; formula-like text stays plain text."""
    february = await issue(api, "monthly", "2026-02-01")
    exports = f"finance/statements/{february['id']}/exports"
    files = {}
    for kind in ("pdf", "xlsx"):
        made = await ok(await api("POST", exports, TREASURER, json=key() | {"format": kind}))
        # Audit E-A13: nothing is available until a rendition succeeds.
        assert (made["format"], made["outcome"], made["produced_at"]) == (kind, "requested", None)
        # Only a holder of finance.export may request or download.
        assert (await api("POST", exports, PRESIDENT, json=key() | {"format": kind})).status_code == 403
        download = f"finance/exports/{made['id']}/file"
        assert (await api("GET", download, PRESIDENT)).status_code == 403
        assert (await api("GET", download, STUDENT_2)).status_code == 403
        got = await api("GET", download, TREASURER)
        assert got.status_code == 200
        assert got.headers["cache-control"] == "no-store"
        assert got.headers["content-disposition"].startswith("attachment;")
        files[kind] = got.content

    pdf = files["pdf"]
    assert pdf.startswith(b"%PDF-1.4") and pdf.rstrip().endswith(b"%%EOF")
    # A PDF cannot run formulas, so the description is shown exactly as written.
    assert b"(Income | 111.00)" in pdf and b"=SUM\\(A1:A2\\) synthetic February income" in pdf

    with zipfile.ZipFile(io.BytesIO(files["xlsx"])) as book:
        sheet = book.read("xl/worksheets/sheet1.xml").decode()
    assert "<f>" not in sheet and "<f " not in sheet
    assert "'=SUM(A1:A2) synthetic February income" in sheet
    assert "<v>111.00</v>" in sheet

    assert (await api("GET", f"finance/exports/{uuid4()}/file", TREASURER)).status_code == 404
