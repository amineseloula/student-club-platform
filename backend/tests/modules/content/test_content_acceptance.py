"""Local HTTP, worker and catalog acceptance for the integrated D contracts."""

import asyncio
import base64
import os
import subprocess
import sys
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.ext.asyncio import create_async_engine

from app.core.errors import ApiError
from app.modules.communications.synthetic_files import _PNG, _sample_pdf
from app.modules.content.service import ContentService
from tests.conftest import fixture_id, verified

pytestmark = pytest.mark.postgres


@pytest.fixture
async def api(pg_app_client):
    client, provider, _ = pg_app_client

    async def request(method, path, subject=None, *, status=200, key=None, body=None):
        headers = {"Authorization": "Bearer " + provider.token(subject)} if subject else {}
        if method != "GET" and key is not False:
            headers["Idempotency-Key"] = str(key or uuid4())
        response = await client.request(method, "/api/v1/" + path, headers=headers, json=body)
        if isinstance(status, tuple):
            assert response.status_code in status, response.text
            return response.status_code, response.json()
        assert response.status_code == status, (method, path, response.status_code, response.text[:450])
        if response.headers.get("content-type") in {"image/png", "application/pdf"}:
            return response.content
        return response.json()

    return request


@pytest.fixture
async def records(target):
    engine = create_async_engine(os.environ["LDC_TEST_FIXTURE_URL"], hide_parameters=True)
    try:
        async with engine.connect() as connection:
            yield connection
    finally:
        await engine.dispose()


async def worker_once():
    await asyncio.to_thread(
        subprocess.run,
        [sys.executable, "-B", "-m", "app.workers", "--once"],
        env={**os.environ, "LDC_WORKER_DATABASE_URL": os.environ["LDC_TEST_WORKER_URL"]},
        capture_output=True,
        check=True,
        timeout=25,
    )


async def draft(api, kind="article", **fields):
    slug = "accept-" + uuid4().hex[:12]
    body = {"slug": slug, "content_kind": kind, **fields}
    key = uuid4()
    item = await api("POST", "content/items", 604, body=body, key=key)
    assert await api("POST", "content/items", 604, body=body, key=key) == item
    return item["content_item_id"], slug


async def wording(api, item, lang="en", title="Fixture"):
    return (await api("POST", f"content/{item}/revisions", 604, body={"language": lang, "title": title}))[
        "content_revision_id"
    ]


async def release(api, item, pins, **fields):
    return (await api("POST", f"content/{item}/releases", 604, body={"revision_ids": pins, **fields}))[
        "content_release_id"
    ]


async def album_access(api, rel, person, issuer=604):
    return (
        await api(
            "POST",
            f"albums/{rel}/access-grants",
            issuer,
            body={
                "person_id": str(fixture_id(person)),
                "authority_evidence": "Synthetic album administration",
            },
        )
    )["album_access_grant_id"]


async def removal(api, rel, actor, asset):
    workspace = await api("GET", "content-workspace", actor)
    version = next(r["placement_version"] for r in workspace["releases"] if r["id"] == rel)
    placement = next(
        p["album_placement_id"]
        for p in workspace["placements"]
        if p["release"] == rel and p["media_asset_id"] == asset
    )
    return {"expected_version": version, "remove_placement_ids": [placement]}


async def publish(api, rel):
    await api("POST", f"content/releases/{rel}/publish", 601)


async def cleared(api, purpose, owner=604, classification="public", *, pdf=False):
    result = await api(
        "POST",
        "media-assets",
        owner,
        body={
            "purpose": purpose,
            "media_kind": "document" if pdf else "image",
            "classification": classification,
            "declared_mime": "application/pdf" if pdf else "image/png",
            "content_base64": base64.b64encode(_sample_pdf() if pdf else _PNG).decode(),
        },
    )
    asset = result["media_asset_id"]
    assert (await api("POST", f"media-assets/{asset}/scans", 601, body={"scan_status": "unavailable"}))[
        "scan_status"
    ] == "clean"
    await api(
        "POST", f"media-assets/{asset}/releases", 601, body={"approval_ref": "Synthetic approved sample"}
    )
    return asset


