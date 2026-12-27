"""Permanent PostgreSQL + FastAPI reproductions of the independent D.3 acceptance cases."""

import asyncio
from datetime import UTC, datetime, timedelta
from urllib.parse import urlencode
from uuid import uuid4

import pytest
from sqlalchemy import text

from tests.conftest import fixture_id
from tests.modules.content.test_content_acceptance import (
    _PNG,
    _sample_pdf,
    album_access,
    cleared,
    draft,
    publish,
    release,
    removal,
    wording,
    worker_once,
)
from tests.modules.content.test_content_acceptance import api as api
from tests.modules.content.test_content_acceptance import records as records

pytestmark = [pytest.mark.postgres, pytest.mark.asyncio]


async def observe(records, asset):
    return await records.scalar(text("select public.d3_observe(:a)"), {"a": asset})


async def new(api, kind="article", **kw):
    i, slug = await draft(api, kind)
    r = await release(api, i, [await wording(api, i)], **kw)
    if kind == "album" and kw.get("visibility") == "restricted":
        await album_access(api, r, 60100)
    return i, slug, r


async def place(api, r, a, actor=604, caption="Caption"):
    return await api(
        "PUT",
        f"albums/{r}/placements",
        actor,
        body={
            "placements": [
                {"media_asset_id": a, "display_order": 1, "captions": {"en": caption}, "is_cover": True}
            ]
        },
    )


async def permit(api, r):
    return (
        await api(
            "POST",
            f"albums/{r}/access-grants",
            601,
            body={"person_id": str(fixture_id(101)), "authority_evidence": "Synthetic"},
        )
    )["album_access_grant_id"]


async def ticket(api, a, purpose, r=None, user=1):
    return (
        await api(
            "POST",
            f"media-assets/{a}/access-requests",
            user,
            body={"purpose": purpose, "release_id": r, "ttl_seconds": 60},
        )
    )["handle"]


async def grant(api, a, purpose="site_media"):
    s = (
        await api(
            "POST",
            "media-subjects",
            601,
            body={"person_id": str(fixture_id(101)), "protected_designation": "Synthetic depiction"},
        )
    )["media_subject_id"]
    await api(
        "POST",
        f"media-assets/{a}/depictions",
        601,
        body={"media_subject_id": s, "identification_basis": "Synthetic"},
    )
    return (
        await api(
            "POST",
            "media-consents",
            601,
            body={
                "media_subject_id": s,
                "authorized_purpose": purpose,
                "asset_ids": [a],
                "evidence_description": "Synthetic evidence",
            },
        )
    )["consent_grant_id"]


async def withdraw(api, g, scope="all"):
    w = (
        await api(
            "POST",
            f"media-consents/{g}/withdrawals",
            1,
            body={"affected_scope": scope, "evidence_description": "Synthetic withdrawal"},
        )
    )["consent_withdrawal_id"]
    return [
        r
        for r in await api("GET", "publication-reviews?disposition=pending", 601)
        if r["consent_withdrawal_id"] == w
    ]


async def schedule(api, r, seconds, actor=601):
    due = (datetime.now(UTC) + timedelta(seconds=seconds)).isoformat()
    await api("POST", f"content/releases/{r}/schedule", actor, body={"scheduled_for": due})
    return due


async def approve(api, r, actor=606):
    generation = (await api("GET", f"content/releases/{r}/preview", actor))["schedule_generation"]
    return await api(
        "POST", f"content/releases/{r}/schedule-approvals", actor, body={"expected_generation": generation}
    )


async def stage(api, r):
    return next(x["stage"] for x in (await api("GET", "content-workspace", 601))["releases"] if x["id"] == r)


async def test_cleanup_bytes(api, records):
    a = await cleared(api, "site_media")
    await api("POST", f"media-assets/{a}/soft-deletes", 601)

    async def queue():
        dec = await records.scalar(text("select public.cms_fixture_disposition(:a,false)"), {"a": a})
        await records.commit()
        assert (await api("POST", f"media-assets/{a}/cleanup", 601, body={}))["queued"]
        return dec

    d = await queue()
    await records.scalar(text("select public.cms_fixture_defer(:d)"), {"d": d})
    await records.commit()
    await worker_once()
    o = await observe(records, a)
    assert (o["state"], o["object"], o["applied"], o["purged"]) == ("blocked", True, 0, None)
    await api("POST", f"media-assets/{a}/cleanup", 601, body={}, status=403)
    await queue()
    await worker_once()
    o = await observe(records, a)
    assert (o["state"], o["object"], o["applied"]) == ("completed", False, 1) and o["purged"]
    await worker_once()
    assert o == await observe(records, a)


