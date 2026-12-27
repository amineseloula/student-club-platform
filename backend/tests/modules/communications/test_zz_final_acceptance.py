"""Package C final acceptance cases against disposable PostgreSQL."""

import asyncio
import os
import subprocess
import sys
from datetime import timedelta
from uuid import uuid4

import pytest
from conftest import fixture_id
from sqlalchemy import text

from app.modules.communications.worker import CommsWorker
from app.shared.values import utc_now

pytestmark = pytest.mark.postgres


async def cli_once():
    result = await asyncio.to_thread(
        subprocess.run,
        [sys.executable, "-B", "-m", "app.workers", "--once"],
        env={**os.environ, "LDC_WORKER_DATABASE_URL": os.environ["LDC_TEST_WORKER_URL"]},
        capture_output=True,
        check=True,
        timeout=25,
    )
    return b"No due work." in result.stdout


async def test_registration_revisions_and_stale_dispatch(api, catalog):
    async def stage(revision=None):
        payload = {"source_kind": "event_registration", "source_id": str(fixture_id(50312))}
        if revision:
            payload["registration_revision"] = revision
        response = await api("POST", "communications/producer-notices", 2, json=payload)
        assert response.status_code == 200, response.text
        return response.json()

    async def transition(stage):
        async with catalog.begin() as conn:
            await conn.execute(text("SELECT comms_test.set_booking_stage(:stage)"), {"stage": stage})

    await transition("confirmed")
    confirmed = await stage()
    await transition("cancelled")
    cancelled = await stage()
    assert cancelled["notification_id"] != confirmed["notification_id"]
    replay = await stage(confirmed["registration_revision"])
    assert replay["notification_id"] == confirmed["notification_id"]
    assert replay["outcome"] == "registration.confirmed" and not replay["deliveries"]
    for _ in range(15):
        if await cli_once():
            break
    inbox = (await api("GET", "me/notifications", 2)).json()["items"]
    assert confirmed["notification_id"] not in {row["notification_id"] for row in inbox}
    row = next(row for row in inbox if row["notification_id"] == cancelled["notification_id"])
    assert row["outcome_description"] == "registration.cancelled"
    assert [d["outcome"] for d in row["deliveries"]] == ["delivered", "delivered"]
    await transition("waiting")


async def test_exhausted_reply_updates_thread(api, comms_worker_db):
    path = f"staff/contact-conversations/{fixture_id(93001)}"
    reply = await api(
        "POST", path + "/replies", 504, json={"message": "Local reply", "idempotency_key": str(uuid4())}
    )
    worker = CommsWorker(comms_worker_db, lease_seconds=2)
    for attempt in range(1, 5):
        claim = await worker.claim()
        assert str(claim.job_id) == reply.json()["job_id"] and claim.attempt == attempt
        await asyncio.sleep(2.1)
    assert await cli_once()
    item = (await api("GET", path, 504)).json()["items"][-1]
    assert item["delivery_finding"] == item["attempts"][0]["outcome"] == "failed"
    assert [a["outcome"] for a in item["attempts"][0]["transport_attempts"]] == ["abandoned"] * 4


async def test_schedule_replacement_pagination_and_positive_offsets(api):
    cfg = f"events/{fixture_id(50301)}/schedules/{fixture_id(50302)}/reminder-rules"
    assert (await api("PUT", cfg, 501, json={"offsets_seconds": [0]})).status_code == 422
    draft = (
        await api(
            "POST",
            "announcements",
            501,
            json={
                "editorial_title": "Schedule history",
                "idempotency_key": str(uuid4()),
                "translations": [{"language": "en", "subject": "Old", "message": "Original"}],
                "criteria": [{"kind": "public"}],
            },
        )
    ).json()["edition_id"]
    path = f"announcements/{draft}"
    approved = await api(
        "POST",
        path + "/schedule-approvals",
        501,
        json={"scheduled_for": (utc_now() + timedelta(hours=1)).isoformat(), "idempotency_key": str(uuid4())},
    )
    assert approved.status_code == 200
    revised = (
        await api(
            "PATCH",
            path,
            501,
            json={"translations": [{"language": "en", "subject": "New", "message": "Revised"}]},
        )
    ).json()["edition_id"]
    old = (await api("GET", "staff/" + path, 501)).json()
    assert old["release_stage"] == "archived" and old["scheduled_for"] is None
    rows = (await api("GET", "staff/announcements", 501, params={"limit": 1})).json()
    assert rows[0]["edition_id"] == revised and rows[0]["release_stage"] == "draft"
    previous = (
        await api(
            "GET",
            "staff/announcements",
            501,
            params={"before_revision": rows[0]["revision_number"], "limit": 1},
        )
    ).json()
    assert previous[0]["edition_id"] == draft


