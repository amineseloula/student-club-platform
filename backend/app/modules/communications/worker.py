"""Local synthetic worker for WP-C jobs (no SMTP, email APIs, or hosted activation)."""

import asyncio
import logging
import random
from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, ValidationError
from sqlalchemy import text

from app.core.errors import ApiError
from app.db.database import Database
from app.shared.notifications import CaptureTransport, Message, RetryableDelivery, UncertainDelivery
from app.shared.values import Language, retry_delay

logger = logging.getLogger("ldc.comms.worker")
Result = Literal["succeeded", "suppressed", "transient", "terminal", "uncertain"]
CommsJobKind = Literal[
    "announcement.publish.synthetic.v1",
    "notification.comms.synthetic.v1",
    "reminder.synthetic.v1",
    "comms.reply.synthetic.v1",
]


class CommsClaim(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    job_id: UUID
    lease_id: UUID
    attempt: int = Field(ge=1, le=20)
    kind: CommsJobKind
    version: Literal[1]
    edition_id: UUID | None = None
    approval_id: UUID | None = None
    delivery_id: UUID | None = None
    attempt_id: UUID | None = None


class CommsDelivery(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    delivery_id: UUID
    channel: Literal["in_app", "email"]
    language: Language
    outcome: str
    content: dict
    eligible: bool


class ReplyAttemptPayload(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    attempt_id: UUID
    item_id: UUID
    conversation_id: UUID
    message: str


@dataclass(frozen=True)
class CommsStep:
    kind: str
    result: Result
    fenced: bool


class CommsWorker:
    """Consumes only C-owned synthetic jobs using bounded leases and CaptureTransport."""

    def __init__(
        self,
        db: Database,
        capture: CaptureTransport | None = None,
        *,
        lease_seconds: int = 30,
        consume_events: bool = False,
    ) -> None:
        if not db.worker or not 2 <= lease_seconds <= 300:
            raise ValueError("The communications worker requires its worker runtime group and bounded lease")
        self.db = db
        self.capture = capture if capture is not None else CaptureTransport()
        self.lease_seconds = lease_seconds
        self.consume_events = consume_events

    async def claim(self) -> CommsClaim | None:
        async with self.db.transaction() as conn:
            raw = await conn.scalar(
                text("SELECT ldc_comms_api.claim_job(:lease)"), {"lease": self.lease_seconds}
            )
        if raw is None:
            return None
        try:
            return CommsClaim.model_validate(raw)
        except ValidationError:
            logger.warning("comms_worker_invalid_job")
            return None

    async def finish(self, claim: CommsClaim, result: Result) -> bool:
        delay = int(retry_delay(claim.attempt, random.random).total_seconds()) if result == "transient" else 0
        fn = (
            "ldc_comms_api.finish_reply_attempt"
            if claim.kind == "comms.reply.synthetic.v1"
            else "ldc_comms_api.finish_job"
        )
        async with self.db.transaction() as conn:
            return bool(
                await conn.scalar(
                    text(f"SELECT {fn}(CAST(:job AS uuid), CAST(:lease AS uuid), :result, :delay)"),
                    {"job": claim.job_id, "lease": claim.lease_id, "result": result, "delay": delay},
                )
            )

    async def _begin_capture(self, claim: CommsClaim) -> bool:
        async with self.db.transaction() as conn:
            return bool(
                await conn.scalar(
                    text("SELECT ldc_comms_api.begin_capture(CAST(:job AS uuid), CAST(:lease AS uuid))"),
                    {"job": claim.job_id, "lease": claim.lease_id},
                )
            )

    async def _capture(self, message: Message) -> None:
        try:
            await self.capture.send(message)
        except (RetryableDelivery, UncertainDelivery):
            raise
        except Exception:
            raise UncertainDelivery() from None

    async def _publish_announcement(self, claim: CommsClaim) -> Result:
        async with self.db.transaction() as conn:
            outcome = await conn.scalar(
                text(
                    "SELECT ldc_comms_api.execute_scheduled_publish(CAST(:job AS uuid), CAST(:lease AS uuid))"
                ),
                {"job": claim.job_id, "lease": claim.lease_id},
            )
            result: Result = "succeeded" if outcome == "succeeded" else "suppressed"
            # Publication and its operation receipt commit together. A lost lease rolls back both.
            finished = await conn.scalar(
                text("SELECT ldc_comms_api.finish_job(CAST(:job AS uuid), CAST(:lease AS uuid), :result, 0)"),
                {"job": claim.job_id, "lease": claim.lease_id, "result": result},
            )
            if not finished:
                raise RetryableDelivery()
        return result

    async def _deliver_notice(self, claim: CommsClaim) -> Result:
        async with self.db.transaction() as conn:
            raw = await conn.scalar(
                text("SELECT ldc_comms_api.prepare_comms_delivery(CAST(:job AS uuid), CAST(:lease AS uuid))"),
                {"job": claim.job_id, "lease": claim.lease_id},
            )
        if raw is None:
            return "suppressed"
        delivery = CommsDelivery.model_validate(raw)
        if not delivery.eligible or delivery.delivery_id != claim.delivery_id:
            return "suppressed"
        if delivery.channel == "email":
            if not await self._begin_capture(claim):
                return "suppressed"
            # Synthetic in-memory capture only. No addresses, credentials, SMTP, or network.
            text_body = str(delivery.content.get("text") or "A synthetic LDC notification is ready.")
            await self._capture(Message(delivery.delivery_id, delivery.language, text_body))
        return "succeeded"

    async def _deliver_reply(self, claim: CommsClaim) -> Result:
        async with self.db.transaction() as conn:
            raw = await conn.scalar(
                text("SELECT ldc_comms_api.prepare_reply_attempt(CAST(:job AS uuid), CAST(:lease AS uuid))"),
                {"job": claim.job_id, "lease": claim.lease_id},
            )
        if raw is None:
            return "suppressed"
        payload = ReplyAttemptPayload.model_validate(raw)
        if payload.attempt_id != claim.attempt_id:
            return "suppressed"
        if not await self._begin_capture(claim):
            return "suppressed"
        # Synthetic capture keyed by attempt UUID. No outbound email sent.
        await self._capture(Message(payload.attempt_id, "en", payload.message))
        return "succeeded"

    async def step(self) -> CommsStep | None:
        if self.consume_events:
            try:
                async with self.db.transaction() as conn:
                    await conn.scalar(text("SELECT ldc_comms_api.consume_producer_events()"))
            except ApiError:
                logger.warning("comms_producer_queue_unavailable")
        claim = await self.claim()
        if claim is None:
            return None
        result: Result
        try:
            async with asyncio.timeout(self.lease_seconds - 1):
                if claim.kind == "announcement.publish.synthetic.v1":
                    result = await self._publish_announcement(claim)
                    return CommsStep(claim.kind, result, False)
                elif claim.kind in ("notification.comms.synthetic.v1", "reminder.synthetic.v1"):
                    result = await self._deliver_notice(claim)
                elif claim.kind == "comms.reply.synthetic.v1":
                    result = await self._deliver_reply(claim)
                else:
                    result = "terminal"
        except RetryableDelivery:
            result = "transient"
        except TimeoutError:
            result = "transient" if claim.kind == "announcement.publish.synthetic.v1" else "uncertain"
        except UncertainDelivery:
            result = "uncertain"
        except ApiError:
            result = "transient"
        except Exception:
            result = "terminal"
        finished = await self.finish(claim, result)
        logger.info("comms_worker_kind=%s outcome=%s lease_current=%s", claim.kind, result, finished)
        return CommsStep(claim.kind, result, not finished)
