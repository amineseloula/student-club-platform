"""Exercise membership through authenticated FastAPI routes and disposable PostgreSQL."""

import asyncio
from dataclasses import replace
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from uuid import uuid4

import pytest
from conftest import fixture_id, verified
from sqlalchemy import text

from app.core.errors import ApiError
from app.modules.identity.service import IdentityService
from app.shared.events import DomainEventV1, EventName
from app.shared.values import TZ

pytestmark = pytest.mark.postgres

CURRENT = 904
NEXT_YEAR = 3502
LATE_YEAR = 3504
REVIEWER = 4
BOARD_PEER = 6


def application(year=CURRENT, *, kind="initial", **fields):
    return {
        "idempotency_key": str(uuid4()),
        "year_id": str(fixture_id(year)),
        "kind": kind,
        "program_id": str(fixture_id(902)),
        "study_level_id": str(fixture_id(903)),
        "academic_statement": "Synthetic academic statement",
        "policy_edition_id": str(fixture_id(3500)),
        "terms_version": "synthetic-v1",
        "accept_terms": True,
    } | fields


def decision(outcome="approved"):
    return {"outcome": outcome, "reason": "Synthetic board justification", "idempotency_key": str(uuid4())}


async def submit(api, subject, body=None):
    reply = await api("POST", "membership-requests", subject, json=body or application())
    assert reply.status_code == 200, reply.json()
    return reply.json()


async def review(api, request_id, body, subject=REVIEWER, **kwargs):
    return await api("POST", f"membership-requests/{request_id}/decisions", subject, json=body, **kwargs)


async def standing(api, subject):
    reply = await api("GET", "me/membership", subject)
    assert reply.status_code == 200, reply.json()
    return reply.json()


def confirmed(subject):
    return replace(verified(subject), email_confirmed_at=datetime(2020, 1, 1, tzinfo=UTC))


async def test_verified_nonmember_can_apply_and_preserves_terms_and_identity_evidence(api):
    before = await standing(api, 301)
    assert before["student_verified"] and before["identity"] is None and before["current_term_id"] is None
    body = application()
    pending = await submit(api, 301, body)
    assert pending["status"] == "pending" and pending["annual_membership_id"] is None
    assert pending["terms_version"] == "synthetic-v1"
    assert pending["terms_accepted_at"] == pending["submitted_at"]
    assert (await standing(api, 301))["identity"] is None
    assert (await api("POST", "membership-requests", 301, json=body)).json() == pending
    reused = await api("POST", "membership-requests", 301, json=body | {"academic_statement": "Changed"})
    assert reused.status_code == 409 and reused.json()["error"]["code"] == "operation_conflict"
    queue = await api("GET", "membership-requests/review-queue", REVIEWER, params={"limit": 100})
    assert queue.status_code == 200, queue.json()
    board_case = next(item for item in queue.json()["items"] if item["id"] == pending["id"])
    assert board_case["verification_request_id"] == str(fixture_id(8301))
    assert board_case["person_id"] == str(fixture_id(4301))
    assert "verification_request_id" not in pending


@pytest.mark.parametrize(("subject", "status"), [(None, 401), (3, 403), (5, 403), (7, 403), (930, 403)])
async def test_ineligible_applicants_cannot_submit(api, subject, status):
    response = await api("POST", "membership-requests", subject, json=application())
    assert response.status_code == status


async def test_one_pending_case_across_concurrent_keys_and_safe_retries(api):
    body = application()
    requests = [body, body, application(), application()]
    responses = await asyncio.gather(
        *(api("POST", "membership-requests", 302, json=item) for item in requests)
    )
    successes = [reply.json()["id"] for reply in responses if reply.status_code == 200]
    assert successes and len(set(successes)) == 1
    assert all(
        reply.status_code == 200
        or (reply.status_code == 409 and reply.json()["error"]["code"] == "membership_pending")
        for reply in responses
    )
    history = (await api("GET", "membership-requests", 302)).json()
    assert len(history["items"]) == 1