async def test_profile_history(api, records):
    a, b = [await cleared(api, "profile", 1, "private") for _ in range(2)]
    old = (await api("PUT", "me/profile-image", 1, body={"media_asset_id": a}))["profile_image_assignment_id"]
    h = await ticket(api, a, "profile")
    assert await api("GET", f"media-handles/{h}", 1) == _PNG
    nextrow = await api(
        "PUT", "me/profile-image", 1, body={"media_asset_id": b, "expected_assignment_id": old}
    )
    assert nextrow["replacement_of_id"] == old
    await api("GET", f"media-handles/{h}", 1, status=403)
    h2 = await ticket(api, b, "profile")
    assert await api("GET", f"media-handles/{h2}", 1) == _PNG
    await api(
        "DELETE", f"me/profile-image?expected_assignment_id={nextrow['profile_image_assignment_id']}", 1
    )
    await api("GET", f"media-handles/{h2}", 1, status=403)
    for x in (a, b):
        o = await observe(records, x)
        assert (o["active"], o["ended"], o["linked"]) == (0, 1, int(x == b))


async def test_scoped_consent_and_revocation(api):
    a = await cleared(api, "gallery_private")
    g = await grant(api, a, "gallery_private")
    _, _, pub = await new(api, "album")
    _, _, res = await new(api, "album", visibility="restricted")
    for r in (pub, res):
        await place(api, r, a)
        await publish(api, r)
    auth = await permit(api, res)
    h = await ticket(api, a, "gallery_private", res)
    hp = await ticket(api, a, "gallery_private", pub)
    reviews = await withdraw(api, g, "public")
    assert [x["content_release_id"] for x in reviews] == [pub]
    await api("GET", f"media-handles/{hp}", 1, status=403)
    await api("GET", f"releases/{pub}/media/{a}", status=403)
    assert await api("GET", f"media-handles/{h}", 1) == _PNG
    await api("POST", f"albums/access-grants/{auth}/revocations", 601)
    await api("GET", f"media-handles/{h}", 1, status=403)
    await api("GET", f"albums/{res}", 1, status=403)
    await api("GET", f"releases/{res}/media/{a}", 1, status=403)


async def test_revoked_scheduler(api, records):
    _, slug, r = await new(api)
    await schedule(api, r, 1.5, 606)
    await approve(api, r, 601)
    try:
        await records.execute(
            text("update ldc_identity.role_grant set revoked_at=clock_timestamp() where role_grant_id=:g"),
            {"g": fixture_id(60660)},
        )
        await records.commit()
        await asyncio.sleep(1.7)
        await worker_once()
        assert await stage(api, r) == "failed"
        await api("GET", "content/" + slug, status=404)
    finally:
        await records.execute(
            text("update ldc_identity.role_grant set revoked_at=null where role_grant_id=:g"),
            {"g": fixture_id(60660)},
        )
        await records.commit()


async def test_delayed_approval(api, records):
    _, slug, r = await new(api)
    due = await schedule(api, r, 3600)
    seen = await api("GET", f"content/releases/{r}/preview", 606)
    assert datetime.fromisoformat(seen["scheduled_for"]) == datetime.fromisoformat(due)
    path = f"content/releases/{r}/schedule-approvals"
    stale = {"expected_generation": seen["schedule_generation"]}
    # Even rescheduling for the exact same instant must fence an obsolete screen.
    key = uuid4()
    body = {"scheduled_for": due}
    result = await api("POST", f"content/releases/{r}/schedule", 601, key=key, body=body)
    assert result == await api("POST", f"content/releases/{r}/schedule", 601, key=key, body=body)
    assert result["schedule_generation"] != stale["expected_generation"]
    await api("POST", path, 606, status=422)
    await api("POST", path, 606, body=stale, status=409)
    await schedule(api, r, 1.5)
    await api("POST", path, 606, body=stale, status=409)
    assert (await observe(records, r))["approvals"] == 0
    await asyncio.sleep(1.6)
    await worker_once()
    await api("GET", "content/" + slug, status=404)
    assert await stage(api, r) == "failed"


