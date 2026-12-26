"""Shared API and DB fixtures for WP-C integration tests."""

import os

import httpx
import pytest
from sqlalchemy.ext.asyncio import create_async_engine

from app.core.config import Settings
from app.db.database import Database
from app.main import create_app


@pytest.fixture
async def api(target, provider):
    settings, _ = target
    app = create_app(
        settings.model_copy(update={"pool_size": 4, "io_timeout_seconds": 10}),
        auth_transport=provider.transport,
    )
    fastapi_app = app.app.app
    async with (
        fastapi_app.router.lifespan_context(fastapi_app),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite/api/v1/") as client,
    ):

        async def request(method, path, subject=None, *, claims=None, **kwargs):
            headers = (
                {"Authorization": f"Bearer {provider.state.token(subject, extra=claims)}"} if subject else {}
            )
            return await client.request(method, path, headers=headers, **kwargs)

        yield request


@pytest.fixture
async def catalog(target):
    engine = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        yield engine
    finally:
        await engine.dispose()


@pytest.fixture
async def comms_worker_db():
    db = Database(Settings(worker_database_url=os.environ["LDC_TEST_WORKER_URL"]), worker=True)
    try:
        yield db
    finally:
        await db.close()