async def test_worker_replaces_schedule_and_rechecks_pins(api):
    item, slug = await draft(api)
    en = await wording(api, item)
    fr = await wording(api, item, "fr", "Texte")
    ar = await wording(api, item, "ar", "Fixture AR")
    await publish(api, await release(api, item, [fr, ar]))
    assert (await api("GET", f"content/{slug}"))["language"] == "fr"
    old = await release(api, item, [en])
    due = (datetime.now(UTC) + timedelta(seconds=3)).isoformat()

    async def schedule(rel, time):
        await api("POST", f"content/releases/{rel}/schedule", 601, body={"scheduled_for": time})

    async def approve(rel):
        preview = await api("GET", f"content/releases/{rel}/preview", 606)
        await api(
            "POST",
            f"content/releases/{rel}/schedule-approvals",
            606,
            body={"expected_generation": preview["schedule_generation"]},
        )

    await schedule(old, due)
    await approve(old)
    rel = await release(api, item, [ar], omit_languages=["fr"])
    await schedule(rel, (datetime.now(UTC) + timedelta(seconds=2)).isoformat())
    await approve(rel)
    await api("POST", f"content/releases/{rel}/publish", 601, status=403)
    await asyncio.sleep(2.1)
    await worker_once()
    await worker_once()
    public = await api("GET", f"content/{slug}")
    assert (public["release_id"], public["language"], public["direction"]) == (rel, "ar", "rtl")
    await api("POST", f"content/releases/{old}/publish", 601, status=409)
    failed = await release(api, item, [en])
    await schedule(failed, (datetime.now(UTC) + timedelta(hours=1)).isoformat())
    await approve(failed)
    # Rescheduling the same release must not reuse its earlier independent approval.
    await schedule(failed, (datetime.now(UTC) + timedelta(seconds=1)).isoformat())
    await asyncio.sleep(1.1)
    await worker_once()
    state = await api("GET", "content-workspace", 601)
    assert next(r for r in state["releases"] if r["id"] == failed)["stage"] == "failed"
    assert (await api("GET", f"content/{slug}"))["release_id"] == rel


async def test_structured_related_and_multilingual_selection(api):
    missing_key = await api(
        "POST",
        "content/items",
        604,
        key=False,
        body={"content_kind": "article", "slug": "missing-key"},
        status=422,
    )
    assert missing_key["error"]["code"] == "idempotency_key_required"
    await api(
        "POST",
        "content/items",
        604,
        body={"slug": "unlisted-section", "content_kind": "section", "section_purpose": "unlisted"},
        status=422,
    )
    article, article_slug = await draft(api)
    await api(
        "POST",
        f"content/{article}/revisions",
        604,
        body={"language": "en", "title": "Invalid markup", "body": "<script>invalid</script>"},
        status=422,
    )
    first = await wording(api, article)
    faq, slug = await draft(api, "faq")
    en = await wording(api, faq)
    await api(
        "POST",
        f"content/{faq}/revisions",
        604,
        body={"language": "en", "title": "Concurrent stale edit", "expected_version": 0},
        status=409,
    )
    ar = await wording(api, faq, "ar")
    await api("POST", f"content/{faq}/releases", 604, body={"revision_ids": [first]}, status=422)
    await api("POST", f"content/{faq}/releases", 604, body={"revision_ids": [en, en]}, status=422)
    await publish(api, await release(api, faq, [ar, en], related_article_ids=[article], featured=True))
    assert (await api("GET", f"content/{slug}?language=fr"))["related_articles"] == []
    article_release = await release(api, article, [first], featured=True)
    await publish(api, article_release)
    assert (await api("GET", f"content/{article_slug}"))["featured"] is True
    assert (await api("GET", f"content/{slug}"))["related_articles"][0]["content_item_id"] == article
    await api("POST", f"content/releases/{article_release}/archive", 601)
    assert (await api("GET", f"content/{slug}"))["related_articles"] == []
    fr = await wording(api, faq, "fr")
    await publish(api, await release(api, faq, [fr]))
    assert (await api("GET", f"content/{slug}?language=ar"))["language"] == "ar"
    assert (await api("GET", f"content/{slug}"))["language"] == "en"


