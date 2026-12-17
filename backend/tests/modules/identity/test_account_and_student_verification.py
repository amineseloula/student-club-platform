"""Identity API and guarded SQL against synthetic Supabase responses and real PostgreSQL."""

import asyncio
import json
import os
import time
from dataclasses import replace
from datetime import UTC, datetime
from uuid import uuid4

import httpx
import pytest
from conftest import fixture_id, verified
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.core.errors import ApiError
from app.main import create_app
from app.modules.identity.service import REVIEW_PERMISSION, IdentityService
from app.shared.events import DomainEventV1, EventName

pytestmark = pytest.mark.postgres


@pytest.fixture
async def api(target, provider):
    settings, _ = target
    app = create_app(
        settings.model_copy(update={"pool_size": 4, "io_timeout_seconds": 10}),
        auth_transport=provider.transport,
    )
    fastapi_app = app.app.app
    async with (
        fastapi_app.router.lifespan_context(fastapi_app),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite/api/v1/") as client,
    ):

        async def request(method, path, subject=None, *, claims=None, **kwargs):
            headers = (
                {"Authorization": f"Bearer {provider.state.token(subject, extra=claims)}"} if subject else {}
            )
            return await client.request(method, path, headers=headers, **kwargs)

        yield request


@pytest.fixture
async def catalog(target):
    engine = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        yield engine
    finally:
        await engine.dispose()


async def test_onboarding_requires_signed_confirmed_institutional_identity(api, provider):
    assert (await api("POST", "me/onboarding")).status_code == 401
    assert (await api("POST", "me/onboarding", 101, claims={"aud": "another-service"})).status_code == 401
    now = int(time.time())
    assert (
        await api("POST", "me/onboarding", 101, claims={"iat": now - 600, "exp": now - 60})
    ).status_code == 401
    provider.state.emails[101] = ("fixture101@estin.dz.invalid", "2020-01-01T00:00:00+00:00")
    provider.state.emails[102] = ("fixture102@estin.dz", None)
    assert (await api("POST", "me/onboarding", 101)).status_code == 403
    assert (await api("POST", "me/onboarding", 102)).status_code == 403
    assert (await api("GET", "me/account", 103)).json()["availability"] == "unbound"
    bound = await api("POST", "me/onboarding", 103)
    assert bound.status_code == 200
    data = bound.json()
    assert data["availability"] == "active" and data["institutional_email_verified"]
    assert not data["student_verified"] and not data["active_membership"] and not data["management_available"]
    assert data["dues_satisfied"] is None and data["permissions"] == []
    assert data == (await api("POST", "me/onboarding", 103)).json()
    provider.state.emails[104] = ("FIXTURE103@ESTIN.DZ", "2020-01-01T00:00:00+00:00")
    assert (await api("POST", "me/onboarding", 104)).status_code == 403
    provider.state.emails[103] = ("other103@estin.dz", "2020-01-01T00:00:00+00:00")
    assert (await api("GET", "me/account", 103)).json()["availability"] == "unavailable"
    assert (await api("GET", "me/profile", 103)).status_code == 403


async def test_concurrent_onboarding_creates_one_person_and_audit(api, catalog):
    responses = await asyncio.gather(*(api("POST", "me/onboarding", 105) for _ in range(8)))
    assert all(response.status_code == 200 for response in responses)
    assert len({response.json()["person_id"] for response in responses}) == 1
    person = responses[0].json()["person_id"]
    async with catalog.connect() as conn:
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_identity.account_identity WHERE external_subject = :subject
        """),
                {"subject": str(fixture_id(105))},
            )
            == 1
        )
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event a JOIN ldc_shared.historical_actor h USING (historical_actor_id)
            WHERE a.action = 'identity.account.bound' AND h.person_id = CAST(:person AS uuid)
        """),
                {"person": person},
            )
            == 1
        )


