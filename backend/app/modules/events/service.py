"""Guarded Events & Reservations service calling ldc_event_api."""

import json
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden, unavailable
from app.db.database import Database
from app.security.authentication import VerifiedIdentity
from app.shared.values import Language

PUBLIC_EVENTS = text("""
    SELECT ldc_event_api.public_events(
        :language,
        CAST(:category_id AS uuid),
        :window,
        :limit,
        CAST(:before AS timestamptz),
        CAST(:before_id AS uuid)
    )
""")
PUBLIC_EVENT_DETAIL = text("""
    SELECT ldc_event_api.public_event_detail(CAST(:event_id AS uuid), :language)
""")
STAFF_EVENTS = text("""
    SELECT ldc_event_api.staff_events(CAST(:identity AS jsonb), :language)
""")
CATALOG_COMMAND = text("""
    SELECT ldc_event_api.catalog_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
REGISTRATION_COMMAND = text("""
    SELECT ldc_event_api.registration_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
MY_REGISTRATIONS = text("""
    SELECT ldc_event_api.my_registrations(CAST(:identity AS jsonb), :language)
""")
MY_TICKET = text("""
    SELECT ldc_event_api.my_ticket(CAST(:identity AS jsonb), CAST(:registration_id AS uuid))
""")
EVENT_ATTENDEES = text("""
    SELECT ldc_event_api.event_attendees(CAST(:identity AS jsonb), CAST(:event_id AS uuid))
""")
MY_CERTIFICATE = text("""
    SELECT ldc_event_api.my_certificate(CAST(:identity AS jsonb), CAST(:registration_id AS uuid))
""")
ATTENDANCE_COMMAND = text("""
    SELECT ldc_event_api.attendance_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")

ERRORS: dict[str, tuple[int, str]] = {
    "unauthorized": (401, "Authentication is required."),
    "forbidden": (403, "You do not have permission to perform this action."),
    "not_found": (404, "The requested event or registration could not be found."),
    "conflict": (409, "The resource state conflicts with this operation."),
    "capacity_full": (409, "No seats remain and waiting list is disabled."),
    "registration_closed": (409, "Registration is not currently open for this event."),
    "cancellation_cutoff_passed": (409, "The cancellation cutoff has passed."),
    "payment_required": (409, "Full verified payment or approved relief is required before confirmation."),
    "invalid_input": (422, "The supplied event payload is invalid."),
    "dependency_unavailable": (503, "A required eligibility or finance service is temporarily unavailable."),
}


class EventsService:
    def __init__(
        self,
        db: Database,
        connection: AsyncConnection,
        identity: VerifiedIdentity | None,
        request_id: UUID,
    ) -> None:
        self._db = db
        self._conn = connection
        self._identity = identity
        self._request_id = request_id

    def _identity_json(self) -> str:
        if self._identity is None:
            raise ApiError(401, "unauthorized", "Authentication is required.")
        return json.dumps(self._identity.database_claims())

    def _unwrap(self, result: object) -> dict:
        if not isinstance(result, dict):
            raise unavailable()
        if "error" in result:
            code = str(result["error"])
            status, message = ERRORS.get(code, (400, "Event operation failed."))
            raise ApiError(status, code, message)
        return result

    async def _call(self, query, params: dict) -> dict:
        try:
            row = await self._conn.scalar(query, params)
        except DBAPIError as exc:
            msg = str(getattr(exc, "orig", exc))
            if "unauthorized" in msg:
                raise ApiError(401, "unauthorized", "Authentication is required.") from None
            if "forbidden" in msg:
                raise forbidden() from None
            raise unavailable() from None
        return self._unwrap(row)

    async def public_events(
        self,
        *,
        language: Language = "en",
        category_id: UUID | None = None,
        window: str = "all",
        limit: int = 20,
        before=None,
        before_id: UUID | None = None,
    ) -> dict:
        return await self._call(
            PUBLIC_EVENTS,
            {
                "language": language,
                "category_id": str(category_id) if category_id else None,
                "window": window,
                "limit": limit,
                "before": before.isoformat() if before else None,
                "before_id": str(before_id) if before_id else None,
            },
        )

    async def public_event_detail(self, event_id: UUID, *, language: Language = "en") -> dict:
        return await self._call(
            PUBLIC_EVENT_DETAIL,
            {"event_id": str(event_id), "language": language},
        )

    async def staff_events(self, *, language: Language = "en") -> dict:
        return await self._call(
            STAFF_EVENTS,
            {"identity": self._identity_json(), "language": language},
        )

    async def catalog_command(self, operation: str, body: dict) -> dict:
        return await self._call(
            CATALOG_COMMAND,
            {
                "identity": self._identity_json(),
                "operation": operation,
                "body": json.dumps(body, default=str),
                "correlation": str(self._request_id),
            },
        )

    async def registration_command(self, operation: str, body: dict) -> dict:
        return await self._call(
            REGISTRATION_COMMAND,
            {
                "identity": self._identity_json(),
                "operation": operation,
                "body": json.dumps(body, default=str),
                "correlation": str(self._request_id),
            },
        )

    async def my_registrations(self, *, language: Language = "en") -> dict:
        return await self._call(
            MY_REGISTRATIONS,
            {"identity": self._identity_json(), "language": language},
        )

    async def my_ticket(self, registration_id: UUID) -> dict:
        return await self._call(
            MY_TICKET,
            {"identity": self._identity_json(), "registration_id": str(registration_id)},
        )

    async def event_attendees(self, event_id: UUID) -> dict:
        return await self._call(
            EVENT_ATTENDEES,
            {"identity": self._identity_json(), "event_id": str(event_id)},
        )

    async def my_certificate(self, registration_id: UUID) -> dict:
        return await self._call(
            MY_CERTIFICATE,
            {"identity": self._identity_json(), "registration_id": str(registration_id)},
        )

    async def attendance_command(self, operation: str, body: dict) -> dict:
        return await self._call(
            ATTENDANCE_COMMAND,
            {
                "identity": self._identity_json(),
                "operation": operation,
                "body": json.dumps(body, default=str),
                "correlation": str(self._request_id),
            },
        )
