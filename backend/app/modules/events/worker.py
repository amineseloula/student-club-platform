"""Local worker for Package B: expire due unpaid seat holds and promote FIFO waitlist."""

from sqlalchemy import text

from app.db.database import Database


class EventsWorker:
    def __init__(self, db: Database) -> None:
        self._db = db

    async def step(self) -> bool | None:
        async with self._db.transaction() as connection:
            exists = await connection.scalar(
                text(
                    "SELECT EXISTS(SELECT FROM pg_catalog.pg_proc p "
                    "JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace "
                    "WHERE n.nspname='ldc_event_api' AND p.proname='expire_due_reservations')"
                )
            )
            if not exists:
                return None
            result = await connection.scalar(text("SELECT ldc_event_api.expire_due_reservations()"))
            if isinstance(result, dict) and (result.get("expired", 0) > 0 or result.get("promoted", 0) > 0):
                return True
        return None