async def test_profile_updates_are_private_and_revision_checked(api):
    for subject in (106, 107):
        assert (await api("POST", "me/onboarding", subject)).status_code == 200
    initial = (await api("GET", "me/profile", 106)).json()
    updated = await api(
        "PATCH",
        "me/profile",
        106,
        json={
            "expected_revision": initial["revision"],
            "preferred_name": "Fixture profile",
            "profile_contact": "Synthetic contact",
            "preferred_language_code": "ar",
        },
    )
    assert updated.status_code == 200
    assert updated.json()["revision"] == initial["revision"] + 1
    assert updated.json()["preferred_language_code"] == "ar"
    assert set(updated.json()) == {
        "preferred_name",
        "biography",
        "profile_contact",
        "preferred_language_code",
        "profile_image_ref",
        "revision",
    }
    assert (await api("GET", "me/profile", 107)).json() == initial
    verified_profile = (await api("GET", "me/profile", 2)).json()
    for field, value in (("academic_number", "123"), ("profile_image_ref", str(uuid4()))):
        unauthorized_change = await api(
            "PATCH", "me/profile", 2, json={"expected_revision": verified_profile["revision"], field: value}
        )
        assert unauthorized_change.status_code == 422
    assert (
        await api(
            "PATCH",
            "me/profile",
            107,
            json={
                "expected_revision": initial["revision"],
                "person_id": str(fixture_id(106)),
            },
        )
    ).status_code == 422
    assert (
        await api(
            "PATCH",
            "me/profile",
            106,
            json={
                "expected_revision": initial["revision"],
                "biography": "Stale",
            },
        )
    ).status_code == 409
    assert (
        await api(
            "PATCH",
            "me/profile",
            106,
            json={
                "expected_revision": updated.json()["revision"],
                "profile_contact": None,
            },
        )
    ).json()["profile_contact"] is None


@pytest.mark.parametrize(("subject", "availability"), [(3, "suspended"), (5, "revoked")])
async def test_unavailable_accounts_cannot_rebind_or_use_profile(api, subject, availability):
    view = (await api("POST", "me/onboarding", subject)).json()
    assert view["availability"] == availability
    assert view["person_id"] is None and view["permissions"] == []
    for path in ("me", "me/profile", "verification-requests", "verification-requests/review-queue"):
        assert (await api("GET", path, subject)).status_code == 403


