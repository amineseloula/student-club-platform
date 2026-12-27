"""PostgreSQL integration tests for FR-COM-004..007 (AT-COM-004..007)."""

import pytest
from sqlalchemy import text

from app.modules.communications.worker import CommsWorker

pytestmark = pytest.mark.postgres

PUBLISHER = 501  # dedicated WP-C fixture subject with comms_publisher / comms_edit


def _fid(n: int) -> str:
    return f"00000000-0000-4000-8000-{n:012d}"


async def test_at_com_004_preferences_lock_essentials_and_enforce_owner(api):
    prefs = (await api("GET", "me/notification-preferences", 1)).json()
    essential = next(p for p in prefs if p["essential"] and p["channel"] == "in_app")
    optional = next(p for p in prefs if not p["essential"] and p["channel"] == "email")

    # Essential cannot be disabled.
    deny = await api(
        "PUT",
        "me/notification-preferences",
        1,
        json={
            "preferences": [
                {
                    "template_edition_id": essential["template_edition_id"],
                    "channel": "in_app",
                    "enabled": False,
                }
            ]
        },
    )
    assert deny.status_code == 422

    # Optional toggle works with optimistic timestamp.
    ok = await api(
        "PUT",
        "me/notification-preferences",
        1,
        json={
            "preferences": [
                {
                    "template_edition_id": optional["template_edition_id"],
                    "channel": "email",
                    "enabled": True,
                    "expected_updated_at": optional["updated_at"],
                }
            ]
        },
    )
    assert ok.status_code == 200, ok.text
    updated = next(
        p
        for p in ok.json()
        if p["template_edition_id"] == optional["template_edition_id"] and p["channel"] == "email"
    )
    assert updated["enabled"] is True

    # Stale expected_updated_at conflicts.
    stale = await api(
        "PUT",
        "me/notification-preferences",
        1,
        json={
            "preferences": [
                {
                    "template_edition_id": optional["template_edition_id"],
                    "channel": "email",
                    "enabled": False,
                    "expected_updated_at": optional["updated_at"],
                }
            ]
        },
    )
    assert stale.status_code == 409


async def test_at_com_005_and_006_delivery_inbox_and_cross_user_isolation(api, catalog, comms_worker_db):
    # Stage committed student verification decision for subject 1 (fixture decision 701).
    payload = {
        "source_kind": "verification_decision",
        "source_id": _fid(701),
        "channels": ["in_app", "email"],
    }
    staged = await api("POST", "communications/producer-notices", 1, json=payload)
    assert staged.status_code == 200, staged.text
    note_id = staged.json()["notification_id"]

    # Replay produces no duplicate notification.
    replay = await api("POST", "communications/producer-notices", 1, json=payload)
    assert replay.status_code == 200 and replay.json()["replayed"] is True

    # Run synthetic worker to deliver both channels (no real email).
    worker = CommsWorker(comms_worker_db)
    for _ in range(2):
        step = await worker.step()
        assert step is not None and step.result == "succeeded"

    # Subject 1 sees delivered in-app notification; subject 2 sees nothing and cannot mutate it.
    inbox_1 = (await api("GET", "me/notifications", 1)).json()
    assert inbox_1["unread_count"] >= 1
    assert any(i["notification_id"] == note_id for i in inbox_1["items"])
    assert (await api("POST", f"me/notifications/{note_id}/reads", 2, json={"read": True})).status_code == 404

    # Mark read -> reverse -> mark all read.
    r1 = await api("POST", f"me/notifications/{note_id}/reads", 1, json={"read": True})
    assert r1.status_code == 200 and r1.json()["read"] is True
    r2 = await api("POST", f"me/notifications/{note_id}/reads", 1, json={"read": False})
    assert r2.status_code == 200 and r2.json()["read"] is False
    r3 = await api("POST", "me/notifications/read-all", 1)
    assert r3.status_code == 200 and r3.json()["unread_count"] == 0

    async with catalog.connect() as conn:
        dedupe = await conn.scalar(
            text("SELECT count(*) FROM ldc_ops.delivery_deduplication WHERE dispatch_key LIKE 'comms:%'")
        )
        assert dedupe >= 2


async def test_at_com_007_reminders_default_offsets_and_invalidation(api, catalog):
    cfg = await api(
        "PUT",
        f"events/{_fid(50301)}/schedules/{_fid(50302)}/reminder-rules",
        PUBLISHER,
        json={},  # defaults to 24h & 1h
    )
    assert cfg.status_code == 200, cfg.text
    assert sorted(r["advance_interval"] for r in cfg.json()["rules"]) == [3600, 86400]

    staged = await api("POST", f"events/{_fid(50301)}/schedules/{_fid(50302)}/reminders/stage", PUBLISHER)
    assert staged.status_code == 200 and staged.json()["staged"] == 2  # 2 rules for 1 confirmed reg

    # Reschedule invalidates both occurrences and pending jobs.
    inv = await api("POST", f"events/{_fid(50301)}/schedules/{_fid(50302)}/reminders/invalidate", PUBLISHER)
    assert inv.status_code == 200 and inv.json()["invalidated"] == 2

    async with catalog.connect() as conn:
        active = await conn.scalar(
            text("SELECT count(*) FROM ldc_comms.reminder_occurrence WHERE reminder_standing = 'scheduled'")
        )
        assert active == 0
