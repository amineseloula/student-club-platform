"""Exercise restricted accounts and shared S03 cases through signed HTTP commands."""

import asyncio
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from conftest import fixture_id
from sqlalchemy import text

from app.shared.events import DomainEventV1

pytestmark = pytest.mark.postgres
OPERATOR = 321
REVIEWER = 320
PRESIDENT = 4
OWN = "me/privacy-requests"
STAFF = "privacy-requests"


def account_id(subject):
    return fixture_id(200 + subject if subject < 10 else 5000 + subject)


def account_path(subject):
    return f"accounts/{account_id(subject)}/lifecycle"


def command(**fields):
    return {"idempotency_key": str(uuid4()), **fields}


def change(standing, previous=None, **fields):
    return command(
        standing=standing, expected_transition_id=previous, reason="Synthetic account review", **fields
    )


async def ok(reply):
    assert reply.status_code == 200, reply.text
    return reply.json()


async def transition(api, subject, body, actor=OPERATOR, **kwargs):
    return await api("POST", f"{account_path(subject)}/transitions", actor, json=body, **kwargs)


async def execute(catalog, statement, **values):
    async with catalog.begin() as conn:
        await conn.execute(text(statement), values)


async def current_transition(api, subject):
    return (await ok(await api("GET", account_path(subject), OPERATOR)))["last_transition_id"]


async def test_lifecycle_transition_is_scoped_serialized_attributed_and_replayable(api):
    subject = 318
    for actor, claims, status in (
        (None, None, 401),
        (subject, None, 403),
        (REVIEWER, None, 403),
        (OPERATOR, {"aal": "aal1"}, 403),
    ):
        denied = await transition(api, subject, change("suspended"), actor, claims=claims)
        assert denied.status_code == status, denied.text
    assert (await transition(api, OPERATOR, change("suspended"))).status_code == 403
    assert (await transition(api, subject, change("active"))).status_code == 409
    assert (await api("GET", account_path(subject), REVIEWER)).status_code == 403

    first = change("suspended")
    replies = await asyncio.gather(*(transition(api, subject, first) for _ in range(3)))
    suspended = await ok(replies[0])
    assert await ok(replies[1]) == suspended
    assert await ok(replies[2]) == suspended
    assert suspended["previous_standing"] == "active" and suspended["new_standing"] == "suspended"
    assert suspended["actor_ref"] and suspended["decided_at"]
    assert (await transition(api, subject, first | {"reason": "Changed"})).status_code == 409

    replies = await asyncio.gather(
        *(transition(api, subject, change("active", suspended["id"])) for _ in range(3))
    )
    assert sorted(reply.status_code for reply in replies) == [200, 409, 409]
    activated = next(reply.json() for reply in replies if reply.status_code == 200)
    assert (await transition(api, subject, change("suspended"))).status_code == 409
    assert await ok(await transition(api, subject, first)) == suspended
    page = await ok(await api("GET", f"{account_path(subject)}/transitions", OPERATOR, params={"limit": 1}))
    assert page["items"] == [activated]
    next_page = await ok(
        await api(
            "GET",
            f"{account_path(subject)}/transitions",
            OPERATOR,
            params={"before": page["next_before"], "before_id": page["next_id"]},
        )
    )
    assert next_page["items"] == [suspended]


async def test_lifecycle_older_session_loses_profile_membership_governance_and_finance(
    api, provider, monkeypatch
):
    original_token = provider.state.token
    issued_token = original_token(1)

    def stable_session(subject, **kwargs):
        return issued_token if subject == 1 else original_token(subject, **kwargs)

    monkeypatch.setattr(provider.state, "token", stable_session)
    protected = (
        "me",
        "me/profile",
        "verification-requests/options",
        "verification-requests",
        "me/membership",
        "membership-requests",
        "governance/roles",
        "finance/budgets",
        "me/financial-obligations",
    )
    for path in protected:
        assert (await api("GET", path, 1)).status_code == 200, path
    membership = await ok(await api("GET", "me/membership", 1))
    finance = await ok(await api("GET", "me/financial-obligations", 1))
    suspended = await ok(await transition(api, 1, change("suspended", await current_transition(api, 1))))
    try:
        visible = await ok(await api("GET", "me/account", 1))
        assert (
            visible["availability"] == "suspended"
            and visible["person_id"] is None
            and not visible["permissions"]
        )
        for path in protected:
            assert (await api("GET", path, 1)).status_code == 403, path
        assert (
            await api("PATCH", "me/profile", 1, json={"expected_revision": 1, "biography": "Synthetic"})
        ).status_code == 403
        assert (await api("POST", OWN, 1, json=command(scope="account"))).status_code == 403
    finally:
        await ok(await transition(api, 1, change("active", suspended["id"])))
    assert (await ok(await api("GET", "me/membership", 1)))["identity"] == membership["identity"]
    assert await ok(await api("GET", "me/financial-obligations", 1)) == finance


