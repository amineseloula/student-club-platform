"""Signed application handles for the synthetic outbox and inbox services."""

import json
from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field
from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden
from app.db.database import Database
from app.security.authentication import VerifiedIdentity
from app.shared.events import DomainEventV1
from app.shared.values import Language, PageWindow


class Command(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    kind: Literal["foundation.ping.v1", "notification.synthetic.v1"]
    effect_id: UUID
    eligible_at: AwareDatetime
    attempt_limit: int = Field(default=4, ge=1, le=20)
    channel: Literal["in_app", "email"] = "in_app"
    language: Language = "en"
    purpose: Literal["synthetic.optional.v1", "synthetic.mandatory.v1"] = "synthetic.mandatory.v1"
    snapshot_id: UUID | None = None
    contract: DomainEventV1 | None = None


class Receipt(BaseModel):
    job_id: UUID
    replayed: bool


class Operations:
    """Use in the same transaction as the owning domain change and required audit."""

    def __init__(self, db: Database):
        self.db = db

    async def publish_synthetic(
        self, conn: AsyncConnection, identity: VerifiedIdentity, event: DomainEventV1, key: UUID
    ) -> Receipt:
        """Exercise an owner-declared event contract without enabling a business effect."""
        intent = Command(
            kind="foundation.ping.v1",
            effect_id=event.effect_id,
            eligible_at=event.occurred_at,
            contract=event,
        )
        return await self.submit(conn, identity, intent, key, event.correlation_id)

    async def audit_self(self, conn: AsyncConnection, identity: VerifiedIdentity, correlation: UUID) -> None:
        proof = await self.db.actor_parameters(conn, identity)
        await self.execute(
            conn,
            text("""
            SELECT ldc_service.audit_self(CAST(:identity AS jsonb), CAST(:correlation AS uuid))
        """),
            {"identity": json.dumps(proof), "correlation": correlation},
        )

    @staticmethod
    async def execute(connection: AsyncConnection, statement, parameters: dict):
        try:
            return await connection.scalar(statement, parameters)
        except DBAPIError as exc:
            code = getattr(exc.orig, "sqlstate", None)
            if code == "42501":
                raise forbidden() from None
            if code == "23505":
                raise ApiError(
                    409, "operation_conflict", "The operation key conflicts with an existing request."
                ) from None
            if code == "22023":
                raise ApiError(422, "invalid_operation", "The requested operation is unavailable.") from None
            raise

    async def submit(
        self,
        conn: AsyncConnection,
        identity: VerifiedIdentity,
        command: Command,
        key: UUID,
        correlation: UUID,
    ) -> Receipt:
        proof = await self.db.actor_parameters(conn, identity)
        result = await self.execute(
            conn,
            text("""
            SELECT ldc_service.submit(CAST(:identity AS jsonb), CAST(:command AS jsonb),
                                      CAST(:key AS uuid), CAST(:correlation AS uuid))
        """),
            {
                "identity": json.dumps(proof),
                "command": command.model_dump_json(),
                "key": str(key),
                "correlation": str(correlation),
            },
        )
        return Receipt.model_validate(result)

    async def cancel(
        self, conn: AsyncConnection, identity: VerifiedIdentity, job: UUID, correlation: UUID
    ) -> bool:
        proof = await self.db.actor_parameters(conn, identity)
        return bool(
            await self.execute(
                conn,
                text("""
            SELECT ldc_service.cancel(CAST(:identity AS jsonb), CAST(:job AS uuid), CAST(:correlation AS uuid))
        """),
                {"identity": json.dumps(proof), "job": str(job), "correlation": str(correlation)},
            )
        )

    async def inbox(
        self,
        conn: AsyncConnection,
        identity: VerifiedIdentity,
        page: PageWindow,
        mark: UUID | None = None,
    ) -> list[dict] | dict:
        proof = await self.db.actor_parameters(conn, identity)
        return await self.execute(
            conn,
            text("""
            SELECT ldc_service.inbox(CAST(:identity AS jsonb), CAST(:mark AS uuid),
              CAST(:before AS timestamptz), CAST(:before_id AS uuid), :page_size)
        """),
            {
                "identity": json.dumps(proof),
                "mark": mark,
                "before": page.before,
                "before_id": page.before_id,
                "page_size": page.limit,
            },
        )

    async def notification_history(
        self, conn: AsyncConnection, identity: VerifiedIdentity, page: PageWindow
    ) -> list[dict]:
        proof = await self.db.actor_parameters(conn, identity)
        return await self.execute(
            conn,
            text("""
            SELECT ldc_service.notification_history(
                CAST(:identity AS jsonb), CAST(:before AS timestamptz), CAST(:before_id AS uuid), :page_size)
            """),
            {
                "identity": json.dumps(proof),
                "before": page.before,
                "before_id": page.before_id,
                "page_size": page.limit,
            },
        )
