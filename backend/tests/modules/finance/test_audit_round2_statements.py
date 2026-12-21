"""Audit round 2, step B: an issued statement never changes (E-S02, E-A12, E-A13).

The independent verification's reproduction: one connection records an earlier-dated verification but has not
committed yet; a second connection issues a statement; after the first commits, the same statement used to show
the extra money. Synthetic people only. Treasurer = subject 1. Student 160 owns event hold 3220 (2000.00 DZD).
"""

from dataclasses import replace
from datetime import UTC, datetime
from decimal import Decimal
from uuid import uuid4
from zoneinfo import ZoneInfo

import pytest
import test_audit_money_safety as base
from conftest import fixture_id, verified
from test_audit_money_safety import PRESIDENT, TREASURER, allocate, event_obligation, key, ok, receipt

from app.db.database import Database
from app.modules.finance.service import FinanceService

pytestmark = pytest.mark.postgres

# The step 1 fixtures, shared by name: the HTTP client and the module A/B caller.
api, finance = base.api, base.finance


def this_month() -> str:
    return datetime.now(UTC).astimezone(ZoneInfo("Africa/Algiers")).date().replace(day=1).isoformat()


async def test_an_issued_statement_keeps_its_figures(api, finance, target):
    """E-S02: a fact committed after issuance, even with an earlier date, never changes the issued figures."""
    event = await event_obligation(finance, 10)
    paid = await ok(
        await api(
            "POST", "finance/receipts", TREASURER, json=receipt(fixture_id(160), "50", f"r-{uuid4().hex}")
        )
    )
    allocation_ids = await allocate(api, paid["id"], (event, "50"))

    settings, _ = target
    writer_db = Database(settings.model_copy(update={"pool_size": 1}))
    identity = replace(verified(TREASURER), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    try:
        async with writer_db.transaction() as conn:
            # The treasurer's verification is recorded (dated now) but not committed yet.
            writer = FinanceService(writer_db, conn, identity, str(uuid4()))
            await writer.command(
                "verify_receipt",
                key()
                | {
                    "receipt_id": paid["id"],
                    "finding": "verified",
                    "evidence_assessment": "Synthetic cash count",
                    "allocation_ids": allocation_ids,
                },
            )
            # Meanwhile another connection issues this month's statement.
            month = key() | {"period_kind": "monthly", "from_date": this_month()}
            issued = await ok(await api("POST", "finance/statements", TREASURER, json=month))
        # The verification commits here, with a date before the statement's cutoff.
    finally:
        await writer_db.close()

    # The issued statement and its download keep the figures it was issued with.
    again = await ok(await api("GET", f"finance/statements/{issued['id']}", TREASURER))
    assert again["verified_collections"] == issued["verified_collections"]
    assert again == issued
    assert (issued["snapshot_basis"], issued["frozen_at"]) == ("issued", issued["issued_at"])
    made = await ok(
        await api(
            "POST", f"finance/statements/{issued['id']}/exports", TREASURER, json=key() | {"format": "pdf"}
        )
    )
    pdf = await api("GET", f"finance/exports/{made['id']}/file", TREASURER)
    assert pdf.status_code == 200
    assert f"Verified collections | {issued['verified_collections']}".encode() in pdf.content
    assert b"Frozen | issued " in pdf.content
    # A statement issued now sees the committed verification: the fact is real, the old statement is just frozen.
    later = await ok(
        await api(
            "POST",
            "finance/statements",
            TREASURER,
            json=key() | {"period_kind": "monthly", "from_date": this_month()},
        )
    )
    assert Decimal(later["verified_collections"]) - Decimal(issued["verified_collections"]) == Decimal(
        "50.00"
    )


async def test_a_failed_rendition_is_recorded_and_access_is_rechecked(api, monkeypatch):
    """E-A13: a render failure leaves a 'failed' export (never 'available'); a download rechecks permission."""
    import app.modules.finance.router as finance_router

    issued = await ok(
        await api(
            "POST",
            "finance/statements",
            TREASURER,
            json=key() | {"period_kind": "monthly", "from_date": this_month()},
        )
    )
    request = key() | {"format": "xlsx"}
    made = await ok(await api("POST", f"finance/statements/{issued['id']}/exports", TREASURER, json=request))
    # Someone without finance.export never receives the file, even with the export's identifier.
    assert (await api("GET", f"finance/exports/{made['id']}/file", PRESIDENT)).status_code == 403

    def broken(_statement):
        raise ValueError("synthetic rendering failure")

    media_type, _ = finance_router.EXPORT_TYPES["xlsx"]
    monkeypatch.setitem(finance_router.EXPORT_TYPES, "xlsx", (media_type, broken))
    failed = await api("GET", f"finance/exports/{made['id']}/file", TREASURER)
    assert failed.status_code == 503
    replay = await ok(
        await api("POST", f"finance/statements/{issued['id']}/exports", TREASURER, json=request)
    )
    assert (replay["outcome"], replay["produced_at"]) == ("failed", None)

    # Once rendering works again, a new download succeeds and the export becomes available.
    monkeypatch.undo()
    assert (await api("GET", f"finance/exports/{made['id']}/file", TREASURER)).status_code == 200
    replay = await ok(
        await api("POST", f"finance/statements/{issued['id']}/exports", TREASURER, json=request)
    )
    assert replay["outcome"] == "available" and replay["produced_at"] is not None