async def test_eligibility_preserves_membership_and_scopes_authority(target):
    _, db = target
    for subject, person in ((2, 102), (4, 104), (6, 106), (5, 105)):
        identity = replace(verified(subject), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
        async with db.transaction() as conn:
            service = IdentityService(db, conn, identity, str(uuid4()))
            if subject == 5:
                with pytest.raises(ApiError) as error:
                    await service.eligibility(fixture_id(person))
                assert error.value.status == 403
                continue
            facts = await service.eligibility(
                fixture_id(person), permission=REVIEW_PERMISSION if subject == 4 else None
            )
            assert facts.evaluated_at.tzinfo and facts.student_verified
            assert facts.active_membership is (subject != 2)
            assert facts.annual_membership_id == (None if subject == 2 else fixture_id(1300 + subject))
            if subject == 6:
                assert facts.dues_satisfied is False
            with pytest.raises(ApiError) as wrong_owner:
                await service.eligibility(fixture_id(101))
            assert wrong_owner.value.status == 403


@pytest.mark.parametrize(("subject", "owner", "allowed"), [(2, 102, True), (2, 101, False), (5, 105, False)])
async def test_profile_image_parent_policy(target, subject, owner, allowed):
    _, db = target
    identity = replace(verified(subject, "aal1"), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    async with db.transaction() as conn:
        service = IdentityService(db, conn, identity, str(uuid4()))
        if allowed:
            assert await service.authorize_profile_image_parent(fixture_id(owner)) == fixture_id(owner)
        else:
            with pytest.raises(ApiError) as error:
                await service.authorize_profile_image_parent(fixture_id(owner))
            assert error.value.status == 403


async def submit(api, subject, identifier, key=None, **changes):
    return await api(
        "POST",
        "verification-requests",
        subject,
        json={
            "idempotency_key": key or str(uuid4()),
            "submitted_identifier": identifier,
            "evidence_description": "Synthetic student evidence",
            **changes,
        },
    )


async def decide(api, case, *, reviewer=4, finding="verified", key=None, claims=None):
    return await api(
        "POST",
        f"verification-requests/{case}/decisions",
        reviewer,
        claims=claims,
        json={
            "idempotency_key": key or str(uuid4()),
            "finding": finding,
            "finding_basis": "Synthetic board justification",
        },
    )


async def test_independent_verification_review_and_identifier_collision(api, catalog):
    for person in (108, 109):
        assert (await api("POST", "me/onboarding", person)).status_code == 200
    options = await api("GET", "verification-requests/options?language=fr", 108)
    assert "Filière de test" in {program["label"] for program in options.json()["programs"]}
    assert (await submit(api, 108, "009008", program_id=str(uuid4()))).status_code == 422
    key = str(uuid4())
    requests = await asyncio.gather(submit(api, 108, "009008", key), submit(api, 108, "009008", key))
    assert all(response.status_code == 200 for response in requests)
    first = requests[0].json()
    assert (
        first == requests[1].json()
        and first["status"] == "pending"
        and first["submitted_identifier"] == "009008"
    )
    assert (await submit(api, 108, "9008")).status_code == 409
    changed = await submit(api, 108, "9008", key)
    assert changed.status_code == 409 and changed.json()["error"]["code"] == "operation_conflict"
    second = (await submit(api, 109, "009008", key)).json()
    assert first["revision"] == second["revision"] == 1
    assert first["id"] != second["id"]
    assert {item["id"] for item in (await api("GET", "verification-requests", 109)).json()["items"]} == {
        second["id"]
    }
    assert (await api("GET", "verification-requests/review-queue", 108)).status_code == 403
    assert (await decide(api, first["id"], reviewer=108)).status_code == 403
    assert (await decide(api, first["id"], claims={"aal": "aal1"})).status_code == 403
    low = (await api("GET", "me/account", 4, claims={"aal": "aal1"})).json()
    assert low["review_mfa_required"] and not low["management_available"]
    queue = (await api("GET", "verification-requests/review-queue", 4)).json()
    assert {first["id"], second["id"]}.issubset({item["id"] for item in queue["items"]})

    decision_keys = [str(uuid4()), str(uuid4())]
    outcomes = await asyncio.gather(
        *(
            decide(api, case["id"], key=key)
            for case, key in zip(
                (first, second),
                decision_keys,
                strict=True,
            )
        )
    )
    assert sorted(response.status_code for response in outcomes) == [200, 409]
    winner_index = next(index for index, response in enumerate(outcomes) if response.status_code == 200)
    winner, loser = (first, second) if winner_index == 0 else (second, first)
    winner_subject = (108, 109)[winner_index]
    loser_subject = (109, 108)[winner_index]
    approved = outcomes[winner_index].json()
    assert approved["reviewer_ref"] == str(fixture_id(404)) and approved["status"] == "verified"
    assert approved["revision"] == 2 and approved["decision_id"]
    assert (await decide(api, winner["id"], key=decision_keys[winner_index])).json() == approved
    conflict = outcomes[1 - winner_index]
    assert conflict.json()["error"]["code"] == "identifier_conflict"
    rejected = await decide(api, loser["id"], finding="rejected")
    assert rejected.status_code == 200
    history = (await api("GET", "verification-requests", loser_subject)).json()["items"][0]
    assert history["status"] == "rejected" and history["finding_basis"] == "Synthetic board justification"
    assert "reviewer_ref" not in history
    assert (await submit(api, loser_subject, "009009")).status_code == 200

    status = (await api("GET", "me/account", winner_subject)).json()
    assert status["student_verified"] and not status["club_identity"] and not status["active_membership"]
    assert (await api("GET", "me", winner_subject)).json()["student_verified"]
    async with catalog.connect() as conn:
        payload = await conn.scalar(
            text("""
            SELECT protected_payload FROM ldc_ops.transactional_outbox WHERE producer_module = 'identity'
              AND event_kind = 'student_verification.decided' AND effect_ref = :decision
        """),
            {"decision": approved["decision_id"]},
        )
        event = DomainEventV1.model_validate_json(payload)
        assert event.kind == EventName.STUDENT_VERIFICATION_DECIDED and str(event.resource_id) == winner["id"]
        assert str(event.effect_id) == approved["decision_id"]
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_ops.idempotency_record WHERE operation_scope = 'identity.verification.submit.v1'
              AND request_key = :key
        """),
                {"key": key},
            )
            == 2
        )
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_identity.academic_identifier_assignment
            WHERE comparison_value='009008' AND valid_until IS NULL
        """)
            )
            == 1
        )
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event a
            WHERE a.action = 'identity.verification.verified'
              AND (a.subject_description::jsonb ->> 'id') = :case
              AND a.historical_actor_id = CAST(:actor AS uuid)
        """),
                {"case": winner["id"], "actor": str(fixture_id(404))},
            )
            == 1
        )


async def test_verified_identifier_correction_history_and_self_review_denial(api):
    bound = (await api("POST", "me/onboarding", 110)).json()
    initial = (await submit(api, 110, "00110")).json()
    assert (await decide(api, initial["id"])).status_code == 200
    rejected = (await submit(api, 110, "00111")).json()
    assert rejected["purpose"] == "identifier_correction"
    assert (await decide(api, rejected["id"], finding="rejected")).status_code == 200
    assert (await api("GET", "me/account", 110)).json()["student_verified"]

    correction = (await submit(api, 110, "00112")).json()
    assert (await decide(api, correction["id"])).status_code == 200
    page = (await api("GET", "me/student-identifiers?limit=1", 110)).json()
    current = page["items"][0]
    older = (
        await api(
            "GET",
            "me/student-identifiers",
            110,
            params={
                "before": page["next_before"],
                "before_id": page["next_id"],
            },
        )
    ).json()["items"][0]
    assert current["identifier"] == "00112" and current["valid_until"] is None
    assert older["identifier"] == "00110" and older["valid_until"] == current["valid_from"]
    after = (await api("GET", "me/account", 110)).json()
    assert after["student_verified"] and after["person_id"] == bound["person_id"]

    other = (await api("POST", "me/onboarding", 113)).json()
    reuse = (await submit(api, 113, "00110")).json()
    assert (await decide(api, reuse["id"])).status_code == 200
    reused = (await api("GET", "me/student-identifiers", 113)).json()["items"][0]
    assert reused["identifier"] == "00110" and reused["id"] != older["id"]
    assert datetime.fromisoformat(reused["valid_from"]) >= datetime.fromisoformat(older["valid_until"])
    assert (
        (await api("GET", "me/account", 113)).json()["person_id"] == other["person_id"] != bound["person_id"]
    )
    assert (await api("GET", "me/student-identifiers", 110)).json()["items"] == [current, older]

    own = (await submit(api, 4, "41004")).json()
    assert own["purpose"] == "identifier_correction"
    assert (await decide(api, own["id"])).status_code == 403


async def test_withdrawal_and_retired_academic_editions_preserve_history(api, catalog):
    for subject in (114, 115):
        assert (await api("POST", "me/onboarding", subject)).status_code == 200
    program_id, level_id = (str(fixture_id(n)) for n in (1393, 1394))
    case = (await submit(api, 114, "00114", program_id=program_id, study_level_id=level_id)).json()
    assert case["revision"] == 1 and case["decision_id"] is None
    path = f"verification-requests/{case['id']}/withdrawals"
    assert (await api("POST", path, 115)).status_code == 404
    async with catalog.begin() as conn:
        await conn.execute(
            text("""
            UPDATE ldc_identity.academic_program_edition
            SET retired_on = (statement_timestamp() AT TIME ZONE 'Africa/Algiers')::date
        """)
        )
        await conn.execute(
            text("""
            UPDATE ldc_identity.study_level_edition
            SET retired_on = (statement_timestamp() AT TIME ZONE 'Africa/Algiers')::date
        """)
        )
    results = await asyncio.gather(api("POST", path, 114), api("POST", path, 114))
    assert all(result.status_code == 200 for result in results)
    withdrawn = results[0].json()
    assert withdrawn == results[1].json() and withdrawn["status"] == "withdrawn"
    assert withdrawn["withdrawn_at"] and withdrawn["revision"] == 2
    assert (await decide(api, case["id"])).status_code == 409
    assert (
        await submit(api, 114, "00114", program_id=program_id, study_level_id=level_id)
    ).status_code == 422
    assert (await submit(api, 114, "00114")).status_code == 200
    history = (await api("GET", "verification-requests", 114)).json()["items"]
    assert history[1] == withdrawn
    assert history[1]["program_label"] == "Earlier synthetic program"
    assert history[1]["study_level_label"] == "Earlier synthetic study level"


async def test_audit_failure_rolls_back_binding_and_profile(target, api):
    _, db = target
    identity = replace(verified(111), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    with pytest.raises(ApiError) as error:
        async with db.transaction() as conn:
            await conn.execute(text("SELECT set_config('ldc_test.fail_identity_audit','on',true)"))
            await IdentityService(db, conn, identity, str(uuid4())).current(bind=True)
    assert error.value.status == 503
    assert (await api("GET", "me/account", 111)).json()["availability"] == "unbound"
    assert (await api("POST", "me/onboarding", 111)).status_code == 200
    with pytest.raises(ApiError) as error:
        async with db.transaction() as conn:
            await conn.execute(text("SELECT set_config('ldc_test.fail_identity_audit','on',true)"))
            await IdentityService(db, conn, identity, str(uuid4())).command(
                "update_profile",
                {
                    "preferred_name": "Must roll back",
                    "expected_revision": 1,
                },
            )
    assert error.value.status == 503
    profile = (await api("GET", "me/profile", 111)).json()
    assert profile["preferred_name"] is None and profile["revision"] == 1


@pytest.mark.parametrize(("cause", "subject"), [("audit", 112), ("outbox", 116)])
async def test_decision_failure_leaves_request_pending(target, api, catalog, cause, subject):
    _, db = target
    reviewer = replace(verified(4), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    assert (await api("POST", "me/onboarding", subject)).status_code == 200
    case = (await submit(api, subject, f"77700{subject}")).json()
    with pytest.raises(ApiError) as error:
        async with db.transaction() as conn:
            await conn.execute(
                text("SELECT set_config(:setting,'on',true)"), {"setting": f"ldc_test.fail_identity_{cause}"}
            )
            await IdentityService(db, conn, reviewer, str(uuid4())).command(
                "decide",
                {
                    "case_id": case["id"],
                    "idempotency_key": str(uuid4()),
                    "finding": "verified",
                    "finding_basis": "Synthetic justification that must roll back",
                },
            )
    assert error.value.status == 503
    assert (await api("GET", "verification-requests", subject)).json()["items"][0]["status"] == "pending"
    assert (await api("GET", "me/student-identifiers", subject)).json()["items"] == []
    async with catalog.connect() as conn:
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event WHERE action = 'identity.verification.verified'
              AND (subject_description::jsonb ->> 'id') = :case
        """),
                {"case": case["id"]},
            )
            == 0
        )