async def test_restoration_keeps_released_translations_and_history(api):
    item, slug = await draft(api, "section", section_purpose="mission")
    first = await wording(api, item, "en", "First mission")
    ar = await wording(api, item, "ar", "المهمة")
    await publish(api, await release(api, item, [first, ar]))
    second = await wording(api, item, "en", "Second mission")
    assert (await api("GET", f"content/{slug}?language=fr"))["title"] == "First mission"
    await publish(api, await release(api, item, [second]))
    restored = await api(
        "POST",
        f"content/revisions/{first}/restorations",
        604,
        body={"restoration_note": "Reinstate original mission"},
    )
    assert restored["version_number"] == 3 and restored["restored_from_revision_id"] == first
    assert (await api("GET", f"content/{slug}"))["title"] == "Second mission"
    latest = await release(api, item, [restored["content_revision_id"]])
    await publish(api, latest)
    assert (await api("GET", f"content/{slug}"))["title"] == "First mission"
    assert (await api("GET", f"content/{slug}?language=ar"))["title"] == "المهمة"
    await api("POST", f"content/releases/{latest}/archive", 601)
    await api("GET", f"content/{slug}", status=404)
    history = await api("GET", f"content/{item}/revisions", 604)
    assert {r["content_revision_id"] for r in history} == {first, second, ar, restored["content_revision_id"]}
    assert next(r for r in history if r["version_number"] == 3)["restored_from_revision_id"] == first


async def test_leadership_tracks_approved_successor(api, records):
    async def leaders():
        visible = await api("GET", "content/leadership")
        assert visible == await api("GET", "leadership")
        assert all(set(row) == {"title", "display_name", "starts_at", "ends_at"} for row in visible)
        return [row["display_name"] for row in visible]

    assert await leaders() == ["Approved Fixture President"]
    start = datetime.now(UTC) + timedelta(seconds=2)
    dates = {
        "starts_at": start.isoformat(),
        "ends_at": (start + timedelta(days=3)).isoformat(),
        "offer_expires": (start + timedelta(minutes=1)).isoformat(),
    }

    async def command(path, actor, **fields):
        return await api("POST", path, actor, body={"idempotency_key": str(uuid4()), **dates, **fields})

    proposal = await command(
        "succession-requests", 4, nominee_person_id=str(fixture_id(106)), reason="Synthetic succession"
    )
    case = f"succession-requests/{proposal['id']}"
    await command(f"{case}/responses", 6, response="accept")
    assert await leaders() == ["Approved Fixture President"]
    await asyncio.sleep(max(0, (start - datetime.now(UTC)).total_seconds()) + 0.05)
    await command(f"{case}/handover-confirmations", 6)
    installed = await command(f"{case}/installations", 4)
    assert installed["status"] == "installed"
    params = {"request": proposal["id"]}
    try:
        assert await leaders() == []
        await records.execute(text("SELECT governance_test.cms_successor_display(:request,true)"), params)
        await records.commit()
        assert await leaders() == ["Approved Fixture Successor"]
        assert await leaders() == ["Approved Fixture Successor"]
    finally:
        await records.rollback()
        await records.execute(text("SELECT governance_test.cms_successor_display(:request,false)"), params)
        await records.execute(text("SELECT governance_test.reset_handover(:request)"), params)
        await records.commit()


