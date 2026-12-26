"""FastAPI router for Package D: CMS, releases, galleries, consent, media, and profile image."""

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request

from app.dependencies.auth import AuthenticatedIdentity, CurrentActor, IdentityConnection
from app.modules.content.schemas import (
    AlbumAccessGrantCreate,
    AlbumPlacementsSet,
    AlbumReadResponse,
    AssetReferenceCheckRequest,
    AssetReferenceCheckResponse,
    ConsentGrantCreate,
    ConsentWithdrawRequest,
    ContentItemRef,
    ContentItemUpsert,
    DepictionCreate,
    MediaAccessHandleResponse,
    MediaAccessRequest,
    MediaAssetRef,
    MediaAssetUploadRequest,
    MediaCleanupRequest,
    MediaReleaseRequest,
    MediaScanRequest,
    MediaSubjectUpsert,
    PartnerPublic,
    PartnerUpsert,
    ProfileImageAssignmentRef,
    ProfileImageSet,
    PublicationReviewResolve,
    PublishedContentFragment,
    ReleaseCreate,
    ReleaseRef,
    ReleaseSchedule,
    RevisionCreate,
    RevisionRef,
    RevisionRestore,
    RevisionSummary,
    ScheduleApprovalRef,
    SponsorshipUpsert,
)
from app.modules.content.service import ContentService
from app.shared.values import Language

router = APIRouter(tags=["content"])


def content_service(
    request: Request, connection: IdentityConnection, identity: AuthenticatedIdentity
) -> ContentService:
    return ContentService(request.app.state.database, connection, identity, request.state.request_id)


Service = Annotated[ContentService, Depends(content_service)]


def require_permission(perm: str, *, mfa: bool = False):
    def check(actor: CurrentActor) -> None:
        if mfa:
            actor.require_mfa()
        actor.require_permission(
            perm, "write" if perm != "content.publish" else "publish", perm.split(".")[0]
        )

    return check


# --- Public Read Endpoints ---


@router.get("/content/leadership", tags=["content"])
async def public_leadership(request: Request):
    async with request.app.state.database.transaction() as conn:
        svc = ContentService(request.app.state.database, conn, None, request.state.request_id)
        return await svc.public_leadership()


@router.get("/content/{slug}", response_model=PublishedContentFragment)
async def get_public_content(
    slug: str,
    request: Request,
    language: Annotated[Language, Query()] = "en",
):
    async with request.app.state.database.transaction() as conn:
        svc = ContentService(request.app.state.database, conn, None, request.state.request_id)
        return await svc.public_content(slug, language)


@router.get("/partners", response_model=list[PartnerPublic])
async def get_public_partners(request: Request):
    async with request.app.state.database.transaction() as conn:
        svc = ContentService(request.app.state.database, conn, None, request.state.request_id)
        return await svc.public_partners()


@router.get("/albums/{release_id}", response_model=AlbumReadResponse)
async def get_album(release_id: UUID, request: Request):
    auth_headers = request.headers.getlist("authorization")
    identity = None
    if auth_headers:
        identity = await request.app.state.auth.authenticate(auth_headers)
    async with request.app.state.database.transaction() as conn:
        svc = ContentService(request.app.state.database, conn, identity, request.state.request_id)
        return await svc.read_album(release_id)


# --- Editorial CMS & Releases ---


@router.post(
    "/content/items",
    response_model=ContentItemRef,
    dependencies=[Depends(require_permission("content.edit"))],
)
async def upsert_content_item(body: ContentItemUpsert, service: Service):
    return await service.content_command("content.upsert_item", body.model_dump(mode="json"))


@router.post(
    "/content/{content_item_id}/revisions",
    response_model=RevisionRef,
    dependencies=[Depends(require_permission("content.edit"))],
)
async def add_revision(content_item_id: UUID, body: RevisionCreate, service: Service):
    return await service.content_command(
        "content.add_revision", body.model_dump(mode="json") | {"content_item_id": str(content_item_id)}
    )


@router.get(
    "/content/{content_item_id}/revisions",
    response_model=list[RevisionSummary],
    dependencies=[Depends(require_permission("content.edit"))],
)
async def list_revisions(content_item_id: UUID, service: Service):
    return await service.content_command("content.list_revisions", {"content_item_id": str(content_item_id)})


