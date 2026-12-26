"""Narrow contracts and factual wording helpers for WP-C without modifying A/B/D/E."""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import datetime
from typing import Literal
from uuid import UUID

from app.shared.events import DomainEventV1, EventName
from app.shared.files import Bucket, FileService
from app.shared.values import Language, direction, localized, schedule_algiers

# Map existing DomainEventV1 kinds to C's producer source kinds (read-only contract).
EVENT_TO_SOURCE_KIND: dict[EventName, str] = {
    EventName.STUDENT_VERIFICATION_DECIDED: "verification_decision",
    EventName.MEMBERSHIP_APPROVED: "membership_decision",
    EventName.MEMBERSHIP_REJECTED: "membership_decision",
    EventName.PAYMENT_VERIFIED: "payment_verification",
    EventName.WAIVER_APPROVED: "waiver_decision",
    EventName.REGISTRATION_CONFIRMED: "event_registration",
    EventName.RESERVATION_EXPIRED: "seat_reservation",
}

DEFAULT_REMINDER_OFFSETS_SECONDS: tuple[int, ...] = (86400, 3600)


@dataclass(frozen=True)
class EventScheduleProjection:
    """Narrow read-only projection expected from WP-B (events)."""

    event_id: UUID
    event_schedule_id: UUID
    local_start_naive: datetime
    cancelled: bool = False


def compute_reminder_due_times_utc(
    local_start_naive: datetime,
    offsets_seconds: tuple[int, ...] = DEFAULT_REMINDER_OFFSETS_SECONDS,
) -> list[tuple[int, datetime]]:
    """Interpret Africa/Algiers wall time and return UTC reminder instants."""
    start_utc = schedule_algiers(local_start_naive)
    return [
        (offset, datetime.fromtimestamp(start_utc.timestamp() - offset, tz=start_utc.tzinfo))
        for offset in offsets_seconds
    ]


def domain_event_to_source_ref(event: DomainEventV1) -> tuple[str, UUID] | None:
    """Translate a reference-only DomainEventV1 into a C producer source lookup, or None if unsupported."""
    source_kind = EVENT_TO_SOURCE_KIND.get(event.kind)
    if source_kind is None:
        return None
    return source_kind, event.resource_id


def check_synthetic_attachment(
    files: FileService,
    actor: UUID,
    asset_id: UUID,
    *,
    is_public: bool,
    clearance_lookup: Callable[[UUID, bool], bool],
) -> bytes | None:
    """Reauthorize an attachment on every request through both D clearance and FileService."""
    if not clearance_lookup(asset_id, is_public):
        return None
    try:
        metadata = files.metadata(actor, asset_id)
        if metadata.purpose != Bucket.ANNOUNCEMENT:
            return None
        return files.download(actor, asset_id)
    except (KeyError, PermissionError):
        return None


def resolve_localized_fragment(
    variants: dict[Language, str],
    requested: Language | None = None,
) -> tuple[Language, Literal["ltr", "rtl"], str]:
    """Reuse shared EN -> FR -> AR fallback and direction helpers (D032)."""
    lang, text = localized(variants, requested)
    return lang, direction(lang), text
