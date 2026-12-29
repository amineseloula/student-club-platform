"""PostgreSQL integration and concurrency tests for Package B: Events & Reservations."""

import asyncio
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text

from app.core.errors import ApiError
from app.modules.events.service import EventsService

pytestmark = pytest.mark.postgres


async def _call_ok(svc: EventsService, op: str, body: dict, kind: str = "catalog") -> dict:
    if kind == "catalog":
        return await svc.catalog_command(op, body)
    if kind == "reg":
        return await svc.registration_command(op, body)
    return await svc.attendance_command(op, body)


@pytest.mark.asyncio
async def test_events_full_lifecycle_fifo_paid_attendance_feedback_and_certs(
    db, president_identity, member_identity, second_member_identity
):
    req_id = uuid4()
    now = datetime(2030, 6, 1, 10, 0, tzinfo=UTC)
    start = now + timedelta(days=5)
    finish = start + timedelta(hours=4)

    async with db.transaction() as conn:
        svc = EventsService(db, conn, president_identity, req_id)
        created = await svc.catalog_command(
            "events.create_event",
            {"title": "Lac Noir Hike", "description": "Day trip", "language": "fr"},
        )
        event_id = created["event_id"]

        await svc.catalog_command(
            "events.upsert_schedule",
            {
                "event_id": event_id,
                "start": start.isoformat(),
                "finish": finish.isoformat(),
                "location": "Akfadou",
                "registration_opens": (now - timedelta(hours=1)).isoformat(),
                "registration_closes": (start - timedelta(hours=2)).isoformat(),
                "cancellation_cutoff": (start - timedelta(hours=6)).isoformat(),
                "latest_admissible_payment": (start - timedelta(hours=4)).isoformat(),
                "promotion_window": 3600,
            },
        )
        await svc.catalog_command(
            "events.upsert_policy",
            {
                "event_id": event_id,
                "eligibility": "verified_student",
                "capacity_mode": "finite",
                "seat_limit": 1,
                "waiting_enabled": True,
                "price": "0.00",
                "certificate_enabled": True,
                "reentry_permitted": True,
            },
        )
        pub = await svc.catalog_command("events.publish_event", {"event_id": event_id})
        assert pub["standing"] == "published"

    # Member 1 gets the 1 seat; Member 2 is waitlisted at position 1.
    async with db.transaction() as conn:
        m1 = EventsService(db, conn, member_identity, uuid4())
        r1 = await m1.registration_command(
            "events.register", {"event_id": event_id, "as_of": now.isoformat()}
        )
        assert r1["standing"] == "confirmed"
        reg1_id = r1["registration_id"]

        m2 = EventsService(db, conn, second_member_identity, uuid4())
        r2 = await m2.registration_command(
            "events.register", {"event_id": event_id, "as_of": now.isoformat()}
        )
        assert r2["standing"] == "waitlisted"
        assert r2["waitlist_position"] == 1
        reg2_id = r2["registration_id"]

        # Member 1 cancels -> Member 2 is promoted automatically in FIFO order!
        cancelled = await m1.registration_command(
            "events.cancel_registration",
            {"registration_id": reg1_id, "reason": "Cannot attend", "as_of": now.isoformat()},
        )
        assert cancelled["standing"] == "cancelled"
        assert cancelled["promoted"] == 1

        t2 = await m2.my_ticket(reg2_id)
        assert t2["valid"] is True
        cred = t2["credential_reference"]

    # QR attendance + duplicate check + detached single-use feedback + certificate.
    async with db.transaction() as conn:
        staff = EventsService(db, conn, president_identity, uuid4())
        att = await staff.attendance_command(
            "events.record_attendance",
            {"event_id": event_id, "method": "qr", "credential_reference": cred},
        )
        assert att["finding"] == "present"
        assert att["duplicate"] is False

        replay = await staff.attendance_command(
            "events.record_attendance",
            {"event_id": event_id, "method": "qr", "credential_reference": cred},
        )
        assert replay["duplicate"] is True

        cert = await staff.attendance_command(
            "events.issue_certificate",
            {"event_id": event_id, "registration_id": reg2_id},
        )
        assert cert["standing"] == "active"

        m2 = EventsService(db, conn, second_member_identity, uuid4())
        fb = await m2.attendance_command(
            "events.submit_feedback",
            {"event_id": event_id, "rating": 5, "recommendation": True, "comment": "Great!"},
        )
        assert "feedback_id" in fb

        with pytest.raises(ApiError) as dup_fb:
            await m2.attendance_command(
                "events.submit_feedback",
                {"event_id": event_id, "rating": 4},
            )
        assert dup_fb.value.status_code == 409

        # Revoking attendance revokes certificate automatically.
        await staff.attendance_command(
            "events.correct_attendance",
            {
                "event_id": event_id,
                "attendance_id": att["attendance_id"],
                "revised_finding": "revoked",
                "reason": "Left early",
            },
        )
        my_cert = await m2.my_certificate(reg2_id)
        assert my_cert["eligible"] is False
        assert my_cert["standing"] == "revoked"


@pytest.mark.asyncio
async def test_concurrent_last_seat_booking_race(db, president_identity, member_identity, second_member_identity):
    now = datetime(2030, 7, 1, 10, 0, tzinfo=UTC)
    start = now + timedelta(days=3)
    async with db.transaction() as conn:
        svc = EventsService(db, conn, president_identity, uuid4())
        created = await svc.catalog_command("events.create_event", {"title": "Race Test", "language": "en"})
        event_id = created["event_id"]
        await svc.catalog_command(
            "events.upsert_schedule",
            {
                "event_id": event_id,
                "start": start.isoformat(),
                "finish": (start + timedelta(hours=2)).isoformat(),
                "location": "Room 1",
                "registration_closes": (start - timedelta(hours=1)).isoformat(),
                "cancellation_cutoff": (start - timedelta(hours=2)).isoformat(),
            },
        )
        await svc.catalog_command(
            "events.upsert_policy",
            {
                "event_id": event_id,
                "eligibility": "verified_student",
                "capacity_mode": "finite",
                "seat_limit": 1,
                "waiting_enabled": True,
                "price": "0.00",
            },
        )
        await svc.catalog_command("events.publish_event", {"event_id": event_id})

    async def book(identity):
        async with db.transaction() as conn:
            s = EventsService(db, conn, identity, uuid4())
            return await s.registration_command("events.register", {"event_id": event_id, "as_of": now.isoformat()})

    res1, res2 = await asyncio.gather(book(member_identity), book(second_member_identity))
    standings = sorted([res1["standing"], res2["standing"]])
    assert standings == ["confirmed", "waitlisted"]

    async with db.transaction() as conn:
        count = await conn.scalar(
            text(
                "SELECT count(*) FROM ldc_event.seat_reservation sr "
                "JOIN ldc_event.event_registration er ON er.event_registration_id = sr.event_registration_id "
                "WHERE er.event_id = CAST(:e AS uuid) AND sr.released_at IS NULL"
            ),
            {"e": event_id},
        )
        assert count == 1