async def test_shared_photo_two_uses_and_subjects(api):
    photo = await cleared(api, "gallery_private")
    replacement = await cleared(api, "gallery_private")
    await api(
        "POST",
        "content/items",
        601,
        body={
            "content_kind": "album",
            "slug": "unapproved-event-" + uuid4().hex[:8],
            "event_id": str(fixture_id(3001)),
        },
        status=403,
    )
    grants = []
    for n in (101, 60400):
        subject = (
            await api(
                "POST",
                "media-subjects",
                601,
                body={"person_id": str(fixture_id(n)), "protected_designation": "Fixture subject"},
            )
        )["media_subject_id"]
        await api(
            "POST",
            f"media-assets/{photo}/depictions",
            601,
            body={"media_subject_id": subject, "identification_basis": "Fixture identification"},
        )
        grants.append(
            (
                await api(
                    "POST",
                    "media-consents",
                    601,
                    body={
                        "media_subject_id": subject,
                        "authorized_purpose": "gallery_private",
                        "asset_ids": [photo],
                        "evidence_description": "Synthetic individual evidence",
                    },
                )
            )["consent_grant_id"]
        )
    albums = []
    for visibility in ("public", "restricted"):
        item, _ = await draft(api, "album", event_id=str(fixture_id(50301)))
        rel = await release(api, item, [await wording(api, item)], visibility=visibility)
        await api(
            "PUT",
            f"albums/{rel}/placements",
            604,
            body={
                "placements": [
                    {
                        "media_asset_id": photo,
                        "display_order": 1,
                        "is_cover": True,
                        "captions": {"fr": "Photo"},
                    }
                ]
            },
        )
        if visibility == "restricted":
            await api(
                "POST",
                f"albums/{rel}/access-grants",
                604,
                body={"person_id": str(fixture_id(60100)), "authority_evidence": "Reviewer fixture"},
            )
        await publish(api, rel)
        if visibility == "public":
            assert (await api("GET", f"albums/{rel}"))["items"][0]["media_asset_id"] == photo
            assert await api("GET", f"releases/{rel}/media/{photo}") == _PNG
        else:
            # Subject 1 has a confirmed registration (50311) for event 50301, but no gallery grant.
            await api("GET", f"albums/{rel}", 1, status=403)
            await api("GET", f"releases/{rel}/media/{photo}", 1, status=403)
            await api("GET", f"albums/{rel}", 604, status=403)
            await api(
                "POST",
                f"albums/{rel}/access-grants",
                601,
                body={"person_id": str(fixture_id(101)), "authority_evidence": "Synthetic grant"},
            )
        assert await api("GET", f"releases/{rel}/media/{photo}", 1) == _PNG
        albums.append(rel)
    assert albums[1] in {r["release_id"] for r in await api("GET", "my-albums?language=fr", 1)}
    assert all(
        r["cover_asset_id"] == photo for r in await api("GET", "my-albums", 1) if r["release_id"] in albums
    )
    assert albums[1] not in {r["release_id"] for r in await api("GET", "my-albums?language=fr", 604)}
    ticket = (
        await api(
            "POST",
            f"media-assets/{photo}/access-requests",
            1,
            body={"purpose": "gallery_private", "release_id": albums[1]},
        )
    )["handle"]
    assert await api("GET", f"media-handles/{ticket}", 1) == _PNG
    key = uuid4()
    body = {"affected_scope": "all", "evidence_description": "Synthetic withdrawal"}
    wd = await api("POST", f"media-consents/{grants[0]}/withdrawals", 1, body=body, key=key)
    assert await api("POST", f"media-consents/{grants[0]}/withdrawals", 1, body=body, key=key) == wd
    await api("GET", f"media-handles/{ticket}", 1, status=403)
    reviews = [
        r
        for r in await api("GET", "publication-reviews?disposition=pending", 601)
        if r["consent_withdrawal_id"] == wd["consent_withdrawal_id"]
    ]
    assert {r["content_release_id"] for r in reviews} == set(albums)
    for r in reviews:
        rel = r["content_release_id"]
        assert (await api("GET", f"albums/{rel}", 1))["items"] == []
        body = (
            {"disposition": "removed"}
            if rel == albums[0]
            else {"disposition": "replaced", "replacement_asset_id": replacement}
        )
        await api(
            "POST",
            f"publication-reviews/{r['publication_review_id']}/resolutions",
            601,
            body={**body, "residual_exposure": "Previously delivered copies"},
        )
    assert await api("GET", f"releases/{albums[1]}/media/{replacement}", 1) == _PNG
    await api(
        "PUT", f"albums/{albums[1]}/placements", 601, body=await removal(api, albums[1], 601, replacement)
    )
    assert (await api("GET", f"albums/{albums[1]}", 1))["items"] == []
    assert all(
        r["cover_asset_id"] is None for r in await api("GET", "my-albums", 1) if r["release_id"] in albums
    )
    await api("GET", f"releases/{albums[1]}/media/{replacement}", 1, status=403)
    assert (await api("GET", f"albums/{albums[0]}", 1))["items"] == []
    # The second subject still owns an independent, withdrawable grant.
    assert (
        await api(
            "POST",
            f"media-consents/{grants[1]}/withdrawals",
            604,
            body={"affected_scope": "all", "evidence_description": "Independent withdrawal"},
        )
    )["consent_grant_id"] == grants[1]


