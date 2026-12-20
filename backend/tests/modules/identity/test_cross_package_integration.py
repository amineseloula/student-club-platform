"""Cross-package tests on the integrated PostgreSQL schema and the synthetic worker transport."""

import asyncio
import os
from datetime import timedelta
from uuid import UUID, uuid4

import pytest
from conftest import fixture_id, verified
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

from app.core.config import Settings
from app.core.errors import ApiError
from app.db.database import Database
from app.modules.identity.service import IdentityService
from app.shared.events import DomainEventV1, EventName
from app.shared.operations import Command, Operations
from app.shared.values import utc_now
from app.workers.runner import Worker

from .test_membership_lifecycle import NEXT_YEAR, application, confirmed, decision, review, submit

pytestmark = pytest.mark.postgres
AUDIENCE = text("""
    SELECT * FROM ldc_access.announcement_identity_matches_v1(:verified, :member, CAST(:roles AS text[]), :person)
""")


async def matches(catalog, *, verified_match=False, member=False, roles=(), person=None):
    async with catalog.connect() as conn:
        return (
            await conn.execute(
                AUDIENCE,
                {"verified": verified_match, "member": member, "roles": list(roles), "person": person},
            )
        ).all()


async def ok(response):
    assert response.status_code == 200, response.text
    return response.json()


async def participant(db, identity, person=None):
    async with db.transaction() as conn:
        return await IdentityService(db, conn, identity, str(uuid4())).participant(person)


@pytest.mark.parametrize(
    ("subject", "student", "member", "dues"),
    [
        (1, True, True, True),
        (6, True, True, False),
        (4, True, True, None),
        (2, True, False, None),
        (7, False, False, None),
        (8, True, False, None),
    ],
)
async def test_cross_package_participant_keeps_finance_and_standing_independent(
    target, subject, student, member, dues
):
    _, db = target
    result = await participant(db, confirmed(subject))
    assert (result.student_verified, result.active_membership, result.dues_satisfied) == (
        student,
        member,
        dues,
    )
    assert result.person_id == fixture_id(100 + subject)
    assert result.student_identity_id == (fixture_id(300 + subject) if student else None)
    assert result.annual_membership_id == (fixture_id(1300 + subject) if member else None)
    assert result.evaluated_at.tzinfo is not None
    assert set(result.model_dump()) == {
        "person_id",
        "student_identity_id",
        "student_verified",
        "active_membership",
        "annual_membership_id",
        "dues_satisfied",
        "evaluated_at",
    }


async def test_cross_package_denies_cross_owner_and_restricted_accounts(target):
    _, db = target
    for user in (3, 5):
        with pytest.raises(ApiError) as denied:
            await participant(db, confirmed(user))
        assert denied.value.status == 403
    async with db.transaction() as conn:
        owner = IdentityService(db, conn, confirmed(1), str(uuid4()))
        assert await owner.authorize_profile_image_parent(fixture_id(101)) == fixture_id(101)
        for check in (owner.participant, owner.authorize_profile_image_parent):
            with pytest.raises(ApiError) as denied:
                await check(fixture_id(102))
            assert denied.value.status == 403


async def test_cross_package_scoped_staff_grants_require_aal2_in_the_shared_actor(target):
    _, db = target
    capability = ("account.lifecycle.manage", "manage", "account_lifecycle")
    async with db.transaction() as conn:
        actor = await db.resolve(conn, verified(321, aal="aal1"))
        assert not any(grant.privileged for grant in actor.facts.grants)
        assert capability in {
            (grant.permission, grant.operation, grant.scope) for grant in actor.facts.grants
        }
        with pytest.raises(ApiError) as denied:
            actor.require_permission(*capability)
        assert denied.value.status == 403
        (await db.resolve(conn, verified(321))).require_permission(*capability)


