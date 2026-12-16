"""Real PostgreSQL checks for the shared service and separate worker interfaces."""

import asyncio
import os
import sys
from datetime import timedelta
from uuid import UUID, uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.ext.asyncio import create_async_engine
from test_postgres_identity import target as target
from test_postgres_identity import verified

from app.core.config import Settings
from app.core.errors import ApiError
from app.db.database import Database
from app.shared.events import DomainEventV1, EventName
from app.shared.notifications import CaptureTransport, RetryableDelivery
from app.shared.operations import Command, Operations
from app.shared.values import PageWindow, utc_now
from app.workers.runner import Worker

pytestmark = pytest.mark.postgres


@pytest.fixture
async def services(target):
    _, db = target
    worker = Database(Settings(worker_database_url=os.environ["LDC_TEST_WORKER_URL"]), worker=True)
    peer = Database(Settings(worker_database_url=os.environ["LDC_TEST_PEER_URL"]), worker=True)
    fixture = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        yield db, Operations(db), Worker(worker), Worker(peer), fixture
    finally:
        await fixture.dispose()
        await worker.close()
        await peer.close()


def command(kind="foundation.ping.v1", **overrides):
    return Command(**({"kind": kind, "effect_id": uuid4(), "eligible_at": utc_now()} | overrides))


async def submit(db, api, value, user=1, key=None, correlation=None):
    async with db.transaction() as conn:
        return await api.submit(conn, verified(user), value, key or uuid4(), correlation or uuid4())


async def test_concurrent_idempotency_and_claiming(services):
    db, api, worker, peer, _ = services
    parallel = Database(db.settings.model_copy(update={"pool_size": 4}))
    try:
        item, key = command(), uuid4()
        a, b = await asyncio.gather(
            submit(parallel, api, item, key=key), submit(parallel, api, item, key=key)
        )
        assert a.job_id == b.job_id and {a.replayed, b.replayed} == {True, False}
        same_effect = await submit(parallel, api, item)
        assert same_effect.job_id == a.job_id and same_effect.replayed
        with pytest.raises(ApiError) as conflict:
            await submit(parallel, api, command(), key=key)
        assert conflict.value.status == 409
        first, second = await asyncio.gather(worker.claim(), peer.claim())
        winner, loser, claimed = (worker, peer, first) if first else (peer, worker, second)
        assert (first is None) != (second is None) and claimed.job_id == a.job_id
        assert not await loser.finish(claimed, "succeeded")
        assert await winner.finish(claimed, "succeeded")
        assert not await winner.finish(claimed, "succeeded")
    finally:
        await parallel.close()


