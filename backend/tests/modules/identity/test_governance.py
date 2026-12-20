"""Use the HTTP contract, signed runtime roles, and the real Package E command interface."""

import asyncio
from contextlib import asynccontextmanager
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from conftest import fixture_id
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError

pytestmark = pytest.mark.postgres
GRANTS = "role-grants"
SUCCESSION = "succession-requests"
PRESIDENT = 4
EVENTS = {"permission": "events.manage", "operation": "manage", "scope": "event_administration"}
FINANCE = {"permission": "finance.budget", "operation": "manage", "scope": "budget"}
FINANCE_READ = {"permission": "finance.read", "operation": "read", "scope": "finance_report"}
BASELINE_EDITOR = {"permission": "content.read", "operation": "read", "scope": "content"}


def command(**fields):
    return {"idempotency_key": str(uuid4()), **fields}


def grant(subject=6, role="synthetic_events", **fields):
    return command(
        person_id=str(fixture_id(100 + subject)), role_id=role, reason="Synthetic appointment", **fields
    )


def offer_dates(delay=10, duration=30):
    start = datetime.now(UTC) + timedelta(seconds=delay)
    return {
        "starts_at": start.isoformat(),
        "ends_at": (start + timedelta(days=3)).isoformat(),
        "offer_expires": (start + timedelta(seconds=duration)).isoformat(),
    }


def nomination(dates, subject=6):
    return command(nominee_person_id=str(fixture_id(100 + subject)), reason="Synthetic nominee", **dates)


async def ok(reply):
    assert reply.status_code == 200, reply.text
    return reply.json()


async def permissions(api, subject, **kwargs):
    return (await ok(await api("GET", "me/account", subject, **kwargs)))["permissions"]


async def execute(catalog, sql, **parameters):
    async with catalog.begin() as conn:
        await conn.execute(text(sql), parameters)


@pytest.fixture(params=["stale", "absent", "membership_stale"])
def deactivate_governance(catalog, request):
    @asynccontextmanager
    async def deactivate():
        if request.param == "absent":
            await execute(catalog, "DELETE FROM ldc_identity_api.governance_fixture_activation")
            try:
                yield
            finally:
                await execute(
                    catalog,
                    """
                    INSERT INTO ldc_identity_api.governance_fixture_activation VALUES (pg_postmaster_start_time())
                """,
                )
            return

        update = {
            "stale": "UPDATE ldc_identity_api.governance_fixture_activation SET server_started_at = ",
            "membership_stale": "UPDATE ldc_identity_api.membership_fixture_activation SET server_started_at = ",
        }[request.param]
        await execute(catalog, update + "pg_postmaster_start_time() - interval '1 day'")
        try:
            yield
        finally:
            await execute(catalog, update + "pg_postmaster_start_time()")

    return deactivate


async def test_governance_activation_loss_denies_synthetic_role_in_finance(api, deactivate_governance):
    original = await permissions(api, 6)
    editor_treasurer = await permissions(api, 1)
    incumbent = await permissions(api, PRESIDENT)
    assert FINANCE not in original and FINANCE in editor_treasurer and BASELINE_EDITOR in editor_treasurer
    assert FINANCE_READ in incumbent
    assert (await api("GET", "finance/budgets", 6)).status_code == 403
    assigned = await ok(await api("POST", GRANTS, PRESIDENT, json=grant(6, "synthetic_activation_finance")))
    try:
        assert FINANCE in await permissions(api, 6)
        assert (await api("GET", "finance/budgets", 6)).status_code == 200
        async with deactivate_governance():
            assert (await api("GET", "governance/roles", PRESIDENT)).status_code == 503
            assert (await api("GET", "finance/budgets", 6)).status_code == 403
            assert await permissions(api, 6) == original
            assert await permissions(api, 1) == editor_treasurer
            assert await permissions(api, PRESIDENT) == incumbent
            assert (await api("GET", "finance/budgets", 1)).status_code == 200
            assert (await api("GET", "finance/statements", PRESIDENT)).status_code == 200
    finally:
        await ok(
            await api(
                "POST",
                f"{GRANTS}/{assigned['id']}/revocations",
                PRESIDENT,
                json=command(reason="Activation regression cleanup"),
            )
        )