async def test_cross_package_audience_unions_live_criteria_and_fences_other_callers(catalog):
    rows = await matches(catalog, verified_match=True, member=True, roles=["editor", "treasurer", "editor"])
    by_person = {row.person_id: row for row in rows}
    assert len(rows) == len(by_person)
    assert tuple(by_person[fixture_id(101)]) == (fixture_id(101), True, True, ["editor", "treasurer"])
    assert tuple(by_person[fixture_id(102)]) == (fixture_id(102), True, False, [])
    assert tuple(by_person[fixture_id(108)]) == (fixture_id(108), True, False, [])
    assert not {fixture_id(103), fixture_id(105), fixture_id(107)} & set(by_person)
    assert await matches(catalog, roles=["editor"], person=fixture_id(102)) == []
    assert await matches(catalog, roles=["editor", "expired", "revoked"], person=fixture_id(101)) == [
        (fixture_id(101), False, False, ["editor"])
    ]
    async with catalog.connect() as conn:
        checks = [
            await conn.scalar(
                text("SELECT ldc_access.announcement_recipient_available_v1(:person)"),
                {"person": fixture_id(number)},
            )
            for number in (102, 103, 105)
        ]
        assert checks == [True, False, False]
    for flags in ({"roles": ["unknown-role"]}, {"roles": [None]}, {}):
        with pytest.raises(DBAPIError) as invalid:
            await matches(catalog, **flags)
        assert invalid.value.orig.sqlstate == "22023"

    async with catalog.connect() as conn:
        access = (
            await conn.execute(
                text("""
            SELECT role_name, has_function_privilege(role_name,
                'ldc_access.announcement_identity_matches_v1(boolean,boolean,text[],uuid)', 'EXECUTE')
            FROM unnest(ARRAY['ldc_announcement_audience_reader', 'ldc_service_owner', 'ldc_finance_owner',
                'ldc_app_runtime', 'ldc_worker_runtime', 'anon', 'authenticated', 'service_role']) AS role_name
        """)
            )
        ).all()
        assert dict(access) == {role: role == "ldc_announcement_audience_reader" for role, _ in access}
        assert not await conn.scalar(
            text("""
            SELECT has_column_privilege('ldc_announcement_audience_reader', 'ldc_identity.account_identity',
                       'institutional_email', 'SELECT')
                OR has_function_privilege('ldc_announcement_audience_reader',
                       'ldc_access.current_actor(text,uuid,text,bigint,text)', 'EXECUTE')
                OR has_function_privilege('ldc_app_runtime',
                       'ldc_access.institutional_account_available_v1(text,uuid,timestamptz)', 'EXECUTE')
                OR has_function_privilege('ldc_announcement_audience_reader',
                       'ldc_access.institutional_account_available_v1(text,uuid,timestamptz)', 'EXECUTE')
        """)
        )


@pytest.mark.parametrize("marker", ["governance_stale", "governance_absent", "lifecycle_stale"])
async def test_cross_package_audience_fixture_activation(api, catalog, marker):
    assert await matches(catalog, roles=["fixture_lifecycle_operator"], person=fixture_id(4321)) == [
        (fixture_id(4321), False, False, ["fixture_lifecycle_operator"])
    ]
    activate = {
        "governance_stale": "UPDATE ldc_identity_api.governance_fixture_activation SET server_started_at = pg_postmaster_start_time()",
        "governance_absent": "INSERT INTO ldc_identity_api.governance_fixture_activation VALUES (pg_postmaster_start_time())",
        "lifecycle_stale": "UPDATE ldc_identity_api.account_lifecycle_fixture_activation SET server_started_at = pg_postmaster_start_time()",
    }[marker]
    deactivate = (
        "DELETE FROM ldc_identity_api.governance_fixture_activation"
        if marker == "governance_absent"
        else (activate + " - interval '1 day'")
    )
    async with catalog.begin() as conn:
        await conn.execute(text(deactivate))
    try:
        if marker == "lifecycle_stale":
            assert await matches(catalog, roles=["fixture_lifecycle_operator"], person=fixture_id(4321)) == []
            assert await matches(catalog, roles=["president"], person=fixture_id(104))
        else:
            with pytest.raises(DBAPIError) as unavailable:
                await matches(catalog, member=True)
            assert unavailable.value.orig.sqlstate == "55000"
            assert await ok(await api("GET", "leadership")) == []
        assert (await api("GET", "finance/budgets", 1)).status_code == 200
    finally:
        async with catalog.begin() as conn:
            await conn.execute(text(activate))


