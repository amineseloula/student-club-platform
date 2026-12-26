"""PostgreSQL job execution with committed claims and fenced outcomes."""

import asyncio
import logging
import random
from collections.abc import Awaitable, Callable
from dataclasses import dataclass
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, ValidationError, model_validator
from sqlalchemy import text

from app.core.errors import ApiError
from app.db.database import Database
from app.shared.notifications import CaptureTransport, RetryableDelivery, UncertainDelivery, render_synthetic
from app.shared.values import Language, retry_delay

logger = logging.getLogger("ldc.worker")
Result = Literal["succeeded", "suppressed", "transient", "terminal", "uncertain"]


class Claim(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    job_id: UUID
    lease_id: UUID
    attempt: int = Field(ge=1, le=20)
    kind: Literal["foundation.ping.v1", "notification.synthetic.v1"]
    version: Literal[1]
    delivery_id: UUID | None = None

    @model_validator(mode="after")
    def delivery_matches_kind(self) -> "Claim":
        if (self.kind == "notification.synthetic.v1") != (self.delivery_id is not None):
            raise ValueError("Delivery reference does not match the kind")
        return self


class Delivery(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)
    delivery_id: UUID
    channel: Literal["email", "in_app"]
    language: Language
    eligible: bool


Handler = Callable[[Claim], Awaitable[Result]]


@dataclass(frozen=True)
class Step:
    result: Result
    fenced: bool


class Worker:
    def __init__(self, db: Database, capture: CaptureTransport | None = None, *, lease_seconds: int = 30):
        if not db.worker or not 2 <= lease_seconds <= 300:
            raise ValueError("The worker requires its own runtime group and a bounded lease")
        self.db = db
        self.capture = capture if capture is not None else CaptureTransport()
        self.lease_seconds = lease_seconds
        self.handlers: dict[str, Handler] = {
            "foundation.ping.v1": self.ping,
            "notification.synthetic.v1": self.notify,
        }

    async def claim(self) -> Claim | None:
        async with self.db.transaction() as conn:
            raw = await conn.scalar(text("SELECT ldc_service.claim(:lease)"), {"lease": self.lease_seconds})
        if raw is None:
            return None
        try:
            return Claim.model_validate(raw)
        except ValidationError:
            # A malformed trusted-store record is never dispatched. A bounded lease still applies.
            logger.warning("worker_invalid_job")
            return None

    async def finish(self, claim: Claim, result: Result) -> bool:
        delay = int(retry_delay(claim.attempt, random.random).total_seconds()) if result == "transient" else 0
        async with self.db.transaction() as conn:
            return bool(
                await conn.scalar(
                    text("""
                SELECT ldc_service.finish(CAST(:job AS uuid),CAST(:lease AS uuid),:result,:delay)
            """),
                    {"job": claim.job_id, "lease": claim.lease_id, "result": result, "delay": delay},
                )
            )

    async def ping(self, claim: Claim) -> Result:
        return "succeeded"

    async def notify(self, claim: Claim) -> Result:
        async with self.db.transaction() as conn:
            raw = await conn.scalar(
                text("""
                SELECT ldc_service.prepare_delivery(CAST(:job AS uuid),CAST(:lease AS uuid))
            """),
                {"job": claim.job_id, "lease": claim.lease_id},
            )
        if raw is None:
            return "suppressed"
        delivery = Delivery.model_validate(raw)
        if not delivery.eligible or delivery.delivery_id != claim.delivery_id:
            return "suppressed"
        if delivery.channel == "email":
            await self.capture.send(render_synthetic(delivery.delivery_id, delivery.language))
        return "succeeded"

    async def step(self) -> Step | None:
        claim = await self.claim()
        if claim is None:
            return None
        result: Result
        try:
            async with asyncio.timeout(self.lease_seconds - 1):
                result = await self.handlers[claim.kind](claim)
        except RetryableDelivery:
            result = "transient"
        except (TimeoutError, UncertainDelivery):
            result = "uncertain"
        except ApiError:
            result = "transient"
        except Exception:
            result = "terminal"
        finished = await self.finish(claim, result)
        logger.info("worker_outcome=%s lease_current=%s", result, finished)
        return Step(result, not finished)

    async def run(
        self,
        stop: asyncio.Event,
        *,
        poll_seconds: float = 1,
        step: Callable[[], Awaitable[object | None]] | None = None,
    ) -> None:
        if not 0.05 <= poll_seconds <= 60:
            raise ValueError("Invalid poll interval")
        while not stop.is_set():
            try:
                if await (step or self.step)() is not None:
                    continue
            except ApiError:
                logger.warning("worker_database_unavailable")
            try:
                await asyncio.wait_for(stop.wait(), timeout=poll_seconds)
            except TimeoutError:
                pass
