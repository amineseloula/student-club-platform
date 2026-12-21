"""Serve the real disposable FastAPI application to Playwright with fixture Auth only."""

import asyncio
import json
import os
import socket
import subprocess
from contextlib import aclosing
from threading import Thread
from time import monotonic, sleep

import httpx
import uvicorn
from conftest import Provider, target
from run_isolated_postgres import ROOT

from app.main import create_app

FRONTEND_PORT = 4179
SUBJECTS = (1, 4, 5, 6, 7, 318, 319, 320, 321, 421)


async def checked_settings():
    async with aclosing(target.__wrapped__()) as context:
        settings, _ = await anext(context)
        return settings.model_copy(
            update={"cors_origins": (f"http://127.0.0.1:{FRONTEND_PORT}",), "rate_limit": 500}
        )


def main():
    if os.name == "nt":
        asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy())
    settings = asyncio.run(checked_settings())
    provider = Provider()
    app = create_app(settings, auth_transport=httpx.MockTransport(provider))
    server = uvicorn.Server(
        uvicorn.Config(
            app, log_level="warning", access_log=False, loop="asyncio", timeout_graceful_shutdown=5
        )
    )
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
        listener.bind(("127.0.0.1", 0))
        port = listener.getsockname()[1]

        def serve():
            with asyncio.Runner(loop_factory=asyncio.SelectorEventLoop) as loop:
                loop.run(server.serve(sockets=[listener]))

        service = Thread(target=serve, daemon=True)
        service.start()
        try:
            deadline = monotonic() + 15
            while not server.started and service.is_alive() and monotonic() < deadline:
                sleep(0.05)
            if not server.started:
                raise RuntimeError("Disposable browser API did not start")
            base_url = f"http://127.0.0.1:{port}"
            httpx.get(f"{base_url}/health/ready", timeout=10, trust_env=False).raise_for_status()
            browser_env = {
                k: v
                for k, v in os.environ.items()
                if not k.startswith(("LDC_TEST_", "LDC_DB_", "SUPABASE_")) and k != "DATABASE_URL"
            }
            browser_env.update(
                LDC_A7_LIVE_API=base_url,
                LDC_A7_FRONTEND_PORT=str(FRONTEND_PORT),
                LDC_A7_SESSIONS=json.dumps({str(subject): provider.token(subject) for subject in SUBJECTS}),
            )
            subprocess.run(
                ["node", "tests/run-browser.js", "identity-live.spec.js", "--workers=1"],
                cwd=ROOT / "frontend",
                env=browser_env,
                timeout=180,
                check=True,
            )
        finally:
            server.should_exit = True
            service.join(timeout=10)


if __name__ == "__main__":
    main()