async def test_cross_package_participant_transaction_orders_account_restriction(api, target):
    _, db = target
    account = f"accounts/{fixture_id(206)}/lifecycle"
    path = f"{account}/transitions"
    operator = 321
    previous = (await ok(await api("GET", account, operator)))["last_transition_id"]
    prior_session = confirmed(6)
    payload = {
        "idempotency_key": str(uuid4()),
        "standing": "suspended",
        "expected_transition_id": previous,
        "reason": "Synthetic eligibility race",
    }
    pending = None
    try:
        async with db.transaction() as conn:
            service = IdentityService(db, conn, prior_session, str(uuid4()))
            assert (await service.participant(fixture_id(106))).active_membership
            pending = asyncio.create_task(api("POST", path, operator, json=payload))
            for _ in range(65):
                blocked = await conn.scalar(
                    text("""
                    SELECT EXISTS (SELECT 1 FROM pg_locks
                     WHERE locktype = 'advisory' AND classid = 1303 AND objid = 1 AND NOT granted)
                """)
                )
                if blocked or pending.done():
                    break
                await asyncio.sleep(0.02)
            assert blocked and not pending.done()
        assert (await ok(await pending))["new_standing"] == "suspended"
        with pytest.raises(ApiError) as denied:
            await participant(db, prior_session)
        assert denied.value.status == 403
        async with db.transaction() as conn:
            service = IdentityService(db, conn, prior_session, str(uuid4()))
            with pytest.raises(ApiError) as denied:
                await service.authorize_profile_image_parent(fixture_id(106))
            assert denied.value.status == 403
    finally:
        if pending is not None:
            await pending
        current = await ok(await api("GET", account, operator))
        if current["standing"] == "suspended":
            await ok(
                await api(
                    "POST",
                    path,
                    operator,
                    json={
                        "idempotency_key": str(uuid4()),
                        "standing": "active",
                        "expected_transition_id": current["last_transition_id"],
                        "reason": "Restore disposable test account",
                    },
                )
            )


