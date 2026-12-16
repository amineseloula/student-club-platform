import asyncio
from datetime import UTC, datetime, timedelta
from uuid import uuid4

import pytest

from app.shared.files import Bucket, FileService, Scan, UploadRule

PNG = b"\x89PNG\r\n\x1a\nsynthetic"


class Clean:
    async def inspect(self, content):
        return Scan.CLEAN


class Broken:
    async def inspect(self, content):
        raise RuntimeError("private scanner diagnostics")


@pytest.fixture
def local_storage():
    owner = uuid4()
    revoked = set()
    now = [datetime(2026, 12, 16, tzinfo=UTC)]
    service = FileService(
        {Bucket.PROFILE: UploadRule(40, frozenset({"image/png"}))},
        lambda actor, action, subject, asset, purpose: actor == subject and actor not in revoked,
        synthetic_key=b"x" * 32,
        clock=lambda: now[0],
    )
    return service, owner, revoked, now


@pytest.mark.parametrize(
    "purpose,mime,content",
    [
        (Bucket.FINANCE, "image/png", PNG),
        (Bucket.PROFILE, "image/png", b"wrong"),
        (Bucket.PROFILE, "image/jpeg", PNG),
        (Bucket.PROFILE, "image/png", PNG * 30),
    ],
)
def test_invalid_or_unapproved_uploads(local_storage, purpose, mime, content):
    service, owner, _, _ = local_storage
    with pytest.raises(ValueError):
        service.upload(owner, purpose, mime, content)


async def test_quarantine_signed_handle_and_revocation(local_storage):
    service, owner, revoked, now = local_storage
    asset = service.upload(owner, Bucket.PROFILE, "image/png", PNG)
    for scanner in (None, Broken()):
        assert await service.scan(owner, asset, scanner) == Scan.UNAVAILABLE
        with pytest.raises(PermissionError):
            service.release(owner, asset)
        with pytest.raises(PermissionError):
            service.issue_handle(owner, asset, 10)
    assert await service.scan(owner, asset, Clean()) == Scan.CLEAN
    service.release(owner, asset)
    handle = service.issue_handle(owner, asset, 10)
    assert service.redeem(owner, handle) == PNG
    with pytest.raises(PermissionError):
        service.redeem(uuid4(), handle)
    revoked.add(owner)
    with pytest.raises(PermissionError):
        service.redeem(owner, handle)
    revoked.clear()
    now[0] += timedelta(seconds=10)
    with pytest.raises(PermissionError):
        service.redeem(owner, handle)


async def test_controlled_cleanup_and_scanner_concurrency(local_storage):
    service, owner, _, _ = local_storage
    asset = service.upload(owner, Bucket.PROFILE, "image/png", PNG)
    await service.scan(owner, asset, Clean())
    started, proceed = asyncio.Event(), asyncio.Event()

    class Slow:
        async def inspect(self, content):
            started.set()
            await proceed.wait()
            return Scan.UNAVAILABLE

    running = asyncio.create_task(service.scan(owner, asset, Slow()))
    await started.wait()
    with pytest.raises(PermissionError):
        service.release(owner, asset)
    proceed.set()
    assert await running == Scan.UNAVAILABLE
    await service.scan(owner, asset, Clean())
    service.release(owner, asset)
    reference = uuid4()
    service.set_reference(owner, asset, reference, linked=True)
    service.soft_delete(owner, asset)
    with pytest.raises(PermissionError):
        service.download(owner, asset)
    with pytest.raises(PermissionError):
        service.cleanup(owner, asset, retention_allows=True)
    service.set_reference(owner, asset, reference, linked=False)
    with pytest.raises(PermissionError):
        service.cleanup(owner, asset)
    service.cleanup(owner, asset, retention_allows=True)
