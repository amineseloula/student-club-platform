"""PostgreSQL integration tests for FR-COM-001, FR-COM-002, FR-COM-003 (AT-COM-001..003)."""

from datetime import timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text

from app.modules.communications.worker import CommsWorker
from app.shared.values import utc_now

pytestmark = pytest.mark.postgres

PUBLISHER = 501  # dedicated WP-C fixture subject with comms_publisher


def _fid(n: int) -> str:
    return f"00000000-0000-4000-8000-{n:012d}"


async def test_at_com_001_lifecycle_schedule_replacement_and_stale_job_fencing(api, catalog, comms_worker_db):
    res = await api(
        "POST",
        "announcements",
        PUBLISHER,
        json={
            "idempotency_key": str(uuid4()),
            "editorial_title": "Lifecycle test",
            "translations": [{"language": "en", "subject": "Draft V1", "message": "Hello world"}],
            "criteria": [{"kind": "public"}],
            "attachments": [_fid(50401)],
        },
    )
    assert res.status_code == 201, res.text
    v1_edition = res.json()["edition_id"]

    # Schedule V1 slightly in the future.
    sched_at = (utc_now() + timedelta(seconds=10)).isoformat()
    sched = await api(
        "POST",
        f"announcements/{v1_edition}/schedule-approvals",
        PUBLISHER,
        json={"idempotency_key": str(uuid4()), "scheduled_for": sched_at},
    )
    assert sched.status_code == 200, sched.text
    old_job = sched.json()["job_id"]

    # Revise scheduled edition -> MUST fork a new draft edition and cancel the old job.
    rev = await api(
        "PATCH",
        f"announcements/{v1_edition}",
        PUBLISHER,
        json={"translations": [{"language": "en", "subject": "Draft V2", "message": "Updated body"}]},
    )
    assert rev.status_code == 200, rev.text
    v2_edition = rev.json()["edition_id"]
    assert v2_edition != v1_edition

    async with catalog.connect() as conn:
        old_state = await conn.scalar(
            text("SELECT state FROM ldc_ops.background_job WHERE job_id = :job"), {"job": old_job}
        )
        assert old_state == "cancelled"

    # Publish V2 and verify anonymous public feed shows ONLY V2.
    pub = await api(
        "POST",
        f"announcements/{v2_edition}/releases",
        PUBLISHER,
        json={"idempotency_key": str(uuid4())},
    )
    assert pub.status_code == 200, pub.text
    assert pub.json()["release_stage"] == "published"

    feed = await api("GET", "announcements")
    assert feed.status_code == 200, feed.text
    subjects = [item["content"]["subject"] for item in feed.json()["items"]]
    assert "Draft V2" in subjects and "Draft V1" not in subjects

    # Worker finds no runnable stale job for V1.
    worker = CommsWorker(comms_worker_db)
    step = await worker.step()
    assert step is None


async def test_at_com_002_and_003_union_dedupe_grounds_mixed_public_denial_and_requalification(api, catalog):
    # Mixed public + restricted attachment MUST fail release.
    mixed = await api(
        "POST",
        "announcements",
        PUBLISHER,
        json={
            "idempotency_key": str(uuid4()),
            "editorial_title": "Mixed leak test",
            "translations": [{"language": "en", "subject": "Bad", "message": "Leak"}],
            "criteria": [{"kind": "public"}],
            "attachments": [_fid(50402)],  # restricted PDF
        },
    )
    assert mixed.status_code == 201, mixed.text
    bad_pub = await api(
        "POST",
        f"announcements/{mixed.json()['edition_id']}/releases",
        PUBLISHER,
        json={"idempotency_key": str(uuid4())},
    )
    assert bad_pub.status_code == 403

    # Restricted union announcement: two roles + confirmed event participants.
    # Person 101 matches editor + treasurer + confirmed event (3 grounds, 1 recipient row).
    # Person 102 is waiting (excluded!). Person 106 is cancelled (excluded!).
    created = await api(
        "POST",
        "announcements",
        PUBLISHER,
        json={
            "idempotency_key": str(uuid4()),
            "editorial_title": "Restricted union",
            "translations": [{"language": "en", "subject": "Board & Confirmed", "message": "Secret"}],
            "criteria": [
                {"kind": "role", "roles": ["editor", "treasurer"]},
                {"kind": "event_participants", "events": [_fid(50301)]},
            ],
            "attachments": [_fid(50402)],
        },
    )
    assert created.status_code == 201, created.text
    edition = created.json()["edition_id"]
    pub = await api(
        "POST",
        f"announcements/{edition}/releases",
        PUBLISHER,
        json={"idempotency_key": str(uuid4())},
    )
    assert pub.status_code == 200, pub.text
    assert pub.json()["recipient_count"] == 1

    # Anonymous and non-recipient (subject 2) denied.
    assert (await api("GET", f"announcements/{edition}")).status_code == 404
    assert (await api("GET", f"announcements/{edition}", 2)).status_code == 403
    # Recipient (subject 1) authorized + attachment authorized.
    assert (await api("GET", f"announcements/{edition}", 1)).status_code == 200
    assert (await api("GET", f"announcements/{edition}/attachments/{_fid(50402)}", 1)).status_code == 200

    # Personal read state isolated.
    assert (await api("POST", f"announcements/{edition}/reads", 1, json={"read": True})).status_code == 200
    assert (await api("GET", f"announcements/{edition}", 1)).json()["read"] is True

    # Revoke role grants AND cancel event registration temporarily -> denied, then restore -> requalified.
    async with catalog.begin() as conn:
        await conn.execute(text("SELECT comms_test.set_recipient_revoked(true)"))
    try:
        assert (await api("GET", f"announcements/{edition}", 1)).status_code == 403
        assert (await api("GET", f"announcements/{edition}/attachments/{_fid(50402)}", 1)).status_code == 403
    finally:
        async with catalog.begin() as conn:
            await conn.execute(text("SELECT comms_test.set_recipient_revoked(false)"))
    # Requalified!
    assert (await api("GET", f"announcements/{edition}", 1)).status_code == 200
