from datetime import UTC, datetime
from decimal import Decimal
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.shared.events import DomainEventV1, EventName
from app.shared.notifications import CaptureTransport, UncertainDelivery, render_synthetic
from app.shared.values import (
    PageWindow,
    algiers,
    allowed_name,
    direction,
    dzd,
    localized,
    retry_delay,
    schedule_algiers,
)


@pytest.mark.parametrize("value", [0.1, "2.001", "2e3", Decimal("NaN"), Decimal("0.001")])
def test_reject_inexact_money(value):
    with pytest.raises(ValueError):
        dzd(value)


def test_decimal_time_and_language():
    assert dzd("0.10") + dzd(Decimal("0.20")) == Decimal("0.30")
    local_time = datetime(2026, 12, 16, 12)
    universal = schedule_algiers(local_time)
    assert universal == datetime(2026, 12, 16, 11, tzinfo=UTC)
    assert algiers(universal).replace(tzinfo=None) == local_time
    assert localized({"en": "approved", "ar": "approved"}, "fr") == ("en", "approved")
    assert localized({"ar": "approved"}) == ("ar", "approved")
    assert direction("ar") == "rtl"
    assert retry_delay(19, lambda: 1).total_seconds() == 900
    assert retry_delay(2, lambda: 0).total_seconds() == 2


def test_pagination_filters_and_event_contract():
    assert PageWindow(limit=100).limit == 100
    with pytest.raises(ValidationError):
        PageWindow(before_id=uuid4())
    with pytest.raises(ValidationError):
        PageWindow(limit=101)
    assert allowed_name("created", {"created": object()}) is not None
    with pytest.raises(ValueError):
        allowed_name("deleted", {"created": object()})
    event = {
        "kind": EventName.MEMBERSHIP_APPROVED,
        "effect_id": uuid4(),
        "resource_id": uuid4(),
        "occurred_at": datetime.now(UTC),
        "correlation_id": uuid4(),
    }
    assert DomainEventV1(producer="identity", **event).version == 1
    with pytest.raises(ValidationError):
        DomainEventV1(producer="finance", **event)


async def test_capture_is_idempotent_for_fixed_rendering():
    capture = CaptureTransport()
    delivery = uuid4()
    await capture.send(render_synthetic(delivery, "fr"))
    await capture.send(render_synthetic(delivery, "fr"))
    assert len(capture.deliveries) == 1
    with pytest.raises(UncertainDelivery):
        await capture.send(render_synthetic(delivery, "ar"))
