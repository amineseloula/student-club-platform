"""Run an independent local worker. Only the synthetic registry is enabled."""

import argparse
import asyncio
import logging
import signal

from app.core.config import Settings
from app.core.errors import ApiError
from app.db.database import Database
from app.modules.communications.worker import CommsWorker
from app.workers.runner import Worker


async def main(once: bool, lease_seconds: int) -> None:
    settings = Settings()
    if settings.environment != "local" or settings.worker_database_url is None:
        raise SystemExit("A local isolated worker database URL is required")
    db = Database(settings, worker=True)
    worker = Worker(db, lease_seconds=lease_seconds)
    communications = CommsWorker(db, capture=worker.capture, lease_seconds=lease_seconds, consume_events=True)
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()

    async def step():
        # Give both queues a turn even under sustained load.
        shared = await worker.step()
        comms = await communications.step()
        return comms or shared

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
