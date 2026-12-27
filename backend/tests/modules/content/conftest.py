"""End-to-end PostgreSQL + FastAPI verification for Package D (D1-D4)."""

import httpx
import pytest

from app.db.database import Database
from app.main import create_app


@pytest.fixture
async def pg_app_client(target, provider):
    settings = target[0].model_copy(update={"pool_size": 4})
    app_boundary = create_app(settings, auth_transport=provider.transport)
    fastapi_app = app_boundary.app.app
    async with fastapi_app.router.lifespan_context(fastapi_app):
        transport = httpx.ASGITransport(app=app_boundary)
        async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
            yield client, provider.state, settings
            # Verify Database class readiness too
            assert isinstance(fastapi_app.state.database, Database)