async def test_lifecycle_revocation_and_historical_mailbox_reservation(api, provider, monkeypatch):
    subject = 319
    token = provider.state.token
    issued = token(subject)
    monkeypatch.setattr(provider.state, "token", lambda n, **kw: issued if n == subject else token(n, **kw))
    original = await ok(await api("GET", "me/account", subject))
    provider.state.emails[subject] = ("renamed@estin.dz", "2020-01-01T00:00:00+00:00")
    assert (await ok(await api("POST", "me/onboarding", subject)))["availability"] == "unavailable"
    assert (await api("GET", "me/profile", subject)).status_code == 403
    del provider.state.emails[subject]
    assert (await ok(await api("GET", "me/account", subject)))["person_id"] == original["person_id"]

    suspended = await ok(await transition(api, subject, change("suspended")))
    revoked = await ok(await transition(api, subject, change("revoked", suspended["id"])))
    assert revoked["previous_standing"] == "suspended" and revoked["new_standing"] == "revoked"
    assert (await ok(await api("GET", "me/account", subject)))["availability"] == "revoked"
    assert (await api("GET", "me/profile", subject)).status_code == 403
    assert (await transition(api, subject, change("active", revoked["id"]))).status_code == 409
    for other, address in (
        (811, "FIXTURE319@ESTIN.DZ"),
        (812, "fixture5@estin.dz"),
        (813, "fixture1@estin.dz"),
    ):
        provider.state.emails[other] = (address, "2020-01-01T00:00:00+00:00")
        assert (await api("POST", "me/onboarding", other)).status_code == 403
        assert (await ok(await api("GET", "me/account", other)))["availability"] == "unbound"


async def create_succession(api):
    start = datetime.now(UTC) + timedelta(minutes=4)
    dates = {
        "starts_at": start.isoformat(),
        "ends_at": (start + timedelta(days=2)).isoformat(),
        "offer_expires": (start + timedelta(minutes=3)).isoformat(),
    }
    offer = await ok(
        await api(
            "POST",
            "succession-requests",
            PRESIDENT,
            json=command(nominee_person_id=str(fixture_id(106)), reason="Synthetic offer", **dates),
        )
    )
    path = f"succession-requests/{offer['id']}"
    await ok(await api("POST", f"{path}/responses", 6, json=command(response="accept", **dates)))
    return path


async def test_lifecycle_account_loss_closes_succession_and_prevents_presidential_restoration(api, catalog):
    offer = await create_succession(api)
    suspended = await ok(await transition(api, 6, change("suspended", await current_transition(api, 6))))
    try:
        assert (await ok(await api("GET", offer, PRESIDENT)))["status"] == "invalidated"
    finally:
        await ok(await transition(api, 6, change("active", suspended["id"])))
    assert (await ok(await api("GET", offer, 6)))["status"] == "invalidated"

    offer = await create_succession(api)
    try:
        suspended = await ok(
            await transition(api, PRESIDENT, change("suspended", await current_transition(api, PRESIDENT)))
        )
        assert (await ok(await api("GET", offer, 6)))["status"] == "invalidated"
        assert await ok(await api("GET", "leadership")) == []
        assert (await api("GET", "finance/statements", PRESIDENT)).status_code == 403
        assert (await api("GET", "finance/budgets", 1)).status_code == 403
        await ok(await transition(api, PRESIDENT, change("active", suspended["id"])))
        assert (await ok(await api("GET", "me/account", PRESIDENT)))["availability"] == "active"
        assert await ok(await api("GET", "leadership")) == []
        assert (await api("GET", "finance/statements", PRESIDENT)).status_code == 403
        assert (await api("GET", "finance/budgets", 1)).status_code == 403
        assert (await ok(await api("GET", offer, PRESIDENT)))["status"] == "invalidated"
        async with catalog.connect() as conn:
            assert await conn.scalar(
                text("""
                SELECT EXISTS (SELECT 1 FROM ldc_identity.mandate_authority_event
                    WHERE mandate_id = :mandate AND action = 'suspended')
            """),
                {"mandate": fixture_id(1804)},
            )
    finally:
        await execute(catalog, "SELECT lifecycle_test.restore_presidency()")


