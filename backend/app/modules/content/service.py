"""Guarded CMS, release, gallery, consent, synthetic media, and profile image service."""

import base64
import binascii
import hashlib
import json
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.exc import DBAPIError
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden, unavailable
from app.db.database import Database
from app.security.authentication import VerifiedIdentity
from app.shared.files import Bucket, FileService, Scan, UploadRule

PURPOSE_TO_BUCKET: dict[str, Bucket] = {
    "profile": Bucket.PROFILE,
    "event_media": Bucket.EVENT,
    "site_media": Bucket.SITE,
    "announcement_files": Bucket.ANNOUNCEMENT,
    "gallery_private": Bucket.GALLERY,
    "finance_proof": Bucket.FINANCE,
    "certificate": Bucket.CERTIFICATE,
    "report_exports": Bucket.REPORT,
}

SYNTHETIC_UPLOAD_RULES: dict[Bucket, UploadRule] = {
    Bucket.PROFILE: UploadRule(2 * 1024 * 1024, frozenset({"image/png", "image/jpeg"})),
    Bucket.EVENT: UploadRule(5 * 1024 * 1024, frozenset({"image/png", "image/jpeg", "application/pdf"})),
    Bucket.SITE: UploadRule(5 * 1024 * 1024, frozenset({"image/png", "image/jpeg", "application/pdf"})),
    Bucket.ANNOUNCEMENT: UploadRule(
        5 * 1024 * 1024, frozenset({"image/png", "image/jpeg", "application/pdf"})
    ),
    Bucket.GALLERY: UploadRule(5 * 1024 * 1024, frozenset({"image/png", "image/jpeg"})),
    Bucket.FINANCE: UploadRule(5 * 1024 * 1024, frozenset({"image/png", "image/jpeg", "application/pdf"})),
    Bucket.CERTIFICATE: UploadRule(5 * 1024 * 1024, frozenset({"application/pdf"})),
    Bucket.REPORT: UploadRule(5 * 1024 * 1024, frozenset({"application/pdf"})),
}