@pytest.mark.parametrize("renew", [False, True])
async def test_scheduled_substitution(api, records, renew):
    a = await cleared(api, "site_media")
    b = await cleared(api, "site_media", pdf=True)
    g = await grant(api, a)
    _, slug, r = await new(api, embed_asset_ids=[a])
    await schedule(api, r, 3)
    await approve(api, r)
    seen = await api("GET", f"content/releases/{r}/preview", 606)
    assert seen["embed_asset_ids"] == [a]
    reviews = await withdraw(api, g)
    assert len(reviews) == 1 and reviews[0]["content_release_id"] == r
    await api(
        "POST",
        f"publication-reviews/{reviews[0]['publication_review_id']}/resolutions",
        601,
        body={"disposition": "replaced", "replacement_asset_id": b, "residual_exposure": "Synthetic"},
    )
    assert (await observe(records, r))["approvals"] == 0
    await api(
        "POST",
        f"content/releases/{r}/schedule-approvals",
        606,
        body={"expected_generation": seen["schedule_generation"]},
        status=409,
    )
    await api("GET", f"releases/{r}/media/{b}", status=403)
    reviewed = await api("GET", f"content/releases/{r}/preview", 606)
    assert (
        reviewed["embed_asset_ids"] == [b] and reviewed["schedule_generation"] != seen["schedule_generation"]
    )
    if renew:
        await approve(api, r)
        assert (await observe(records, r))["approvals"] == 1
    await asyncio.sleep(3.1)
    await worker_once()
    await api("GET", f"releases/{r}/media/{a}", status=403)
    if renew:
        assert (await api("GET", "content/" + slug))["embeds"][0]["media_asset_id"] == b
        assert await api("GET", f"releases/{r}/media/{b}") == _sample_pdf()
    else:
        await api("GET", "content/" + slug, status=404)
        await api("GET", f"releases/{r}/media/{b}", status=403)
        assert await stage(api, r) == "failed"


async def test_stale_draft_cannot_cancel_approved_schedule(api, records):
    i, slug = await draft(api)
    stale = await release(api, i, [await wording(api, i, title="One")])
    await publish(api, await release(api, i, [await wording(api, i, title="Two")]))
    current = await release(api, i, [await wording(api, i, title="Three")])
    await schedule(api, current, 2)
    await approve(api, current)
    later = (datetime.now(UTC) + timedelta(hours=1)).isoformat()
    await api("POST", f"content/releases/{stale}/schedule", 601, body={"scheduled_for": later}, status=409)
    assert (await observe(records, current))["approvals"] == 1
    assert await stage(api, current) == "scheduled"
    await asyncio.sleep(2.2)
    await worker_once()
    await worker_once()
    assert (await api("GET", f"content/{slug}"))["title"] == "Three"
    assert await stage(api, stale) == "draft"


async def test_edit_only_live_album(api):
    _, _, r = await new(api, "album")
    a = await cleared(api, "gallery_private")
    b = await cleared(api, "gallery_private")
    await api("POST", f"content/releases/{r}/publish", 604, status=403)
    await place(api, r, a)
    await publish(api, r)
    original = (await api("GET", f"albums/{r}"))["items"][0]
    for delta in (
        {"media_asset_id": b},
        {"is_cover": False},
        {"display_order": 2},
        {"captions": {"en": "Changed"}},
    ):
        await api(
            "PUT",
            f"albums/{r}/placements",
            604,
            body={
                "placements": [
                    {
                        "media_asset_id": a,
                        "display_order": 1,
                        "is_cover": True,
                        "captions": {"en": "Caption"},
                        **delta,
                    }
                ]
            },
            status=403,
        )
    assert (await api("GET", f"albums/{r}"))["items"] == [original]
    await api("GET", f"releases/{r}/media/{b}", status=403)
    await api("PUT", f"albums/{r}/placements", 604, body=await removal(api, r, 604, a))
    assert (await api("GET", f"albums/{r}"))["items"] == []
    await api(
        "PUT",
        f"albums/{r}/placements",
        604,
        body={"placements": [{"media_asset_id": b, "display_order": 1}]},
        status=403,
    )