async def test_atomic_audit_and_outbox_rollback(services):
    db, api, worker, _, fixture = services
    trigger, note = uuid4(), uuid4()
    with pytest.raises(RuntimeError, match="rollback"):
        async with db.transaction() as conn:
            receipt = await api.submit(conn, verified(1), command(), uuid4(), trigger)
            await api.audit_self(conn, verified(1), note)
            raise RuntimeError("rollback")
    async with fixture.connect() as conn:
        assert (
            await conn.scalar(
                text("SELECT count(*) FROM ldc_ops.background_job WHERE job_id=:id"), {"id": receipt.job_id}
            )
            == 0
        )
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event WHERE subject_description::jsonb->>'correlation' IN (:a,:b)
        """),
                {"a": str(trigger), "b": str(note)},
            )
            == 0
        )
    assert await worker.claim() is None
    async with db.transaction() as conn:
        await api.audit_self(conn, verified(1), note)
    async with fixture.connect() as conn:
        record = (
            await conn.execute(
                text("""
            SELECT h.person_id, a.subject_description::jsonb AS subject
            FROM ldc_shared.audit_event a JOIN ldc_shared.historical_actor h
            ON h.historical_actor_id=a.historical_actor_id WHERE a.subject_description::jsonb->>'correlation'=:c
        """),
                {"c": str(note)},
            )
        ).one()
        assert str(record.person_id) == "00000000-0000-4000-8000-000000000101"
        assert record.subject == {
            "id": str(record.person_id),
            "type": "person",
            "correlation": str(note),
            "version": 1,
        }
    with pytest.raises(ApiError):
        async with db.transaction() as conn:
            await conn.execute(text("DELETE FROM ldc_shared.audit_event WHERE false"))


async def test_required_audit_failure_rolls_back_job(services):
    db, api, worker, _, fixture = services
    async with fixture.connect() as conn:
        before = await conn.scalar(text("SELECT count(*) FROM ldc_ops.background_job"))
    with pytest.raises(ApiError) as rejected:
        await submit(db, api, command(), correlation=UUID("00000000-0000-4000-8000-000000009999"))
    assert rejected.value.status == 503
    async with fixture.connect() as conn:
        assert await conn.scalar(text("SELECT count(*) FROM ldc_ops.background_job")) == before
    assert await worker.claim() is None


async def test_future_schedule_and_cancellation_ownership(services):
    db, api, worker, _, _ = services
    receipt = await submit(db, api, command(eligible_at=utc_now() + timedelta(minutes=5)))
    assert await worker.claim() is None
    async with db.transaction() as conn:
        assert not await api.cancel(conn, verified(2), receipt.job_id, uuid4())
        assert await api.cancel(conn, verified(1), receipt.job_id, uuid4())
    running = await submit(db, api, command())
    lease = await worker.claim()
    assert lease.job_id == running.job_id
    async with db.transaction() as conn:
        assert await api.cancel(conn, verified(1), running.job_id, uuid4())
    assert not await worker.finish(lease, "succeeded")


async def test_recovery_and_terminal_failure(services):
    db, api, worker, peer, fixture = services
    receipt = await submit(db, api, command(attempt_limit=2))
    async with worker.db.transaction() as conn:
        abandoned = await conn.scalar(text("SELECT ldc_service.claim(1)"))
    await asyncio.sleep(1.1)
    active = await peer.claim()
    assert active.job_id == receipt.job_id and active.attempt == 2
    async with worker.db.transaction() as conn:
        assert not await conn.scalar(
            text("""
            SELECT ldc_service.finish(CAST(:j AS uuid),CAST(:l AS uuid),'succeeded',0)
        """),
            {"j": abandoned["job_id"], "l": abandoned["lease_id"]},
        )
    assert await peer.finish(active, "transient")
    assert await worker.claim() is None
    async with fixture.connect() as conn:
        rows = await conn.scalars(
            text("""
          SELECT outcome FROM ldc_ops.job_attempt WHERE job_id=:id ORDER BY attempt_number
        """),
            {"id": receipt.job_id},
        )
        assert list(rows) == ["abandoned", "transient"]
        assert (
            await conn.scalar(
                text("SELECT state FROM ldc_ops.background_job WHERE job_id=:id"), {"id": receipt.job_id}
            )
            == "failed"
        )


async def test_notifications_mandatory_optional_and_private_reads(services):
    db, api, worker, _, fixture = services
    await submit(db, api, command("notification.synthetic.v1", purpose="synthetic.optional.v1"))
    assert (await worker.step()).result == "suppressed"
    await submit(db, api, command("notification.synthetic.v1", language="ar"), user=2)
    assert (await worker.step()).result == "succeeded"
    async with db.transaction() as conn:
        assert await api.inbox(conn, verified(1), PageWindow()) == []
        own = await api.inbox(conn, verified(2), PageWindow())
        assert len(own) == 1 and not own[0]["read"] and own[0]["language_code"] == "ar"
        note_id = UUID(own[0]["notification_id"])
        assert not (await api.inbox(conn, verified(1), PageWindow(), mark=note_id))["marked"]
        assert (await api.inbox(conn, verified(2), PageWindow(), mark=note_id))["marked"]
        assert (await api.inbox(conn, verified(2), PageWindow()))[0]["read"]
        assert (await api.notification_history(conn, verified(2), PageWindow()))[0][
            "delivery_outcome"
        ] == "delivered"
    await submit(db, api, command("notification.synthetic.v1", channel="email", language="fr"), user=2)
    async with fixture.begin() as conn:
        await conn.execute(text("UPDATE ldc_identity.account_identity SET access_standing='suspended'"))
    try:
        assert (await worker.step()).result == "suppressed"
        assert not worker.capture.deliveries
    finally:
        async with fixture.begin() as conn:
            await conn.execute(text("UPDATE ldc_identity.account_identity SET access_standing='active'"))
    with pytest.raises(ApiError) as denied:
        await submit(db, api, command("notification.synthetic.v1", snapshot_id=uuid4()))
    assert denied.value.status == 403


async def test_synthetic_email_retry_and_delivery_dedupe(services):
    db, api, worker, _, fixture = services

    class Later(CaptureTransport):
        failed = False

        async def send(self, message):
            if not self.failed:
                self.failed = True
                raise RetryableDelivery()
            await super().send(message)

    worker.capture = Later()
    receipt = await submit(db, api, command("notification.synthetic.v1", channel="email", language="fr"))
    assert (await worker.step()).result == "transient"
    assert await worker.claim() is None
    await asyncio.sleep(2.1)
    assert (await worker.step()).result == "succeeded"
    assert await worker.step() is None
    (capture,) = worker.capture.deliveries.values()
    assert capture.locale == "fr"
    async with fixture.connect() as conn:
        assert (
            await conn.scalar(
                text("SELECT count(*) FROM ldc_ops.delivery_deduplication WHERE delivery_id=:id"),
                {"id": capture.delivery_id},
            )
            == 1
        )
        outcomes = await conn.scalars(
            text("""
            SELECT outcome FROM ldc_ops.job_attempt WHERE job_id=:id ORDER BY attempt_number
        """),
            {"id": receipt.job_id},
        )
        assert list(outcomes) == ["transient", "succeeded"]


@pytest.mark.parametrize(
    "statement,as_worker",
    [
        ("SELECT ldc_service.claim(30)", False),
        ("SELECT * FROM ldc_ops.background_job", True),
        ("SELECT * FROM ldc_shared.audit_event", True),
        ("SELECT ldc_service.audit_self('{}'::jsonb, null)", True),
        ("SELECT ldc_access.current_actor('fixture',null,'x',0,'x')", True),
    ],
)
async def test_separate_least_privilege_interfaces(services, statement, as_worker):
    db, _, worker, _, _ = services
    selected = worker.db if as_worker else db
    with pytest.raises(DBAPIError) as denied:
        async with selected.engine.begin() as conn:
            await conn.execute(text(statement))
    assert denied.value.orig.sqlstate == "42501"


async def test_missing_signed_actor_fails_closed(services):
    db, _, _, _, _ = services
    with pytest.raises(DBAPIError) as denied:
        async with db.engine.begin() as conn:
            await conn.execute(text("SELECT ldc_service.audit_self('{}'::jsonb, gen_random_uuid())"))
    assert denied.value.orig.sqlstate == "42501"


async def test_rollback_of_uncommitted_worker_claim(services):
    db, api, worker, peer, _ = services
    receipt = await submit(db, api, command())
    with pytest.raises(RuntimeError, match="abort"):
        async with worker.db.transaction() as conn:
            abandoned = await conn.scalar(text("SELECT ldc_service.claim(30)"))
            assert abandoned["job_id"] == str(receipt.job_id)
            assert await peer.claim() is None
            raise RuntimeError("abort")
    new_claim = await peer.claim()
    assert new_claim.job_id == receipt.job_id and new_claim.attempt == 1
    assert str(new_claim.lease_id) != abandoned["lease_id"]
    assert await peer.finish(new_claim, "succeeded")


async def test_worker_entry_point(services):
    db, api, _, _, fixture = services
    receipt = await submit(db, api, command("notification.synthetic.v1", channel="email", language="ar"))
    child = await asyncio.create_subprocess_exec(
        sys.executable,
        "-B",
        "-m",
        "app.workers",
        "--once",
        env={"LDC_WORKER_DATABASE_URL": os.environ["LDC_TEST_WORKER_URL"], "PYTHONDONTWRITEBYTECODE": "1"},
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    out, _ = await asyncio.wait_for(child.communicate(), timeout=8)
    assert child.returncode == 0 and b"synthetic job" in out
    async with fixture.connect() as conn:
        assert (
            await conn.scalar(
                text("SELECT state FROM ldc_ops.background_job WHERE job_id=:id"), {"id": receipt.job_id}
            )
            == "succeeded"
        )


async def test_optional_opt_in_and_versioned_event(services):
    db, api, worker, _, _ = services
    await submit(
        db, api, command("notification.synthetic.v1", channel="email", purpose="synthetic.optional.v1")
    )
    assert (await worker.step()).result == "succeeded"
    assert len(worker.capture.deliveries) == 1
    event = DomainEventV1(
        kind=EventName.MEMBERSHIP_APPROVED,
        producer="identity",
        effect_id=uuid4(),
        resource_id=uuid4(),
        occurred_at=utc_now(),
        correlation_id=uuid4(),
    )
    async with db.transaction() as conn:
        submitted = await api.publish_synthetic(conn, verified(1), event, uuid4())
    claim = await worker.claim()
    assert claim.job_id == submitted.job_id and claim.kind == "foundation.ping.v1" and claim.version == 1
    assert await worker.finish(claim, "succeeded")