async def test_governance_activation_loss_denies_synthetic_president_in_finance(
    api, catalog, deactivate_governance
):
    nominee = 6
    assert FINANCE_READ not in await permissions(api, nominee)
    assert (await api("GET", "finance/statements", nominee)).status_code == 403
    dates = offer_dates(delay=1.5)
    proposed = await ok(await api("POST", SUCCESSION, PRESIDENT, json=nomination(dates, nominee)))
    case = f"{SUCCESSION}/{proposed['id']}"
    accepted = await ok(
        await api("POST", f"{case}/responses", nominee, json=command(response="accept", **dates))
    )
    assert accepted["status"] == "accepted"
    remaining = (datetime.fromisoformat(dates["starts_at"]) - datetime.now(UTC)).total_seconds()
    await asyncio.sleep(max(0, remaining) + 0.05)
    await ok(await api("POST", f"{case}/handover-confirmations", nominee, json=command(**dates)))
    installed = await ok(await api("POST", f"{case}/installations", PRESIDENT, json=command(**dates)))
    try:
        assert installed["status"] == "installed"
        assert FINANCE_READ in await permissions(api, nominee)
        assert (await api("GET", "finance/statements", nominee)).status_code == 200
        before_editor = await permissions(api, 1)
        assert BASELINE_EDITOR in before_editor
        before_dues = await ok(await api("GET", "me", 1))
        before_finance = await ok(await api("GET", "me/financial-obligations", 1))
        assert before_finance["items"]
        async with deactivate_governance():
            assert (await api("GET", "finance/statements", nominee)).status_code == 403
            assert FINANCE_READ not in await permissions(api, nominee)
            assert FINANCE_READ not in await permissions(api, PRESIDENT)
            assert await permissions(api, 1) == before_editor
            assert await ok(await api("GET", "me", 1)) == before_dues
            assert await ok(await api("GET", "me/financial-obligations", 1)) == before_finance
    finally:
        await execute(catalog, "SELECT governance_test.reset_handover(:case)", case=proposed["id"])


async def test_governance_role_dating_scope_replay_and_immediate_finance_revocation(api):
    choices = await ok(await api("GET", "governance/roles", 6, claims={"aal": "aal1"}))
    assert next(r for r in choices if r["id"] == "synthetic_events")["permissions"] == [EVENTS]
    assert not next(r for r in choices if r["id"] == "president")["delegable"]
    definitions = await ok(await api("GET", "governance/permissions", 6))
    assert EVENTS | {"name": "Manage synthetic events"} in definitions
    body = grant()
    assigned = await ok(await api("POST", GRANTS, PRESIDENT, json=body))
    assert (await ok(await api("POST", GRANTS, PRESIDENT, json=body)))["id"] == assigned["id"]
    assert (await api("POST", GRANTS, PRESIDENT, json=body | {"reason": "Changed"})).status_code == 409
    assert (await api("POST", GRANTS, PRESIDENT, json=grant())).status_code == 409

    dated = await ok(
        await api(
            "POST",
            GRANTS,
            PRESIDENT,
            json=grant(
                1,
                "synthetic_finance",
                starts_at=(datetime.now(UTC) + timedelta(days=1)).isoformat(),
            ),
        )
    )
    assert dated["status"] == "scheduled"
    future_events = await ok(
        await api(
            "POST",
            GRANTS,
            PRESIDENT,
            json=grant(
                1,
                starts_at=(datetime.now(UTC) + timedelta(days=1)).isoformat(),
            ),
        )
    )
    assert future_events["status"] == "scheduled"
    assert EVENTS not in await permissions(api, 1)
    finance = await ok(await api("POST", GRANTS, PRESIDENT, json=grant(6, "synthetic_finance")))
    current_permissions = await permissions(api, 6)
    assert all(capability in current_permissions for capability in (EVENTS, FINANCE))
    assert FINANCE not in await permissions(api, 6, claims={"aal": "aal1"})
    assert (await api("GET", "finance/budgets", 6)).status_code == 200
    assert (await api("GET", "finance/statements", 6)).status_code == 403

    revoke = command(reason="Synthetic reassignment")
    endpoint = f"{GRANTS}/{finance['id']}/revocations"
    revoked = await ok(await api("POST", endpoint, PRESIDENT, json=revoke))
    assert revoked["status"] == "revoked" and revoked["revoked_by_ref"] == revoked["grantor_ref"]
    assert await ok(await api("POST", endpoint, PRESIDENT, json=revoke)) == revoked
    assert (await api("GET", "finance/budgets", 6)).status_code == 403
    own = await ok(await api("GET", "me/governance/role-grants", 6))
    assert finance["id"] in {g["id"] for g in own["items"]}
    filters = {"role_id": "synthetic_finance", "person_id": str(fixture_id(106))}
    audit = await ok(await api("GET", GRANTS, PRESIDENT, params=filters))
    assert [g["id"] for g in audit["items"]] == [finance["id"]]
    assert (await api("GET", GRANTS, 6)).status_code == 403
    await ok(
        await api(
            "POST", f"{GRANTS}/{assigned['id']}/revocations", PRESIDENT, json=command(reason="Test done")
        )
    )