async def test_privacy_concurrent_intake_owner_isolation_review_and_withdrawal(api):
    subject = 307
    responses = await asyncio.gather(
        *(api("POST", OWN, subject, json=command(scope="account")) for _ in range(3))
    )
    assert sorted(reply.status_code for reply in responses) == [200, 409, 409]
    request = next(reply.json() for reply in responses if reply.status_code == 200)
    case = f"{OWN}/{request['id']}"
    staff_case = f"{STAFF}/{request['id']}"
    assert request["status"] == "pending"
    assert (await api("GET", case, 308)).status_code == 404
    assert (await ok(await api("GET", OWN, 308)))["items"] == []
    assert (await api("GET", staff_case, OPERATOR)).status_code == 403
    assert (await api("GET", staff_case, REVIEWER, claims={"aal": "aal1"})).status_code == 403
    staff = await ok(await api("GET", staff_case, REVIEWER))
    assert staff["requester_ref"] and staff["account_id"] == str(account_id(subject))
    assert "requester_ref" not in await ok(await api("GET", case, subject))
    withdrawal = command(reason="Synthetic owner withdrew before review")
    assert (await api("POST", f"{case}/withdrawals", 308, json=withdrawal)).status_code == 404
    withdrawn = await ok(await api("POST", f"{case}/withdrawals", subject, json=withdrawal))
    assert withdrawn["status"] == "withdrawn" and withdrawn["closed_at"]
    assert await ok(await api("POST", f"{case}/withdrawals", subject, json=withdrawal)) == withdrawn
    assert (
        await api(
            "POST", f"{staff_case}/decisions", REVIEWER, json=command(outcome="approve", reason="Synthetic")
        )
    ).status_code == 409

    submission = command(scope="account")
    subsequent = await ok(await api("POST", OWN, subject, json=submission))
    assert await ok(await api("POST", OWN, subject, json=submission)) == subsequent
    rejected = await ok(
        await api(
            "POST",
            f"{STAFF}/{subsequent['id']}/decisions",
            REVIEWER,
            json=command(outcome="reject", reason="Synthetic denial"),
        )
    )
    assert rejected["status"] == "rejected" and rejected["requester_ref"] != rejected["resolver_ref"]
    page = await ok(await api("GET", OWN, subject, params={"limit": 1}))
    assert [item["id"] for item in page["items"]] == [subsequent["id"]]
    older = await ok(
        await api("GET", OWN, subject, params={"before": page["next_before"], "before_id": page["next_id"]})
    )
    assert older["items"] == [withdrawn]


