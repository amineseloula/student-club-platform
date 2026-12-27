"""Pure non-PostgreSQL unit tests for WP-C schemas, adapters, rate limiter, and D032 localization."""

from datetime import UTC, datetime
from uuid import uuid4

import pytest
from pydantic import ValidationError

from app.modules.communications.adapters import (
    DEFAULT_REMINDER_OFFSETS_SECONDS,
    check_synthetic_attachment,
    compute_reminder_due_times_utc,
    domain_event_to_source_ref,
    resolve_localized_fragment,
)
from app.modules.communications.schemas import (
    AnnouncementCreate,
    ContactInquiryCreate,
    ManualReviewResolve,
    PreferenceUpdateItem,
)
from app.modules.communications.service import ContactRateLimiter
from app.shared.events import DomainEventV1, EventName
from app.shared.files import Bucket, FileService, Scan, UploadRule


def test_announcement_requires_unique_languages_and_valid_criteria():
    with pytest.raises(ValidationError):
        AnnouncementCreate(
            idempotency_key=uuid4(),
            editorial_title="Duplicate lang",
            translations=[
                {"language": "en", "subject": "A", "message": "B"},
                {"language": "en", "subject": "C", "message": "D"},
            ],
            criteria=[{"kind": "public"}],
        )
    with pytest.raises(ValidationError):
        AnnouncementCreate(
            idempotency_key=uuid4(),
            editorial_title="Empty role",
            translations=[{"language": "en", "subject": "A", "message": "B"}],
            criteria=[{"kind": "role", "roles": []}],
        )
    with pytest.raises(ValidationError):
        AnnouncementCreate(
            idempotency_key=uuid4(),
            editorial_title="Unexpected extra",
            translations=[{"language": "en", "subject": "A", "message": "B"}],
            criteria=[{"kind": "public"}],
            unexpected="blocked",
        )


def test_contact_inquiry_requires_explicit_consent_and_bounds():
    with pytest.raises(ValidationError):
        ContactInquiryCreate(
            idempotency_key="key-12345678",
            name="Alice",
            reply_address="alice@estin.dz",
            subject="Hello",
            message="Test inquiry",
            consent=False,
        )
    valid = ContactInquiryCreate(
        idempotency_key="key-12345678",
        name="Alice",
        reply_address="alice@estin.dz",
        subject="Hello",
        message="Test inquiry",
        consent=True,
    )
    assert valid.consent is True


def test_manual_review_attach_requires_target_and_message():
    with pytest.raises(ValidationError):
        ManualReviewResolve(resolution="attach")
    assert ManualReviewResolve(resolution="dismiss").resolution == "dismiss"


def test_preference_update_forbids_extra_fields():
    with pytest.raises(ValidationError):
        PreferenceUpdateItem(
            template_edition_id=uuid4(),
            channel="email",
            enabled=False,
            person_id=uuid4(),
        )


def test_reminder_due_times_convert_algiers_to_utc():
    # Africa/Algiers is UTC+1 year-round; 15:00 local == 14:00 UTC.
    due = dict(compute_reminder_due_times_utc(datetime(2030, 5, 10, 15, 0), DEFAULT_REMINDER_OFFSETS_SECONDS))
    assert due[86400] == datetime(2030, 5, 9, 14, 0, tzinfo=UTC)
    assert due[3600] == datetime(2030, 5, 10, 13, 0, tzinfo=UTC)


def test_localized_fallback_and_rtl_direction():
    assert resolve_localized_fragment({"fr": "Bonjour", "ar": "مرحبا"}, "en") == ("fr", "ltr", "Bonjour")
    assert resolve_localized_fragment({"ar": "مرحبا"}, "fr") == ("ar", "rtl", "مرحبا")


def test_domain_event_adapter_maps_known_events_without_touching_contracts():
    ev = DomainEventV1(
        kind=EventName.RESERVATION_EXPIRED,
        producer="events",
        effect_id=uuid4(),
        resource_id=uuid4(),
        occurred_at=datetime(2030, 1, 15, 10, tzinfo=UTC),
        correlation_id=uuid4(),
    )
    assert domain_event_to_source_ref(ev) == ("seat_reservation", ev.resource_id)


def test_contact_rate_limiter_enforces_window_and_bound():
    limiter = ContactRateLimiter(limit=2, window_seconds=60, max_clients=2)
    assert limiter.allow("10.0.0.1", now=100.0)
    assert limiter.allow("10.0.0.1", now=105.0)
    assert not limiter.allow("10.0.0.1", now=110.0)
    assert limiter.allow("10.0.0.2", now=110.0)
    # max_clients reached before window expiration.
    assert not limiter.allow("10.0.0.3", now=110.0)
    # After window expires, slot opens again.
    assert limiter.allow("10.0.0.1", now=161.0)


@pytest.mark.asyncio
async def test_synthetic_attachment_rechecks_clearance_and_quarantine():
    actor = uuid4()
    files = FileService(
        {Bucket.ANNOUNCEMENT: UploadRule(1024, frozenset({"application/pdf"}))},
        lambda *_args: True,
        synthetic_key=b"k" * 32,
    )
    asset = files.upload(actor, Bucket.ANNOUNCEMENT, "application/pdf", b"%PDF-1.4\nfixture")
    # Still quarantined -> denied.
    assert (
        check_synthetic_attachment(files, actor, asset, is_public=True, clearance_lookup=lambda *_: True)
        is None
    )

    class _CleanScanner:
        async def inspect(self, _content: bytes) -> Scan:
            return Scan.CLEAN

    await files.scan(actor, asset, _CleanScanner())
    files.release(actor, asset)
    # D clearance denied -> denied.
    assert (
        check_synthetic_attachment(files, actor, asset, is_public=True, clearance_lookup=lambda *_: False)
        is None
    )
    # Both authorized -> returns synthetic bytes.
    assert (
        check_synthetic_attachment(files, actor, asset, is_public=True, clearance_lookup=lambda *_: True)
        == b"%PDF-1.4\nfixture"
    )
