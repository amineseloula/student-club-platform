"""Audit corrections, step 4: statement figures and exports (E-A12, E-A13).

Synthetic people only. Treasurer = subject 1 (records, verifies, reads, exports). Student 159 owns dues term
1359 (100.00 DZD). The renderer tests use a made-up statement and need no database.
"""

import io
import zipfile
from datetime import UTC, datetime
from decimal import Decimal
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
import test_audit_money_safety as base
from conftest import fixture_id
from test_audit_money_safety import TREASURER, allocate, dues_obligation, key, ok, receipt, verify

from app.modules.finance.exports import render_pdf, render_xlsx, statement_rows

# The step 1 fixtures, shared by name: the HTTP client and the module A/B caller.
api, finance = base.api, base.finance


def this_month() -> str:
    return datetime.now(UTC).astimezone(ZoneInfo("Africa/Algiers")).date().replace(day=1).isoformat()


@pytest.mark.postgres
async def test_verified_collections_follow_the_finding_at_the_cutoff(api, finance):
    """E-A12: a later rejection removes money from new statements; an issued statement keeps its figure."""
    dues = await dues_obligation(finance, 9)
    paid = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(159), "100", f"r-{uuid4().hex}")
        )
    )
    allocation_ids = await allocate(api, paid["id"], (dues, "100"))
    await verify(api, paid["id"], allocation_ids)

    month = key() | {"period_kind": "monthly", "from_date": this_month()}
    before = await ok(await api("POST", "finance/statements", TREASURER, json=month))
    assert before["measure_scope"]["verified_collections"].startswith("first verified in period")
    await verify(api, paid["id"], allocation_ids, finding="rejected")
    after = await ok(
        await api(
            "POST",
            "finance/statements",
            TREASURER,
            json=key() | {"period_kind": "monthly", "from_date": this_month()},
        )
    )
    assert Decimal(before["verified_collections"]) - Decimal(after["verified_collections"]) == Decimal(
        "100.00"
    )
    # The earlier statement is rebuilt from facts dated at or before its cutoff, so it does not move.
    again = await ok(await api("GET", f"finance/statements/{before['id']}", TREASURER))
    assert again["verified_collections"] == before["verified_collections"]

    # E-A13: the export is 'requested' until a rendition succeeds, then 'available' (seen on replay).
    request = key() | {"format": "xlsx"}
    made = await ok(await api("POST", f"finance/statements/{after['id']}/exports", TREASURER, json=request))
    assert made["outcome"] == "requested"
    assert (await api("GET", f"finance/exports/{made['id']}/file", TREASURER)).status_code == 200
    replay = await ok(await api("POST", f"finance/statements/{after['id']}/exports", TREASURER, json=request))
    assert replay["outcome"] == "available" and replay["produced_at"] is not None


def synthetic_statement(description: str, amount: str = "111.00") -> dict:
    return {
        "id": str(uuid4()),
        "issued_at": "2034-02-28T23:00:00+00:00",
        "period_kind": "monthly",
        "from_date": "2034-02-01",
        "through_date": "2034-02-28",
        "recognition_start": "2034-01-31T23:00:00+00:00",
        "next_recognition_start": "2034-02-28T23:00:00+00:00",
        "scope": "club",
        "as_of": "2034-02-28T23:00:00+00:00",
        "income": amount,
        "expense": "0.00",
        "net": amount,
        "postings": 1,
        "pending": {"count": 0, "amount": "0.00"},
        "rejected": {"count": 0, "amount": "0.00"},
        "approved_relief": "0.00",
        "verified_collections": "0.00",
        "lines": [
            {
                "posted_at": "2034-02-10T09:00:00+00:00",
                "accounting_date": "2034-02-10",
                "effective_date": "2034-02-10",
                "direction": "income",
                "nature": "original",
                "amount": amount,
                "description": description,
            }
        ],
        "budget_use": [
            {
                "category_allocation_id": str(fixture_id(3901)),
                "event_allocation_id": None,
                "label": "Synthetic supplies",
                "posted": "75.50",
            }
        ],
    }


def sheet_of(statement: dict) -> str:
    with zipfile.ZipFile(io.BytesIO(render_xlsx(statement))) as book:
        return book.read("xl/worksheets/sheet1.xml").decode()


def test_exports_keep_budget_use_rows():
    """E-A13: the budget-use section of the statement is exported in both formats."""
    statement = synthetic_statement("Synthetic income")
    assert ["Synthetic supplies", str(fixture_id(3901)), "", Decimal("75.50")] in statement_rows(statement)
    assert "Synthetic supplies" in sheet_of(statement)
    assert b"Synthetic supplies" in render_pdf(statement)


def test_pdf_wraps_long_text_and_keeps_other_scripts():
    """E-A13: long rows are wrapped, never cut; Arabic text survives as codes in PDF and as-is in XLSX."""
    long_text = "Synthetic long description " + " ".join(f"part{n:03d}" for n in range(60)) + " END"
    statement = synthetic_statement(long_text + " نادي")
    pdf = render_pdf(statement)
    assert b"part059 END" in pdf and b"part000" in pdf
    assert b"<U+0646><U+0627><U+062F><U+064A>" in pdf
    assert "نادي" in sheet_of(statement)


def test_xlsx_never_rounds_large_amounts():
    """E-A13: an amount beyond Excel's 15 significant digits is stored as exact text."""
    sheet = sheet_of(synthetic_statement("Synthetic large", amount="9999999999999999.99"))
    assert "<v>9999999999999999.99</v>" not in sheet
    assert ">9999999999999999.99</t>" in sheet
    assert "<v>111.00</v>" in sheet_of(synthetic_statement("Synthetic normal"))