async def test_rejection_withdrawal_reapplication_history_and_ownership(api):
    initial = await submit(api, 303)
    another = await api("GET", "membership-requests", 304)
    assert another.json()["items"] == []
    withdraw_path = f"membership-requests/{initial['id']}/withdrawals"
    key = {"idempotency_key": str(uuid4())}
    assert (await api("POST", withdraw_path, 304, json=key)).status_code == 404
    withdrawn = await api("POST", withdraw_path, 303, json=key)
    assert withdrawn.status_code == 200, withdrawn.json()
    assert withdrawn.json()["status"] == "withdrawn" and withdrawn.json()["withdrawn_at"]
    assert (await api("POST", withdraw_path, 303, json=key)).json() == withdrawn.json()
    assert (await review(api, initial["id"], decision())).status_code == 409

    second = await submit(api, 303)
    rejected = await review(api, second["id"], decision("rejected"))
    assert rejected.status_code == 200, rejected.json()
    assert rejected.json()["decision_reason"] and rejected.json()["reviewer_ref"]
    assert rejected.json()["annual_membership_id"] is None
    path = f"membership-requests/review-cases/{second['id']}"
    assert (await api("GET", path, BOARD_PEER)).json()["reviewer_ref"] == rejected.json()["reviewer_ref"]
    assert (await api("GET", path, 303)).status_code == 403
    third = await submit(api, 303)
    page = (await api("GET", "membership-requests", 303, params={"limit": 1})).json()
    assert page["items"][0]["id"] == third["id"]
    cursor = {"before": page["next_before"], "before_id": page["next_id"]}
    older = (await api("GET", "membership-requests", 303, params=cursor)).json()
    assert [item["status"] for item in older["items"]] == ["rejected", "withdrawn"]
    assert all("reviewer_ref" not in item for item in older["items"])
    assert (await standing(api, 303))["student_verified"]
    assert (await standing(api, 303))["identity"] is None


async def test_review_requires_scope_assurance_independence_and_allows_recusal(api, catalog):
    pending = await submit(api, 304)
    identity = pending["id"]
    assert (await review(api, identity, decision(), 1)).status_code == 403
    assert (await review(api, identity, decision(), REVIEWER, claims={"aal": "aal1"})).status_code == 403
    for subject in (1, 3, 5, 304):
        assert (await api("GET", "membership-requests/review-queue", subject)).status_code == 403

    own = await submit(api, REVIEWER, application(NEXT_YEAR, kind="renewal"))
    assert (await review(api, own["id"], decision(), REVIEWER)).status_code == 403
    queue = (await api("GET", "membership-requests/review-queue", REVIEWER, params={"limit": 100})).json()
    assert all(item["id"] != own["id"] for item in queue["items"])

    body = {"idempotency_key": str(uuid4()), "reason": "Synthetic reviewer conflict"}
    path = f"membership-requests/{identity}/recusals"
    recusal = await api("POST", path, REVIEWER, json=body)
    assert recusal.status_code == 200, recusal.json()
    assert recusal.json()["recused"] and recusal.json()["status"] == "pending"
    assert (await api("POST", path, REVIEWER, json=body)).json() == recusal.json()
    assert (await review(api, identity, decision())).status_code == 403
    assert (await standing(api, 304))["identity"] is None
    pending_count = (await api("GET", "membership-requests", 304)).json()["items"]
    assert pending_count[0]["status"] == "pending"
    async with catalog.connect() as conn:
        count = await conn.scalar(
            text("""
            SELECT count(*) FROM ldc_identity.membership_review_recusal WHERE membership_request_id = :request
        """),
            {"request": identity},
        )
        assert count == 1
    approved = await review(api, identity, decision(), BOARD_PEER)
    assert approved.status_code == 200, approved.json()
    assert approved.json()["status"] == "approved"


