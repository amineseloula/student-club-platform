"""Package C corrections exercised through the committed application interfaces."""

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
from app.shared.notifications import CaptureTransport, RetryableDelivery
from app.shared.values import utc_now

pytestmark = pytest.mark.postgres


async def result(response, status=200):
    assert response.status_code == status, response.text
    return response.json()


def key():
    return {"idempotency_key": str(uuid4())}


async def set_preference(api, purpose, subject, enabled):
    entries = await result(await api("GET", "me/notification-preferences", subject))
    entry = next(row for row in entries if row["purpose"] == purpose and row["channel"] == "in_app")
    await result(
        await api(
            "PUT",
            "me/notification-preferences",
            subject,
            json={
                "preferences": [
                    {
                        "template_edition_id": entry["template_edition_id"],
                        "channel": "in_app",
                        "enabled": enabled,
                        "expected_updated_at": entry["updated_at"],
                    }
                ]
            },
        )
    )


async def wait_for_step(worker):
    for _ in range(60):
        step = await worker.step()
        if step is not None:
            return step
        await asyncio.sleep(0.1)
    pytest.fail("synthetic work did not become due")


async def test_historical_inquiry_upgrade_preserves_original_message_and_status(api, catalog):
    async with catalog.connect() as conn:
        original = await conn.scalar(text("SELECT comms_test.historical_stage()"))
    response = await api("GET", f"staff/contact-conversations/{fixture_id(92001)}", 504)
    if os.environ.get("LDC_TEST_COMMS_LEGACY") != "1":
        assert original is None and response.status_code == 404
        return
    conversation = await result(response)
    history = conversation["items"][0]["attempts"]
    assert [(a["legacy_outcome"], a["outcome"]) for a in history] == [
        ("transient", "transient"),
        ("sent", "uncertain"),
        ("delivered", "delivered"),
    ]
    assert {a["external_message_ref"] for a in history} == {"same-message"}
    assert original == "new" and conversation["handling_stage"] == "open"
    assert [(row["item_id"], row["message"]) for row in conversation["items"]] == [
        (str(fixture_id(92002)), "Original historical message")
    ]


async def test_due_publication_freezes_one_recipient_and_delivers_optional_notice(api, comms_worker_db):
    await set_preference(api, "site.announcement.v1", 1, True)
    draft = await result(
        await api(
            "POST",
            "announcements",
            501,
            json={
                **key(),
                "editorial_title": "Due publication",
                "translations": [
                    {"language": "en", "subject": "Due edition", "message": "Synthetic content"}
                ],
                "criteria": [
                    {"kind": "role", "roles": ["editor", "treasurer"]},
                    {"kind": "event_participants", "events": [str(fixture_id(50301))]},
                ],
                "attachments": [str(fixture_id(50402))],
            },
        ),
        201,
    )
    path = f"announcements/{draft['edition_id']}"
    due = (utc_now() + timedelta(seconds=2.5)).isoformat()
    approvals = await asyncio.gather(
        *(
            api("POST", path + "/schedule-approvals", 501, json={**key(), "scheduled_for": due})
            for _ in range(2)
        )
    )
    assert all(
        response.status_code == 200 and response.json()["release_stage"] == "scheduled"
        for response in approvals
    )
    assert (await api("POST", path + "/releases", 501, json=key())).status_code == 409
    assert (await api("GET", path, 1)).status_code == 404
    worker = CommsWorker(comms_worker_db)
    assert (await wait_for_step(worker)).kind == "announcement.publish.synthetic.v1"
    assert (await wait_for_step(worker)).kind == "notification.comms.synthetic.v1"
    notices = await result(await api("GET", "me/notifications", 1))
    matching = [
        row
        for row in notices["items"]
        if row["reference"].get("announcement_edition_id") == draft["edition_id"]
    ]
    assert len(matching) == 1
    assert [d["channel"] for d in matching[0]["deliveries"]] == ["in_app"]
    attachment_path = f"{path}/attachments/{fixture_id(50402)}/content"
    attachment = await api("GET", attachment_path, 1)
    assert attachment.status_code == 200 and attachment.content.startswith(b"%PDF-")
    assert (await api("GET", attachment_path)).status_code == 404
    await set_preference(api, "site.announcement.v1", 1, False)


