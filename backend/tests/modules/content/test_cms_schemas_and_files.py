"""Unit tests for Package D schemas, synthetic media validation, and error translation."""

import base64
from types import SimpleNamespace
from unittest.mock import MagicMock
from uuid import uuid4

import pytest
from pydantic import ValidationError
from sqlalchemy.exc import DBAPIError

from app.core.errors import ApiError
from app.modules.content.schemas import (
    ContentItemUpsert,
    MediaAssetUploadRequest,
    ProfileImageSet,
    RevisionCreate,
)
from app.modules.content.service import (
    ContentService,
    build_synthetic_file_service,
    decode_and_validate_upload,
)
from app.shared.files import Bucket, Scan
from app.shared.values import direction, localized

PNG_BYTES = b"\x89PNG\r\n\x1a\n" + b"\x00" * 16
JPEG_BYTES = b"\xff\xd8\xff\xe0" + b"\x00" * 16
PDF_BYTES = b"%PDF-1.7\n" + b"\x00" * 16


def test_schema_forbids_extra_fields_and_invalid_slugs():
    with pytest.raises(ValidationError):
        ContentItemUpsert(content_kind="article", slug="valid-slug", unexpected="x")
    with pytest.raises(ValidationError):
        ContentItemUpsert(content_kind="article", slug="Invalid Slug!")
    item = ContentItemUpsert(content_kind="article", slug="mission-2026")
    assert item.slug == "mission-2026"

    rev = RevisionCreate(language="ar", title="مهمة النادي")
    assert rev.language == "ar"
    assert direction(rev.language) == "rtl"


def test_localized_fallback_order_no_duplicates():
    variants = {"fr": "Mission FR", "ar": "المهمة"}
    lang, text = localized(variants, "en")
    assert lang == "fr"
    assert text == "Mission FR"
    assert direction(lang) == "ltr"


def test_decode_and_validate_upload_sniffs_magic_bytes():
    raw, digest = decode_and_validate_upload("image/png", "profile", base64.b64encode(PNG_BYTES).decode())
    assert raw == PNG_BYTES
    assert len(digest) == 64

    # Mismatched declared mime vs actual bytes fails closed.
    with pytest.raises(ApiError) as exc:
        decode_and_validate_upload("image/jpeg", "profile", base64.b64encode(PNG_BYTES).decode())
    assert exc.value.status == 422
    assert exc.value.code == "invalid_file_signature"

    # Profile bucket disallows PDF.
    with pytest.raises(ApiError) as exc2:
        decode_and_validate_upload("application/pdf", "profile", base64.b64encode(PDF_BYTES).decode())
    assert exc2.value.status == 422


@pytest.mark.asyncio
async def test_synthetic_file_service_quarantine_scan_release_and_handles():
    svc = build_synthetic_file_service()
    actor = uuid4()
    asset = svc.upload(actor, Bucket.GALLERY, "image/jpeg", JPEG_BYTES)
    meta = svc.metadata(actor, asset)
    assert meta.bucket == Bucket.QUARANTINE
    assert meta.scan == Scan.UNAVAILABLE

    # Cannot release or download while quarantined.
    with pytest.raises(PermissionError):
        svc.release(actor, asset)
    with pytest.raises(PermissionError):
        svc.download(actor, asset)

    class CleanScanner:
        async def inspect(self, content: bytes) -> Scan:
            return Scan.CLEAN

    assert await svc.scan(actor, asset, CleanScanner()) == Scan.CLEAN
    svc.release(actor, asset)
    assert svc.metadata(actor, asset).bucket == Bucket.GALLERY

    handle = svc.issue_handle(actor, asset, 30)
    assert svc.redeem(actor, handle) == JPEG_BYTES

    # Wrong actor cannot redeem handle.
    with pytest.raises(PermissionError):
        svc.redeem(uuid4(), handle)


def test_db_error_translation():
    service = ContentService(MagicMock(), MagicMock(), None, str(uuid4()))

    def make_exc(msg: str, sqlstate: str = "42501"):
        orig = SimpleNamespace(diag=SimpleNamespace(message_primary=msg), sqlstate=sqlstate)
        return DBAPIError("SELECT 1", {}, orig)

    assert service._translate_db_error(make_exc("self_approval_denied")).status == 403
    assert service._translate_db_error(make_exc("quarantine_clearance_required")).status == 403
    assert service._translate_db_error(make_exc("asset_in_use", "42501")).status == 409
    assert service._translate_db_error(make_exc("not_found", "P0002")).status == 404
    assert service._translate_db_error(make_exc("conflict", "40001")).status == 409


def test_upload_and_profile_schemas():
    req = MediaAssetUploadRequest(
        purpose="profile",
        media_kind="image",
        declared_mime="image/png",
        content_base64=base64.b64encode(PNG_BYTES).decode(),
    )
    assert req.classification == "private"
    prof = ProfileImageSet(media_asset_id=uuid4())
    assert prof.visibility == "members"