async def test_profile_contention_bytes_and_retention(api, records):
    a, b = await asyncio.gather(
        cleared(api, "profile", 606, "private"), cleared(api, "profile", 606, "private")
    )
    await api("PUT", "me/profile-image", 604, body={"media_asset_id": a}, status=403)
    assert a not in {row["id"] for row in await api("GET", "me/profile-image/assets", 604)}
    key = uuid4()
    first = await api("PUT", "me/profile-image", 606, body={"media_asset_id": a}, key=key)
    assert await api("PUT", "me/profile-image", 606, body={"media_asset_id": a}, key=key) == first
    previous = first["profile_image_assignment_id"]
    outcomes = await asyncio.gather(
        *(
            api(
                "PUT",
                "me/profile-image",
                606,
                body={"media_asset_id": asset, "expected_assignment_id": previous},
                status=(200, 409),
            )
            for asset in (a, b)
        )
    )
    assert sorted(result[0] for result in outcomes) == [200, 409]
    assert next(value["replacement_of_id"] for status, value in outcomes if status == 200) == previous
    effective = await api("GET", "me/profile-image", 606)
    ticket = (
        await api(
            "POST",
            f"media-assets/{effective['media_asset_id']}/access-requests",
            606,
            body={"purpose": "profile"},
        )
    )["handle"]
    assert await api("GET", f"media-handles/{ticket}", 606) == _PNG
    await api("GET", f"media-handles/{ticket}", 604, status=403)
    await api(
        "POST",
        f"media-assets/{effective['media_asset_id']}/access-requests",
        604,
        body={"purpose": "profile"},
        status=403,
    )
    await api("POST", f"media-assets/{effective['media_asset_id']}/soft-deletes", 601)
    unavailable = await api("GET", "me/profile-image", 606)
    assert not unavailable["available"]
    assert unavailable["profile_image_assignment_id"] == effective["profile_image_assignment_id"]
    await api("GET", f"media-handles/{ticket}", 606, status=403)
    await api(
        "DELETE", f"me/profile-image?expected_assignment_id={effective['profile_image_assignment_id']}", 606
    )
    assert await api("GET", "me/profile-image", 606) is None
    await api("GET", f"media-handles/{ticket}", 606, status=403)
    candidates = await asyncio.gather(
        cleared(api, "profile", 606, "private"), cleared(api, "profile", 606, "private")
    )
    empty_race = await asyncio.gather(
        *(
            api("PUT", "me/profile-image", 606, body={"media_asset_id": asset}, status=(200, 409))
            for asset in candidates
        )
    )
    assert sorted(status for status, _ in empty_race) == [200, 409]
    assigned = next(row["profile_image_assignment_id"] for status, row in empty_race if status == 200)
    await api("DELETE", f"me/profile-image?expected_assignment_id={assigned}", 606)
    await api(
        "PUT",
        "me/profile-image",
        606,
        body={
            "media_asset_id": b if effective["media_asset_id"] == a else a,
            "expected_assignment_id": previous,
        },
        status=409,
    )
    await api("POST", f"media-assets/{a}/soft-deletes", 601)
    await api("POST", f"media-assets/{a}/cleanup", 601, body={"retention_allows": True}, status=403)
    await records.scalar(text("SELECT public.cms_fixture_disposition(:asset,false)"), {"asset": a})
    await records.commit()
    await api("POST", f"media-assets/{a}/cleanup", 601, body={}, status=409)


async def test_partner_localization_finance_authorization_and_leadership(api, records):
    assert await api("GET", "content/leadership") == await api("GET", "leadership")
    count = text("SELECT count(*) FROM ldc_finance.ledger_posting")
    before = await records.scalar(count)
    partner = str(fixture_id(68100))
    await api(
        "POST", "partners", 604, body={"partner_id": partner, "recognized_name": "Internal fixture name"}
    )
    item, _ = await draft(api, "partner_presentation", partner_id=partner)
    logo = await cleared(api, "site_media")
    rel = await release(api, item, [await wording(api, item, "ar", "Public fixture")], embed_asset_ids=[logo])
    await publish(api, rel)
    profile = next(p for p in await api("GET", "partners") if p["partner_id"] == partner)
    assert profile["sponsorships"] == []
    assert await records.scalar(count) == before
    body = {"contribution_description": "Private terms", "movement_id": str(fixture_id(3401))}
    await api("POST", f"partners/{partner}/sponsorships", 601, body=body, status=403)
    await api("POST", f"partners/{partner}/sponsorships", 604, body=body)
    profile = next(p for p in await api("GET", "partners?language=fr") if p["partner_id"] == partner)
    assert (profile["recognized_name"], profile["profile"]["direction"]) == ("Public fixture", "rtl")
    assert "Private terms" not in str(profile) and body["movement_id"] not in str(profile)
    assert await api("GET", f"releases/{rel}/media/{logo}") == _PNG
    titles = {"en": "Public partner", "fr": "Partenaire publié", "ar": "الشريك المعتمد"}
    pins = [await wording(api, item, lang, title) for lang, title in titles.items()]
    rel = await release(api, item, pins, embed_asset_ids=[logo])
    await publish(api, rel)
    for lang, title in titles.items():
        profile = next(p for p in await api("GET", f"partners?language={lang}") if p["partner_id"] == partner)
        assert (
            profile["recognized_name"],
            profile["profile"]["language"],
            profile["profile"]["direction"],
        ) == (title, lang, "rtl" if lang == "ar" else "ltr")
        assert len(profile["sponsorships"]) == 1
        assert "Private terms" not in str(profile) and body["movement_id"] not in str(profile)
    assert await records.scalar(count) == before
    await api("POST", f"content/releases/{rel}/archive", 601)