async def test_privacy_review_cannot_decide_own_case_or_execute_disposition(api, catalog):
    own = await ok(await api("POST", OWN, REVIEWER, json=command(scope="account")))
    assert (
        await api(
            "POST",
            f"{STAFF}/{own['id']}/decisions",
            REVIEWER,
            json=command(outcome="approve", reason="Synthetic"),
        )
    ).status_code == 403
    await ok(
        await api("POST", f"{OWN}/{own['id']}/withdrawals", REVIEWER, json=command(reason="Fixture cleanup"))
    )

    # Create a real term and assessment for a dedicated synthetic subject, then assign existing Finance scope.
    subject = 317
    application = command(
        year_id=str(fixture_id(904)),
        kind="initial",
        program_id=str(fixture_id(902)),
        study_level_id=str(fixture_id(903)),
        policy_edition_id=str(fixture_id(3500)),
        terms_version="synthetic-v1",
        accept_terms=True,
        academic_statement="Synthetic evidence",
    )
    submitted = await ok(await api("POST", "membership-requests", subject, json=application))
    await ok(
        await api(
            "POST",
            f"membership-requests/{submitted['id']}/decisions",
            PRESIDENT,
            json=command(outcome="approved", reason="Synthetic board approval"),
        )
    )
    grant = await ok(
        await api(
            "POST",
            "role-grants",
            PRESIDENT,
            json=command(
                person_id=str(fixture_id(4000 + subject)),
                role_id="synthetic_finance",
                reason="Synthetic finance history",
            ),
        )
    )
    assert (await api("GET", "finance/budgets", subject)).status_code == 200
    standing = await ok(await api("GET", "me/membership", subject))
    obligations = (await ok(await api("GET", "me/financial-obligations", subject)))["items"]
    assert standing["current_term_id"] and len(obligations) == 1

    request = await ok(await api("POST", OWN, subject, json=command(scope="account")))
    decision = command(outcome="approve", reason="Synthetic reviewed intake")
    endpoint = f"{STAFF}/{request['id']}/decisions"
    assert (await api("POST", endpoint, OPERATOR, json=decision)).status_code == 403
    assert (await api("POST", endpoint, REVIEWER, claims={"aal": "aal1"}, json=decision)).status_code == 403
    approved = await ok(await api("POST", endpoint, REVIEWER, json=decision))
    assert await ok(await api("POST", endpoint, REVIEWER, json=decision)) == approved
    assert (
        approved["status"] == "policy_blocked"
        and approved["disposition_blocked"]
        and approved["closed_at"] is None
    )
    assert (
        approved["requester_ref"] != approved["resolver_ref"]
        and approved["resolution_reason"] == decision["reason"]
    )
    assert (await ok(await api("GET", "me/account", subject)))["availability"] == "active"
    assert (await api("POST", OWN, subject, json=command(scope="account"))).status_code == 409
    assert (
        await api("POST", f"{OWN}/{request['id']}/withdrawals", subject, json=command(reason="Late"))
    ).status_code == 409
    assert (
        await api("POST", f"{STAFF}/{request['id']}/dispositions", REVIEWER, json=command())
    ).status_code == 404

    revoked = await ok(await transition(api, subject, change("revoked")))
    assert (await api("GET", "finance/budgets", subject)).status_code == 403
    assert (await api("GET", f"{OWN}/{request['id']}", subject)).status_code == 403
    assert await ok(await api("GET", f"{STAFF}/{request['id']}", REVIEWER)) == approved
    assert (await api("GET", f"finance/obligations/{obligations[0]['id']}", 1)).status_code == 200
    assert grant["id"] in {
        item["id"]
        for item in (
            await ok(
                await api(
                    "GET", "role-grants", PRESIDENT, params={"person_id": str(fixture_id(4000 + subject))}
                )
            )
        )["items"]
    }
    async with catalog.connect() as conn:
        checks = (
            await conn.execute(
                text("""
            SELECT EXISTS (SELECT 1 FROM ldc_identity.annual_membership WHERE annual_membership_id = :term),
                   EXISTS (SELECT 1 FROM ldc_shared.audit_event WHERE action = 'identity.account.revoked'
                       AND subject_description::jsonb->>'id' = :event),
                   (SELECT count(*) FROM ldc_shared.privacy_disposition WHERE privacy_request_id = :request),
                   (SELECT count(*) FROM ldc_shared.retention_hold)
        """),
                {"term": standing["current_term_id"], "event": revoked["id"], "request": request["id"]},
            )
        ).one()
    assert tuple(checks) == (True, True, 0, 0)


