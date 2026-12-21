"""Exercise scoped reads and calendar writes against the disposable PostgreSQL database."""

import asyncio
from datetime import UTC, date, datetime, timedelta

import pytest
from conftest import fixture_id
from sqlalchemy import text

from .test_account_lifecycle_privacy import change, current_transition, transition
from .test_governance import command, grant, nomination, offer_dates, ok

pytestmark = pytest.mark.postgres


async def test_workspace_database_grants_are_restricted(catalog):
    async with catalog.connect() as conn:
        row = (
            await conn.execute(
                text("""
                SELECT has_function_privilege('ldc_app_runtime',
                    'ldc_identity_api.workspace_command(jsonb,text,jsonb,uuid)', 'EXECUTE'),
                    has_function_privilege('authenticated',
                    'ldc_identity_api.workspace_command(jsonb,text,jsonb,uuid)', 'EXECUTE'),
                    has_function_privilege('ldc_app_runtime',
                    'ldc_identity_api.workspace_journal(jsonb,integer)', 'EXECUTE'),
                    has_column_privilege('ldc_app_runtime', 'ldc_shared.audit_event', 'subject_description', 'SELECT'),
                    has_column_privilege('ldc_identity_owner', 'ldc_shared.audit_event', 'reason', 'SELECT'),
                    has_table_privilege('ldc_app_runtime', 'ldc_identity.calendar_interval', 'INSERT')
            """)
            )
        ).one()
        assert row == (True, False, False, False, False, False)


async def test_directory_pagination_scope_and_revoked_reads(api):
    path = "membership-directory"
    for subject, status in ((None, 401), (6, 403)):
        assert (await api("GET", path, subject)).status_code == status
    assert (await api("GET", path, 4, claims={"aal": "aal1"})).status_code == 403

    first = await ok(await api("GET", path, 4, params={"limit": 1, "active_membership": True}))
    second = await ok(
        await api(
            "GET", path, 4, params={"limit": 1, "active_membership": True, "after": first["next_after"]}
        )
    )
    assert first["items"][0]["id"] != second["items"][0]["id"]
    assert second["items"][0]["active_membership"]
    assert first["items"][0].keys() == {
        "id",
        "account_id",
        "display_name",
        "standing",
        "permanent_number",
        "active_membership",
    }
    assert first["items"][0]["account_id"] is None
    members = await ok(await api("GET", path, 4))
    assert all(item["permanent_number"] for item in members["items"])
    assert (await api("GET", path, 4, params={"purpose": "accounts"})).status_code == 403

    previous = await current_transition(api, 318)
    suspended = await ok(await transition(api, 318, change("suspended", previous)))
    restricted = await ok(
        await api(
            "GET",
            path,
            321,
            params={"purpose": "accounts", "search": "fixture318@estin.dz", "standing": "suspended"},
        )
    )
    assert len(restricted["items"]) == 1
    assert restricted["items"][0]["standing"] == "suspended"
    assert (await api("GET", path, 318)).status_code == 403
    missing = await ok(await api("GET", path, 4, params={"standing": "suspended"}))
    assert missing["items"] == []
    await ok(await transition(api, 318, change("active", suspended["id"])))

    role = await ok(await api("POST", "role-grants", 4, json=grant(role="synthetic_workspace_reader")))
    for route in (path, "governance/audit", "governance/audit/export"):
        assert (await api("GET", route, 6)).status_code == 200
    await ok(
        await api("POST", f"role-grants/{role['id']}/revocations", 4, json=command(reason="Test revocation"))
    )
    for route in (path, "governance/audit", "governance/audit/export"):
        assert (await api("GET", route, 6)).status_code == 403


async def test_succession_inbox_isolates_nominees_and_retains_closed_offers(api):
    pending = await ok(await api("POST", "succession-requests", 4, json=nomination(offer_dates())))
    route = "me/governance/succession-offers"
    assert (await api("GET", route)).status_code == 401
    assert (await api("GET", route, 6, claims={"aal": "aal1"})).status_code == 403
    nominee = await ok(await api("GET", route, 6, params={"limit": 1}))
    assert nominee["items"][0]["id"] == pending["id"]
    assert nominee["items"][0]["outgoing_person_id"] == str(fixture_id(104))
    assert not nominee["items"][0]["current_operator"]
    assert "closure_evidence" not in nominee["items"][0]
    assert (await ok(await api("GET", route, 4)))["items"][0]["current_operator"]
    assert pending["id"] not in {offer["id"] for offer in (await ok(await api("GET", route, 1)))["items"]}

    await ok(
        await api(
            "POST",
            f"succession-requests/{pending['id']}/responses",
            6,
            json=command(response="decline", reason="Nominee declined the fixture offer"),
        )
    )
    assert (await ok(await api("GET", route, 6, params={"limit": 1})))["items"][0]["status"] == "declined"


