"""Shared local API and catalog fixtures for Package A integration tests."""

import os

import httpx
import pytest
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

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
async def component_finance(catalog):
    async with catalog.connect() as conn:
        return await conn.scalar(text("SELECT to_regnamespace('membership_fixture') IS NOT NULL"))


@pytest.fixture
def assessment_rows(component_finance):
    if component_finance:
        return "WITH assessments AS (SELECT * FROM membership_fixture.assessment)"
    return """
        WITH assessments AS (
            SELECT o.financial_obligation_id AS assessment_id, o.annual_fee_edition_id AS fee_edition_id,
                   t.annual_membership_id AS term_id, t.academic_year_id AS year_id,
                   s.person_id, o.assessed_amount AS amount, o.assessed_at
            FROM ldc_finance.financial_obligation o
            JOIN ldc_identity.annual_membership t USING (annual_membership_id)
            JOIN ldc_identity.membership_identity m USING (membership_identity_id)
            JOIN ldc_identity.student_identity s USING (student_identity_id)
        )
    """