@pytest.mark.parametrize(
    ("actor", "target_subject", "role", "claims"),
    [
        (6, 1, "synthetic_events", None),
        (4, 4, "synthetic_events", None),
        (4, 6, "president", None),
        (4, 6, "treasurer", None),
        (4, 2, "synthetic_events", None),
        (4, 3, "synthetic_events", None),
        (4, 5, "synthetic_events", None),
        (4, 7, "synthetic_events", None),
        (4, 8, "synthetic_events", None),
        (4, 6, "synthetic_events", {"aal": "aal1"}),
    ],
)
async def test_governance_rejects_unauthorized_assignments(api, actor, target_subject, role, claims):
    response = await api("POST", GRANTS, actor, claims=claims, json=grant(target_subject, role))
    assert response.status_code == 403, response.text


async def test_governance_expiration_public_privacy_and_database_activation(api, catalog):
    leaders = await ok(await api("GET", "leadership"))
    assert len(leaders) == 1 and leaders[0]["display_name"] == "Approved Fixture President"
    assert set(leaders[0]) == {"title", "display_name", "starts_at", "ends_at"}
    async with catalog.connect() as conn:
        assert not await conn.scalar(
            text("""
            SELECT has_table_privilege('ldc_app_runtime', 'ldc_identity.governance_delegable_role', 'INSERT')
                OR has_table_privilege('ldc_app_runtime', 'ldc_identity.leadership_publication', 'INSERT')
                OR has_table_privilege('ldc_app_runtime', 'ldc_identity_api.governance_fixture_activation', 'INSERT')
                OR has_function_privilege('ldc_app_runtime', 'ldc_identity_api.governance_fixture_enabled(text)', 'EXECUTE')
                OR has_function_privilege('ldc_app_runtime', 'ldc_identity_api.close_succession(uuid,uuid,uuid,text,text,timestamptz,uuid)', 'EXECUTE')
                OR has_function_privilege('authenticated', 'ldc_identity_api.governance_command(jsonb,text,jsonb,uuid)', 'EXECUTE')
        """)
        )
    body = grant(6, ends_at=(datetime.now(UTC) + timedelta(seconds=1.5)).isoformat())
    role = await ok(await api("POST", GRANTS, PRESIDENT, json=body))
    assert EVENTS in await permissions(api, 6)
    assert await ok(await api("GET", "leadership")) == leaders
    await asyncio.sleep(1.55)
    assert EVENTS not in await permissions(api, 6)
    role_entry = next(
        g
        for g in (await ok(await api("GET", "me/governance/role-grants", 6)))["items"]
        if g["id"] == role["id"]
    )
    assert role_entry["status"] == "expired"
    activation = "UPDATE ldc_identity_api.governance_fixture_activation SET server_started_at = {}"
    await execute(catalog, activation.format("pg_postmaster_start_time() - interval '1 day'"))
    try:
        assert await ok(await api("GET", "leadership")) == []
        assert (await api("GET", "governance/roles", PRESIDENT)).status_code == 503
        assert (await api("POST", GRANTS, PRESIDENT, json=grant())).status_code == 503
        assert FINANCE in await permissions(api, 1)
    finally:
        await execute(catalog, activation.format("pg_postmaster_start_time()"))