async def test_approval_rejection_race_creates_one_decision_audit_event_and_matching_effect(
    api, catalog, assessment_rows
):
    request = await submit(api, 305)
    first, second = decision(), decision("rejected")
    results = await asyncio.gather(
        review(api, request["id"], first), review(api, request["id"], second, BOARD_PEER)
    )
    assert sorted(reply.status_code for reply in results) == [200, 409], [reply.json() for reply in results]
    winning_index = next(index for index, reply in enumerate(results) if reply.status_code == 200)
    winner = results[winning_index].json()
    replay = await review(
        api, request["id"], [first, second][winning_index], [REVIEWER, BOARD_PEER][winning_index]
    )
    assert replay.json() == winner
    async with catalog.connect() as conn:
        notices = (
            await conn.scalars(
                text(
                    "SELECT protected_payload FROM ldc_ops.transactional_outbox WHERE effect_ref = :decision"
                ),
                {"decision": winner["decision_id"]},
            )
        ).all()
        assert len(notices) == 1
        notice = DomainEventV1.model_validate_json(notices[0])
        assert str(notice.resource_id) == request["id"]
        kind = EventName.MEMBERSHIP_APPROVED if winning_index == 0 else EventName.MEMBERSHIP_REJECTED
        assert notice.kind == kind
        result = await conn.scalar(
            text("""SELECT count(*) FROM ldc_shared.audit_event
                WHERE action = :action AND subject_description::jsonb->>'id' = :id
            """),
            {"action": f"identity.membership.{winner['status']}", "id": request["id"]},
        )
        assert result == 1
        assessments = await conn.scalar(
            text(assessment_rows + "SELECT count(*) FROM assessments WHERE person_id = :person"),
            {"person": fixture_id(4305)},
        )
        assert assessments == (1 if winning_index == 0 else 0)
    assert bool(winner["annual_membership_id"]) is (winning_index == 0)


async def test_existing_reviewer_session_loses_authority_after_grant_revocation(api, catalog):
    request = await submit(api, 324)
    path = "membership-requests/review-queue"
    assert (await api("GET", path, BOARD_PEER)).status_code == 200
    change = text("UPDATE ldc_identity.role_grant SET revoked_at = :time WHERE role_grant_id = :grant")
    reviewer_grant = fixture_id(3510)
    async with catalog.begin() as conn:
        await conn.execute(change, {"time": datetime.now(UTC), "grant": reviewer_grant})
    try:
        assert (await api("GET", path, BOARD_PEER)).status_code == 403
        assert (await review(api, request["id"], decision(), BOARD_PEER)).status_code == 403
    finally:
        async with catalog.begin() as conn:
            await conn.execute(change, {"time": None, "grant": reviewer_grant})


async def test_approval_rechecks_student_verification_after_submission(api, catalog):
    request = await submit(api, 325)
    async with catalog.begin() as conn:
        await conn.execute(
            text("""
            UPDATE ldc_identity.academic_identifier_assignment SET valid_until = clock_timestamp()
            WHERE academic_identifier_assignment_id = :assignment
        """),
            {"assignment": fixture_id(7325)},
        )
    denied = await review(api, request["id"], decision())
    assert denied.status_code == 403
    assert (await api("GET", "membership-requests", 325)).json()["items"][0]["status"] == "pending"
    assert (await standing(api, 325))["identity"] is None


async def test_distinct_permanent_numbers_and_no_second_term_in_year(api):
    stored = []
    for subject in (306, 307):
        request = await submit(api, subject)
        approved = await review(api, request["id"], decision())
        assert approved.status_code == 200, approved.json()
        state = await standing(api, subject)
        stored.append(state["identity"]["permanent_number"])
        assert state["active_membership"] and state["dues_satisfied"] is False
        assert state["current_term_id"] == approved.json()["annual_membership_id"]
        repeat = await api("POST", "membership-requests", subject, json=application(kind="renewal"))
        assert repeat.status_code == 409 and repeat.json()["error"]["code"] == "term_exists"
        terms = (await api("GET", "me/membership/terms", subject)).json()["items"]
        assert terms[0]["effective_from"] == approved.json()["decided_at"]
        assert terms[0]["status"] == "active"
    assert len(set(stored)) == 2