@router.post(
    "/content/revisions/{revision_id}/restorations",
    response_model=RevisionRef,
    dependencies=[Depends(require_permission("content.edit"))],
)
async def restore_revision(revision_id: UUID, body: RevisionRestore, service: Service):
    return await service.content_command(
        "content.restore_revision", body.model_dump(mode="json") | {"source_revision_id": str(revision_id)}
    )


@router.post(
    "/content/{content_item_id}/releases",
    response_model=ReleaseRef,
    dependencies=[Depends(require_permission("content.edit"))],
)
async def create_release(content_item_id: UUID, body: ReleaseCreate, service: Service):
    return await service.content_command(
        "content.create_release", body.model_dump(mode="json") | {"content_item_id": str(content_item_id)}
    )


@router.get(
    "/content/releases/{release_id}/preview",
    dependencies=[Depends(require_permission("content.edit"))],
)
async def preview_release(release_id: UUID, service: Service):
    return await service.content_command("content.preview_release", {"content_release_id": str(release_id)})


@router.post(
    "/content/releases/{release_id}/schedule",
    response_model=ReleaseRef,
    dependencies=[Depends(require_permission("content.publish", mfa=True))],
)
async def schedule_release(release_id: UUID, body: ReleaseSchedule, service: Service):
    return await service.content_command(
        "content.schedule_release", body.model_dump(mode="json") | {"content_release_id": str(release_id)}
    )


@router.post(
    "/content/releases/{release_id}/schedule-approvals",
    response_model=ScheduleApprovalRef,
    dependencies=[Depends(require_permission("content.publish", mfa=True))],
)
async def approve_schedule(release_id: UUID, service: Service):
    return await service.content_command("content.approve_schedule", {"content_release_id": str(release_id)})


@router.post(
    "/content/releases/{release_id}/publish",
    response_model=ReleaseRef,
    dependencies=[Depends(require_permission("content.publish", mfa=True))],
)
async def publish_release(release_id: UUID, service: Service):
    return await service.content_command("content.publish_release", {"content_release_id": str(release_id)})


@router.post(
    "/content/releases/{release_id}/archive",
    response_model=ReleaseRef,
    dependencies=[Depends(require_permission("content.publish", mfa=True))],
)
async def archive_release(release_id: UUID, service: Service):
    return await service.content_command("content.archive_release", {"content_release_id": str(release_id)})


@router.post("/partners", dependencies=[Depends(require_permission("content.edit"))])
async def upsert_partner(body: PartnerUpsert, service: Service):
    return await service.content_command("content.upsert_partner", body.model_dump(mode="json"))


@router.post(
    "/partners/{partner_id}/sponsorships", dependencies=[Depends(require_permission("content.edit"))]
)
async def upsert_sponsorship(partner_id: UUID, body: SponsorshipUpsert, service: Service):
    return await service.content_command(
        "content.upsert_sponsorship", body.model_dump(mode="json") | {"partner_id": str(partner_id)}
    )


# --- Galleries, Album Access, Media Assets & Consent ---


@router.put("/albums/{release_id}/placements", dependencies=[Depends(require_permission("content.edit"))])
async def set_album_placements(release_id: UUID, body: AlbumPlacementsSet, service: Service):
    return await service.media_command(
        "album.set_placements", body.model_dump(mode="json") | {"content_release_id": str(release_id)}
    )


@router.post("/albums/{release_id}/access-grants", dependencies=[Depends(require_permission("content.edit"))])
async def grant_album_access(release_id: UUID, body: AlbumAccessGrantCreate, service: Service):
    return await service.media_command(
        "album.grant_access", body.model_dump(mode="json") | {"content_release_id": str(release_id)}
    )


@router.post(
    "/albums/access-grants/{grant_id}/revocations", dependencies=[Depends(require_permission("content.edit"))]
)
async def revoke_album_access(grant_id: UUID, service: Service):
    return await service.media_command("album.revoke_access", {"album_access_grant_id": str(grant_id)})


@router.post("/media-assets", response_model=MediaAssetRef)
async def upload_media_asset(body: MediaAssetUploadRequest, _actor: CurrentActor, service: Service):
    return await service.upload_quarantine(
        purpose=body.purpose,
        media_kind=body.media_kind,
        declared_mime=body.declared_mime,
        content_base64=body.content_base64,
        classification=body.classification,
        retention_policy_ref=body.retention_policy_ref,
    )


