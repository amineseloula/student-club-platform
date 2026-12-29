"""Unit tests for Package B schemas and domain event contracts."""

from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.modules.events.schemas import (
    AdmissionPolicyUpsert,
    AttendanceRecordRequest,
    FeedbackSubmitRequest,
    ScheduleUpsert,
)
from app.shared.events import DomainEventV1, EventName


def test_schedule_rejects_invalid_windows():
    now = datetime(2030, 5, 1, 10, 0, tzinfo=UTC)
    with pytest.raises(ValidationError):
        ScheduleUpsert(
            start=now,
            finish=now - timedelta(hours=1),
            location="ESTIN Campus",
            registration_closes=now - timedelta(hours=2),
            cancellation_cutoff=now - timedelta(hours=2),
        )
    with pytest.raises(ValidationError):
        ScheduleUpsert(
            start=now,
            finish=now + timedelta(hours=2),
            location="ESTIN Campus",
            registration_closes=now + timedelta(minutes=30),
            cancellation_cutoff=now - timedelta(hours=1),
        )


def test_admission_policy_validates_capacity_and_dzd():
    policy = AdmissionPolicyUpsert(
        eligibility="verified_student",
        capacity_mode="finite",
        seat_limit=30,
        price="1500.5",
    )
    assert policy.price == "1500.50"

    with pytest.raises(ValidationError):
        AdmissionPolicyUpsert(capacity_mode="finite", seat_limit=None)
    with pytest.raises(ValidationError):
        AdmissionPolicyUpsert(capacity_mode="unlimited", seat_limit=10)
    with pytest.raises(ValidationError):
        AdmissionPolicyUpsert(capacity_mode="unlimited", price="-10.00")


def test_attendance_request_requires_method_specific_fields():
    with pytest.raises(ValidationError):
        AttendanceRecordRequest(method="qr")
    with pytest.raises(ValidationError):
        AttendanceRecordRequest(method="manual", registration_id=uuid4())

    qr = AttendanceRecordRequest(method="qr", credential_reference="TKT-123")
    assert qr.method == "qr"


def test_feedback_bounds_and_domain_events():
    with pytest.raises(ValidationError):
        FeedbackSubmitRequest(rating=6)
    ev = DomainEventV1(
        kind=EventName.REGISTRATION_CONFIRMED,
        producer="events",
        effect_id=uuid4(),
        resource_id=uuid4(),
        occurred_at=datetime.now(UTC),
        correlation_id=uuid4(),
    )
    assert ev.producer == "events"