async def test_renewal_reuses_identity_across_years_and_gaps_and_never_extends_pending(
    api, catalog, assessment_rows
):
    current = await submit(api, 308)
    approved = await review(api, current["id"], decision())
    assert approved.status_code == 200, approved.json()
    state = await standing(api, 308)
    for year, fields in [(NEXT_YEAR, {}), (LATE_YEAR, {"late_justification": "Synthetic late explanation"})]:
        renewal = await submit(api, 308, application(year, kind="renewal", **fields))
        assert (await standing(api, 308))["current_term_id"] == state["current_term_id"]
        decision_body = decision()
        accepted = await review(api, renewal["id"], decision_body)
        assert accepted.status_code == 200, accepted.json()
        assert (await review(api, renewal["id"], decision_body)).json() == accepted.json()
        async with catalog.connect() as conn:
            event = await conn.scalar(
                text("SELECT event_kind FROM ldc_ops.transactional_outbox WHERE effect_ref = :id"),
                {"id": accepted.json()["decision_id"]},
            )
            assert event == "membership.renewed"

    after = await standing(api, 308)
    assert after["identity"] == state["identity"] and after["current_term_id"] == state["current_term_id"]
    terms = (await api("GET", "me/membership/terms", 308)).json()["items"]
    assert [term["status"] for term in terms] == ["scheduled", "scheduled", "active"]
    assert [term["year_id"] for term in terms] == [
        str(fixture_id(n)) for n in (LATE_YEAR, NEXT_YEAR, CURRENT)
    ]
    async with catalog.connect() as conn:
        charges = (
            await conn.execute(
                text(assessment_rows + "SELECT year_id, amount FROM assessments WHERE person_id = :person"),
                {"person": fixture_id(4308)},
            )
        ).all()
        assert len(charges) == 3
        assert dict(charges) == {
            fixture_id(CURRENT): 100,
            fixture_id(NEXT_YEAR): 150,
            fixture_id(LATE_YEAR): 200,
        }
    assert datetime.fromisoformat(terms[0]["effective_from"]) > datetime.fromisoformat(
        terms[1]["effective_until"]
    )
    year = (await api("GET", f"membership-years/{fixture_id(NEXT_YEAR)}", 308)).json()
    assert (
        datetime.fromisoformat(terms[1]["effective_from"]).astimezone(TZ).date().isoformat()
        == year["starts_on"]
    )
    expired_member = await standing(api, 8)
    assert (
        expired_member["identity"]
        and not expired_member["active_membership"]
        and expired_member["dues_satisfied"] is None
    )
    prior = (await api("GET", "me/membership/terms", 8)).json()["items"]
    assert len(prior) == 1 and prior[0]["status"] == "expired"
    resumed = await submit(
        api, 8, application(LATE_YEAR, kind="renewal", late_justification="Synthetic return after lapse")
    )
    accepted = await review(api, resumed["id"], decision())
    assert accepted.status_code == 200, accepted.json()
    assert (await standing(api, 8))["identity"] == expired_member["identity"]


async def test_late_justification_expired_year_and_post_close_review(api):
    invalid = await api("POST", "membership-requests", 309, json=application(LATE_YEAR))
    assert invalid.status_code == 422 and invalid.json()["error"]["code"] == "late_justification_required"
    late = await submit(api, 309, application(LATE_YEAR, late_justification="Synthetic late reason"))
    assert late["late_justification"] == "Synthetic late reason"
    closed = await api("POST", "membership-requests", 309, json=application(3505))
    assert closed.status_code == 409 and closed.json()["error"]["code"] == "intake_closed"
    post_close = await review(api, str(fixture_id(9322)), decision())
    assert post_close.status_code == 200, post_close.json()
    calendar = (await api("GET", f"membership-years/{fixture_id(3505)}", 322)).json()
    assert datetime.fromisoformat(post_close.json()["decided_at"]) > datetime.fromisoformat(
        calendar["applications_close"]
    )
    expired = await review(api, str(fixture_id(9323)), decision())
    assert expired.status_code == 409 and expired.json()["error"]["code"] == "membership_year_ended"
    assert (await standing(api, 323))["identity"] is None


