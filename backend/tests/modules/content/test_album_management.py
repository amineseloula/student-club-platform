"""Release-scoped management through FastAPI and the signed PostgreSQL entry point."""

import asyncio
from uuid import uuid4

import pytest
from sqlalchemy import text

from app.core.errors import ApiError
from app.modules.content.service import ContentService
from tests.conftest import fixture_id, verified
from tests.modules.content.test_content_acceptance import (
    _PNG,
    album_access,
    cleared,
    draft,
    publish,
    release,
    removal,
    wording,
)
from tests.modules.content.test_content_acceptance import api as api
from tests.modules.content.test_content_acceptance import records as records
from tests.modules.content.test_content_corrections import grant, new, place, ticket, withdraw

pytestmark = [pytest.mark.postgres, pytest.mark.asyncio]


async def state(records, rel):
    return await records.scalar(text("select public.album_state(:rel)"), {"rel": rel})


async def pair(api, rel, a, b):
    rows = [
        {
            "media_asset_id": a,
            "display_order": 2,
            "is_cover": True,
            "caption": "First",
            "captions": {"fr": "Couverture"},
        },
        {"media_asset_id": b, "display_order": 7, "caption": "Second", "captions": {"ar": "صورة"}},
    ]
    await api("PUT", f"albums/{rel}/placements", 604, body={"placements": rows})
    await publish(api, rel)
    return rows


async def pending(api):
    _, _, rel = await new(api, "album")
    a, b, c = [await cleared(api, "gallery_private") for _ in range(3)]
    consent = await grant(api, a, "gallery_private")
    rows = await pair(api, rel, a, b)
    before = await removal(api, rel, 604, a)
    (review,) = await withdraw(api, consent)
    assert review["content_release_id"] == rel
    return rel, rows, before, review["publication_review_id"], c


async def replace(api, review, c):
    return await api(
        "POST",
        f"publication-reviews/{review}/resolutions",
        601,
        body={"disposition": "replaced", "replacement_asset_id": c, "residual_exposure": "Synthetic copy"},
    )


async def test_hidden_sibling_survives_and_can_be_replaced(api, records, target):
    rel, rows, old, review, c = await pending(api)
    a, b = [p["media_asset_id"] for p in rows]
    _, _, other = await new(api, "album")
    await place(api, other, b)
    await publish(api, other)
    control = await state(records, other)
    url = f"albums/{rel}/placements"
    ws = await api("GET", "content-workspace", 604)
    initial = await state(records, rel)
    first, second = initial["rows"]
    assert first["album_placement_id"] == old["remove_placement_ids"][0]
    assert all(secret not in str(ws) for secret in (a, first["album_placement_id"], "Couverture"))
    assert [p["media_asset_id"] for p in ws["placements"] if p["release"] == rel] == [b]
    cmd = await removal(api, rel, 604, b)
    assert cmd["expected_version"] != old["expected_version"]
    await api("PUT", url, 604, body=old, status=409)
    for foreign in (first["album_placement_id"], control["rows"][0]["album_placement_id"], str(uuid4())):
        denied = await api(
            "PUT",
            url,
            604,
            body={**cmd, "remove_placement_ids": cmd["remove_placement_ids"] + [foreign]},
            status=403,
        )
        assert foreign not in str(denied)
    await api(
        "PUT", url, 604, body={**cmd, "remove_placement_ids": cmd["remove_placement_ids"] * 2}, status=422
    )
    for subset in ([], rows[1:]):
        await api("PUT", url, 604, body={"placements": subset}, status=403)
    await api("PUT", url, 604, body={**cmd, "placements": []}, status=422)
    # The database also rejects old or mixed commands independently of Pydantic.
    _, database = target
    for payload in ({"placements": []}, {**cmd, "placements": []}, {"placements": rows[1:]}):
        with pytest.raises(ApiError) as denied:
            async with database.transaction() as connection:
                service = ContentService(database, connection, verified(604), str(uuid4()))
                service.request_key = uuid4()
                await service.media_command("album.set_placements", {"content_release_id": rel, **payload})
        assert denied.value.status == 403
    assert await state(records, rel) == initial
    key = uuid4()
    ok = await api("PUT", url, 604, key=key, body=cmd)
    assert await api("PUT", url, 604, key=key, body=cmd) == ok
    await api("PUT", url, 604, key=key, body=old, status=409)
    saved = await state(records, rel)
    assert saved["rows"] == [first] and saved["writes"] == initial["writes"] + 1
    assert saved["reviews"] == initial["reviews"] and saved["reviews"][0]["disposition"] == "pending"
    assert len(saved["history"]) == 1 and second.items() <= saved["history"][0].items()
    assert (await api("GET", f"albums/{rel}"))["items"] == []
    await api("GET", f"releases/{rel}/media/{a}", status=403)
    await replace(api, review, c)
    await api("PUT", url, 604, body={**old, "expected_version": saved["version"]}, status=409)
    final = await state(records, rel)
    assert final["rows"] == [{**first, "media_asset_id": c}]
    assert (
        final["reviews"][0]["disposition"] == "replaced" and final["reviews"][0]["replacement_asset_id"] == c
    )
    assert len(final["history"]) == 2 and any(first.items() <= v.items() for v in final["history"])
    assert await api("GET", f"releases/{rel}/media/{c}") == _PNG
    await api("GET", f"releases/{rel}/media/{a}", status=403)
    assert await state(records, other) == control and await api("GET", f"releases/{other}/media/{b}") == _PNG