async def test_private_original_and_replacement(api):
    _, _, r = await new(api, "album", visibility="restricted")
    private = await cleared(api, "gallery_private", 601, "private")
    a = await cleared(api, "gallery_private", 601, "restricted")
    g = await grant(api, a, "gallery_private")
    await api(
        "PUT",
        f"albums/{r}/placements",
        604,
        body={"placements": [{"media_asset_id": private, "display_order": 1}]},
        status=403,
    )
    await place(api, r, a, 601)
    await publish(api, r)
    await permit(api, r)
    assert await api("GET", f"releases/{r}/media/{a}", 1) == _PNG
    await api("GET", f"releases/{r}/media/{private}", 1, status=403)
    await api(
        "POST",
        f"media-assets/{private}/access-requests",
        1,
        body={"purpose": "gallery_private", "release_id": r},
        status=403,
    )
    review = (await withdraw(api, g))[0]
    await api(
        "POST",
        f"publication-reviews/{review['publication_review_id']}/resolutions",
        601,
        body={"disposition": "replaced", "replacement_asset_id": private, "residual_exposure": "Synthetic"},
        status=403,
    )
    assert (await api("GET", f"albums/{r}", 1))["items"] == []


async def test_private_legacy_placement_and_ticket(api, records):
    photo = await cleared(api, "gallery_private", 601, "private")
    _, _, live = await new(api, "album", visibility="restricted")
    _, _, pending = await new(api, "album", visibility="restricted")
    await publish(api, live)
    await permit(api, live)
    for rel in (pending, live):
        old_handle = await records.scalar(
            text("SELECT public.cms_fixture_private_placement(:r,:a)"), {"r": rel, "a": photo}
        )
    await records.commit()
    await api("POST", f"content/releases/{pending}/publish", 601, status=422)
    detail = await api("GET", f"albums/{live}", 1)
    assert detail["items"] == [] and photo not in str(detail)
    await api("GET", f"releases/{live}/media/{photo}", 1, status=403)
    await api(
        "POST",
        f"media-assets/{photo}/access-requests",
        1,
        body={"purpose": "gallery_private", "release_id": live},
        status=403,
    )
    await api("GET", f"media-handles/{old_handle}", 1, status=403)


async def test_restricted_workspace(api):
    _, slug, r = await new(api, "album", visibility="restricted")
    a = await cleared(api, "gallery_private", 601, "restricted")
    await place(api, r, a, 601, "Restricted caption")
    other = await api("GET", "content-workspace", 606)
    assert all(secret not in str(other) for secret in (r, slug, a, "Restricted caption"))
    await api("GET", f"content/releases/{r}/preview", 606, status=403)
    await publish(api, r)
    await api("GET", f"albums/{r}", 604, status=403)
    await api("GET", f"releases/{r}/media/{a}", 604, status=403)
    await api("GET", f"content/releases/{r}/preview", 604, status=403)
    w = await api("GET", "content-workspace", 604)
    for protected in (slug, r, a, "Restricted caption"):
        assert protected not in str(w)
    auth = await api(
        "POST",
        f"albums/{r}/access-grants",
        601,
        body={"person_id": str(fixture_id(60400)), "authority_evidence": "Editorial grant"},
    )
    w = await api("GET", "content-workspace", 604)
    assert any(
        p["release"] == r and p["media_asset_id"] == a and p["captions"]["en"] == "Restricted caption"
        for p in w["placements"]
    )
    await api("POST", f"albums/access-grants/{auth['album_access_grant_id']}/revocations", 601)
    assert r not in str(await api("GET", "content-workspace", 604))


async def test_legacy_album(api, records):
    r = str(fixture_id(77703))
    a = str(fixture_id(77704))

    async def catalog():
        return (await api("GET", "content-catalog?kind=album"))["items"]

    assert all(x["release_id"] != r for x in await catalog())
    await api("GET", f"albums/{r}", status=404)
    await api("GET", f"releases/{r}/media/{a}", status=403)
    await api("PUT", f"albums/{r}/placements", 604, body={"placements": []}, status=422)
    await api(
        "POST",
        f"media-assets/{a}/access-requests",
        1,
        body={"purpose": "gallery_private", "release_id": r},
        status=403,
    )
    await records.scalar(text("SELECT public.cms_fixture_adjudicate_album()"))
    await records.commit()
    row = await api("GET", f"albums/{r}")
    assert row["title"] == "Unresolved legacy album" and row["language"] == "en"
    assert row["items"][0]["media_asset_id"] == a
    assert next(x for x in await catalog() if x["release_id"] == r)["cover_asset_id"] == a
    assert await api("GET", f"releases/{r}/media/{a}") == _PNG
    h = await ticket(api, a, "gallery_private", r)
    assert await api("GET", f"media-handles/{h}", 1) == _PNG


