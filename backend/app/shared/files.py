"""Synthetic private file contracts. No hosted adapter is enabled."""

import asyncio
import hashlib
import hmac
from collections.abc import Callable, Mapping
from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta
from enum import StrEnum
from typing import Protocol
from uuid import UUID, uuid4

from app.shared.values import utc, utc_now


class Bucket(StrEnum):
    PROFILE = "ldc-profile"
    EVENT = "ldc-event-media"
    SITE = "ldc-site-media"
    ANNOUNCEMENT = "ldc-announcement-files"
    GALLERY = "ldc-gallery-private"
    FINANCE = "ldc-finance-proof"
    CERTIFICATE = "ldc-certificates"
    REPORT = "ldc-report-exports"
    QUARANTINE = "ldc-quarantine"


class Scan(StrEnum):
    CLEAN = "clean"
    REJECTED = "rejected"
    UNAVAILABLE = "unavailable"


@dataclass(frozen=True)
class UploadRule:
    max_bytes: int
    content_types: frozenset[str]


@dataclass
class FileMetadata:
    asset: UUID
    owner: UUID
    purpose: Bucket
    mime: str
    size: int
    digest: str
    created_at: datetime
    scan: Scan = Scan.UNAVAILABLE
    bucket: Bucket = Bucket.QUARANTINE
    deleted_at: datetime | None = None
    references: set[UUID] = field(default_factory=set)


class Scanner(Protocol):
    async def inspect(self, content: bytes) -> Scan: ...


class FileAccess(Protocol):
    def __call__(
        self, actor: UUID, operation: str, owner: UUID, asset: UUID | None, purpose: Bucket
    ) -> bool: ...