async def test_concurrent_removal_and_replacement(api, records):
    rel, rows, _, review, c = await pending(api)
    a, b = [p["media_asset_id"] for p in rows]
    before = await state(records, rel)
    url = f"albums/{rel}/placements"
    cmd = await removal(api, rel, 604, b)
    (status, _), _ = await asyncio.gather(
        api("PUT", url, 604, body=cmd, status=(200, 409)), replace(api, review, c)
    )
    if status == 409:
        assert [x["media_asset_id"] for x in (await state(records, rel))["rows"]] == [c, b]
        await api("PUT", url, 604, body=await removal(api, rel, 604, b))
    after = await state(records, rel)
    assert after["rows"] == [{**before["rows"][0], "media_asset_id": c}]
    assert sorted(p["media_asset_id"] for p in after["history"]) == sorted([a, b])
    assert after["reviews"][0]["disposition"] == "replaced"


async def test_concurrent_saves_preserve_survivor_and_last_removal(api, records):
    _, _, rel = await new(api, "album")
    a, b = [await cleared(api, "gallery_private") for _ in range(2)]
    await pair(api, rel, a, b)
    url = f"albums/{rel}/placements"
    before = await state(records, rel)
    commands = [await removal(api, rel, 604, asset) for asset in (a, b)]
    replies = await asyncio.gather(*(api("PUT", url, 604, body=cmd, status=(200, 409)) for cmd in commands))
    assert sorted(code for code, _ in replies) == [200, 409]
    winner = next(i for i, (code, _) in enumerate(replies) if code == 200)
    survivor = before["rows"][1 - winner]
    saved = await state(records, rel)
    assert saved["rows"] == [survivor] and saved["writes"] == before["writes"] + 1
    assert before["rows"][winner].items() <= saved["history"][0].items()
    await api("PUT", url, 604, body=await removal(api, rel, 604, survivor["media_asset_id"]))
    final = await state(records, rel)
    assert final["rows"] == [] and len(final["history"]) == 2
    assert (await api("GET", f"albums/{rel}"))["items"] == []


async def test_draft_save_requires_complete_current_view(api, records):
    _, _, rel = await new(api, "album")
    a = await cleared(api, "gallery_private")
    g = await grant(api, a, "gallery_private")
    await place(api, rel, a)
    url = f"albums/{rel}/placements"
    cmd = await removal(api, rel, 604, a)
    body = {
        "expected_version": cmd["expected_version"],
        "placements": [{"media_asset_id": a, "display_order": 5, "caption": "Edited", "is_cover": False}],
    }
    await api("PUT", url, 604, body=body)
    await api("PUT", url, 604, body=body, status=409)
    await api("PUT", url, 604, body={"placements": []}, status=409)
    await withdraw(api, g)
    before = await state(records, rel)
    assert before["rows"][0]["caption"] == "Edited"
    await api("PUT", url, 604, body={"placements": [], "expected_version": before["version"]}, status=409)
    assert before == await state(records, rel)


