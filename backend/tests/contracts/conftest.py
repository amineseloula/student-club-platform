"""Reusable local examples for the Task 012 module interfaces."""

from collections.abc import Callable
from datetime import UTC, datetime
from decimal import Decimal
from uuid import UUID

import pytest

from app.security.authorization import ActorFacts
from app.shared.events import DomainEventV1, EventName
from app.shared.files import Bucket

PERSON = UUID(int=101)
OTHER_PERSON = UUID(int=102)
EVENT = UUID(int=201)
RESERVATION = UUID(int=202)
OBLIGATION = UUID(int=301)
EDITION = UUID(int=401)
ASSET = UUID(int=501)
AT = datetime(2030, 1, 15, 10, tzinfo=UTC)


@pytest.fixture
def eligibility_stub() -> Callable[[UUID, UUID], ActorFacts | None]:
    """A's permitted sample for a verified, active, unpaid person at EVENT."""
    facts = ActorFacts(
        person_id=PERSON,
        student_verified=True,
        club_identity=True,
        active_membership=True,
        dues_satisfied=False,
        grants=(),
    )

    def eligibility(person: UUID, event: UUID) -> ActorFacts | None:
        if person == PERSON and event == EVENT:
            return facts
        return None

    return eligibility


@pytest.fixture
def coverage_stub() -> Callable:
    """E's example quote and outcome, bound to one person and reservation."""
    assessed = Decimal("275.50")
    versions = {
        1: (Decimal("150.00"), Decimal("0.00")),
        2: (Decimal("150.00"), Decimal("125.50")),
    }

    def coverage(person: UUID, reservation: UUID, version: int) -> dict:
        if (person, reservation) != (PERSON, RESERVATION):
            return {"status": "denied"}
        if version not in versions:
            return {"status": "unavailable"}
        verified, approved_relief = versions[version]
        remaining = assessed - verified - approved_relief
        return {
            "status": "satisfied" if remaining == 0 else "unsatisfied",
            "obligation_id": OBLIGATION,
            "source_version": version,
            "as_of": AT,
            "assessed": assessed,
            "verified": verified,
            "approved_relief": approved_relief,
            "remaining": remaining,
        }

    return coverage


@pytest.fixture
def snapshot_and_asset_stubs() -> tuple[Callable, Callable]:
    """C's snapshot and D's current asset use are independently scoped."""
    snapshot = frozenset({PERSON})

    def audience(person: UUID, edition: UUID, current_matches: frozenset[UUID]) -> bool:
        return edition == EDITION and person in snapshot and person in current_matches

    def asset(
        asset_ref: UUID, parent: UUID, purpose: Bucket, *, parent_allowed: bool, consent_current: bool
    ) -> UUID | None:
        if (
            (asset_ref, parent, purpose) == (ASSET, EDITION, Bucket.ANNOUNCEMENT)
            and parent_allowed
            and consent_current
        ):
            return ASSET
        return None

    return audience, asset


@pytest.fixture
def expiry_event() -> DomainEventV1:
    """B's committed-reference shape, without personal or payment data."""
    return DomainEventV1(
        kind=EventName.RESERVATION_EXPIRED,
        producer="events",
        effect_id=UUID(int=601),
        resource_id=RESERVATION,
        occurred_at=AT,
        correlation_id=UUID(int=602),
    )