async def test_signup_hook_scope_and_signed_operation_proof(target, catalog):
    _, db = target
    async with catalog.connect() as conn:
        value = await conn.execute(
            text("""
            SELECT
              ldc_identity_api.before_user_created('{"user":{"email":"fixture@ESTIN.DZ","app_metadata":{"provider":"email"}}}'),
              ldc_identity_api.before_user_created('{"user":{"email":"fixture@estin.dz.evil","app_metadata":{"provider":"email"}}}'),
              ldc_identity_api.before_user_created('{"user":{"email":"fixture@estin.dz","app_metadata":{"provider":"oauth"}}}'),
              ldc_identity_api.before_user_created('{}'),
              has_function_privilege('supabase_auth_admin','ldc_identity_api.before_user_created(jsonb)','EXECUTE'),
              has_function_privilege('authenticated','ldc_identity_api.before_user_created(jsonb)','EXECUTE'),
              has_function_privilege('ldc_worker_runtime','ldc_identity_api.command(jsonb,text,jsonb,uuid)','EXECUTE'),
              has_function_privilege('ldc_app_runtime','ldc_service.write_audit(uuid,text,text,uuid,uuid,text,text)','EXECUTE'),
              has_function_privilege('ldc_app_runtime','ldc_service.complete_identity_request(text,uuid,uuid,jsonb,uuid)','EXECUTE'),
              has_function_privilege('ldc_app_runtime','ldc_service.record_verification_decision(uuid,uuid,timestamptz,uuid)','EXECUTE')
        """)
        )
        good, domain, wrong_provider, missing, *acl = value.one()
        assert good == {} and all(
            result["error"]["http_code"] == 403 for result in (domain, wrong_provider, missing)
        )
        assert acl == [True, False, False, False, False, False]

    identity = replace(verified(4, "aal1"), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))
    sql = text("""
        SELECT ldc_identity_api.command(CAST(:param AS jsonb), :operation, jsonb_build_object('limit', 1),
                                        CAST(:correlation AS uuid))
    """)
    async with db.transaction() as conn:
        proof = await db.actor_parameters(conn, identity, operation="review_queue")
        status_params = {"param": json.dumps(proof), "operation": "review_queue", "correlation": str(uuid4())}
        assert (await conn.scalar(sql, status_params))["error"] == "forbidden"
        assert (await conn.scalar(sql, status_params | {"param": json.dumps(proof | {"aal": "aal2"})}))[
            "error"
        ] == "forbidden"
        assert (await conn.scalar(sql, status_params | {"operation": "status"}))["error"] == "forbidden"
    async with db.transaction() as conn:
        assert (await conn.scalar(sql, status_params))["error"] == "forbidden"