async def test_guarded_worker_cleanup_and_acl(api, records, target):
    _, database = target
    for identity in (verified(601, aal="aal1"), verified(604)):
        with pytest.raises(ApiError) as denied:
            async with database.transaction() as connection:
                service = ContentService(database, connection, identity, str(uuid4()))
                service.request_key = uuid4()
                await service.media_command("media.soft_delete", {"media_asset_id": str(uuid4())})
        assert denied.value.status == 403
    for role, function, allowed in [
        ("ldc_app_runtime", "ldc_content_api.run_asset_cleanup()", False),
        ("ldc_worker_runtime", "ldc_content_api.run_asset_cleanup()", True),
        ("ldc_app_runtime", "ldc_content_api.object_bytes(uuid)", False),
        ("ldc_app_runtime", "ldc_content_api.account_assets(uuid)", False),
        ("ldc_worker_runtime", "ldc_content_api.media_command(jsonb,text,jsonb,uuid)", False),
        ("anon", "ldc_content_api.release_media(jsonb,uuid,uuid)", False),
    ]:
        assert (
            await records.scalar(
                text(
                    "SELECT has_function_privilege(:role,p.oid,'EXECUTE') FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname||'.'||p.proname||'('||oidvectortypes(p.proargtypes)||')'=replace(:fn,',',', ')"
                ),
                {"role": role, "fn": function},
            )
            is allowed
        )
    for relation in (
        "ldc_content_api.synthetic_object",
        "ldc_content.revision_locale_decision",
        "ldc_content.profile_image_assignment",
    ):
        privileges = await records.scalar(
            text("""
                SELECT has_table_privilege('ldc_app_runtime', c.oid, 'SELECT,INSERT,UPDATE,DELETE')
                FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid=c.relnamespace
                WHERE n.nspname||'.'||c.relname=:relation
            """),
            {"relation": relation},
        )
        assert privileges is False
    for held, referenced in [(True, False), (False, True), (False, False)]:
        asset = await cleared(api, "site_media")
        if referenced:
            item, _ = await draft(api)
            await release(api, item, [await wording(api, item)], embed_asset_ids=[asset])
        await api("POST", f"media-assets/{asset}/soft-deletes", 601)
        decision = await records.scalar(
            text("SELECT public.cms_fixture_disposition(:asset,:held)"), {"asset": asset, "held": held}
        )
        await records.commit()
        try:
            expected = 403 if held else 409 if referenced else 200
            for _ in range(2):
                result = await api("POST", f"media-assets/{asset}/cleanup", 601, body={}, status=expected)
            if expected == 200:
                assert result["queued"]
                await worker_once()
                assert (await api("POST", f"media-assets/{asset}/cleanup", 601, body={}))["purged"]
                await worker_once()
        finally:
            if held:
                await records.scalar(
                    text("SELECT public.cms_fixture_teardown_hold(:decision)"), {"decision": decision}
                )
                await records.commit()

    asset = await cleared(api, "site_media")
    await api("POST", f"media-assets/{asset}/soft-deletes", 601)
    decision = await records.scalar(
        text("SELECT public.cms_fixture_disposition(:asset,false)"), {"asset": asset}
    )
    await records.commit()
    assert (await api("POST", f"media-assets/{asset}/cleanup", 601, body={}))["queued"]
    await records.scalar(text("SELECT public.cms_fixture_defer(:decision)"), {"decision": decision})
    await records.commit()
    await worker_once()
    await api("POST", f"media-assets/{asset}/cleanup", 601, body={}, status=403)