@router.post(
    "/media-assets/{asset_id}/scans", dependencies=[Depends(require_permission("media.manage", mfa=True))]
)
async def record_media_scan(asset_id: UUID, body: MediaScanRequest, service: Service):
    return await service.media_command(
        "media.record_scan", body.model_dump(mode="json") | {"media_asset_id": str(asset_id)}
    )


@router.post(
    "/media-assets/{asset_id}/releases", dependencies=[Depends(require_permission("media.manage", mfa=True))]
)
async def release_media_asset(asset_id: UUID, body: MediaReleaseRequest, service: Service):
    return await service.media_command(
        "media.release_asset", body.model_dump(mode="json") | {"media_asset_id": str(asset_id)}
    )


@router.post("/media-assets/{asset_id}/access-requests", response_model=MediaAccessHandleResponse)
async def request_media_access(
    asset_id: UUID, body: MediaAccessRequest, _actor: CurrentActor, service: Service
):
    return await service.request_access_handle(asset_id, body.purpose, body.ttl_seconds)


@router.post(
    "/media-assets/{asset_id}/soft-deletes",
    dependencies=[Depends(require_permission("media.manage", mfa=True))],
)
async def soft_delete_media_asset(asset_id: UUID, service: Service):
    return await service.media_command("media.soft_delete", {"media_asset_id": str(asset_id)})


@router.post(
    "/media-assets/{asset_id}/cleanup", dependencies=[Depends(require_permission("media.manage", mfa=True))]
)
async def cleanup_media_asset(asset_id: UUID, body: MediaCleanupRequest, service: Service):
    return await service.media_command(
        "media.cleanup", body.model_dump(mode="json") | {"media_asset_id": str(asset_id)}
    )


@router.post("/media-subjects", dependencies=[Depends(require_permission("consent.manage"))])
async def upsert_media_subject(body: MediaSubjectUpsert, service: Service):
    return await service.media_command("subject.upsert", body.model_dump(mode="json"))


@router.post(
    "/media-assets/{asset_id}/depictions", dependencies=[Depends(require_permission("consent.manage"))]
)
async def create_depiction(asset_id: UUID, body: DepictionCreate, service: Service):
    return await service.media_command(
        "subject.depict", body.model_dump(mode="json") | {"media_asset_id": str(asset_id)}
    )


@router.post("/media-consents", dependencies=[Depends(require_permission("consent.manage"))])
async def grant_consent(body: ConsentGrantCreate, service: Service):
    return await service.media_command("consent.grant", body.model_dump(mode="json"))


@router.post("/media-consents/{grant_id}/withdrawals")
async def withdraw_consent(
    grant_id: UUID, body: ConsentWithdrawRequest, _actor: CurrentActor, service: Service
):
    return await service.media_command(
        "consent.withdraw", body.model_dump(mode="json") | {"consent_grant_id": str(grant_id)}
    )


@router.get("/publication-reviews", dependencies=[Depends(require_permission("consent.manage"))])
async def list_publication_reviews(service: Service, disposition: str | None = None):
    return await service.media_command("consent.list_reviews", {"disposition": disposition})


@router.post(
    "/publication-reviews/{review_id}/resolutions",
    dependencies=[Depends(require_permission("consent.manage", mfa=True))],
)
async def resolve_publication_review(review_id: UUID, body: PublicationReviewResolve, service: Service):
    return await service.media_command(
        "consent.resolve_review", body.model_dump(mode="json") | {"publication_review_id": str(review_id)}
    )


# --- Profile Image (D17) & Cross-Module Asset Reference ---


@router.get("/me/profile-image", response_model=ProfileImageAssignmentRef | None)
async def get_my_profile_image(_actor: CurrentActor, service: Service):
    return await service.profile_command("profile_image.get", {})


@router.put("/me/profile-image", response_model=ProfileImageAssignmentRef)
async def set_my_profile_image(body: ProfileImageSet, _actor: CurrentActor, service: Service):
    return await service.profile_command("profile_image.set", body.model_dump(mode="json"))


@router.post("/media-assets/{asset_id}/reference-checks", response_model=AssetReferenceCheckResponse)
async def check_asset_reference(
    asset_id: UUID, body: AssetReferenceCheckRequest, _actor: CurrentActor, service: Service
):
    authorized = await service.authorize_asset_reference(asset_id, body.expected_purpose)
    return AssetReferenceCheckResponse(
        media_asset_id=asset_id, expected_purpose=body.expected_purpose, authorized=authorized
    )