async def test_cross_package_finance_renewal_event_and_participant_current_term(
    api, target, catalog, assessment_rows
):
    subject = 318
    _, db = target
    identity = confirmed(subject)
    initial = await submit(api, subject)
    current = await ok(await review(api, initial["id"], decision()))
    snapshot = await participant(db, identity)
    assert (
        snapshot.annual_membership_id == UUID(current["annual_membership_id"])
        and snapshot.dues_satisfied is False
    )

    renewal = await submit(api, subject, application(NEXT_YEAR, kind="renewal"))
    outcome = decision()
    rejected_trace = str(uuid4())
    with pytest.raises(ApiError) as unavailable:
        async with db.transaction() as conn:
            await conn.execute(text("SELECT set_config('ldc_test.fail_identity_outbox', 'on', true)"))
            await IdentityService(db, conn, confirmed(4), rejected_trace).command(
                "membership.decide", outcome | {"request_id": renewal["id"]}
            )
    assert unavailable.value.status == 503
    assert (await participant(db, identity)).annual_membership_id == snapshot.annual_membership_id
    async with catalog.connect() as conn:
        unchanged = (
            await conn.execute(
                text(
                    assessment_rows
                    + """
            SELECT (SELECT count(*) FROM assessments WHERE person_id = :person),
                   (SELECT count(*) FROM ldc_shared.audit_event WHERE subject_description::jsonb->>'correlation' = :trace),
                   (SELECT count(*) FROM ldc_ops.transactional_outbox WHERE protected_payload::jsonb->>'resource_id' = :request)
        """
                ),
                {"person": snapshot.person_id, "trace": rejected_trace, "request": renewal["id"]},
            )
        ).one()
    assert tuple(unchanged) == (1, 0, 0)
    approved = await ok(await review(api, renewal["id"], outcome))
    assert await ok(await review(api, renewal["id"], outcome)) == approved
    assert (await participant(db, identity)).annual_membership_id == snapshot.annual_membership_id
    async with catalog.connect() as conn:
        charges = (
            await conn.execute(
                text(
                    assessment_rows
                    + """
            SELECT term_id, amount FROM assessments WHERE person_id = :person
        """
                ),
                {"person": snapshot.person_id},
            )
        ).all()
        assert dict(charges) == {
            snapshot.annual_membership_id: 100,
            UUID(approved["annual_membership_id"]): 150,
        }
        payload = await conn.scalar(
            text("""
            SELECT protected_payload FROM ldc_ops.transactional_outbox WHERE effect_ref = :decision
        """),
            {"decision": approved["decision_id"]},
        )
        notice = DomainEventV1.model_validate_json(payload)
        assert notice.kind is EventName.MEMBERSHIP_RENEWED and notice.resource_id == UUID(renewal["id"])
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event WHERE action = 'identity.membership.approved'
                AND subject_description::jsonb->>'id' = :request AND subject_description::jsonb->>'correlation' = :trace
        """),
                {"request": renewal["id"], "trace": str(notice.correlation_id)},
            )
            == 1
        )


async def test_cross_package_transferred_presidency_then_expiry_updates_audience_and_finance(api, catalog):
    start = utc_now() + timedelta(seconds=2)
    end = start + timedelta(seconds=7)
    dates = {
        "starts_at": start.isoformat(),
        "offer_expires": (end - timedelta(seconds=1)).isoformat(),
        "ends_at": end.isoformat(),
    }
    assert await matches(catalog, roles=["president"]) == [(fixture_id(104), False, False, ["president"])]

    async def action(path, subject, **fields):
        return await ok(await api("POST", path, subject, json={"idempotency_key": str(uuid4()), **fields}))

    proposal = await action(
        "succession-requests",
        4,
        nominee_person_id=str(fixture_id(106)),
        reason="Synthetic cross-package handover",
        **dates,
    )
    path = f"succession-requests/{proposal['id']}"
    await action(f"{path}/responses", 6, response="accept", **dates)
    await asyncio.sleep(max(0, (start - utc_now()).total_seconds()) + 0.05)
    await action(f"{path}/handover-confirmations", 6, **dates)
    try:
        installed = await action(f"{path}/installations", 4, **dates)
        assert installed["status"] == "installed"
        assert await matches(catalog, roles=["president"]) == [(fixture_id(106), False, False, ["president"])]
        assert (await api("GET", "finance/statements", 6)).status_code == 200
        assert (await api("GET", "finance/statements", 4)).status_code == 403
        assert await ok(await api("GET", "leadership")) == []
        await asyncio.sleep(max(0, (end - utc_now()).total_seconds()) + 0.05)
        assert await matches(catalog, roles=["president"]) == []
        assert (await api("GET", "finance/statements", 6)).status_code == 403
        assert (await api("GET", "finance/statements", 4)).status_code == 403
    finally:
        async with catalog.begin() as conn:
            await conn.execute(text("SELECT governance_test.reset_handover(:case)"), {"case": proposal["id"]})


async def test_cross_package_shared_delivery_suppresses_unusable_institutional_recipient(target, catalog):
    _, db = target
    worker_db = Database(Settings(worker_database_url=os.environ["LDC_TEST_WORKER_URL"]), worker=True)
    try:
        async with db.transaction() as conn:
            receipt = await Operations(db).submit(
                conn,
                verified(2),
                Command(
                    kind="notification.synthetic.v1",
                    effect_id=uuid4(),
                    eligible_at=utc_now(),
                    channel="email",
                ),
                uuid4(),
                uuid4(),
            )
        async with catalog.begin() as conn:
            await conn.execute(text("SELECT cross_package_test.set_fixture_mailbox(2, false)"))
        try:
            worker = Worker(worker_db)
            result = await worker.step()
            assert result is not None and result.result == "suppressed"
            assert not worker.capture.deliveries
            async with catalog.connect() as conn:
                assert (
                    await conn.scalar(
                        text("SELECT outcome FROM ldc_ops.job_attempt WHERE job_id = :job"),
                        {"job": receipt.job_id},
                    )
                    == "suppressed"
                )
        finally:
            async with catalog.begin() as conn:
                await conn.execute(text("SELECT cross_package_test.set_fixture_mailbox(2, true)"))
    finally:
        await worker_db.close()


async def test_cross_package_unusable_presidential_mailbox_fences_dependent_authority(api, catalog):
    assert (await api("GET", "finance/budgets", 1)).status_code == 200
    async with catalog.begin() as conn:
        await conn.execute(text("SELECT cross_package_test.set_fixture_mailbox(4, false)"))
    try:
        assert (await api("GET", "finance/budgets", 1)).status_code == 403
        assert await matches(catalog, roles=["president", "treasurer"]) == []
        assert await ok(await api("GET", "leadership")) == []
    finally:
        async with catalog.begin() as conn:
            await conn.execute(text("SELECT cross_package_test.set_fixture_mailbox(4, true)"))