@pytest.mark.parametrize("stage", ["audit", "outbox"])
async def test_lifecycle_audit_or_outbox_failure_rolls_back_account_and_privacy_commands(api, catalog, stage):
    subject = 306
    previous = await current_transition(api, subject)
    previous_cases = await ok(await api("GET", OWN, subject))
    body = change("suspended", previous)
    privacy = command(scope="account")
    await execute(catalog, "INSERT INTO lifecycle_test.fault VALUES (:stage)", stage=stage)
    try:
        assert (await transition(api, subject, body)).status_code == 503
        assert (await api("POST", OWN, subject, json=privacy)).status_code == 503
        assert (await ok(await api("GET", "me/account", subject)))["availability"] == "active"
        assert await ok(await api("GET", OWN, subject)) == previous_cases
        assert await current_transition(api, subject) == previous
        async with catalog.connect() as conn:
            assert (
                await conn.scalar(
                    text("""
                SELECT count(*) FROM ldc_ops.idempotency_record WHERE request_key IN (:account_key, :case_key)
            """),
                    {"account_key": body["idempotency_key"], "case_key": privacy["idempotency_key"]},
                )
                == 0
            )
    finally:
        await execute(catalog, "DELETE FROM lifecycle_test.fault WHERE stage = :stage", stage=stage)

    suspended = await ok(await transition(api, subject, body))
    await ok(await transition(api, subject, change("active", suspended["id"])))
    request = await ok(await api("POST", OWN, subject, json=privacy))
    await ok(
        await api(
            "POST", f"{OWN}/{request['id']}/withdrawals", subject, json=command(reason="Fixture cleanup")
        )
    )


async def test_lifecycle_activation_acl_and_reference_only_events(api, catalog):
    async with catalog.connect() as conn:
        assert not await conn.scalar(
            text("""
            SELECT has_column_privilege('ldc_app_runtime', 'ldc_identity.account_identity', 'access_standing', 'UPDATE')
              OR has_table_privilege('ldc_app_runtime', 'ldc_shared.privacy_request', 'INSERT')
              OR has_table_privilege('ldc_identity_owner', 'ldc_shared.privacy_disposition', 'INSERT')
              OR has_table_privilege('ldc_identity_owner', 'ldc_shared.retention_hold', 'INSERT')
              OR has_table_privilege('ldc_app_runtime', 'ldc_identity_api.account_lifecycle_fixture_activation', 'INSERT')
              OR has_function_privilege('ldc_app_runtime', 'ldc_identity_api.account_lifecycle_fixture_enabled(text)', 'EXECUTE')
              OR has_function_privilege('authenticated', 'ldc_identity_api.lifecycle_command(jsonb,text,jsonb,uuid)', 'EXECUTE')
              OR has_function_privilege('ldc_app_runtime', 'ldc_identity_api.change_account_standing(uuid,text,jsonb,uuid)', 'EXECUTE')
        """)
        )
    case = await ok(await api("POST", OWN, 305, json=command(scope="account")))
    async with catalog.connect() as conn:
        payload = await conn.scalar(
            text("""
            SELECT protected_payload FROM ldc_ops.transactional_outbox WHERE event_kind = 'privacy_request.submitted'
                AND protected_payload::jsonb->>'resource_id' = :case
        """),
            {"case": case["id"]},
        )
    event = DomainEventV1.model_validate_json(payload)
    assert str(event.resource_id) == case["id"]
    operator = await ok(await api("GET", "me/account", OPERATOR))
    assert any(grant["permission"] == "account.lifecycle.manage" for grant in operator["permissions"])

    await execute(
        catalog,
        """
        UPDATE ldc_identity_api.account_lifecycle_fixture_activation
        SET server_started_at = pg_postmaster_start_time() - interval '1 day'
    """,
    )
    try:
        assert (await api("GET", OWN, 305)).status_code == 503
        assert (await transition(api, 305, change("suspended"))).status_code == 503
        assert (await ok(await api("GET", "me/account", 305)))["availability"] == "active"
        inert = await ok(await api("GET", "me/account", OPERATOR))
        assert not any(grant["scope"] == "account_lifecycle" for grant in inert["permissions"])
        assert (await api("GET", "finance/budgets", 1)).status_code == 200
    finally:
        await execute(
            catalog,
            """
            UPDATE ldc_identity_api.account_lifecycle_fixture_activation SET server_started_at = pg_postmaster_start_time()
        """,
        )
        await ok(
            await api("POST", f"{OWN}/{case['id']}/withdrawals", 305, json=command(reason="Fixture cleanup"))
        )