async def test_public_feed_cursor_continues_after_an_older_pinned_edition(api):
    async def publish(subject, pinned):
        draft = await result(
            await api(
                "POST",
                "announcements",
                501,
                json={
                    **key(),
                    "editorial_title": subject,
                    "pinned": pinned,
                    "translations": [{"language": "en", "subject": subject, "message": "Public content"}],
                    "criteria": [{"kind": "public"}],
                },
            ),
            201,
        )
        await result(await api("POST", f"announcements/{draft['edition_id']}/releases", 501, json=key()))
        return draft["edition_id"]

    older = await publish("Older pinned fixture", True)
    newer = await publish("Newer unpinned fixture", False)
    first = await result(await api("GET", "announcements", params={"limit": 1, "locale": "en"}))
    assert first["items"][0]["edition_id"] == older
    second = await result(
        await api(
            "GET",
            "announcements",
            params={
                "limit": 1,
                "before": first["next_before"],
                "before_id": first["next_id"],
            },
        )
    )
    assert second["items"][0]["edition_id"] == newer


async def test_same_schedule_id_stages_replacements_and_keeps_invalidation_history(
    api, catalog, comms_worker_db
):
    path = f"events/{fixture_id(50301)}/schedules/{fixture_id(50302)}"
    await result(await api("PUT", path + "/reminder-rules", 501, json={}))
    assert (await result(await api("POST", path + "/reminders/stage", 501)))["staged"] == 2
    assert (await result(await api("POST", path + "/reminders/stage", 501)))["staged"] == 0
    async with catalog.begin() as conn:
        await conn.execute(text("SELECT comms_test.advance_schedule(3600)"))
    assert (await result(await api("POST", path + "/reminders/stage", 501)))["staged"] == 2
    async with catalog.connect() as conn:
        rows = (
            await conn.execute(
                text("""
            SELECT reminder_standing, count(*) FROM ldc_comms.reminder_occurrence
            WHERE reminder_standing IN ('scheduled','superseded') GROUP BY reminder_standing
        """)
            )
        ).all()
    assert dict(rows)["scheduled"] == 2 and dict(rows)["superseded"] >= 2
    await set_preference(api, "event.reminder.v1", 1, True)
    async with catalog.begin() as conn:
        await conn.execute(
            text("SELECT comms_test.set_schedule_start(:start)"),
            {"start": utc_now() + timedelta(days=1, seconds=2.5)},
        )
    assert (await result(await api("POST", path + "/reminders/stage", 501)))["staged"] == 2
    worker = CommsWorker(comms_worker_db)
    assert all(
        step.kind == "reminder.synthetic.v1"
        for step in [await wait_for_step(worker), await wait_for_step(worker)]
    )
    async with catalog.connect() as conn:
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_comms.reminder_occurrence WHERE reminder_standing = 'delivered'
        """)
            )
            == 1
        )
    assert (await result(await api("POST", f"events/{fixture_id(50301)}/reminders/invalidate", 501)))[
        "invalidated"
    ] == 1
    await set_preference(api, "event.reminder.v1", 1, False)


class RetryOnce(CaptureTransport):
    calls = 0

    async def send(self, message):
        self.calls += 1
        if self.calls == 1:
            raise RetryableDelivery()
        await super().send(message)


async def test_conflicting_reply_references_preserve_message_and_retry_history(api, comms_worker_db):
    async def inquiry(email):
        return (
            await result(
                await api(
                    "POST",
                    "contact-inquiries",
                    json={
                        **key(),
                        "name": "Synthetic visitor",
                        "reply_address": email,
                        "subject": "Same inquiry subject",
                        "message": "Initial message",
                        "consent": True,
                    },
                ),
                201,
            )
        )["reference"]

    first = await inquiry("c2-a@example.invalid")
    second = await inquiry("c2-b@example.invalid")
    path = f"staff/contact-conversations/{first}"
    reply = await result(
        await api("POST", path + "/replies", 504, json={**key(), "message": "Reply content"})
    )
    capture = RetryOnce()
    worker = CommsWorker(comms_worker_db, capture)
    assert (await wait_for_step(worker)).result == "transient"
    assert (await wait_for_step(worker)).result == "succeeded"
    thread = await result(await api("GET", path, 504))
    assert [a["outcome"] for a in thread["items"][-1]["attempts"][0]["transport_attempts"]] == [
        "transient",
        "succeeded",
    ]
    conflict = await result(
        await api(
            "POST",
            "staff/contact-conversations/inbound-evidence",
            504,
            json={
                "provider_namespace": "synthetic.capture.invalid",
                "external_message_ref": str(uuid4()),
                "in_reply_to_ref": reply["attempt_id"],
                "conversation_id": second,
                "message": "Original inbound body",
                "external_correspondent": "original@example.invalid",
            },
        )
    )
    assert conflict["outcome"] == "pending_manual_review"
    reviews = await result(await api("GET", "staff/contact-conversations/manual-reviews", 504))
    assert (
        next(row for row in reviews if row["attempt_id"] == conflict["attempt_id"])["message"]
        == "Original inbound body"
    )
    assert len((await result(await api("GET", path, 504)))["items"]) == 2
    assert len((await result(await api("GET", f"staff/contact-conversations/{second}", 504)))["items"]) == 1
    await result(
        await api(
            "POST",
            f"staff/contact-conversations/manual-reviews/{conflict['attempt_id']}/resolve",
            504,
            json={"conversation_id": first, "message": "Staff resolution note"},
        )
    )
    final = (await result(await api("GET", path, 504)))["items"][-1]
    assert final["external_correspondent"] == "original@example.invalid"
    assert final["attempts"][0]["resolver_actor_id"]
    assert final["message"] == "Original inbound body"
    assert final["attempts"][0]["resolution_note"] == "Staff resolution note"


async def test_application_worker_consumes_committed_identity_and_finance_events(api, comms_worker_db):
    subject = 621
    await result(await api("POST", "me/onboarding", subject, json={"institutional_identifier": "006621"}))
    verification = await result(
        await api(
            "POST",
            "verification-requests",
            subject,
            json={
                **key(),
                "submitted_identifier": "006621",
                "evidence_description": "Synthetic student evidence",
            },
        )
    )
    await result(
        await api(
            "POST",
            f"verification-requests/{verification['id']}/decisions",
            4,
            json={
                **key(),
                "finding": "verified",
                "finding_basis": "Reviewed synthetic document",
            },
        )
    )
    receipt = await result(
        await api(
            "POST",
            "finance/receipts",
            1,
            json={
                **key(),
                "payer_person_id": str(fixture_id(153)),
                "amount": "25.00",
                "received_at": (utc_now() - timedelta(minutes=5)).isoformat(),
                "method": "bank_transfer",
                "reference": str(uuid4()),
            },
        )
    )
    await result(
        await api(
            "POST",
            f"finance/receipts/{receipt['id']}/verifications",
            1,
            json={
                **key(),
                "finding": "verified",
                "evidence_assessment": "Reviewed synthetic receipt",
                "allocation_ids": [],
            },
        )
    )
    process = await asyncio.to_thread(
        subprocess.run,
        [sys.executable, "-B", "-m", "app.workers", "--once"],
        env={**os.environ, "LDC_WORKER_DATABASE_URL": os.environ["LDC_TEST_WORKER_URL"]},
        capture_output=True,
        timeout=20,
    )
    assert process.returncode == 0 and b"A synthetic job was processed." in process.stdout

    worker = CommsWorker(comms_worker_db, consume_events=True)
    for _ in range(20):
        if await worker.step() is None:
            break
    for recipient, code in ((subject, "student_verification.verified"), (53, "payment.verified")):
        page = await result(await api("GET", "me/notifications", recipient))
        assert sum(item["outcome_description"] == code for item in page["items"]) == 1


async def test_capture_interruption_is_fenced_and_channel_replay_can_complete(api, catalog, comms_worker_db):
    notice = {"source_kind": "event_registration", "source_id": str(fixture_id(50311))}
    staged = await result(
        await api("POST", "communications/producer-notices", 1, json={**notice, "channels": ["email"]})
    )
    worker = CommsWorker(comms_worker_db, lease_seconds=2)
    competing = await asyncio.gather(worker.claim(), worker.claim())
    claimed = [claim for claim in competing if claim is not None]
    assert len(claimed) == 1 and str(claimed[0].job_id) == staged["deliveries"][0]["job_id"]
    assert await worker._begin_capture(claimed[0])
    await asyncio.sleep(2.1)
    assert await worker.claim() is None
    assert not await worker.finish(claimed[0], "succeeded")
    async with catalog.connect() as conn:
        assert (
            await conn.scalar(
                text("SELECT state FROM ldc_ops.background_job WHERE job_id = :id"), {"id": claimed[0].job_id}
            )
            == "uncertain"
        )
    replay = await result(
        await api(
            "POST", "communications/producer-notices", 1, json={**notice, "channels": ["email", "in_app"]}
        )
    )
    assert replay["replayed"] and replay["notification_id"] == staged["notification_id"]
    assert [item["channel"] for item in replay["deliveries"]] == ["in_app"]
    assert (await wait_for_step(worker)).result == "succeeded"