async def test_announcement_attachment_uses_current_consent(api):
    asset = await cleared(api, "announcement_files", 501)
    pdf = await cleared(api, "announcement_files", 501, pdf=True)

    async def publish_announcement(attachments):
        edition = (
            await api(
                "POST",
                "announcements",
                501,
                status=201,
                body={
                    "idempotency_key": str(uuid4()),
                    "editorial_title": "Fixture",
                    "translations": [{"language": "en", "subject": "A local notice", "message": "Fixture"}],
                    "criteria": [{"kind": "public"}],
                    "attachments": attachments,
                },
            )
        )["edition_id"]
        await api("POST", f"announcements/{edition}/releases", 501, body={"idempotency_key": str(uuid4())})
        return edition

    edition = await publish_announcement([asset, pdf])
    independent = await publish_announcement([pdf])
    path = f"announcements/{edition}/attachments/{asset}/content"
    assert await api("GET", path) == _PNG
    assert await api("GET", f"announcements/{edition}/attachments/{pdf}/content") == _sample_pdf()
    subject = (
        await api(
            "POST",
            "media-subjects",
            601,
            body={"protected_designation": "Fixture attachment subject", "person_id": str(fixture_id(101))},
        )
    )["media_subject_id"]
    await api(
        "POST",
        f"media-assets/{asset}/depictions",
        601,
        body={"media_subject_id": subject, "identification_basis": "Local evidence"},
    )
    grant = (
        await api(
            "POST",
            "media-consents",
            601,
            body={
                "media_subject_id": subject,
                "authorized_purpose": "announcement",
                "asset_ids": [asset],
                "evidence_description": "Synthetic evidence",
            },
        )
    )["consent_grant_id"]
    assert await api("GET", path, 1) == _PNG
    await api(
        "POST", f"media-consents/{grant}/withdrawals", 1, body={"evidence_description": "Fixture withdrawal"}
    )
    await api("GET", path, status=404)
    # C withholds an entire edition when a required attachment loses clearance.
    await api("GET", f"announcements/{edition}/attachments/{pdf}/content", status=404)
    assert await api("GET", f"announcements/{independent}/attachments/{pdf}/content") == _sample_pdf()
    assert any(
        r["parent_use_id"] == edition
        for r in await api("GET", "publication-reviews?disposition=pending", 601)
    )


async def test_finance_proof_requires_parent_and_current_e_authority(api, records):
    asset = await cleared(api, "finance_proof", 1, "private")
    document = str(
        await records.scalar(
            text("SELECT public.cms_fixture_attach_proof(:asset,:reader)"),
            {"asset": asset, "reader": fixture_id(101)},
        )
    )
    await records.commit()
    path = f"media-assets/{asset}/access-requests"
    await api("POST", path, 1, body={"purpose": "finance_proof", "parent_id": str(uuid4())}, status=403)
    await api("POST", path, 4, body={"purpose": "finance_proof", "parent_id": document}, status=403)
    ticket = (await api("POST", path, 1, body={"purpose": "finance_proof", "parent_id": document}))["handle"]
    assert await api("GET", f"media-handles/{ticket}", 1) == _PNG
    item, _ = await draft(api)
    await api(
        "POST",
        f"content/{item}/releases",
        604,
        body={"revision_ids": [await wording(api, item)], "embed_asset_ids": [asset]},
        status=422,
    )
    await api("POST", f"media-assets/{asset}/soft-deletes", 601)
    await api("GET", f"media-handles/{ticket}", 1, status=403)


async def test_report_artifact_requires_available_export_and_its_requester(api, records):
    statement = await api(
        "POST",
        "finance/statements",
        1,
        body={
            "idempotency_key": str(uuid4()),
            "period_kind": "monthly",
            "from_date": datetime.now(UTC).date().replace(day=1).isoformat(),
        },
    )
    export = await api(
        "POST",
        f"finance/statements/{statement['id']}/exports",
        1,
        body={"idempotency_key": str(uuid4()), "format": "pdf"},
    )
    parent = export["id"]
    assert (await api("GET", f"finance/exports/{parent}/file", 1)).startswith(b"%PDF")
    asset = await records.scalar(
        text("SELECT public.cms_fixture_report_artifact(:parent,:pdf)"),
        {"parent": parent, "pdf": _sample_pdf()},
    )
    await records.commit()
    path = f"media-assets/{asset}/access-requests"
    use = {"purpose": "report_exports", "parent_id": parent}
    await api("POST", path, 1, body=use, status=403)
    assert (await api("POST", f"media-assets/{asset}/scans", 601, body={"scan_status": "unavailable"}))[
        "scan_status"
    ] == "clean"
    await api("POST", f"media-assets/{asset}/releases", 601, body={"approval_ref": "Reviewed synthetic PDF"})
    await api("POST", path, 604, body=use, status=403)
    await api("POST", path, 1, body={**use, "parent_id": str(uuid4())}, status=403)
    ticket = (await api("POST", path, 1, body=use))["handle"]
    assert await api("GET", f"media-handles/{ticket}", 1) == _sample_pdf()


