import asyncio
import os
import re
from datetime import UTC, datetime, timedelta

import httpx
import pytest
from conftest import ISSUER, fixture_id
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from app.core.config import Settings
from app.core.errors import ApiError
from app.db.database import Database, signed_context
from app.main import create_app
from app.security.authentication import VerifiedIdentity

pytestmark = pytest.mark.postgres


@pytest.fixture
async def target():
    url = os.environ.get("LDC_TEST_DATABASE_URL")
    key = os.environ.get("LDC_TEST_CONTEXT_KEY")
    cluster = os.environ.get("LDC_TEST_CLUSTER")
    if not url or not key or not cluster:
        pytest.skip("Requires the guarded disposable socket-only PostgreSQL runner")
    assert re.fullmatch(r"ldc-008-009-pg-[a-f0-9]{10}", cluster)
    from sqlalchemy.engine import make_url

    parsed = make_url(url)
    assert parsed.username == "ldc_runtime_test" and parsed.database == "ldc_008_009_validation"
    assert parsed.host is None and parsed.query == {"host": "/ldc-socket"}
    settings = Settings(
        database_url=url,
        auth_enabled=True,
        issuer=ISSUER,
        publishable_key="sb_publishable_fixture",
        context_key=key,
        pool_size=1,
    )
    db = Database(settings)
    try:
        async with db.transaction() as conn:
            true_target = (
                await conn.execute(
                    text("""
                SELECT current_database(), current_setting('cluster_name'),
                       inet_server_addr() IS NULL AND current_setting('listen_addresses') = ''
            """)
                )
            ).one()
            assert tuple(true_target) == ("ldc_008_009_validation", cluster, True)
        yield settings, db
    finally:
        await db.close()


async def test_signed_jwt_me_and_membership_dues(target, provider):
    settings, _ = target
    app = create_app(settings, auth_transport=provider.transport)
    # ASGI transport keeps the integration test on the isolated Unix socket without publishing an HTTP port.
    fastapi_app = app.app.app
    async with (
        fastapi_app.router.lifespan_context(fastapi_app),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite") as client,
    ):
        assert (await client.get("/health/ready")).status_code == 200
        assert (await client.get("/api/v1/me")).status_code == 401

        async def me(subject):
            return await client.get(
                "/api/v1/me", headers={"authorization": f"Bearer {provider.state.token(subject)}"}
            )

        expected = {
            "account_authenticated": True,
            "institutional_email_verified": True,
            "student_verified": True,
            "club_identity": True,
            "active_membership": True,
            "dues_satisfied": True,
        }
        assert (await me(1)).json() == expected
        assert (await me(2)).json() == expected | {
            "club_identity": False,
            "active_membership": False,
            "dues_satisfied": None,
        }
        assert (await me(6)).json() == expected | {"dues_satisfied": False}
        assert (await me(7)).json() == expected | {
            "student_verified": False,
            "club_identity": False,
            "active_membership": False,
            "dues_satisfied": None,
        }
        assert (await me(8)).json() == expected | {"active_membership": False, "dues_satisfied": None}
        assert (await me(3)).status_code == (await me(5)).status_code == 403

        response = await client.get(
            "/api/v1/me?person=ignored",
            headers={
                "authorization": f"Bearer {provider.state.token(2)}",
                "x-person-id": str(fixture_id(101)),
            },
        )
        assert response.json()["club_identity"] is False
        assert "person_id" not in response.json() and "email" not in response.json()


def verified(n, aal="aal2"):
    return VerifiedIdentity(
        fixture_id(n), fixture_id(8000 + n), f"fixture{n}@estin.dz", aal, datetime.now(UTC)
    )


async def test_authoritative_roles_and_financial_independence(target):
    _, db = target
    async with db.transaction() as conn:
        owner = await db.resolve(conn, verified(1))
        assert {g.role for g in owner.facts.grants} == {"treasurer", "editor"}
        owner.require_permission("receipts.review", "review", "receipt")
        owner.require_permission("content.read", "read", "content")
        owner.require_financial_independence((fixture_id(102),))
        assert owner.has_recent_mfa(datetime.now(UTC), timedelta(minutes=1))
        assert not owner.has_recent_mfa(datetime.now(UTC) + timedelta(minutes=5), timedelta(minutes=1))
        for call in (
            lambda: owner.require_permission("old.read", "read", "old"),
            lambda: owner.require_financial_independence((fixture_id(101), fixture_id(102))),
            lambda: owner.require_owner(fixture_id(102)),
            owner.require_critical_authentication,
        ):
            with pytest.raises(ApiError) as denied:
                call()
            assert denied.value.status == 403
        low = await db.resolve(conn, verified(1, "aal1"))
        assert not low.has_recent_mfa(datetime.now(UTC), timedelta(minutes=1))
        with pytest.raises(ApiError):
            low.require_permission("content.read", "read", "content")
        president = await db.resolve(conn, verified(4))
        assert {g.role for g in president.facts.grants} == {"president"}


IDENTITY = text("""
    SELECT ldc_access.current_actor(:issuer, CAST(:subject AS uuid), :email, :epoch, :proof)
""")