async def test_audit_export_matches_authorized_projection(api, catalog):
    after = datetime.now(UTC) - timedelta(seconds=3)
    role = await ok(await api("POST", "role-grants", 4, json=grant()))
    reason = "Assignment ended after the approved handover"
    await ok(await api("POST", f"role-grants/{role['id']}/revocations", 4, json=command(reason=reason)))
    filters = {
        "action": "identity.governance.role_revoked",
        "resource": "role_grant",
        "from_at": after.isoformat(),
    }
    route = "governance/audit"
    entry = (await ok(await api("GET", route, 4, params=filters)))["items"][0]
    assert entry["resource_id"] == role["id"] and entry["actor_id"]
    assert set(entry) == {
        "id",
        "actor_id",
        "occurred_at",
        "action",
        "resource",
        "resource_id",
        "result",
        "reason",
    }
    assert entry["reason"] == reason
    filters["actor_id"] = entry["actor_id"]
    export = await api("GET", f"{route}/export", 4, params=filters)
    assert export.headers["cache-control"] == "no-store"
    assert export.headers["content-disposition"] == 'attachment; filename="governance-audit.json"'
    assert entry in (await ok(export))["items"]
    assert "authority_exercised" not in export.text and "subject_description" not in export.text
    assigned = await ok(await api("GET", route, 4, params={"action": "identity.governance.role_assigned"}))
    assert all(item["reason"] is None for item in assigned["items"])
    assert (await api("GET", f"{route}/export", 6, params=filters)).status_code == 403
    async with catalog.connect() as conn:
        assert await conn.scalar(
            text("""
            SELECT EXISTS (SELECT FROM ldc_shared.audit_event
                WHERE action = 'identity.governance.journal_exported')
        """)
        )


async def test_policy_discovery_and_calendar_term_revision(api):
    policy = "membership-policy-editions"
    assert (await api("GET", policy, 6)).status_code == 403
    policies = (await ok(await api("GET", policy, 4)))["items"]
    assert any(item["version"] == "synthetic-v3-unassigned" for item in policies)
    year_path = f"membership-years/{fixture_id(3507)}"
    route = f"{year_path}/calendar-terms"
    info = await ok(await api("GET", year_path, 4))
    start = date.fromisoformat(info["starts_on"])
    original = (await ok(await api("GET", route, 4)))["items"][0]
    assert original["label"] == "Synthetic named term"
    body = command(
        expected_revision=info["revision"],
        label="Fixture orientation term",
        starts_on=start.isoformat(),
        ends_on=(start + timedelta(days=5)).isoformat(),
    )
    assert (await api("POST", route, 6, json=body)).status_code == 403
    replies = await asyncio.gather(
        api("POST", route, 4, json=body),
        api("POST", route, 4, json=body | command(label="Competing term")),
    )
    assert sorted(reply.status_code for reply in replies) == [200, 409], [r.text for r in replies]
    winner_index = next(i for i, reply in enumerate(replies) if reply.status_code == 200)
    latest = await ok(replies[winner_index])
    assert latest["revision"] == info["revision"] + 1
    assert latest["policy_edition_id"] == info["policy_edition_id"]
    assert len((await ok(await api("GET", route, 4)))["items"]) == 2
    overlap = body | command(expected_revision=latest["revision"])
    assert (await api("POST", route, 4, json=overlap)).status_code == 422
    renamed = await ok(
        await api(
            "PUT",
            f"{route}/{original['id']}",
            4,
            json=command(
                expected_revision=latest["revision"],
                label="Updated named term",
                starts_on=original["starts_on"],
                ends_on=original["ends_on"],
            ),
        )
    )
    assert renamed["revision"] == latest["revision"] + 1
