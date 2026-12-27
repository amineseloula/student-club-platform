"""Service layer bridging FastAPI routes and guarded ldc_comms_api PostgreSQL operations."""

import json
import time
from collections import OrderedDict
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden, unavailable
from app.db.database import Database
from app.security.authentication import VerifiedIdentity

# Permission codes coordinated for WP-C (seeded in isolated C test fixtures;
# production seeding requires team-lead approval via WP-A governance).
COMMS_EDIT_PERMISSION = ("communications.edit", "edit", "announcement")
COMMS_PUBLISH_PERMISSION = ("communications.publish", "publish", "announcement")
NOTIFICATIONS_SELF_PERMISSION = ("notifications.self", "read", "notification")
INBOX_READ_PERMISSION = ("inbox.read", "read", "contact_conversation")
INBOX_REPLY_PERMISSION = ("inbox.reply", "reply", "contact_conversation")

PUBLIC_ANNOUNCEMENTS = text("""
    SELECT ldc_comms_api.public_announcements(
        :locale, CAST(:before AS timestamptz), CAST(:before_id AS uuid), :page_size
    )
""")
PUBLIC_ANNOUNCEMENT_DETAIL = text("""
    SELECT ldc_comms_api.public_announcement_detail(CAST(:edition_id AS uuid), :locale)
""")
ANNOUNCEMENT_COMMAND = text("""
    SELECT ldc_comms_api.announcement_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
PREFERENCE_COMMAND = text("""
    SELECT ldc_comms_api.preference_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
NOTIFICATION_COMMAND = text("""
    SELECT ldc_comms_api.notification_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
STAGE_PRODUCER_NOTICE = text("""
    SELECT ldc_comms_api.stage_producer_notice(
        CAST(:identity AS jsonb), CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
REMINDER_COMMAND = text("""
    SELECT ldc_comms_api.reminder_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")
SUBMIT_CONTACT_INQUIRY = text("""
    SELECT ldc_comms_api.submit_contact_inquiry(CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
CONTACT_COMMAND = text("""
    SELECT ldc_comms_api.contact_command(
        CAST(:identity AS jsonb), :operation, CAST(:body AS jsonb), CAST(:correlation AS uuid)
    )
""")

ERRORS: dict[str, tuple[int, str]] = {
    "not_found": (404, "The requested communication record could not be found."),
    "conflict": (409, "The record has changed. Reload before trying again."),
    "edition_immutable": (409, "Approved editions are immutable. Create a new revision instead."),
    "translation_required": (422, "At least one localized translation is required."),
    "audience_required": (422, "At least one audience criterion is required."),
    "invalid_audience_role": (422, "One or more selected roles are invalid."),
    "invalid_audience_event": (422, "One or more selected events are invalid."),
    "attachment_not_cleared": (403, "One or more attachments are not cleared for this visibility."),
    "invalid_schedule_time": (422, "Scheduled publication time must be in the future."),
    "essential_preference_locked": (422, "Essential notifications cannot be disabled."),
    "template_unavailable": (503, "No active notification template is available for this event."),
    "cross_thread_item": (422, "Read progress must reference an item in the same conversation."),
    "invalid_input": (422, "The supplied request data is invalid."),
    "invalid_operation": (422, "The requested operation is unavailable."),
    "comms_unavailable": (503, "The communications service is unavailable in this environment."),
}


class ContactRateLimiter:
    """Dedicated endpoint-scoped, bounded in-memory limiter for public contact inquiries."""

    def __init__(self, *, limit: int = 5, window_seconds: int = 300, max_clients: int = 5000) -> None:
        self.limit = limit
        self.window_seconds = window_seconds
        self.max_clients = max_clients
        self.clients: OrderedDict[str, tuple[float, int]] = OrderedDict()

    def allow(self, client_key: str, now: float | None = None) -> bool:
        current = time.monotonic() if now is None else now
        while self.clients and current - next(iter(self.clients.values()))[0] >= self.window_seconds:
            self.clients.popitem(last=False)
        entry = self.clients.get(client_key)
        if entry is None:
            if len(self.clients) >= self.max_clients:
                return False
            self.clients[client_key] = (current, 1)
            return True
        started, count = entry
        if count >= self.limit:
            return False
        self.clients[client_key] = (started, count + 1)
        return True


def _map_db_error(exc: DBAPIError) -> ApiError:
    sqlstate = getattr(exc.orig, "sqlstate", None)
    message = str(getattr(exc.orig, "diag", None) and exc.orig.diag.message_primary or exc.orig).strip()
    if sqlstate == "42501":
        if message == "attachment_not_cleared":
            return ApiError(*ERRORS["attachment_not_cleared"])
        return forbidden()
    if sqlstate == "55000":
        return unavailable()
    if sqlstate == "23505":
        return ApiError(409, "conflict", ERRORS["conflict"][1])
    if sqlstate == "22023":
        if message in ERRORS:
            status, detail = ERRORS[message]
            return ApiError(status, message, detail)
        return ApiError(422, "invalid_input", ERRORS["invalid_input"][1])
    if message in ERRORS:
        status, detail = ERRORS[message]
        return ApiError(status, message, detail)
    return unavailable()


class CommunicationsService:
    """Executes guarded ldc_comms_api operations in the caller's request transaction."""

    def __init__(
        self,
        db: Database,
        connection: AsyncConnection,
        correlation_id: str,
        identity: VerifiedIdentity | None = None,
    ) -> None:
        self.db = db
        self.connection = connection
        self.correlation_id = correlation_id
        self.identity = identity

    async def _scalar(self, statement, params: dict):
        try:
            return await self.connection.scalar(statement, params)
        except DBAPIError as exc:
            raise _map_db_error(exc) from None

    async def _proof(self, *, operation: str | None = None) -> dict:
        if self.identity is None:
            raise forbidden()
        return await self.db.actor_parameters(self.connection, self.identity, operation=operation)

    async def public_announcements(
        self, *, locale: str, before=None, before_id: UUID | None = None, limit: int = 20
    ) -> list[dict]:
        return await self._scalar(
            PUBLIC_ANNOUNCEMENTS,
            {
                "locale": locale,
                "before": before,
                "before_id": before_id,
                "page_size": limit,
            },
        )

    async def public_announcement_detail(self, edition_id: UUID, *, locale: str) -> dict:
        return await self._scalar(
            PUBLIC_ANNOUNCEMENT_DETAIL,
            {"edition_id": edition_id, "locale": locale},
        )

    async def announcement(self, operation: str, body: dict | None = None, *, write: bool = False):
        proof = await self._proof(operation=f"comms.{operation}" if write else None)
        return await self._scalar(
            ANNOUNCEMENT_COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def synthetic_attachment(self, edition, asset):
        if not await self.connection.scalar(
            text("SELECT to_regprocedure('ldc_comms_api.attachment_bytes(jsonb,uuid,uuid,uuid)') IS NOT NULL")
        ):
            return None
        proof = await self._proof() if self.identity else None
        return await self._scalar(
            text("""
            SELECT ldc_comms_api.attachment_bytes(CAST(:identity AS jsonb),:edition,:asset,CAST(:request AS uuid))
        """),
            {
                "identity": json.dumps(proof) if proof else None,
                "edition": edition,
                "asset": asset,
                "request": self.correlation_id,
            },
        )

    async def preferences(self, operation: str, body: dict | None = None, *, write: bool = False):
        proof = await self._proof(operation="comms.preferences.put" if write else None)
        return await self._scalar(
            PREFERENCE_COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def notifications(self, operation: str, body: dict | None = None, *, write: bool = False):
        proof = await self._proof(operation=f"comms.notification.{operation}" if write else None)
        return await self._scalar(
            NOTIFICATION_COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def stage_producer_notice(self, body: dict):
        proof = await self._proof(operation="comms.notice.stage")
        return await self._scalar(
            STAGE_PRODUCER_NOTICE,
            {
                "identity": json.dumps(proof),
                "body": json.dumps(body, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def reminder(self, operation: str, body: dict):
        proof = await self._proof(operation=f"comms.reminder.{operation}")
        return await self._scalar(
            REMINDER_COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def submit_contact_inquiry(self, body: dict) -> dict:
        return await self._scalar(
            SUBMIT_CONTACT_INQUIRY,
            {
                "body": json.dumps(body, default=str),
                "correlation": self.correlation_id,
            },
        )

    async def contact(self, operation: str, body: dict | None = None, *, write: bool = False):
        proof = await self._proof(operation=f"comms.contact.{operation}" if write else None)
        return await self._scalar(
            CONTACT_COMMAND,
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}, default=str),
                "correlation": self.correlation_id,
            },
        )