async def test_calendar_create_edit_scope_revision_overlap_and_policy(api):
    start = date.today() + timedelta(days=1200)
    body = {
        "idempotency_key": str(uuid4()),
        "year_designation": "Synthetic draft calendar",
        "starts_on": start.isoformat(),
        "ends_on": (start + timedelta(days=100)).isoformat(),
        "membership_policy_edition_id": str(fixture_id(3500)),
    }
    assert (await api("POST", "membership-years", BOARD_PEER, json=body)).status_code == 403
    saved = await api("POST", "membership-years", REVIEWER, json=body)
    assert saved.status_code == 200, saved.json()
    assert (await api("POST", "membership-years", REVIEWER, json=body)).json() == saved.json()
    assert saved.json()["revision"] == 1
    path = f"membership-years/{saved.json()['id']}"
    edit = body | {
        "idempotency_key": str(uuid4()),
        "expected_revision": 1,
        "ends_on": (start + timedelta(days=101)).isoformat(),
    }
    updated = await api("PUT", path, REVIEWER, json=edit)
    assert updated.status_code == 200, updated.json()
    assert updated.json()["revision"] == 2 and updated.json()["ends_on"] == edit["ends_on"]
    assert (await api("GET", path, 311)).json() == updated.json()
    assert (
        await api("PUT", path, REVIEWER, json=edit | {"idempotency_key": str(uuid4())})
    ).status_code == 409
    invalid_dates = body | {
        "idempotency_key": str(uuid4()),
        "year_designation": "Reversed dates",
        "ends_on": start.isoformat(),
    }
    assert (await api("POST", "membership-years", REVIEWER, json=invalid_dates)).status_code == 422
    overlap = body | {"idempotency_key": str(uuid4()), "year_designation": "Synthetic overlapping dates"}
    assert (await api("POST", "membership-years", REVIEWER, json=overlap)).status_code == 422
    half_window = edit | {
        "idempotency_key": str(uuid4()),
        "expected_revision": 2,
        "applications_open": datetime.now(UTC).isoformat(),
    }
    assert (await api("PUT", path, REVIEWER, json=half_window)).status_code == 422
    assert (await api("GET", path, 311)).json() == updated.json()


@pytest.mark.parametrize(
    ("minutes", "expected"), [(-1, None), (0, "regular"), (20, None), (30, "late"), (50, None)]
)
async def test_intake_open_is_inclusive_and_close_is_exclusive(catalog, minutes, expected):
    start = datetime(2030, 1, 2, tzinfo=UTC)
    async with catalog.connect() as conn:
        actual = await conn.scalar(
            text("""
            SELECT ldc_identity_api.membership_intake(:instant, :opens, :closes, :late_opens, :late_closes)
        """),
            {
                "instant": start + timedelta(minutes=minutes),
                "opens": start,
                "closes": start + timedelta(minutes=20),
                "late_opens": start + timedelta(minutes=30),
                "late_closes": start + timedelta(minutes=50),
            },
        )
    assert actual == expected


@pytest.mark.parametrize("year_id", [CURRENT, 3507])
async def test_calendar_cannot_invalidate_membership_history_or_named_term(api, year_id):
    path = f"membership-years/{fixture_id(year_id)}"
    existing = (await api("GET", path, REVIEWER)).json()
    changed_end = date.fromisoformat(existing["ends_on"]) - timedelta(days=1)
    body = {
        "idempotency_key": str(uuid4()),
        "year_designation": existing["designation"],
        "starts_on": existing["starts_on"],
        "ends_on": changed_end.isoformat(),
        "applications_open": existing["applications_open"],
        "applications_close": existing["applications_close"],
        "late_opening": existing["late_opening"],
        "late_closing": existing["late_closing"],
        "late_criteria": existing["late_criteria"],
        "membership_policy_edition_id": existing["policy_edition_id"],
        "expected_revision": existing["revision"],
    }
    denied = await api("PUT", path, REVIEWER, json=body)
    assert denied.status_code == 409 and denied.json()["error"]["code"] == "calendar_in_use"
    assert (await api("GET", path, REVIEWER)).json() == existing


