"""Exercise Package A approvals and the authoritative Package E contracts together."""

import asyncio
from datetime import datetime, timedelta
from uuid import UUID, uuid4

import pytest
from conftest import fixture_id
from sqlalchemy import text

from app.modules.finance.schemas import Assessment
from app.modules.finance.service import FinanceService
from app.shared.events import DomainEventV1, EventName

from .test_account_and_student_verification import decide as decide_identifier
from .test_account_and_student_verification import enroll
from .test_account_and_student_verification import submit as submit_identifier
from .test_membership_lifecycle import CURRENT, confirmed, decision, review, submit

pytestmark = pytest.mark.postgres


async def test_concurrent_membership_approval_replays_the_authoritative_charge(api, target, catalog):
    request = await submit(api, 316)
    body = decision()
    replies = await asyncio.gather(*(review(api, request["id"], body) for _ in range(2)))
    assert [reply.status_code for reply in replies] == [200, 200], [reply.json() for reply in replies]
    approved = replies[0].json()
    assert replies[1].json() == approved
    assert (await review(api, request["id"], decision())).status_code == 409
    assert (await review(api, request["id"], body)).json() == approved

    term = UUID(approved["annual_membership_id"])
    person = fixture_id(4316)
    _, db = target
    async with db.transaction() as conn:
        original = await FinanceService(db, conn, confirmed(2), str(uuid4())).assess_obligation(
            Assessment(source_kind="annual_dues", source_id=term, person_id=person)
        )

    async with catalog.connect() as conn:
        charge = (
            await conn.execute(
                text("""
                    SELECT financial_obligation_id, assessed_amount, assessed_at, annual_fee_edition_id,
                           finance_assessment_id, d.reviewer_actor_id
                    FROM ldc_finance.financial_obligation
                    JOIN ldc_identity.annual_membership USING (annual_membership_id)
                    JOIN ldc_identity.membership_decision d USING (membership_decision_id)
                    WHERE annual_membership_id = :term
                """),
                {"term": term},
            )
        ).one()
        assert charge.financial_obligation_id == charge.finance_assessment_id == original.id
        assert charge.assessed_amount == 100 and charge.annual_fee_edition_id == fixture_id(905)
        assert charge.assessed_at == datetime.fromisoformat(approved["decided_at"])

        audits = (
            await conn.execute(
                text("""
                    SELECT action, historical_actor_id, subject_description::jsonb->>'correlation' AS correlation
                    FROM ldc_shared.audit_event
                    WHERE (action = 'identity.membership.approved' AND subject_description::jsonb->>'id' = :request)
                       OR (action = 'finance.obligation.assessed' AND subject_description::jsonb->>'id' = :obligation)
                    ORDER BY action
                """),
                {"request": request["id"], "obligation": str(original.id)},
            )
        ).all()
        notice = DomainEventV1.model_validate_json(
            (
                await conn.scalars(
                    text("SELECT protected_payload FROM ldc_ops.transactional_outbox WHERE effect_ref = :id"),
                    {"id": approved["decision_id"]},
                )
            ).one()
        )
        assert notice.kind == EventName.MEMBERSHIP_APPROVED and str(notice.resource_id) == request["id"]
        assert audits == [
            ("finance.obligation.assessed", charge.reviewer_actor_id, str(notice.correlation_id)),
            ("identity.membership.approved", charge.reviewer_actor_id, str(notice.correlation_id)),
        ]

        scope = {"term": term, "person": person, "year": fixture_id(CURRENT), "assessed": original.id}
        coverage = text(
            "SELECT membership_contract_test.coverage(:term, :person, :year, :assessed, :instant)"
        )
        assert await conn.scalar(coverage, scope | {"instant": charge.assessed_at}) is False
        for mismatch in (
            {"person": fixture_id(101)},
            {"term": fixture_id(1301)},
            {"year": fixture_id(3502)},
            {"assessed": fixture_id(1901)},
            {"assessed": None},
            {"instant": charge.assessed_at - timedelta(microseconds=1)},
        ):
            assert await conn.scalar(coverage, scope | {"instant": charge.assessed_at} | mismatch) is None

        assess = text("SELECT membership_contract_test.assess(:term, :person, :year, :instant)")
        for mismatch in (
            {"person": fixture_id(101)},
            {"term": fixture_id(1301)},
            {"year": fixture_id(3502)},
            {"instant": charge.assessed_at - timedelta(microseconds=1)},
        ):
            assert await conn.scalar(assess, scope | {"instant": charge.assessed_at} | mismatch) is None

    # Reuse of an exact historical identifier cannot reassign a term or the associated fee.
    before = (await api("GET", "me/membership/terms", 316)).json()["items"]
    assert before[0]["id"] == str(term)
    former_text = "membership-student-316"
    correction = await submit_identifier(api, 316, "00316")
    assert correction.status_code == 200, correction.text
    assert (await decide_identifier(api, correction.json()["id"])).status_code == 200

    assert (await enroll(api, 416)).status_code == 200
    later = await submit_identifier(api, 416, former_text)
    assert later.status_code == 200, later.text
    assert (await decide_identifier(api, later.json()["id"])).status_code == 200
    history = (await api("GET", "me/student-identifiers", 316)).json()["items"]
    reassigned = (await api("GET", "me/student-identifiers", 416)).json()["items"][0]
    assert [item["identifier"] for item in history] == ["00316", former_text]
    assert datetime.fromisoformat(reassigned["valid_from"]) >= datetime.fromisoformat(
        history[1]["valid_until"]
    )
    assert (await api("GET", "me/membership/terms", 316)).json()["items"] == before
    assert (await api("GET", "me/membership/terms", 416)).json()["items"] == []
    async with catalog.connect() as conn:
        assert await conn.scalar(coverage, scope | {"instant": charge.assessed_at}) is False
        new_person = (await api("GET", "me/account", 416)).json()["person_id"]
        assert (
            await conn.scalar(coverage, scope | {"instant": charge.assessed_at, "person": UUID(new_person)})
            is None
        )


async def test_finance_bridge_grants_are_scoped(target):
    _, db = target
    async with db.transaction() as conn:
        grants = (
            await conn.execute(
                text("""
                    WITH contracts AS (
                        SELECT f.oid, f.proname FROM pg_proc f JOIN pg_namespace n ON n.oid = f.pronamespace
                        WHERE n.nspname = 'ldc_finance'
                    )
                    SELECT name,
                        (SELECT has_function_privilege(name, oid, 'execute') FROM contracts
                         WHERE proname = 'assess_membership_v1'),
                        (SELECT has_function_privilege(name, oid, 'execute') FROM contracts
                         WHERE proname = 'membership_coverage_v1')
                    FROM unnest(ARRAY['ldc_identity_owner', 'ldc_actor_reader', 'ldc_app_runtime',
                                      'ldc_worker_runtime', 'anon', 'authenticated', 'service_role']) AS name
                """)
            )
        ).all()
        assert grants == [
            ("ldc_identity_owner", True, False),
            ("ldc_actor_reader", False, True),
            ("ldc_app_runtime", False, False),
            ("ldc_worker_runtime", False, False),
            ("anon", False, False),
            ("authenticated", False, False),
            ("service_role", False, False),
        ]
        assert (
            await conn.scalar(
                text("SELECT has_schema_privilege('ldc_finance_owner', 'ldc_finance', 'CREATE')")
            )
            is False
        )
