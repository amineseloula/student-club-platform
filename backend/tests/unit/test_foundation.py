import logging

import httpx
import pytest
from pydantic import ValidationError

from app.core.config import Settings
from app.main import create_app


@pytest.mark.parametrize(
    "kwargs",
    [
        {"environment": "staging", "auth_enabled": True},
        {"environment": "production", "docs_password": "fixture-long-password"},
        {"environment": "staging", "database_url": "postgresql+psycopg://runtime@server.invalid/db"},
        {"database_url": "postgresql+psycopg://postgres@server.invalid/db"},
        {"database_url": "postgresql+psycopg://runtime@server.invalid:6543/db"},
        {"cors_origins": ["*"]},
        {"cors_origins": ["https://example.invalid/path"]},
        {"trusted_proxies": ["0.0.0.0/0"]},
        {"max_body_bytes": 0},
    ],
)
def test_insecure_settings_are_rejected(kwargs):
    with pytest.raises(ValidationError):
        Settings(**kwargs)


async def test_lifespan_health_request_id_and_redaction(caplog):
    caplog.set_level(logging.INFO, logger="ldc.request")
    app = create_app()
    inner = app.app.app
    async with (
        inner.router.lifespan_context(inner),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite") as client,
    ):
        response = await client.get(
            "/health/live?marker=private-fixture-query",
            headers={"authorization": "Bearer private-fixture-token"},
        )
        assert response.json() == {"status": "ok"}
        assert response.headers["x-request-id"] and response.headers["server-timing"]
        assert response.headers["x-content-type-options"] == "nosniff"
        assert (await client.get("/health/ready")).status_code == 503
        assert (await client.get("/api/v1/me")).status_code == 503
        assert (await client.get("/docs")).status_code == 404
        assert (await client.get("/private-fixture-path")).status_code == 404
    assert inner.state.auth.client.is_closed
    assert "private-fixture" not in "\n".join(r.message for r in caplog.records)
    assert "http_request" in caplog.text


async def test_docs_and_limits_and_cors():
    app = create_app(
        Settings(
            docs_password="fixture-long-password",
            cors_origins=("https://frontend.invalid",),
            max_body_bytes=4,
            rate_limit=7,
        )
    )
    inner = app.app.app
    async with (
        inner.router.lifespan_context(inner),
        httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://suite") as client,
    ):
        assert (await client.get("/docs")).status_code == 401
        schema = await client.get("/openapi.json", auth=("developer", "fixture-long-password"))
        assert schema.status_code == 200
        assert schema.json()["paths"]["/api/v1/me"]["get"]["security"] == [{"HTTPBearer": []}]
        assert (await client.post("/health/live", content="oversize")).status_code == 413
        assert (await client.get("/health/live", headers={"content-length": "bogus"})).status_code == 422
        assert (await client.get("/health/live", headers={"origin": "https://frontend.invalid"})).headers[
            "access-control-allow-origin"
        ] == "https://frontend.invalid"
        assert (
            "access-control-allow-origin"
            not in (await client.get("/health/live", headers={"origin": "https://other.invalid"})).headers
        )
        preflight = await client.options(
            "/api/v1/me",
            headers={
                "origin": "https://frontend.invalid",
                "access-control-request-method": "GET",
            },
        )
        assert preflight.status_code == 200 and preflight.headers["x-request-id"]
        limited = await client.get("/health/live", headers={"x-forwarded-for": "1.2.3.4"})
        assert limited.status_code == 429 and limited.headers["retry-after"]


@pytest.mark.asyncio
async def test_trusted_proxy_only_accepts_nearest_untrusted_address():
    options = Settings(rate_limit=1, trusted_proxies=("10.1.0.0/24",))
    async with httpx.AsyncClient(
        base_url="http://suite",
        transport=httpx.ASGITransport(app=create_app(options), client=("10.1.0.2", 80)),
    ) as client:
        assert (
            await client.get("/health/live", headers={"x-forwarded-for": "192.0.2.1, 198.51.100.1"})
        ).status_code == 200
        assert (
            await client.get("/health/live", headers={"x-forwarded-for": "192.0.2.2, 198.51.100.1"})
        ).status_code == 429