async def test_test_database_requires_current_postmaster_fixture_activation(api, catalog):
    path = "me/membership"
    assert (await api("GET", path, 302)).status_code == 200
    change = text("""
        UPDATE ldc_identity_api.membership_fixture_activation
        SET server_started_at = pg_postmaster_start_time() - CAST(:offset AS interval)
    """)
    async with catalog.begin() as conn:
        await conn.execute(change, {"offset": "1 second"})
    try:
        denied = await api("GET", path, 302)
        assert denied.status_code == 503 and denied.json()["error"]["code"] == "unavailable"
        assert (await api("POST", "membership-requests", 302, json=application())).status_code == 503
        assert (await api("GET", "me", 302)).status_code == 200
    finally:
        async with catalog.begin() as conn:
            await conn.execute(change, {"offset": "0 seconds"})


async def test_accepts_exact_terms_and_applies_configurable_evidence(api):
    body = application(3506, policy_edition_id=str(fixture_id(3501)), terms_version="synthetic-v2")
    wrong = await api("POST", "membership-requests", 310, json=body | {"terms_version": "synthetic-v1"})
    assert wrong.status_code == 409 and wrong.json()["error"]["code"] == "membership_terms_required"
    missing = await api("POST", "membership-requests", 310, json=body)
    assert missing.status_code == 422 and missing.json()["error"]["code"] == "membership_evidence_required"
    refused = await api("POST", "membership-requests", 310, json=body | {"accept_terms": False})
    assert refused.status_code == 422
    accepted = await submit(api, 310, body | {"additional_evidence": "Synthetic evidence"})
    assert (
        accepted["terms_version"] == "synthetic-v2"
        and accepted["additional_evidence"] == "Synthetic evidence"
    )
    unavailable = await review(api, accepted["id"], decision())
    assert unavailable.status_code == 503
    assert (await standing(api, 310))["identity"] is None


async def finance_post(api, path, subject=1, **fields):
    result = await api("POST", f"finance/{path}", subject, json={"idempotency_key": str(uuid4())} | fields)
    assert result.status_code == 200, result.text
    return result.json()


