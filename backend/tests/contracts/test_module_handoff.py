"""Executable examples for consumers while the owning modules are built."""

from uuid import UUID

import pytest
from pydantic import ValidationError

from app.shared.events import DomainEventV1
from app.shared.files import Bucket
from app.shared.values import dzd


def test_events_receive_independent_eligibility_facts(eligibility_stub):
    person = UUID(int=101)
    event = UUID(int=201)
    actor = eligibility_stub(person, event)
    assert actor.student_verified and actor.active_membership
    assert actor.dues_satisfied is False
    assert eligibility_stub(UUID(int=102), event) is None
    assert eligibility_stub(person, UUID(int=999)) is None


@pytest.mark.parametrize(
    ("version", "status", "remaining"),
    [(1, "unsatisfied", "125.50"), (2, "satisfied", "0.00")],
)
def test_event_coverage_can_use_verified_funds_and_approved_relief(coverage_stub, version, status, remaining):
    coverage = coverage_stub(UUID(int=101), UUID(int=202), version)
    assert coverage["status"] == status
    assert coverage["remaining"] == dzd(remaining)
    assert coverage["assessed"] == coverage["verified"] + coverage["approved_relief"] + coverage["remaining"]
    assert coverage["source_version"] == version


def test_coverage_denial_and_unavailable_do_not_disclose_amounts(coverage_stub):
    assert coverage_stub(UUID(int=102), UUID(int=202), 2) == {"status": "denied"}
    assert coverage_stub(UUID(int=101), UUID(int=202), 100) == {"status": "unavailable"}


def test_restricted_audience_requires_original_and_current_match(snapshot_and_asset_stubs):
    audience, _ = snapshot_and_asset_stubs
    original = UUID(int=101)
    new_person = UUID(int=102)
    edition = UUID(int=401)
    current = frozenset({original, new_person})
    assert audience(original, edition, current)
    assert not audience(new_person, edition, current)
    assert not audience(original, edition, frozenset())
    assert not audience(original, UUID(int=999), current)


@pytest.mark.parametrize(("parent_allowed", "consent_current"), [(True, False), (False, True)])
def test_asset_reference_rechecks_both_parent_and_consent(
    snapshot_and_asset_stubs, parent_allowed, consent_current
):
    _, asset = snapshot_and_asset_stubs
    asset_ref, edition = UUID(int=501), UUID(int=401)
    assert (
        asset(asset_ref, edition, Bucket.ANNOUNCEMENT, parent_allowed=True, consent_current=True) == asset_ref
    )
    assert (
        asset(
            asset_ref,
            edition,
            Bucket.ANNOUNCEMENT,
            parent_allowed=parent_allowed,
            consent_current=consent_current,
        )
        is None
    )
    assert asset(asset_ref, edition, Bucket.FINANCE, parent_allowed=True, consent_current=True) is None


def test_expiry_reference_crosses_the_bus_without_payment_evidence(expiry_event):
    wire = expiry_event.model_dump_json()
    received = DomainEventV1.model_validate_json(wire)
    assert received == expiry_event and received.resource_id == UUID(int=202)
    assert set(received.model_dump()) == {
        "version",
        "kind",
        "producer",
        "effect_id",
        "resource_id",
        "occurred_at",
        "correlation_id",
    }
    with pytest.raises(ValidationError):
        DomainEventV1.model_validate(received.model_dump() | {"producer": "finance"})