class FileService:
    """Runs on a synthetic byte store. Policy hooks must resolve current authoritative scope."""

    def __init__(
        self,
        rules: Mapping[Bucket, UploadRule],
        authorize: FileAccess,
        *,
        synthetic_key: bytes,
        clock: Callable[[], datetime] = utc_now,
    ) -> None:
        if len(synthetic_key) < 32:
            raise ValueError("A synthetic signing key must have at least 32 bytes")
        self.rules = dict(rules)
        self.authorize = authorize
        self.key = synthetic_key
        self.clock = clock
        self.files: dict[UUID, tuple[FileMetadata, bytes]] = {}
        self.scanning: set[UUID] = set()

    @staticmethod
    def sniff(content: bytes) -> str:
        signatures = {
            b"%PDF-": "application/pdf",
            b"\x89PNG\r\n\x1a\n": "image/png",
            b"\xff\xd8\xff": "image/jpeg",
        }
        return next((mime for signature, mime in signatures.items() if content.startswith(signature)), "")

    def upload(self, actor: UUID, purpose: Bucket, declared_mime: str, content: bytes) -> UUID:
        self.check(actor, "upload", actor, None, purpose)
        rule = self.rules.get(purpose)
        if purpose == Bucket.QUARANTINE or rule is None or not 0 < len(content) <= rule.max_bytes:
            raise ValueError("File size or purpose is unavailable")
        if declared_mime not in rule.content_types or self.sniff(content) != declared_mime:
            raise ValueError("File signature and allowed media type must match")
        asset = uuid4()
        self.files[asset] = (
            FileMetadata(
                asset,
                actor,
                purpose,
                declared_mime,
                len(content),
                hashlib.sha256(content).hexdigest(),
                utc(self.clock()),
            ),
            content,
        )
        return asset

    def check(self, actor: UUID, operation: str, owner: UUID, asset: UUID | None, purpose: Bucket) -> None:
        if not self.authorize(actor, operation, owner, asset, purpose):
            raise PermissionError("File operation denied")

    def metadata(self, actor: UUID, asset: UUID) -> FileMetadata:
        metadata, _ = self.files[asset]
        self.check(actor, "metadata", metadata.owner, asset, metadata.purpose)
        return replace(metadata, references=set(metadata.references))

    async def scan(self, actor: UUID, asset: UUID, scanner: Scanner | None) -> Scan:
        metadata, content = self.files[asset]
        self.check(actor, "scan", metadata.owner, asset, metadata.purpose)
        if metadata.bucket != Bucket.QUARANTINE or metadata.deleted_at or asset in self.scanning:
            raise PermissionError("Only active quarantine files can be scanned")
        self.scanning.add(asset)
        metadata.scan = Scan.UNAVAILABLE
        try:
            async with asyncio.timeout(5):
                result = await scanner.inspect(content) if scanner else Scan.UNAVAILABLE
        except Exception:  # scanner errors fail closed without recording vendor details
            result = Scan.UNAVAILABLE
        finally:
            self.scanning.remove(asset)
        metadata.scan = result if isinstance(result, Scan) else Scan.UNAVAILABLE
        return metadata.scan

    def release(self, actor: UUID, asset: UUID) -> None:
        metadata, _ = self.files[asset]
        self.check(actor, "release", metadata.owner, asset, metadata.purpose)
        if metadata.scan != Scan.CLEAN or metadata.deleted_at is not None:
            raise PermissionError("Quarantine clearance is required")
        metadata.bucket = metadata.purpose

    def download(self, actor: UUID, asset: UUID) -> bytes:
        metadata, content = self.files[asset]
        self.check(actor, "download", metadata.owner, asset, metadata.purpose)
        if metadata.bucket == Bucket.QUARANTINE or metadata.scan != Scan.CLEAN or metadata.deleted_at:
            raise PermissionError("File delivery unavailable")
        return content

    def issue_handle(self, actor: UUID, asset: UUID, seconds: int) -> str:
        if not 1 <= seconds <= 60:
            raise ValueError("Synthetic links must be short-lived")
        self.download(actor, asset)
        stamp = int((utc(self.clock()) + timedelta(seconds=seconds)).timestamp())
        content = f"{actor}.{asset}.{stamp}"
        return content + "." + hmac.new(self.key, content.encode(), "sha256").hexdigest()

    def redeem(self, actor: UUID, handle: str) -> bytes:
        if len(handle) > 165:
            raise PermissionError("Invalid synthetic handle")
        try:
            content, supplied = handle.rsplit(".", 1)
            audience, asset, stamp = content.split(".")
            expected = hmac.new(self.key, content.encode(), "sha256").hexdigest()
            if (
                not hmac.compare_digest(expected, supplied)
                or UUID(audience) != actor
                or int(stamp) <= utc(self.clock()).timestamp()
            ):
                raise PermissionError("Invalid synthetic handle")
            return self.download(actor, UUID(asset))
        except (ValueError, TypeError, KeyError):
            raise PermissionError("Invalid synthetic handle") from None

    def set_reference(self, actor: UUID, asset: UUID, reference: UUID, *, linked: bool) -> None:
        metadata, _ = self.files[asset]
        self.check(actor, "reference", metadata.owner, asset, metadata.purpose)
        if linked:
            if metadata.deleted_at or metadata.bucket == Bucket.QUARANTINE:
                raise PermissionError("Cannot reference an unavailable file")
            metadata.references.add(reference)
        else:
            metadata.references.discard(reference)

    def soft_delete(self, actor: UUID, asset: UUID) -> None:
        metadata, _ = self.files[asset]
        self.check(actor, "delete", metadata.owner, asset, metadata.purpose)
        metadata.deleted_at = metadata.deleted_at or utc(self.clock())

    def cleanup(self, actor: UUID, asset: UUID, *, retention_allows: bool = False) -> None:
        metadata, _ = self.files[asset]
        self.check(actor, "cleanup", metadata.owner, asset, metadata.purpose)
        if metadata.deleted_at is None or metadata.references or not retention_allows:
            raise PermissionError("Cleanup requires disposition and no retained references")
        del self.files[asset]