async def test_coverage_is_authoritative_and_independent_of_active_standing(
    api, target, catalog, component_finance, assessment_rows
):
    request = await submit(api, 311)
    approved = await review(api, request["id"], decision())
    assert approved.status_code == 200, approved.json()
    term = approved.json()["annual_membership_id"]
    async with catalog.connect() as conn:
        assessment = (
            await conn.execute(
                text(
                    assessment_rows
                    + """
                    SELECT person_id, year_id, fee_edition_id, amount, assessment_id
                    FROM assessments WHERE term_id = :term
                """
                ),
                {"term": term},
            )
        ).one()
        assert tuple(assessment[:4]) == (
            fixture_id(4311),
            fixture_id(CURRENT),
            fixture_id(3600 if component_finance else 905),
            Decimal("100.00"),
        )
    obligation = str(assessment.assessment_id)
    assert (await standing(api, 311))["dues_satisfied"] is False
    if component_finance:
        async with catalog.begin() as conn:
            await conn.execute(
                text("""
                    UPDATE membership_fixture.assessment SET verified_sample = 75, pending_relief_sample = 25
                    WHERE term_id = :term
                """),
                {"term": term},
            )
    else:
        receipt = await finance_post(
            api,
            "receipts",
            payer_person_id=str(fixture_id(4311)),
            amount="75.00",
            received_at=(datetime.now(UTC) - timedelta(minutes=5)).isoformat(),
            method="cash",
            reference="Synthetic partial dues",
        )
        path = f"receipts/{receipt['id']}"
        allocation = await finance_post(
            api, f"{path}/allocations", allocations=[{"obligation_id": obligation, "amount": "75.00"}]
        )
        payment = await finance_post(
            api,
            f"{path}/verifications",
            finding="verified",
            evidence_assessment="Synthetic cash count matches",
            allocation_ids=[allocation["allocations"][0]["id"]],
        )
        assert payment["verification"] == "verified"
        assert (await standing(api, 311))["dues_satisfied"] is False
        waiver = await finance_post(
            api,
            f"obligations/{obligation}/waiver-proposals",
            amount="25.00",
            justification="Synthetic relief",
        )
        assert waiver["status"] == "pending"
    assert (await api("GET", "me", 311)).json()["dues_satisfied"] is False
    if component_finance:
        async with catalog.begin() as conn:
            await conn.execute(
                text("""
                    UPDATE membership_fixture.assessment SET approved_relief_sample = 25, pending_relief_sample = 0
                    WHERE term_id = :term
                """),
                {"term": term},
            )
    else:
        decision_result = await finance_post(
            api, f"waiver-proposals/{waiver['id']}/decisions", subject=REVIEWER, decision="approved"
        )
        assert decision_result["status"] == "approved"
    assert (await standing(api, 311))["dues_satisfied"] is True
    _, db = target
    async with db.transaction() as conn:
        current = await IdentityService(db, conn, confirmed(311), str(uuid4())).eligibility(fixture_id(4311))
        assert str(current.annual_membership_id) == term and current.dues_satisfied is True
    if component_finance:
        async with catalog.begin() as conn:
            await conn.execute(
                text("UPDATE membership_fixture.assessment SET available = false WHERE term_id = :term"),
                {"term": term},
            )
    else:
        await finance_post(
            api, "refund-reviews", obligation_id=obligation, cause="other", basis="Synthetic coverage hold"
        )
    assert (await standing(api, 311))["dues_satisfied"] is None
    assert (await standing(api, 311))["active_membership"]
    assert (await standing(api, 312))["dues_satisfied"] is None


async def test_legacy_fee_evidence_never_bypasses_installed_authoritative_coverage(
    api, catalog, component_finance
):
    assert (await api("GET", "me", 1)).json()["dues_satisfied"] is True
    assert (await api("GET", "me", 6)).json()["dues_satisfied"] is False
    if not component_finance:
        missing = await standing(api, 4)
        assert missing["active_membership"] and missing["dues_satisfied"] is None
        async with catalog.connect() as conn:
            cases = await conn.execute(
                text("""
                SELECT t.finance_assessment_id, o.financial_obligation_id
                FROM ldc_identity.annual_membership t
                LEFT JOIN ldc_finance.financial_obligation o USING (annual_membership_id)
                WHERE t.annual_membership_id IN (:covered, :unassessed)
                ORDER BY t.annual_membership_id
            """),
                {"covered": fixture_id(1301), "unassessed": fixture_id(1304)},
            )
            assert cases.all() == [(None, fixture_id(1901)), (None, None)]
        return
    change = text(
        "UPDATE membership_fixture.legacy_coverage SET satisfied = :satisfied WHERE term_id = :term"
    )
    term_id = fixture_id(1301)
    async with catalog.begin() as conn:
        await conn.execute(change, {"satisfied": None, "term": term_id})
    try:
        result = (await api("GET", "me", 1)).json()
        assert result["active_membership"] and result["dues_satisfied"] is None
    finally:
        async with catalog.begin() as conn:
            await conn.execute(change, {"satisfied": True, "term": term_id})