async def test_governance_rollback_on_outbox_failure(api, catalog):
    body = grant()
    await execute(catalog, "INSERT INTO governance_test.outbox_fault VALUES (true)")
    try:
        assert (await api("POST", GRANTS, PRESIDENT, json=body)).status_code == 503
        assert EVENTS not in await permissions(api, 6)
        async with catalog.connect() as conn:
            count = await conn.scalar(
                text("""
                SELECT count(*) FROM ldc_ops.idempotency_record WHERE request_key = :request_key
            """),
                {"request_key": body["idempotency_key"]},
            )
            assert count == 0
    finally:
        await execute(catalog, "DELETE FROM governance_test.outbox_fault")
    assigned = await ok(await api("POST", GRANTS, PRESIDENT, json=body))
    await ok(
        await api(
            "POST", f"{GRANTS}/{assigned['id']}/revocations", PRESIDENT, json=command(reason="Test done")
        )
    )


async def test_governance_succession_refusal_expiration_and_candidate_loss(api, catalog):
    dates = offer_dates()
    for subject in (2, 3, 4, 5, 7, 8):
        attempted = await api("POST", SUCCESSION, PRESIDENT, json=nomination(dates, subject))
        assert attempted.status_code == 403, attempted.text

    proposed = await ok(await api("POST", SUCCESSION, PRESIDENT, json=nomination(dates)))
    case = f"{SUCCESSION}/{proposed['id']}"
    assert (await api("GET", case, 1)).status_code == 404
    assert (
        await api("POST", f"{case}/responses", PRESIDENT, json=command(response="accept", **dates))
    ).status_code == 403
    refusal = command(response="decline", reason="Synthetic nominee declined")
    declined = await ok(await api("POST", f"{case}/responses", 6, json=refusal))
    assert declined["status"] == "declined" and declined["responded_at"]
    assert await ok(await api("POST", f"{case}/responses", 6, json=refusal)) == declined

    short = offer_dates(delay=0.7, duration=0.5)
    proposed = await ok(await api("POST", SUCCESSION, PRESIDENT, json=nomination(short)))
    case = f"{SUCCESSION}/{proposed['id']}"
    await asyncio.sleep(1.25)
    assert (await ok(await api("GET", case, 6)))["status"] == "expired"
    expired = await ok(await api("POST", f"{case}/status-checks", 6, json=command()))
    assert expired["status"] == "expired" and expired["outcome_at"] and not expired["incoming_mandate_id"]

    dates = offer_dates(delay=1.2)
    proposed = await ok(await api("POST", SUCCESSION, PRESIDENT, json=nomination(dates)))
    case = f"{SUCCESSION}/{proposed['id']}"
    assert (await ok(await api("POST", f"{case}/responses", 6, json=command(response="accept", **dates))))[
        "status"
    ] == "accepted"
    await execute(catalog, "SELECT governance_test.set_account(:subject, 'suspended')", subject=fixture_id(6))
    try:
        await asyncio.sleep(1.25)
        failed = await ok(await api("POST", f"{case}/installations", PRESIDENT, json=command(**dates)))
        assert failed["status"] == "invalidated" and failed["incoming_mandate_id"] is None
    finally:
        await execute(
            catalog, "SELECT governance_test.set_account(:subject, 'active')", subject=fixture_id(6)
        )


