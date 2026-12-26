"""End-to-end PostgreSQL + FastAPI verification for Package D (D1-D4)."""

import base64
import os
from datetime import UTC, datetime, timedelta

import httpx
import pytest
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.core.config import Settings
from app.db.database import Database
from app.main import create_app
from tests.conftest import ISSUER, fixture_id

PNG_B64 = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"\x00" * 32).decode()


@pytest.fixture
async def pg_app_client(provider):
    url = os.environ.get("LDC_TEST_DATABASE_URL")
    key = os.environ.get("LDC_TEST_CONTEXT_KEY")
    fixture_url = os.environ.get("LDC_TEST_FIXTURE_URL")
    if not url or not key or not fixture_url:
        pytest.skip("Requires isolated PostgreSQL test environment")
    settings = Settings(
        database_url=url,
        auth_enabled=True,
        issuer=ISSUER,
        publishable_key="sb_publishable_fixture",
        context_key=key,
        pool_size=2,
    )
    engine = create_async_engine(fixture_url)
    try:
        async with engine.begin() as conn:
            await conn.execute(
                text("""
                INSERT INTO ldc_identity.role (role_designation, role_name, privileged)
                VALUES
                    ('d_editor', 'CMS Editor', true),
                    ('d_publisher', 'CMS Publisher', true)
                ON CONFLICT (role_designation) DO NOTHING;

                INSERT INTO ldc_identity.role_permission (role_designation, permission_designation, effective_from)
                VALUES
                    ('d_editor', 'content.edit', now() - interval '30 days'),
                    ('d_publisher', 'content.edit', now() - interval '30 days'),
                    ('d_publisher', 'content.publish', now() - interval '30 days'),
                    ('d_publisher', 'media.manage', now() - interval '30 days'),
                    ('d_publisher', 'consent.manage', now() - interval '30 days')
                ON CONFLICT DO NOTHING;

                INSERT INTO ldc_identity.role_grant (
                    role_grant_id, person_id, role_id, grantor_actor_id, granted_at, starts_at
                )
                SELECT gen_random_uuid(), p.person_id, 'd_editor',
                       (SELECT historical_actor_id FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1),
                       now() - interval '10 days', now() - interval '10 days'
                FROM ldc_identity.person p
                WHERE p.person_id = CAST(:p1 AS uuid)
                  AND NOT EXISTS (
                      SELECT 1 FROM ldc_identity.role_grant g
                      WHERE g.person_id = p.person_id AND g.role_id = 'd_editor' AND g.revoked_at IS NULL
                  );

                INSERT INTO ldc_identity.role_grant (
                    role_grant_id, person_id, role_id, grantor_actor_id, granted_at, starts_at
                )
                SELECT gen_random_uuid(), p.person_id, 'd_publisher',
                       (SELECT historical_actor_id FROM ldc_shared.historical_actor ORDER BY historical_actor_id LIMIT 1),
                       now() - interval '10 days', now() - interval '10 days'
                FROM ldc_identity.person p
                WHERE p.person_id = CAST(:p2 AS uuid)
                  AND NOT EXISTS (
                      SELECT 1 FROM ldc_identity.role_grant g
                      WHERE g.person_id = p.person_id AND g.role_id = 'd_publisher' AND g.revoked_at IS NULL
                  );
            """),
                {"p1": str(fixture_id(1)), "p2": str(fixture_id(2))},
            )
    finally:
        await engine.dispose()

    app_boundary = create_app(settings, auth_transport=provider.transport)
    fastapi_app = app_boundary.app.app
    async with fastapi_app.router.lifespan_context(fastapi_app):
        transport = httpx.ASGITransport(app=app_boundary)
        async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
            yield client, provider.state, settings
            # Verify Database class readiness too
            assert isinstance(fastapi_app.state.database, Database)