async def test_dual_grant(api):
    a = await cleared(api, "site_media")
    first = await grant(api, a)
    second = await grant(api, a)
    assert first != second
    _, _, r = await new(api, embed_asset_ids=[a])
    await publish(api, r)
    h = await ticket(api, a, "site_media", r)
    reviews = await withdraw(api, first)
    assert len(reviews) == 1 and reviews[0]["content_release_id"] == r
    await api("GET", f"media-handles/{h}", 1, status=403)
    await api("GET", f"releases/{r}/media/{a}", status=403)
    reviewed = reviews[0]["publication_review_id"]
    await api(
        "POST",
        f"publication-reviews/{reviewed}/resolutions",
        601,
        body={
            "disposition": "retained_with_basis",
            "residual_exposure": "Remaining independent synthetic evidence verified",
        },
    )
    assert await api("GET", f"releases/{r}/media/{a}") == _PNG
    assert any(
        x["publication_review_id"] == reviewed
        for x in await api("GET", "publication-reviews?disposition=retained_with_basis", 601)
    )
    assert len(await withdraw(api, second)) == 1
    await api("GET", f"releases/{r}/media/{a}", status=403)


async def test_finance_parent_review(api, records):
    a = await cleared(api, "finance_proof", 1, "private")
    doc = str(
        await records.scalar(
            text("SELECT public.cms_fixture_attach_proof(:a,:p)"), {"a": a, "p": fixture_id(101)}
        )
    )
    await records.commit()
    g = await grant(api, a, "finance_proof")
    h = await ticket(api, a, "finance_proof", doc)
    assert await api("GET", f"media-handles/{h}", 1) == _PNG
    reviews = await withdraw(api, g)
    await api("GET", f"media-handles/{h}", 1, status=403)
    assert len(reviews) == 1 and reviews[0]["affected_use"] == "finance_proof"
    assert await records.scalar(text("SELECT public.cms_fixture_proof_review(:a,:d)"), {"a": a, "d": doc})
    assert doc not in str(reviews) and a not in str(reviews)
    assert not reviews[0]["parent_visible"]
    await api("GET", "publication-reviews", 604, status=403)


async def test_leadership_slug(api):
    i, _ = await draft(api, slug="leadership")
    r = await release(api, i, [await wording(api, i)])
    await publish(api, r)
    assert any(x["slug"] == "leadership" for x in (await api("GET", "content-catalog?kind=journal"))["items"])
    assert await api("GET", "content/leadership") == await api("GET", "leadership")
    assert (await api("GET", "content/by-slug/leadership"))["release_id"] == r


async def test_published_slug_and_address_history(api):
    i, slug, r = await new(api)
    await publish(api, r)
    new_slug = slug + "-changed"
    await api(
        "POST",
        "content/items",
        604,
        body={"content_item_id": i, "content_kind": "article", "slug": new_slug},
        status=409,
    )
    assert (await api("GET", "content/by-slug/" + slug))["release_id"] == r
    rep = await release(api, i, [await wording(api, i, title="Next")], proposed_slug=new_slug)
    await api("GET", "content/" + new_slug, status=404)
    assert (await api("GET", "content/" + slug))["release_id"] == r
    await publish(api, rep)
    for address in (slug, new_slug):
        assert (await api("GET", "content/by-slug/" + address))["release_id"] == rep
        assert (await api("GET", "content/" + address))["title"] == "Next"
    await api("POST", "content/items", 604, body={"content_kind": "news", "slug": slug}, status=409)


