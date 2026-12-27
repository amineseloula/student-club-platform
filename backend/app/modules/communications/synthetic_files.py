"""Reviewed fixture assets for the local announcement attachment workflow."""

import secrets
from base64 import b64decode
from uuid import UUID, uuid4

from app.modules.communications.adapters import check_synthetic_attachment
from app.shared.files import Bucket, FileService, Scan, UploadRule

_PNG = b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQtI0GAAE8ALogKB3iAAAAAElFTkSuQmCC"
)


def _sample_pdf() -> bytes:
    objects = (
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Count 1 /Kids [3 0 R] >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 120] >>",
    )
    document = bytearray(b"%PDF-1.4\n")
    offsets = []
    for number, value in enumerate(objects, 1):
        offsets.append(len(document))
        document.extend(f"{number} 0 obj\n".encode() + value + b"\nendobj\n")
    xref = len(document)
    document.extend(b"xref\n0 4\n0000000000 65535 f \n")
    for offset in offsets:
        document.extend(f"{offset:010} 00000 n \n".encode())
    document.extend(f"trailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode())
    return bytes(document)


class _ReviewedFixtureScanner:
    async def inspect(self, content: bytes) -> Scan:
        return Scan.CLEAN if content in (_PNG, _sample_pdf()) else Scan.REJECTED


class SyntheticAnnouncementFiles:
    """Maps cleared synthetic media UUIDs to FileService uploads."""

    def __init__(self) -> None:
        self.owner = uuid4()
        self.files = FileService(
            {Bucket.ANNOUNCEMENT: UploadRule(4096, frozenset({"image/png", "application/pdf"}))},
            lambda actor, operation, owner, asset, purpose: (
                actor == owner == self.owner and purpose == Bucket.ANNOUNCEMENT
            ),
            synthetic_key=secrets.token_bytes(32),
        )
        self.assets: dict[UUID, UUID] = {}

    async def prepare(self) -> None:
        for suffix, mime, content in (
            ("050401", "image/png", _PNG),
            ("050402", "application/pdf", _sample_pdf()),
        ):
            public_id = UUID(f"00000000-0000-4000-8000-000000{suffix}")
            uploaded = self.files.upload(self.owner, Bucket.ANNOUNCEMENT, mime, content)
            await self.files.scan(self.owner, uploaded, _ReviewedFixtureScanner())
            self.files.release(self.owner, uploaded)
            self.assets[public_id] = uploaded

    def fetch_authorized(self, asset: UUID) -> tuple[bytes, str] | None:
        stored = self.assets.get(asset)
        if stored is None:
            return None
        # The HTTP caller has just resolved membership and D clearance through PostgreSQL.
        content = check_synthetic_attachment(
            self.files, self.owner, stored, is_public=False, clearance_lookup=lambda *_: True
        )
        return (content, self.files.metadata(self.owner, stored).mime) if content is not None else None