async def test_context_replay_cannot_cross_transaction_or_select_another_account(target):
    settings, db = target
    owner = verified(1)
    async with db.engine.begin() as conn:
        row = (
            await conn.execute(
                text("""
            SELECT pg_backend_pid() AS pid, pg_current_xact_id()::text AS xid,
                   floor(extract(epoch FROM clock_timestamp()))::bigint AS epoch
        """)
            )
        ).one()
        proof = signed_context(
            bytes.fromhex(settings.context_key.get_secret_value()), ISSUER, owner, row.pid, row.xid, row.epoch
        )
        params = {
            "issuer": ISSUER,
            "subject": str(owner.subject),
            "email": owner.email,
            "epoch": row.epoch,
            "proof": proof,
        }
        assert (await conn.scalar(IDENTITY, params))["person_id"] == str(fixture_id(101))
        assert (
            await conn.scalar(
                IDENTITY, params | {"subject": str(fixture_id(2)), "email": "fixture2@estin.dz"}
            )
            is None
        )
    async with db.transaction() as reused:
        assert await reused.scalar(text("SELECT pg_backend_pid()")) == row.pid
        assert await reused.scalar(IDENTITY, params) is None
        assert (await db.resolve(reused, verified(2))).facts.person_id == fixture_id(102)


@pytest.mark.parametrize(
    "statement",
    [
        "SELECT person_id FROM ldc_identity.person",
        "SELECT proof_key FROM ldc_access.identity_trust",
        "SELECT received_amount FROM ldc_finance.payment_receipt",
        "SET ROLE ldc_actor_reader",
    ],
)
async def test_runtime_cannot_read_private_tables_or_assume_reader(target, statement):
    _, db = target
    with pytest.raises(DBAPIError) as failure:
        async with db.engine.begin() as conn:
            await conn.execute(text(statement))
    assert failure.value.orig.sqlstate == "42501"


async def test_pool_cleanup_after_rollback_timeout_and_cancellation(target):
    settings, db = target
    async with db.engine.connect() as connection:
        tx = await connection.begin()
        pid = await connection.scalar(text("SELECT pg_backend_pid()"))
        await connection.execute(text("SELECT pg_catalog.set_config('ldc_test.marker', 'explicit', true)"))
        await tx.rollback()
    async with db.transaction() as connection:
        assert await connection.scalar(text("SELECT pg_backend_pid()")) == pid
        assert not await connection.scalar(text("SELECT current_setting('ldc_test.marker', true)"))
    settings.io_timeout_seconds = 0.3
    try:
        with pytest.raises(ApiError):
            async with db.transaction() as conn:
                await conn.execute(text("SELECT pg_catalog.set_config('ldc_test.marker', 'rollback', true)"))
                await conn.execute(text("SELECT 1/0"))
        with pytest.raises(ApiError):
            async with db.transaction() as conn:
                await conn.execute(text("SELECT pg_catalog.set_config('ldc_test.marker', 'timeout', true)"))
                await conn.execute(text("SELECT pg_sleep(3)"))
        settings.io_timeout_seconds = 4
        entered = asyncio.Event()

        async def interrupted():
            async with db.transaction() as conn:
                await conn.execute(text("SELECT pg_catalog.set_config('ldc_test.marker', 'cancel', true)"))
                entered.set()
                await conn.execute(text("SELECT pg_sleep(3)"))

        task = asyncio.create_task(interrupted())
        await entered.wait()
        task.cancel()
        with pytest.raises(asyncio.CancelledError):
            await task
        async with db.transaction() as conn:
            assert not await conn.scalar(text("SELECT current_setting('ldc_test.marker', true)"))
            assert (await db.resolve(conn, verified(2))).facts.person_id == fixture_id(102)
    finally:
        settings.io_timeout_seconds = 4


async def test_identity_function_owner_search_path_and_grantee_boundary(target):
    _, db = target
    async with db.transaction() as conn:
        row = (
            await conn.execute(
                text("""
            SELECT r.rolname, r.rolcanlogin, r.rolsuper, r.rolbypassrls,
                   p.prosecdef, p.proconfig,
                   pg_catalog.pg_has_role(current_user, r.oid, 'MEMBER') AS runtime_is_owner_member,
                   pg_catalog.has_function_privilege(current_user,p.oid,'EXECUTE') AS runtime_can_execute,
                   ARRAY(
                       SELECT role_name FROM unnest(ARRAY['anon','authenticated','service_role','ldc_worker_runtime'])
                           AS roles(role_name)
                       WHERE pg_catalog.has_function_privilege(role_name,p.oid,'EXECUTE')
                   ) AS unintended_execute,
                   EXISTS (
                       SELECT 1 FROM pg_catalog.aclexplode(p.proacl) acl
                       WHERE acl.grantee=0 AND acl.privilege_type='EXECUTE'
                   ) AS public_execute
              FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_roles r ON r.oid=p.proowner
             WHERE p.oid=pg_catalog.to_regprocedure('ldc_access.current_actor(text,uuid,text,bigint,text)')
        """)
            )
        ).one()
        assert tuple(row) == (
            "ldc_actor_reader",
            False,
            False,
            False,
            True,
            ["search_path=pg_catalog"],
            False,
            True,
            [],
            False,
        )
