"""Regression evidence for the A8.4 acceptance findings."""

import asyncio

import pytest
from conftest import fixture_id
from sqlalchemy import text

from .test_account_and_student_verification import decide, enroll, submit
from .test_governance import command, ok

pytestmark = pytest.mark.postgres


async def test_enrollment_captures_claim_without_authorizing_student_standing(api, catalog):
    missing = await api("POST", "me/onboarding", 421)
    assert missing.status_code == 422
    assert missing.json()["error"]["code"] == "identifier_required"
    assert (await enroll(api, 421, " invalid ")).status_code == 422
    assert (await ok(await api("GET", "me/account", 421)))["availability"] == "unbound"
    assert (await ok(await api("POST", "me/onboarding", 1)))["availability"] == "active"

    identifier = "0007421/A"
    linked = await ok(await enroll(api, 421, identifier))
    assert not linked["student_verified"] and not linked["active_membership"]
    assert linked == await ok(await enroll(api, 421, identifier))
    assert (await enroll(api, 421, "007421/A")).status_code == 409
    async with catalog.connect() as conn:
        assert await conn.scalar(
            text("""
            SELECT NOT has_function_privilege('ldc_app_runtime',
                'ldc_identity_api.account_command(jsonb,text,jsonb,uuid)', 'EXECUTE')
                AND NOT has_table_privilege('ldc_app_runtime',
                    'ldc_identity.enrollment_identifier_claim', 'SELECT')
        """)
        )
        row = (
            await conn.execute(
                text("""
            SELECT e.submitted_identifier, e.identifier_rule_edition_id
            FROM ldc_identity.enrollment_identifier_claim e
            JOIN ldc_identity.account_identity a USING (account_identity_id)
            WHERE a.external_subject = :subject
        """),
                {"subject": str(fixture_id(421))},
            )
        ).one()
        assert tuple(row) == (identifier, fixture_id(1391))
    assert (await ok(await api("GET", "me/student-identifiers", 421)))["items"] == []

    # Unverified submissions do not reserve a number. The reviewed assignment remains exclusive.
    assert not (await ok(await enroll(api, 423, identifier)))["student_verified"]
    first = await ok(await submit(api, 421, identifier))
    competing = await ok(await submit(api, 423, identifier))
    await ok(await decide(api, first["id"]))
    assert (await decide(api, competing["id"])).json()["error"]["code"] == "identifier_conflict"
    conflict = await enroll(api, 424, identifier)
    assert conflict.status_code == 409
    assert (await ok(await api("GET", "me/account", 424)))["availability"] == "unbound"


async def test_club_identity_retains_editions_and_exposes_only_the_designated_name(api, catalog):
    route = "club-settings"
    assert (await api("GET", route, 6)).status_code == 403
    assert (await api("GET", route, 4, claims={"aal": "aal1"})).status_code == 403
    initial = await ok(await api("GET", route, 4))
    assert initial["revision"] is None and initial["club_name"] is None
    body = command(club_name="Synthetic Club Identity", expected_revision=None)
    assert (await api("PUT", route, 6, json=body)).status_code == 403
    first = await ok(await api("PUT", route, 4, json=body))
    assert first == await ok(await api("PUT", route, 4, json=body))
    assert (await api("PUT", route, 4, json=body | {"club_name": "Changed replay"})).status_code == 409
    assert (
        await api("PUT", route, 4, json=command(club_name="Stale name", expected_revision=None))
    ).status_code == 409

    revisions = [
        command(club_name=name, expected_revision=first["revision"])
        for name in ("First competing revision", "Second competing revision")
    ]
    replies = await asyncio.gather(*(api("PUT", route, 4, json=version) for version in revisions))
    assert sorted(reply.status_code for reply in replies) == [200, 409]
    winner = next(reply.json() for reply in replies if reply.status_code == 200)
    assert await ok(await api("GET", route, 4)) == winner
    async with catalog.begin() as conn:
        editions = (
            await conn.execute(
                text("""
            SELECT club_name, effective_from, effective_until, issuer_actor_id
            FROM ldc_identity.club_configuration_edition ORDER BY effective_from
        """)
            )
        ).all()
        assert len(editions) == 2
        assert (
            editions[0].club_name == first["club_name"]
            and editions[0].effective_until == editions[1].effective_from
        )
        assert editions[1].effective_until is None and editions[1].issuer_actor_id
        assert (
            await conn.scalar(
                text("""
            SELECT count(*) FROM ldc_shared.audit_event WHERE action = 'identity.configuration.club_saved'
        """)
            )
            == 2
        )
        assert await conn.scalar(
            text("""
            SELECT NOT has_function_privilege('ldc_app_runtime',
                'ldc_identity_api.club_identity_for_content_v1()', 'EXECUTE')
        """)
        )
        await conn.execute(text("SET LOCAL ROLE ldc_club_identity_reader"))
        assert (
            await conn.scalar(text("SELECT ldc_identity_api.club_identity_for_content_v1()"))
            == winner["club_name"]
        )


async def test_policy_editions_distinguish_shared_terms_and_preserve_selected_evidence(api):
    items = (await ok(await api("GET", "membership-policy-editions", 4)))["items"]
    shared_terms = [policy for policy in items if policy["version"] == "synthetic-v3-unassigned"]
    assert {policy["edition"] for policy in shared_terms} == {"workspace-three", "workspace-four"}
    chosen = next(policy for policy in shared_terms if policy["requires_additional_evidence"])
    assert chosen["evidence_rules"] == "Provide the synthetic supplementary attestation"
    route = f"membership-years/{fixture_id(3507)}"
    year = await ok(await api("GET", route, 4))
    saved = await ok(
        await api(
            "PUT",
            route,
            4,
            json=command(
                expected_revision=year["revision"],
                year_designation=year["designation"],
                starts_on=year["starts_on"],
                ends_on=year["ends_on"],
                membership_policy_edition_id=chosen["id"],
            ),
        )
    )
    assert saved["policy_edition_id"] == chosen["id"] and saved["terms_version"] == chosen["version"]
    assert saved["evidence_rules"] == chosen["evidence_rules"] and saved["requires_additional_evidence"]


async def test_legacy_revocation_controls_directory_filter_and_display(api):
    path = "membership-directory"
    scope = {"purpose": "accounts", "search": "fixture422@estin.dz"}
    active = await ok(await api("GET", path, 321, params=scope | {"standing": "active"}))
    assert active["items"] == []
    revoked = await ok(await api("GET", path, 321, params=scope | {"standing": "revoked"}))
    account = await ok(await api("GET", f"accounts/{fixture_id(6422)}/lifecycle", 321))
    assert revoked["items"][0]["standing"] == account["standing"] == "revoked"
    assert (await api("GET", "me/profile", 422)).status_code == 403
