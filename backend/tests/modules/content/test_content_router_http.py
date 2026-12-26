"""HTTP boundary and authorization tests for Package D FastAPI routes."""

import base64
from contextlib import asynccontextmanager
from datetime import UTC, datetime
from unittest.mock import AsyncMock, MagicMock
from uuid import uuid4

import httpx
import pytest

from app.core.config import Settings
from app.main import create_app
from app.security.authentication import VerifiedIdentity
from app.security.authorization import Actor, ActorFacts, Grant

PNG_B64 = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"\x00" * 16).decode()


def _make_actor(
    permissions: list[tuple[str, str, str]], *, aal: str = "aal1", verified: bool = True
) -> Actor:
    person_id = uuid4()
    grants = tuple(
        Grant(role="editor", privileged=False, permission=p, operation=op, scope=sc)
        for p, op, sc in permissions
    )
    identity = VerifiedIdentity(
        subject=person_id,
        session_id=uuid4(),
        email="member@estin.dz",
        aal=aal,
        mfa_at=datetime.now(UTC) if aal == "aal2" else None,
    )
    facts = ActorFacts(
        person_id=person_id,
        student_verified=verified,
        club_identity=True,
        active_membership=True,
        dues_satisfied=True,
        grants=grants,
    )
    return Actor(identity=identity, facts=facts)


def _setup_app(scalar_side_effect, actor: Actor | None = None):
    app_boundary = create_app(Settings(auth_enabled=False, cors_origins=()))
    fastapi_app = app_boundary.app.app
    conn = AsyncMock()
    conn.scalar = AsyncMock(side_effect=scalar_side_effect)

    @asynccontextmanager
    async def tx():
        yield conn

    db = MagicMock()
    db.transaction = tx
    db.actor_parameters = AsyncMock(return_value={"issuer": "https://auth.fixture.invalid/auth/v1"})
    db.resolve = AsyncMock(return_value=actor)
    db.close = AsyncMock()

    auth = MagicMock()
    auth.authenticate = AsyncMock(return_value=actor.identity if actor else None)

    @asynccontextmanager
    async def lifespan(_app):
        fastapi_app.state.database = db
        fastapi_app.state.auth = auth
        yield

    fastapi_app.state.database = db
    fastapi_app.state.auth = auth
    fastapi_app.router.lifespan_context = lifespan
    return app_boundary, conn


@pytest.mark.asyncio
async def test_public_content_returns_arabic_rtl_and_draft_returns_404():
    item_id = uuid4()
    release_id = uuid4()
    payload = {
        "content_item_id": str(item_id),
        "slug": "about-ldc",
        "content_kind": "section",
        "section_purpose": "about",
        "release_id": str(release_id),
        "featured": False,
        "published_at": datetime.now(UTC).isoformat(),
        "language": "ar",
        "direction": "rtl",
        "title": "من نحن",
        "summary": "نادي الترفيه والاكتشاف",
        "body": "نص تجريبي",
        "display_caption": None,
        "related_articles": [],
        "embeds": [],
    }
    app, _ = _setup_app([payload, None])
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
        ok = await client.get("/api/v1/content/about-ldc?language=ar")
        assert ok.status_code == 200
        assert ok.json()["direction"] == "rtl"
        assert ok.json()["language"] == "ar"

        missing = await client.get("/api/v1/content/draft-only")
        assert missing.status_code == 404


@pytest.mark.asyncio
async def test_protected_cms_and_publish_enforce_permissions_and_mfa():
    editor = _make_actor([("content.edit", "write", "content")], aal="aal1")
    app, _ = _setup_app([{"content_item_id": str(uuid4()), "slug": "faq", "content_kind": "faq"}], editor)
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
        # Editor can upsert item
        res = await client.post(
            "/api/v1/content/items",
            headers={"Authorization": "Bearer fake"},
            json={"content_kind": "faq", "slug": "faq"},
        )
        assert res.status_code == 200

        # Editor without content.publish + MFA cannot publish
        denied = await client.post(
            f"/api/v1/content/releases/{uuid4()}/publish",
            headers={"Authorization": "Bearer fake"},
        )
        assert denied.status_code == 403


@pytest.mark.asyncio
async def test_profile_image_and_reference_check_endpoints():
    member = _make_actor([])
    asset_id = uuid4()
    assignment_id = uuid4()
    app, _ = _setup_app(
        [
            {
                "profile_image_assignment_id": str(assignment_id),
                "media_asset_id": str(asset_id),
                "replacement_of_id": None,
                "visibility": "members",
                "effective_from": datetime.now(UTC).isoformat(),
            },
            True,
        ],
        member,
    )
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
        updated = await client.put(
            "/api/v1/me/profile-image",
            headers={"Authorization": "Bearer fake"},
            json={"media_asset_id": str(asset_id)},
        )
        assert updated.status_code == 200
        assert updated.json()["media_asset_id"] == str(asset_id)

        ref = await client.post(
            f"/api/v1/media-assets/{asset_id}/reference-checks",
            headers={"Authorization": "Bearer fake"},
            json={"expected_purpose": "profile"},
        )
        assert ref.status_code == 200
        assert ref.json()["authorized"] is True