async def test_catalog_window(api, records):
    ids = []
    for featured in [False, True, False, True]:
        _, _, rel = await new(api, "news", featured=featured)
        await publish(api, rel)
        ids.append(rel)
    await records.scalar(text("SELECT public.cms_fixture_equal_times(CAST(:ids AS uuid[]))"), {"ids": ids})
    await records.commit()
    path = "content-catalog?kind=news&language=ar&limit=1"
    url = path
    seen = []
    for _ in range(100):
        page = await api("GET", url)
        assert len(page["items"]) == 1
        row = page["items"][0]
        seen.append(row["release_id"])
        if not page["next_id"]:
            assert page["next_before"] is None
            break
        assert page["next_id"] == row["release_id"]
        url = path + "&" + urlencode({"before": page["next_before"], "before_id": page["next_id"]})
    else:
        pytest.fail("Catalog never reached final page")
    assert len(set(seen)) == len(seen)
    assert [x for x in seen if x in ids] == sorted(ids[1::2], reverse=True) + sorted(ids[::2], reverse=True)
    tail = urlencode({"before": row["published_at"], "before_id": row["release_id"]})
    assert (await api("GET", path + "&" + tail)) == {"items": [], "next_before": None, "next_id": None}
    for invalid in (
        "limit=0",
        "limit=101",
        "kind=other",
        "language=de",
        "before_id=" + ids[0],
        "before=invalid",
        "before=2020-01-01T00:00:00&before_id=" + ids[0],
        "before=2000-01-01T00:00:00Z&before_id=" + ids[0],
        "kind=section&" + tail,
        "unsafe=1",
    ):
        await api("GET", "content-catalog?" + invalid, status=422)


async def test_idempotency_and_history(api):
    key = uuid4()
    b = {"content_kind": "news", "slug": "d3-key"}
    x = await api("POST", "content/items", 604, key=key, body=b)
    await api("POST", "content/items", 604, key=key, body={**b, "slug": "d3-other"}, status=409)
    assert await api("POST", "content/items", 604, key=key, body=b) == x
    i = str(fixture_id(66001))
    # On the populated 056 lineage, exercise the real adjudicated revision.
    if not any(x["content_item_id"] == i for x in (await api("GET", "content-workspace", 604))["items"]):
        i, _ = await draft(api)
        for v in range(3):
            await wording(api, i, title=f"Local {v}")
    rows = await api("GET", f"content/{i}/revisions", 604)
    assert sorted(row["version_number"] for row in rows) == [1, 2, 3]
    created = await api(
        "POST",
        f"content/{i}/revisions",
        604,
        body={"language": "en", "title": "Fourth", "expected_version": 3},
    )
    assert created["version_number"] == 4


async def test_late_finance_reference(api, records):
    a = await cleared(api, "finance_proof", 1, "private")
    await api("POST", f"media-assets/{a}/soft-deletes", 601)
    await records.scalar(text("select public.cms_fixture_disposition(:a,false)"), {"a": a})
    await records.commit()
    assert (await api("POST", f"media-assets/{a}/cleanup", 601, body={}))["queued"]
    await records.scalar(
        text("SELECT public.cms_fixture_attach_proof(:a,:p)"), {"a": a, "p": fixture_id(101)}
    )
    await records.commit()
    await worker_once()
    o = await observe(records, a)
    assert (o["state"], o["object"], o["applied"], o["purged"]) == ("blocked", True, 0, None)


async def test_multilingual_base(api):
    i, slug = await draft(api)
    ar = await wording(api, i, "ar", "AR")
    fr = await wording(api, i, "fr", "FR")
    en = await wording(api, i, "en", "EN draft")
    await publish(api, await release(api, i, [ar, fr]))
    assert (await api("GET", f"content/{slug}?language=en"))["title"] == "FR"
    other = await release(api, i, [en])
    await publish(api, await release(api, i, [ar], omit_languages=["fr"]))
    await api("POST", f"content/releases/{other}/publish", 601, status=409)
    out = await api("GET", f"content/{slug}?language=fr")
    assert (out["title"], out["language"], out["direction"]) == ("AR", "ar", "rtl")


async def test_derivative(api):
    a, b = map(str, (fixture_id(77711), fixture_id(77712)))
    for x in (a, b):
        assert (await api("POST", f"media-assets/{x}/scans", 601, body={}))["scan_status"] == "clean"
        await api("POST", f"media-assets/{x}/releases", 601, body={"approval_ref": "Synthetic"})
    g = await grant(api, a)
    parents = []
    for x in (a, b):
        _, _, r = await new(api, embed_asset_ids=[x])
        await publish(api, r)
        assert await api("GET", f"releases/{r}/media/{x}") == _PNG
        parents.append(r)
    reviews = await withdraw(api, g)
    assert {x["content_release_id"] for x in reviews if x["affected_use"] == "embed"} == set(parents)
    assert any(x["affected_use"] == "derivative" and x["reviewed_asset_id"] == b for x in reviews)
    for x, r in zip((a, b), parents, strict=True):
        await api("GET", f"releases/{r}/media/{x}", status=403)