@pytest.mark.parametrize("failure", ["membership_assessment", "identity_audit", "identity_outbox"])
async def test_failed_effect_rolls_back_decision_assessment_audit_and_receipt(
    api, target, catalog, assessment_rows, failure
):
    subject = {"membership_assessment": 313, "identity_audit": 314, "identity_outbox": 315}[failure]
    request = await submit(api, subject)
    body = decision()
    correlation = str(uuid4())
    _, db = target
    with pytest.raises(ApiError) as raised:
        async with db.transaction() as conn:
            await conn.execute(
                text("SELECT set_config(:setting, 'on', true)"), {"setting": f"ldc_test.fail_{failure}"}
            )
            await IdentityService(db, conn, confirmed(REVIEWER), correlation).command(
                "membership.decide", body | {"request_id": request["id"]}
            )
    assert (raised.value.status, raised.value.code) == (503, "unavailable")
    async with catalog.connect() as conn:
        result = (
            await conn.execute(
                text(
                    assessment_rows
                    + """
                SELECT q.review_stage, d.membership_decision_id, i.membership_identity_id,
                    (SELECT count(*) FROM assessments WHERE person_id = :person),
                    (SELECT count(*) FROM ldc_ops.idempotency_record
                     WHERE operation_scope = 'identity.membership.decide.v1' AND request_key = :key),
                    (SELECT count(*) FROM ldc_shared.audit_event WHERE action = 'identity.membership.approved'
                     AND subject_description::jsonb->>'id' = :request),
                    (SELECT count(*) FROM ldc_shared.audit_event WHERE action = 'finance.obligation.assessed'
                     AND subject_description::jsonb->>'correlation' = :correlation),
                    (SELECT count(*) FROM ldc_ops.transactional_outbox
                     WHERE protected_payload::jsonb->>'resource_id' = :request)
                FROM ldc_identity.membership_request q
                LEFT JOIN ldc_identity.membership_decision d USING (membership_request_id)
                LEFT JOIN ldc_identity.membership_identity i USING (student_identity_id)
                WHERE q.membership_request_id = CAST(:request AS uuid)
            """
                ),
                {
                    "person": fixture_id(4000 + subject),
                    "key": body["idempotency_key"],
                    "request": request["id"],
                    "correlation": correlation,
                },
            )
        ).one()
        assert tuple(result) == ("pending", None, None, 0, 0, 0, 0, 0)
    successful = await review(api, request["id"], body)
    assert successful.status_code == 200, successful.json()
    async with catalog.connect() as conn:
        assert (
            await conn.scalar(
                text(assessment_rows + "SELECT count(*) FROM assessments WHERE person_id = :person"),
                {"person": fixture_id(4000 + subject)},
            )
            == 1
        )


async def test_membership_tables_and_finance_interface_are_private(target):
    _, db = target
    async with db.transaction() as conn:
        access = (
            await conn.execute(
                text("""
                    WITH contracts AS (
                        SELECT f.oid, f.proname FROM pg_proc f JOIN pg_namespace n ON n.oid = f.pronamespace
                        WHERE n.nspname = 'ldc_finance'
                    )
                SELECT (SELECT has_table_privilege(current_user, c.oid, 'select')
                        FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                        WHERE n.nspname = 'ldc_identity' AND c.relname = 'membership_request'),
                       (SELECT has_table_privilege(current_user, c.oid, 'insert')
                        FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                        WHERE n.nspname = 'ldc_identity' AND c.relname = 'annual_membership'),
                           (SELECT has_function_privilege(current_user, oid, 'execute') FROM contracts
                            WHERE proname = 'assess_membership_v1'),
                           (SELECT has_function_privilege(current_user, oid, 'execute') FROM contracts
                            WHERE proname = 'membership_coverage_v1'),
                       has_function_privilege(current_user, 'ldc_identity_api.membership_case(uuid,uuid)', 'execute'),
                       has_table_privilege(current_user, 'ldc_identity_api.membership_fixture_activation', 'insert'),
                       ldc_identity_api.membership_command('{}', 'membership.standing', '{}', gen_random_uuid())
            """)
            )
        ).one()
        assert tuple(access) == (False, False, False, False, False, False, {"error": "forbidden"})
