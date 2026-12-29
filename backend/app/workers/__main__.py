"""Run an independent local worker. Only the synthetic registry is enabled."""

import argparse
import asyncio
import logging
import signal

from sqlalchemy import text

from app.core.config import Settings
from app.core.errors import ApiError
from app.db.database import Database
from app.modules.communications.worker import CommsWorker
from app.modules.events.worker import EventsWorker
from app.workers.runner import Worker


async def main(once: bool, lease_seconds: int) -> None:
    settings = Settings()
    if settings.environment != "local" or settings.worker_database_url is None:
        raise SystemExit("A local isolated worker database URL is required")
    db = Database(settings, worker=True)
    worker = Worker(db, lease_seconds=lease_seconds)
    communications = CommsWorker(db, capture=worker.capture, lease_seconds=lease_seconds, consume_events=True)
    events = EventsWorker(db)
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()

    async def step():
        # Give both queues a turn even under sustained load.
        shared = await worker.step()
        comms = await communications.step()
        evts = await events.step()
        async with db.transaction() as connection:
            cms = None
            # C cutovers deliberately start the same worker before D is installed.
            if await connection.scalar(
                text(
                    "SELECT EXISTS(SELECT FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='ldc_content_api' AND p.proname='run_due_publication')"
                )
            ):
                published = await connection.scalar(text("SELECT ldc_content_api.run_due_publication()"))
                cleaned = await connection.scalar(text("SELECT ldc_content_api.run_asset_cleanup()"))
                cms = True if published or cleaned else None
        return comms or shared or cms or evts

    def shutdown(*_) -> None:
        loop.call_soon_threadsafe(stop.set)

    handlers = {sig: signal.signal(sig, shutdown) for sig in (signal.SIGINT, signal.SIGTERM)}
    try:
        await db.ready()
        if once:
            result = await step()
            print("No due work." if result is None else "A synthetic job was processed.")
        else:
            await worker.run(stop, step=step)
    except ApiError:
        raise SystemExit("The restricted worker database interface is unavailable") from None
    finally:
        await db.close()
        for sig, previous in handlers.items():
            signal.signal(sig, previous)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--once", action="store_true")
    parser.add_argument("--lease-seconds", type=int, default=30)
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(name)s %(message)s")
    asyncio.run(main(args.once, args.lease_seconds), loop_factory=asyncio.SelectorEventLoop)