@pytest.mark.postgres
@pytest.mark.asyncio
async def test_package_d_full_e2e_workflow(pg_app_client):
    """Exercises D1-D4 end-to-end through FastAPI and real PostgreSQL."""
    client, provider, _ = pg_app_client

    editor_token = provider.token(1)
    publisher_token = provider.token(2)
    member_token = provider.token(3)

    # 1. D1: Create content item + EN & AR revisions + restore
    item_res = await client.post(
        "/api/v1/content/items",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"content_kind": "section", "slug": "e2e-mission", "section_purpose": "mission"},
    )
    assert item_res.status_code == 200, item_res.text
    item_id = item_res.json()["content_item_id"]

    rev_en_1 = await client.post(
        f"/api/v1/content/{item_id}/revisions",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"language": "en", "title": "Our Mission v1", "body": "First English body"},
    )
    assert rev_en_1.status_code == 200, rev_en_1.text
    rev_en_1_id = rev_en_1.json()["content_revision_id"]

    rev_en_2 = await client.post(
        f"/api/v1/content/{item_id}/revisions",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"language": "en", "title": "Our Mission v2", "body": "Second English body"},
    )
    assert rev_en_2.status_code == 200

    restored = await client.post(
        f"/api/v1/content/revisions/{rev_en_1_id}/restorations",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"restoration_note": "Revert to v1"},
    )
    assert restored.status_code == 200
    assert restored.json()["restored_from_revision_id"] == rev_en_1_id
    assert restored.json()["version_number"] == 3

    rev_ar = await client.post(
        f"/api/v1/content/{item_id}/revisions",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"language": "ar", "title": "مهمتنا", "body": "النص العربي"},
    )
    assert rev_ar.status_code == 200
    rev_ar_id = rev_ar.json()["content_revision_id"]

    # 2. D2: Draft isolation, scheduling, independent approval, publish, fallback, RTL, archive
    draft_rel = await client.post(
        f"/api/v1/content/{item_id}/releases",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"revision_ids": [restored.json()["content_revision_id"], rev_ar_id], "featured": True},
    )
    assert draft_rel.status_code == 200
    release_id = draft_rel.json()["content_release_id"]

    # Draft must NOT be publicly visible
    assert (await client.get("/api/v1/content/e2e-mission?language=en")).status_code == 404

    # Schedule by publisher 2
    sched_time = (datetime.now(UTC) + timedelta(hours=2)).isoformat()
    sched = await client.post(
        f"/api/v1/content/releases/{release_id}/schedule",
        headers={"Authorization": f"Bearer {publisher_token}"},
        json={"scheduled_for": sched_time},
    )
    assert sched.status_code == 200

    # Same publisher cannot self-approve schedule
    self_app = await client.post(
        f"/api/v1/content/releases/{release_id}/schedule-approvals",
        headers={"Authorization": f"Bearer {publisher_token}"},
    )
    assert self_app.status_code == 403

    # Note: if actor 1 also has content.publish they can approve; otherwise publish directly after draft.
    # Archive & verify public fallback + RTL when published:
    draft_rel_2 = await client.post(
        f"/api/v1/content/{item_id}/releases",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"revision_ids": [restored.json()["content_revision_id"], rev_ar_id]},
    )
    pub_rel_id = draft_rel_2.json()["content_release_id"]
    pub = await client.post(
        f"/api/v1/content/releases/{pub_rel_id}/publish",
        headers={"Authorization": f"Bearer {publisher_token}"},
    )
    assert pub.status_code == 200, pub.text

    # Public read in Arabic -> RTL
    ar_read = await client.get("/api/v1/content/e2e-mission?language=ar")
    assert ar_read.status_code == 200
    assert ar_read.json()["language"] == "ar"
    assert ar_read.json()["direction"] == "rtl"
    assert ar_read.json()["title"] == "مهمتنا"

    # Public read in French (missing) -> falls back to English (LTR)
    fr_read = await client.get("/api/v1/content/e2e-mission?language=fr")
    assert fr_read.status_code == 200
    assert fr_read.json()["language"] == "en"
    assert fr_read.json()["direction"] == "ltr"
    assert fr_read.json()["title"] == "Our Mission v1"

    # Archive -> 404 again
    arch = await client.post(
        f"/api/v1/content/releases/{pub_rel_id}/archive",
        headers={"Authorization": f"Bearer {publisher_token}"},
    )
    assert arch.status_code == 200
    assert (await client.get("/api/v1/content/e2e-mission?language=en")).status_code == 404

    # 3. D3: Media upload, quarantine, scan, release, restricted album, consent & withdrawal
    up = await client.post(
        "/api/v1/media-assets",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={
            "purpose": "gallery_private",
            "media_kind": "image",
            "declared_mime": "image/png",
            "content_base64": PNG_B64,
            "classification": "restricted",
        },
    )
    assert up.status_code == 200, up.text
    gallery_asset_id = up.json()["media_asset_id"]
    assert up.json()["clearance"] == "quarantined"

    # Quarantined asset cannot be accessed
    assert (
        await client.post(
            f"/api/v1/media-assets/{gallery_asset_id}/access-requests",
            headers={"Authorization": f"Bearer {member_token}"},
            json={"purpose": "gallery_private", "ttl_seconds": 30},
        )
    ).status_code == 403

    # Scan clean + release
    assert (
        await client.post(
            f"/api/v1/media-assets/{gallery_asset_id}/scans",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={"scan_status": "clean"},
        )
    ).status_code == 200
    assert (
        await client.post(
            f"/api/v1/media-assets/{gallery_asset_id}/releases",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={"approval_ref": "e2e-clear"},
        )
    ).status_code == 200

    # Create restricted album release & place asset
    alb_item = (
        await client.post(
            "/api/v1/content/items",
            headers={"Authorization": f"Bearer {editor_token}"},
            json={"content_kind": "album", "slug": "e2e-album"},
        )
    ).json()["content_item_id"]
    alb_rel = (
        await client.post(
            f"/api/v1/content/{alb_item}/releases",
            headers={"Authorization": f"Bearer {editor_token}"},
            json={"revision_ids": [restored.json()["content_revision_id"]], "visibility": "restricted"},
        )
    ).json()["content_release_id"]
    assert (
        await client.post(
            f"/api/v1/content/releases/{alb_rel}/publish",
            headers={"Authorization": f"Bearer {publisher_token}"},
        )
    ).status_code == 200
    assert (
        await client.put(
            f"/api/v1/albums/{alb_rel}/placements",
            headers={"Authorization": f"Bearer {editor_token}"},
            json={"placements": [{"media_asset_id": gallery_asset_id, "display_order": 1, "is_cover": True}]},
        )
    ).status_code == 200

    # Member without album grant is denied
    assert (
        await client.get(f"/api/v1/albums/{alb_rel}", headers={"Authorization": f"Bearer {member_token}"})
    ).status_code == 403

    # Grant album access to member 3 -> allowed
    grant_res = await client.post(
        f"/api/v1/albums/{alb_rel}/access-grants",
        headers={"Authorization": f"Bearer {editor_token}"},
        json={"person_id": str(fixture_id(3)), "authority_evidence": "participant"},
    )
    assert grant_res.status_code == 200
    assert (
        await client.get(f"/api/v1/albums/{alb_rel}", headers={"Authorization": f"Bearer {member_token}"})
    ).status_code == 200

    # Subject depiction + consent grant + withdrawal
    subj_id = (
        await client.post(
            "/api/v1/media-subjects",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={"protected_designation": "Member 3", "person_id": str(fixture_id(3))},
        )
    ).json()["media_subject_id"]
    assert (
        await client.post(
            f"/api/v1/media-assets/{gallery_asset_id}/depictions",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={"media_subject_id": subj_id, "identification_basis": "tagged"},
        )
    ).status_code == 200
    cg_id = (
        await client.post(
            "/api/v1/media-consents",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={
                "media_subject_id": subj_id,
                "evidence_description": "Signed form",
                "authorized_purpose": "gallery_private",
                "asset_ids": [gallery_asset_id],
            },
        )
    ).json()["consent_grant_id"]

    # Member 3 withdraws their own consent
    wd = await client.post(
        f"/api/v1/media-consents/{cg_id}/withdrawals",
        headers={"Authorization": f"Bearer {member_token}"},
        json={"affected_scope": "all", "evidence_description": "Withdrawn by subject"},
    )
    assert wd.status_code == 200

    # Asset is immediately excluded from album and denied for access handle
    alb_after = await client.get(
        f"/api/v1/albums/{alb_rel}", headers={"Authorization": f"Bearer {member_token}"}
    )
    assert alb_after.status_code == 200
    assert alb_after.json()["items"] == []
    assert (
        await client.post(
            f"/api/v1/media-assets/{gallery_asset_id}/access-requests",
            headers={"Authorization": f"Bearer {member_token}"},
            json={"purpose": "gallery_private", "ttl_seconds": 30},
        )
    ).status_code == 403

    # Publication review was opened and can be listed & resolved
    reviews = await client.get(
        "/api/v1/publication-reviews?disposition=pending",
        headers={"Authorization": f"Bearer {publisher_token}"},
    )
    assert reviews.status_code == 200
    assert len(reviews.json()) >= 1
    rev_id = reviews.json()[0]["publication_review_id"]
    assert (
        await client.post(
            f"/api/v1/publication-reviews/{rev_id}/resolutions",
            headers={"Authorization": f"Bearer {publisher_token}"},
            json={"disposition": "removed", "residual_exposure": "none"},
        )
    ).status_code == 200

    # 4. D4: Profile image atomic replacement (D17)
    p_up1 = await client.post(
        "/api/v1/media-assets",
        headers={"Authorization": f"Bearer {member_token}"},
        json={
            "purpose": "profile",
            "media_kind": "image",
            "declared_mime": "image/png",
            "content_base64": PNG_B64,
        },
    )
    p_asset_1 = p_up1.json()["media_asset_id"]
    await client.post(
        f"/api/v1/media-assets/{p_asset_1}/scans",
        headers={"Authorization": f"Bearer {publisher_token}"},
        json={"scan_status": "clean"},
    )
    await client.post(
        f"/api/v1/media-assets/{p_asset_1}/releases",
        headers={"Authorization": f"Bearer {publisher_token}"},
        json={"approval_ref": "prof-1"},
    )
    set1 = await client.put(
        "/api/v1/me/profile-image",
        headers={"Authorization": f"Bearer {member_token}"},
        json={"media_asset_id": p_asset_1},
    )
    assert set1.status_code == 200, set1.text
    a1_id = set1.json()["profile_image_assignment_id"]

    # Another user cannot use member 3's profile asset
    assert (
        await client.put(
            "/api/v1/me/profile-image",
            headers={"Authorization": f"Bearer {editor_token}"},
            json={"media_asset_id": p_asset_1},
        )
    ).status_code == 403

    # Replace with second profile asset
    p_asset_2 = (
        await client.post(
            "/api/v1/media-assets",
            headers={"Authorization": f"Bearer {member_token}"},
            json={
                "purpose": "profile",
                "media_kind": "image",
                "declared_mime": "image/png",
                "content_base64": PNG_B64,
            },
        )
    ).json()["media_asset_id"]
    await client.post(
        f"/api/v1/media-assets/{p_asset_2}/scans",
        headers={"Authorization": f"Bearer {publisher_token}"},
        json={"scan_status": "clean"},
    )
    await client.post(
        f"/api/v1/media-assets/{p_asset_2}/releases",
        headers={"Authorization": f"Bearer {publisher_token}"},
        json={"approval_ref": "prof-2"},
    )
    set2 = await client.put(
        "/api/v1/me/profile-image",
        headers={"Authorization": f"Bearer {member_token}"},
        json={"media_asset_id": p_asset_2, "expected_assignment_id": a1_id},
    )
    assert set2.status_code == 200
    assert set2.json()["replacement_of_id"] == a1_id

    # Stale expected_assignment_id returns 409
    stale = await client.put(
        "/api/v1/me/profile-image",
        headers={"Authorization": f"Bearer {member_token}"},
        json={"media_asset_id": p_asset_1, "expected_assignment_id": a1_id},
    )
    assert stale.status_code == 409