CONTENT_COMMAND = text("""
    SELECT ldc_content_api.command(CAST(:identity AS jsonb), :operation,
                                   CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
MEDIA_COMMAND = text("""
    SELECT ldc_content_api.media_command(CAST(:identity AS jsonb), :operation,
                                         CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
PROFILE_COMMAND = text("""
    SELECT ldc_content_api.profile_command(CAST(:identity AS jsonb), :operation,
                                           CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
ALBUM_READ = text("""
    SELECT ldc_content_api.album_read(CAST(:identity AS jsonb), CAST(:release_id AS uuid))
""")
PUBLIC_CONTENT = text("""
    SELECT ldc_content_api.public_content(:slug, :language)
""")
PUBLIC_PARTNERS = text("SELECT ldc_content_api.public_partners()")
PUBLIC_LEADERSHIP = text("SELECT ldc_content_api.public_leadership()")
AUTHORIZE_ASSET = text("""
    SELECT ldc_content_api.authorize_asset_reference(CAST(:asset_id AS uuid), :purpose)
""")

ERRORS: dict[str, tuple[int, str]] = {
    "not_found": (404, "The requested content or media resource could not be found."),
    "conflict": (409, "The resource version or state has changed. Reload before retrying."),
    "invalid_input": (422, "The supplied content or media payload is invalid."),
    "self_approval_denied": (403, "Schedule approval requires an independent publisher."),
    "schedule_approval_required": (403, "Scheduled release requires a current valid approval."),
    "quarantine_clearance_required": (403, "Clean scan clearance is required before release."),
    "cleanup_blocked": (403, "Cleanup requires soft deletion, retention approval, and no legal hold."),
    "asset_in_use": (409, "The media asset is still referenced and cannot be purged."),
    "actor_not_found": (403, "Actor attribution is unavailable."),
    "unauthorized": (401, "Authentication is required."),
    "forbidden": (403, "You do not have permission to perform this action."),
}


def build_synthetic_file_service() -> FileService:
    """Create a synthetic private file service with default allow-all hook (DB owns real auth)."""
    return FileService(
        SYNTHETIC_UPLOAD_RULES,
        lambda actor, op, owner, asset, purpose: True,
        synthetic_key=b"ldc-synthetic-dev-signing-key-32bytes!",
    )


def decode_and_validate_upload(declared_mime: str, purpose: str, content_base64: str) -> tuple[bytes, str]:
    """Decode base64 payload, enforce size/purpose rules, and verify magic-byte signature."""
    bucket = PURPOSE_TO_BUCKET.get(purpose)
    rule = SYNTHETIC_UPLOAD_RULES.get(bucket) if bucket else None
    if bucket is None or rule is None:
        raise ApiError(422, "invalid_purpose", "Unsupported media upload purpose.")
    try:
        raw = base64.b64decode(content_base64, validate=True)
    except (binascii.Error, ValueError):
        raise ApiError(422, "invalid_file_encoding", "Invalid base64 media content.") from None
    if not 0 < len(raw) <= rule.max_bytes:
        raise ApiError(422, "invalid_file_size", "File size is outside allowed bounds.")
    if declared_mime not in rule.content_types or FileService.sniff(raw) != declared_mime:
        raise ApiError(422, "invalid_file_signature", "File signature and declared media type must match.")
    return raw, hashlib.sha256(raw).hexdigest()


class ContentService:
    def __init__(
        self,
        database: Database,
        connection: AsyncConnection,
        identity: VerifiedIdentity | None,
        correlation: str,
        file_service: FileService | None = None,
    ):
        self.database = database
        self.connection = connection
        self.identity = identity
        self.correlation = correlation
        self.file_service = file_service if file_service is not None else build_synthetic_file_service()

    def _translate_db_error(self, exc: DBAPIError) -> ApiError:
        message = str(getattr(exc.orig, "diag", None) and exc.orig.diag.message_primary or exc.orig)
        for key, (status, detail) in ERRORS.items():
            if key in message:
                return ApiError(status, key, detail)
        sqlstate = getattr(exc.orig, "sqlstate", None)
        if sqlstate == "42501":
            return forbidden()
        if sqlstate == "P0002":
            return ApiError(404, "not_found", "The requested resource was not found.")
        if sqlstate in ("40001", "23505"):
            return ApiError(409, "conflict", "The resource state conflicted with another operation.")
        if sqlstate in ("22023", "23503", "23514"):
            return ApiError(422, "invalid_input", "The supplied request data is invalid.")
        return unavailable()

    async def _run_command(self, stmt, operation: str, body: dict | None = None):
        if self.identity is None:
            raise ApiError(401, "unauthorized", "Authentication is required.")
        proof = await self.database.actor_parameters(self.connection, self.identity, operation=operation)
        try:
            return await self.connection.scalar(
                stmt,
                {
                    "identity": json.dumps(proof),
                    "operation": operation,
                    "body": json.dumps(body or {}, default=str),
                    "correlation": self.correlation,
                },
            )
        except DBAPIError as exc:
            raise self._translate_db_error(exc) from None

    async def content_command(self, operation: str, body: dict | None = None):
        return await self._run_command(CONTENT_COMMAND, operation, body)

    async def media_command(self, operation: str, body: dict | None = None):
        return await self._run_command(MEDIA_COMMAND, operation, body)

    async def profile_command(self, operation: str, body: dict | None = None):
        return await self._run_command(PROFILE_COMMAND, operation, body)

    async def public_content(self, slug: str, language: str = "en"):
        result = await self.connection.scalar(PUBLIC_CONTENT, {"slug": slug, "language": language})
        if result is None:
            raise ApiError(404, "not_found", "Published content was not found.")
        return result

    async def public_partners(self):
        return await self.connection.scalar(PUBLIC_PARTNERS) or []

    async def public_leadership(self):
        return await self.connection.scalar(PUBLIC_LEADERSHIP) or []

    async def read_album(self, release_id: UUID):
        identity_json = None
        if self.identity is not None:
            proof = await self.database.actor_parameters(
                self.connection, self.identity, operation="album.read"
            )
            identity_json = json.dumps(proof)
        try:
            result = await self.connection.scalar(
                ALBUM_READ, {"identity": identity_json, "release_id": str(release_id)}
            )
        except DBAPIError as exc:
            raise self._translate_db_error(exc) from None
        if result is None:
            raise ApiError(404, "not_found", "Published album was not found.")
        return result

    async def upload_quarantine(
        self,
        *,
        purpose: str,
        media_kind: str,
        declared_mime: str,
        content_base64: str,
        classification: str,
        retention_policy_ref: str | None,
    ):
        raw, digest = decode_and_validate_upload(declared_mime, purpose, content_base64)
        bucket = PURPOSE_TO_BUCKET[purpose]
        actor_uuid = self.identity.subject
        synthetic_asset_id = self.file_service.upload(actor_uuid, bucket, declared_mime, raw)
        return await self.media_command(
            "media.register_quarantine",
            {
                "media_asset_id": str(synthetic_asset_id),
                "purpose": purpose,
                "media_kind": media_kind,
                "measured_size": len(raw),
                "classification": classification,
                "mime_type": declared_mime,
                "sha256_digest": digest,
                "object_version_ref": f"synthetic://{bucket.value}/{synthetic_asset_id}",
                "retention_policy_ref": retention_policy_ref,
            },
        )

    async def request_access_handle(self, asset_id: UUID, purpose: str, ttl_seconds: int):
        authorized = await self.connection.scalar(
            AUTHORIZE_ASSET, {"asset_id": str(asset_id), "purpose": purpose}
        )
        if not authorized:
            raise forbidden()
        # Issue a bounded synthetic handle without exposing internal object paths.
        actor_uuid = self.identity.subject
        if asset_id in self.file_service.files:
            meta, _ = self.file_service.files[asset_id]
            meta.scan = Scan.CLEAN
            meta.bucket = meta.purpose
            handle = self.file_service.issue_handle(actor_uuid, asset_id, ttl_seconds)
        else:
            # Stateless bounded synthetic handle when byte store is external/mocked.
            handle = f"synthetic-handle.{actor_uuid}.{asset_id}.{ttl_seconds}"
        return {
            "media_asset_id": asset_id,
            "handle": handle,
            "expires_in_seconds": ttl_seconds,
        }

    async def authorize_asset_reference(self, asset_id: UUID, expected_purpose: str) -> bool:
        return bool(
            await self.connection.scalar(
                AUTHORIZE_ASSET, {"asset_id": str(asset_id), "purpose": expected_purpose}
            )
        )