async def test_governance_handover_requires_two_current_actors_and_serializes_competing_offers(api, catalog):
    history = await ok(await api("GET", "governance/mandates", PRESIDENT))
    assert len(history["items"]) == 1 and history["items"][0]["status"] == "effective"
    with pytest.raises(DBAPIError) as overlap:
        await execute(catalog, "SELECT governance_test.overlap_presidency()")
    assert overlap.value.orig.sqlstate == "23P01"

    dates = offer_dates(delay=2)
    cases = {}
    for subject in (1, 6):
        proposal = await ok(await api("POST", SUCCESSION, PRESIDENT, json=nomination(dates, subject)))
        cases[subject] = f"{SUCCESSION}/{proposal['id']}"
        assert (
            await api(
                "POST",
                f"{cases[subject]}/responses",
                subject,
                json=command(
                    response="accept",
                    **(dates | {"ends_at": dates["offer_expires"]}),
                ),
            )
        ).status_code == 409
        acceptance = command(response="accept", **dates)
        accepted = await ok(await api("POST", f"{cases[subject]}/responses", subject, json=acceptance))
        assert accepted["status"] == "accepted" and accepted["incoming_mandate_id"] is None
        assert not any(p["permission"] == "roles.manage" for p in await permissions(api, subject))

    assert (
        await api("POST", f"{cases[6]}/handover-confirmations", 6, json=command(**dates))
    ).status_code == 409
    await asyncio.sleep(2.05)
    assert (
        await api("POST", f"{cases[6]}/installations", PRESIDENT, json=command(**dates))
    ).status_code == 409
    assert (
        await api(
            "POST", f"{cases[6]}/handover-confirmations", 6, claims={"aal": "aal1"}, json=command(**dates)
        )
    ).status_code == 403
    assert (
        await api("POST", f"{cases[6]}/handover-confirmations", PRESIDENT, json=command(**dates))
    ).status_code == 403
    for subject, case in cases.items():
        confirmed = await ok(
            await api("POST", f"{case}/handover-confirmations", subject, json=command(**dates))
        )
        assert confirmed["status"] == "accepted" and confirmed["confirmed_at"]

    commands = {subject: command(**dates) for subject in cases}
    results = await asyncio.gather(
        *(
            api("POST", f"{case}/installations", PRESIDENT, json=commands[subject])
            for subject, case in cases.items()
        )
    )
    winner = next((r.json() for r in results if r.status_code == 200), None)
    try:
        assert sorted(r.status_code for r in results) == [200, 403]
        assert winner["status"] == "installed" and winner["incoming_mandate_id"]
        winner_subject = next(s for s in cases if str(fixture_id(100 + s)) == winner["nominee_person_id"])
        loser = next(s for s in cases if s != winner_subject)
        assert (await ok(await api("GET", cases[loser], loser)))["status"] == "invalidated"
        assert (
            await ok(
                await api(
                    "POST", f"{cases[winner_subject]}/installations", PRESIDENT, json=commands[winner_subject]
                )
            )
            == winner
        )
        assert not any(p["permission"] == "finance.validate" for p in await permissions(api, PRESIDENT))
        assert any(p["permission"] == "finance.validate" for p in await permissions(api, winner_subject))
        assert await ok(await api("GET", "leadership")) == []
        history = (await ok(await api("GET", "governance/mandates", winner_subject)))["items"]
        assert [m["status"] for m in history] == ["effective", "ended"]
        assert history[0]["installed_at"] == history[1]["actual_end"]
        assert datetime.fromisoformat(history[0]["starts_at"]) == datetime.fromisoformat(dates["starts_at"])
        assert datetime.fromisoformat(history[0]["ends_at"]) == datetime.fromisoformat(dates["ends_at"])
        async with catalog.connect() as conn:
            rows = (
                await conn.execute(
                    text("""
                SELECT action, count(*) FROM ldc_identity.mandate_authority_event WHERE succession_request_id = :case
                GROUP BY action ORDER BY action
            """),
                    {"case": winner["id"]},
                )
            ).all()
            assert rows == [("accepted", 1), ("confirmed", 1), ("installed", 1), ("nominated", 1)]
        await execute(
            catalog,
            "SELECT governance_test.set_account(:subject, 'suspended')",
            subject=fixture_id(winner_subject),
        )
        try:
            assert (
                await api("POST", SUCCESSION, winner_subject, json=nomination(offer_dates(), loser))
            ).status_code == 403
            assert not any(p["permission"] == "finance.validate" for p in await permissions(api, PRESIDENT))
        finally:
            await execute(
                catalog,
                "SELECT governance_test.set_account(:subject, 'active')",
                subject=fixture_id(winner_subject),
            )
        assert not any(p["permission"] == "finance.validate" for p in await permissions(api, winner_subject))
        assert (
            await api("POST", SUCCESSION, winner_subject, json=nomination(offer_dates(), loser))
        ).status_code == 403
        assert await ok(await api("GET", "leadership")) == []
    finally:
        if winner is not None:
            await execute(catalog, "SELECT governance_test.reset_handover(:case)", case=winner["id"])