async def test_renewal_keeps_distinct_localized_fact(api):
    subject = 681

    async def write(path, actor, **body):
        response = await api("POST", path, actor, json={"idempotency_key": str(uuid4()), **body})
        assert response.is_success, response.text
        return response.json()

    response = await api("POST", "me/onboarding", subject, json={"institutional_identifier": "006681"})
    assert response.is_success
    request = await write(
        "verification-requests",
        subject,
        submitted_identifier="006681",
        evidence_description="Synthetic evidence",
    )
    await write(
        f"verification-requests/{request['id']}/decisions",
        4,
        finding="verified",
        finding_basis="Fixture review",
    )
    for year, kind in [(904, "initial"), (3502, "renewal")]:
        case = await write(
            "membership-requests",
            subject,
            year_id=str(fixture_id(year)),
            kind=kind,
            program_id=str(fixture_id(902)),
            study_level_id=str(fixture_id(903)),
            academic_statement="Test",
            policy_edition_id=str(fixture_id(3500)),
            terms_version="synthetic-v1",
            accept_terms=True,
        )
        await write(
            f"membership-requests/{case['id']}/decisions",
            4,
            outcome="approved",
            reason="Synthetic membership review",
        )
    for _ in range(12):
        if await cli_once():
            break
    for language, word in [("en", "renewed"), ("fr", "renouvelée"), ("ar", "تجديد")]:
        page = (await api("GET", "me/notifications", subject, params={"locale": language})).json()
        rows = {row["outcome_description"]: row["content"]["text"] for row in page["items"]}
        assert "membership.approved" in rows and word in rows["membership.renewed"]


async def test_exhausted_publication_and_fresh_approval(api, catalog, comms_worker_db):
    async def approve(path, delay, actor=501):
        return await api(
            "POST",
            path + "/schedule-approvals",
            actor,
            json={
                "scheduled_for": (utc_now() + timedelta(seconds=delay)).isoformat(),
                "idempotency_key": str(uuid4()),
            },
        )

    async def state(approval):
        async with catalog.connect() as conn:
            return await conn.scalar(
                text("SELECT comms_test.publication_state(CAST(:approval AS uuid))"), {"approval": approval}
            )

    draft = await api(
        "POST",
        "announcements",
        501,
        json={
            "idempotency_key": str(uuid4()),
            "editorial_title": "Terminal schedule",
            "translations": [{"language": "en", "subject": "Terminal schedule", "message": "Local test"}],
            "criteria": [{"kind": "public"}],
        },
    )
    assert draft.status_code == 201, draft.text
    path = "announcements/" + draft.json()["edition_id"]
    first = await approve(path, 300)
    assert first.status_code == 200, first.text
    replacement = await approve(path, 2)
    assert replacement.status_code == 200, replacement.text
    cancelled = {"active": False, "job": "cancelled", "outbox": "cancelled", "attempts": []}
    assert await state(first.json()["approval_id"]) == cancelled
    await asyncio.sleep(2.1)
    worker = CommsWorker(comms_worker_db, lease_seconds=2)
    for attempt in range(1, 6):
        claim = await worker.claim()
        assert str(claim.job_id) == replacement.json()["job_id"] and claim.attempt == attempt
        await asyncio.sleep(2.15)
    assert await cli_once()
    exhausted = {"active": False, "job": "failed", "outbox": "failed", "attempts": ["abandoned"] * 5}
    assert await state(replacement.json()["approval_id"]) == exhausted
    staff = (await api("GET", "staff/" + path, 501)).json()
    assert staff["release_stage"] == "archived" and staff["scheduled_for"] is None
    assert (await approve(path, 300)).status_code == 409

    async def copy_path():
        result = await api("POST", path + "/copies", 501, json={})
        assert result.status_code == 201, result.text
        return "announcements/" + result.json()["edition_id"]

    copy = await copy_path()
    assert (await approve(copy, 300, actor=2)).status_code == 403
    explicit = await approve(copy, 300)
    assert explicit.status_code == 200, explicit.text
    assert (await api("POST", copy + "/archive", 501, json={})).status_code == 200
    assert await state(explicit.json()["approval_id"]) == cancelled

    fresh = await copy_path()
    approved = await approve(fresh, 2)
    assert approved.status_code == 200, approved.text
    assert approved.json()["approval_id"] != replacement.json()["approval_id"]
    await asyncio.sleep(2.1)
    assert not await cli_once()
    final = await state(approved.json()["approval_id"])
    assert final["job"] == final["outbox"] == "succeeded" and final["attempts"] == ["succeeded"]
    assert (await api("GET", "staff/" + fresh, 501)).json()["release_stage"] == "published"
    assert await state(replacement.json()["approval_id"]) == exhausted