async def test_deletion_handoff_and_independent_reuse(api, records):
    photo = await cleared(api, "site_media", 604)
    case = await api(
        "POST", "me/privacy-requests", 604, body={"idempotency_key": str(uuid4()), "scope": "account"}
    )
    assert case["status"] == "pending"
    assert await records.scalar(
        text(
            "SELECT EXISTS(SELECT FROM ldc_shared.privacy_request_asset WHERE media_asset_id=:asset AND privacy_request_id=:case)"
        ),
        {"asset": photo, "case": case["id"]},
    )
    # A second person's upload also belongs in this case once the requester is identified in it.
    other_upload = await cleared(api, "gallery_private", 601)
    subject = await api(
        "POST",
        "media-subjects",
        601,
        body={"person_id": str(fixture_id(60400)), "protected_designation": "Deletion inventory fixture"},
    )
    await api(
        "POST",
        f"media-assets/{other_upload}/depictions",
        601,
        body={
            "media_subject_id": subject["media_subject_id"],
            "identification_basis": "Reviewed fixture depiction",
        },
    )
    assert await records.scalar(
        text(
            "SELECT EXISTS(SELECT FROM ldc_shared.privacy_request_asset WHERE media_asset_id=:asset AND privacy_request_id=:case)"
        ),
        {"asset": other_upload, "case": case["id"]},
    )
    await api(
        "POST",
        f"me/privacy-requests/{case['id']}/withdrawals",
        604,
        body={"idempotency_key": str(uuid4()), "reason": "End synthetic case"},
    )
    uses = []
    for _ in range(2):
        item, _ = await draft(api)
        rel = await release(api, item, [await wording(api, item)], embed_asset_ids=[photo])
        await publish(api, rel)
        assert await api("GET", f"releases/{rel}/media/{photo}") == _PNG
        uses.append(rel)
    await api("POST", f"content/releases/{uses[0]}/archive", 601)
    await api("GET", f"releases/{uses[0]}/media/{photo}", status=403)
    assert await api("GET", f"releases/{uses[1]}/media/{photo}") == _PNG


async def test_scheduled_execution_rechecks_authority_and_asset(api, records):
    asset = await cleared(api, "site_media")
    pending = []
    for embeds in ([], [asset]):
        item, slug = await draft(api)
        rel = await release(api, item, [await wording(api, item)], embed_asset_ids=embeds)
        await api(
            "POST",
            f"content/releases/{rel}/schedule",
            601,
            body={"scheduled_for": (datetime.now(UTC) + timedelta(seconds=2)).isoformat()},
        )
        preview = await api("GET", f"content/releases/{rel}/preview", 606)
        await api(
            "POST",
            f"content/releases/{rel}/schedule-approvals",
            606,
            body={"expected_generation": preview["schedule_generation"]},
        )
        pending.append((rel, slug))
    await api("POST", f"media-assets/{asset}/soft-deletes", 601)
    await asyncio.sleep(2.1)
    grant = {"grant": fixture_id(60660)}
    try:
        await records.execute(
            text("UPDATE ldc_identity.role_grant SET revoked_at=now() WHERE role_grant_id=:grant"), grant
        )
        await records.commit()
        await worker_once()
    finally:
        await records.execute(
            text("UPDATE ldc_identity.role_grant SET revoked_at=NULL WHERE role_grant_id=:grant"), grant
        )
        await records.commit()
    await worker_once()
    states = {r["id"]: r for r in (await api("GET", "content-workspace", 601))["releases"]}
    assert [states[rel]["failure_reason"] for rel, _ in pending] == [
        "schedule_approval_required",
        "invalid_input",
    ]
    for _, slug in pending:
        await api("GET", f"content/{slug}", status=404)
