"""PostgreSQL integration tests for Package D migrations 060-062."""

from uuid import uuid4

import pytest
from sqlalchemy import text


@pytest.mark.postgres
@pytest.mark.asyncio
async def test_content_migrations_and_guarded_interfaces(target):
    """Verify ldc_content_api functions exist and public reads return safe defaults."""
    _, db = target
    async with db.transaction() as pg_conn:
        assert (
            await pg_conn.scalar(text("SELECT ldc_content_api.public_content('nonexistent', 'en')")) is None
        )
        assert await pg_conn.scalar(text("SELECT ldc_content_api.public_partners()")) == []
        assert (
            await pg_conn.scalar(
                text("SELECT ldc_content_api.authorize_asset_reference(CAST(:id AS uuid), 'profile')"),
                {"id": str(uuid4())},
            )
            is False
        )