async def test_current_grant_is_independent_of_archived_and_draft_grants(api, records):
    item, slug = await draft(api, "album")
    past = await wording(api, item, title="Earlier confidential text")
    old = await release(api, item, [past], visibility="restricted")
    await album_access(api, old, 60400)
    former = await cleared(api, "gallery_private", 604, "restricted")
    await place(api, old, former, 604, "Earlier confidential caption")
    await publish(api, old)
    now = await wording(api, item, title="Accessible edition")
    cur = await release(api, item, [now], visibility="restricted")
    admin = await album_access(api, cur, 60400)
    access = await album_access(api, cur, 60600)
    a, b = [await cleared(api, "gallery_private", 604, "restricted") for _ in range(2)]
    await pair(api, cur, a, b)
    future = await wording(api, item, title="Future confidential text")
    hidden = await release(api, item, [future], visibility="restricted")
    await place(api, hidden, former, 604, "Future confidential caption")
    ws = await api("GET", "content-workspace", 606)
    (context,) = [i for i in ws["items"] if i["content_item_id"] == item]
    assert context == {"content_item_id": item, "slug": slug, "content_kind": "album", "event_id": None}
    assert [r["id"] for r in ws["releases"] if r["item"] == item] == [cur]
    assert (await api("GET", f"content/releases/{old}/preview", 604))["stage"] == "archived"
    assert (await api("GET", f"content/releases/{cur}/preview", 606))["stage"] == "published"
    revisions = await api("GET", f"content/{item}/revisions", 606)
    assert [r["content_revision_id"] for r in revisions] == [now]
    assert all(
        token not in str([ws, revisions]) for token in (old, former, past, hidden, future, "confidential")
    )
    for forbidden, rev in ((old, past), (hidden, future)):
        await api("GET", f"content/releases/{forbidden}/preview", 606, status=403)
        await api(
            "POST",
            f"content/revisions/{rev}/restorations",
            606,
            body={"restoration_note": "Fixture"},
            status=403,
        )
        await api("POST", f"content/{item}/releases", 606, body={"revision_ids": [rev]}, status=403)
    unauthorized = await api("GET", "content-workspace", 601)
    assert all(v not in str(unauthorized) for v in (item, slug, old, cur, hidden, former, a, b))
    url = f"albums/{cur}/placements"
    cmd = await removal(api, cur, 606, b)
    await api("PUT", url, 601, body=cmd, status=403)
    await api("PUT", url, 606, body=cmd)
    assert [p["media_asset_id"] for p in (await state(records, cur))["rows"]] == [a]
    handle = await ticket(api, a, "gallery_private", cur, 606)
    assert await api("GET", f"media-handles/{handle}", 606) == _PNG
    next_cmd = await removal(api, cur, 606, a)
    await api("POST", f"albums/access-grants/{access}/revocations", 604)
    before = await state(records, cur)
    excluded = await api("GET", "content-workspace", 606)
    assert all(v not in str(excluded) for v in (item, slug, cur, a, admin, access))
    for path in (
        f"media-handles/{handle}",
        f"content/{item}/revisions",
        f"content/releases/{cur}/preview",
        f"albums/{cur}",
    ):
        await api("GET", path, 606, status=403)
    await api("PUT", url, 606, body=next_cmd, status=403)
    await api(
        "POST",
        f"albums/{cur}/access-grants",
        606,
        body={"person_id": str(fixture_id(60600)), "authority_evidence": "Synthetic"},
        status=403,
    )
    await api("POST", f"albums/access-grants/{admin}/revocations", 606, status=403)
    await api(
        "POST", f"content/{item}/revisions", 606, body={"language": "en", "title": "Revoked"}, status=403
    )
    assert before == await state(records, cur)


async def test_parallel_duplicate_batch_commits_once(api, records):
    _, _, rel = await new(api, "album")
    a, b = [await cleared(api, "gallery_private") for _ in range(2)]
    await pair(api, rel, a, b)
    before = await state(records, rel)
    url = f"albums/{rel}/placements"
    body = await removal(api, rel, 604, a)
    body["remove_placement_ids"] += (await removal(api, rel, 604, b))["remove_placement_ids"]
    key = uuid4()
    first, second = await asyncio.gather(*(api("PUT", url, 604, key=key, body=body) for _ in range(2)))
    assert first == second
    final = await state(records, rel)
    assert final["rows"] == [] and final["writes"] == before["writes"] + 1
    assert sorted(row["album_placement_id"] for row in final["history"]) == sorted(
        body["remove_placement_ids"]
    )
