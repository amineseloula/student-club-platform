"""Versioned HTTP routes for Work Package C – Communication & Notifications."""

from collections.abc import AsyncIterator
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request, Response
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden
from app.dependencies.auth import AuthenticatedIdentity, CurrentActor, IdentityConnection
from app.modules.communications.schemas import (
    AnnouncementCopy,
    AnnouncementCreate,
    AnnouncementDraftResult,
    AnnouncementPin,
    AnnouncementPublish,
    AnnouncementPublishResult,
    AnnouncementReadUpdate,
    AnnouncementRevise,
    AnnouncementScheduleApprove,
    AnnouncementScheduleResult,
    AnnouncementSummary,
    AttachmentAccessResult,
    ContactInquiryAck,
    ContactInquiryCreate,
    ConversationStatusUpdate,
    HandlingStage,
    InboundEvidenceCreate,
    ManualReviewItem,
    ManualReviewResolve,
    NotificationPage,
    NotificationReadAllResult,
    NotificationReadResult,
    NotificationReadUpdate,
    PreferenceEntry,
    PreferencesUpdate,
    ProducerNoticeRequest,
    ProducerNoticeResult,
    ReadStateResult,
    ReleaseStage,
    ReminderInvalidateResult,
    ReminderRulesConfigure,
    ReminderRulesResult,
    ReminderStageResult,
    StaffAnnouncementDetail,
    StaffAnnouncementItem,
    StaffConversationDetail,
    StaffConversationSummary,
    StaffReadProgressUpdate,
    StaffReplyCreate,
    StaffReplyResult,
)
from app.modules.communications.service import (
    COMMS_EDIT_PERMISSION,
    COMMS_PUBLISH_PERMISSION,
    INBOX_READ_PERMISSION,
    INBOX_REPLY_PERMISSION,
    CommunicationsService,
    ContactRateLimiter,
)
from app.security.authentication import VerifiedIdentity
from app.security.authorization import Actor
from app.shared.values import Language, Page, PageWindow

router = APIRouter(tags=["communications"])

# Dedicated endpoint-specific rate limiter for anonymous public contact inquiries.
_contact_limiter = ContactRateLimiter(limit=5, window_seconds=300, max_clients=5000)


async def anon_connection(request: Request) -> AsyncIterator[AsyncConnection]:
    """Narrow transaction under ldc_app_runtime for explicitly public endpoints only."""
    async with request.app.state.database.transaction() as connection:
        yield connection


AnonConnection = Annotated[AsyncConnection, Depends(anon_connection, scope="function")]


async def optional_identity(request: Request) -> VerifiedIdentity | None:
    headers = request.headers.getlist("authorization")
    if not headers:
        return None
    return await request.app.state.auth.authenticate(headers)


OptionalIdentity = Annotated[VerifiedIdentity | None, Depends(optional_identity)]


def comms_service(
    request: Request, connection: IdentityConnection, identity: AuthenticatedIdentity
) -> CommunicationsService:
    return CommunicationsService(request.app.state.database, connection, request.state.request_id, identity)


Service = Annotated[CommunicationsService, Depends(comms_service)]


class AnnouncementWindow(PageWindow):
    locale: Language = "en"
    unread_only: bool = False


class NotificationWindow(PageWindow):
    locale: Language | None = None
    unread_only: bool = False


class ConversationWindow(PageWindow):
    stage: HandlingStage | None = None


def _requires_any(*permissions: tuple[str, str, str]):
    def check(current: CurrentActor) -> Actor:
        current.require_mfa()
        held = {(g.permission, g.operation, g.scope) for g in current.facts.grants}
        if not current.facts.student_verified or not (held & set(permissions)):
            raise forbidden()
        return current

    return check


def _page_result(items: list[dict], window: PageWindow, ts_field: str, id_field: str) -> dict:
    shown = items[: window.limit]
    if len(items) > window.limit:
        return {"items": shown, "next_before": shown[-1][ts_field], "next_id": shown[-1][id_field]}
    return {"items": shown}


# ---------- Public & Authorized Announcement Feed (FR-COM-003) ----------


@router.get("/announcements", response_model=Page[AnnouncementSummary])
async def list_announcements(
    request: Request,
    window: Annotated[AnnouncementWindow, Query()],
    conn: AnonConnection,
    identity: OptionalIdentity,
):
    svc = CommunicationsService(request.app.state.database, conn, request.state.request_id, identity)
    if identity is None:
        items = await svc.public_announcements(
            locale=window.locale, before=window.before, before_id=window.before_id, limit=window.limit
        )
    else:
        items = await svc.announcement(
            "list_feed",
            {
                "locale": window.locale,
                "unread_only": window.unread_only,
                "limit": window.limit,
                "before": window.before.isoformat() if window.before else None,
                "before_id": str(window.before_id) if window.before_id else None,
            },
        )
    return _page_result(items, window, "published_at", "edition_id")


@router.get("/announcements/{edition_id}", response_model=AnnouncementSummary)
async def get_announcement_detail(
    edition_id: UUID,
    request: Request,
    conn: AnonConnection,
    identity: OptionalIdentity,
    locale: Language = "en",
):
    svc = CommunicationsService(request.app.state.database, conn, request.state.request_id, identity)
    if identity is None:
        return await svc.public_announcement_detail(edition_id, locale=locale)
    return await svc.announcement("get_detail", {"edition_id": str(edition_id), "locale": locale})


@router.get(
    "/announcements/{edition_id}/attachments/{asset_id}",
    response_model=AttachmentAccessResult,
)
async def check_announcement_attachment(edition_id: UUID, asset_id: UUID, service: Service):
    return await service.announcement(
        "check_attachment", {"edition_id": str(edition_id), "asset_id": str(asset_id)}
    )


@router.get("/announcements/{edition_id}/attachments/{asset_id}/content", response_class=Response)
async def download_announcement_attachment(
    edition_id: UUID, asset_id: UUID, request: Request, conn: AnonConnection, identity: OptionalIdentity
):
    svc = CommunicationsService(request.app.state.database, conn, request.state.request_id, identity)
    if identity is None:
        edition = await svc.public_announcement_detail(edition_id, locale="en")
        if str(asset_id) not in edition["attachments"]:
            raise ApiError(404, "not_found", "The requested attachment is unavailable.")
    else:
        await svc.announcement("check_attachment", {"edition_id": str(edition_id), "asset_id": str(asset_id)})
    files = request.app.state.announcement_files
    asset = files.fetch_authorized(asset_id) if files else None
    if asset is None and files is not None:
        import base64

        stored = await svc.synthetic_attachment(edition_id, asset_id)
        if stored:
            asset = (base64.b64decode(stored["data"]), stored["mime"])
    if asset is None:
        raise ApiError(404, "not_found", "The requested attachment is unavailable.")
    content, media_type = asset
    extension = "pdf" if media_type == "application/pdf" else "png"
    return Response(
        content,
        media_type=media_type,
        headers={
            "Content-Disposition": f'attachment; filename="announcement-{asset_id}.{extension}"',
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


@router.post("/announcements/{edition_id}/reads", response_model=ReadStateResult)
async def mark_announcement_read(edition_id: UUID, body: AnnouncementReadUpdate, service: Service):
    return await service.announcement(
        "mark_read",
        {"edition_id": str(edition_id), "read": body.read},
        write=True,
    )


# ---------- Staff Announcement Lifecycle (FR-COM-001, FR-COM-002) ----------


@router.get("/staff/announcements", response_model=list[StaffAnnouncementItem])
async def list_staff_announcements(
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION, COMMS_PUBLISH_PERMISSION))],
    before_revision: int | None = Query(default=None, gt=0),
    stage: ReleaseStage | None = None,
    locale: Language = "en",
    limit: int = Query(default=20, ge=1, le=100),
):
    return await service.announcement(
        "list_staff", {"stage": stage, "locale": locale, "limit": limit, "before_revision": before_revision}
    )


@router.get("/staff/announcements/{edition_id}", response_model=StaffAnnouncementDetail)
async def get_staff_announcement(
    edition_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION, COMMS_PUBLISH_PERMISSION))],
):
    return await service.announcement("get_staff", {"edition_id": str(edition_id)})


@router.post("/announcements", response_model=AnnouncementDraftResult, status_code=201)
async def create_announcement(
    body: AnnouncementCreate,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION))],
):
    return await service.announcement("create_draft", body.model_dump(mode="json"), write=True)


@router.patch("/announcements/{edition_id}", response_model=AnnouncementDraftResult)
async def revise_announcement(
    edition_id: UUID,
    body: AnnouncementRevise,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION))],
):
    payload = body.model_dump(mode="json", exclude_unset=True) | {"edition_id": str(edition_id)}
    return await service.announcement("revise_draft", payload, write=True)


@router.post("/announcements/{edition_id}/copies", response_model=AnnouncementDraftResult, status_code=201)
async def copy_announcement(
    edition_id: UUID,
    body: AnnouncementCopy,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION))],
):
    return await service.announcement(
        "copy", body.model_dump(mode="json", exclude_unset=True) | {"edition_id": str(edition_id)}, write=True
    )


@router.post("/announcements/{edition_id}/pin")
async def pin_announcement(
    edition_id: UUID,
    body: AnnouncementPin,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    return await service.announcement(
        "set_pin", {"edition_id": str(edition_id), "pinned": body.pinned}, write=True
    )


@router.post("/announcements/{edition_id}/archive")
async def archive_announcement(
    edition_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    return await service.announcement("archive", {"edition_id": str(edition_id)}, write=True)


@router.post("/announcements/{edition_id}/schedule-approvals", response_model=AnnouncementScheduleResult)
async def approve_announcement_schedule(
    edition_id: UUID,
    body: AnnouncementScheduleApprove,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    payload = body.model_dump(mode="json") | {"edition_id": str(edition_id)}
    return await service.announcement("approve_schedule", payload, write=True)


@router.post("/announcements/{edition_id}/releases", response_model=AnnouncementPublishResult)
async def publish_announcement(
    edition_id: UUID,
    body: AnnouncementPublish,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    payload = body.model_dump(mode="json") | {"edition_id": str(edition_id)}
    return await service.announcement("publish", payload, write=True)


# ---------- Notification Preferences & Inbox (FR-COM-004, FR-COM-005) ----------


@router.get("/me/notification-preferences", response_model=list[PreferenceEntry])
async def get_my_preferences(service: Service):
    return await service.preferences("get")


@router.put("/me/notification-preferences", response_model=list[PreferenceEntry])
async def put_my_preferences(body: PreferencesUpdate, service: Service):
    return await service.preferences("put", body.model_dump(mode="json"), write=True)


@router.get("/me/notifications", response_model=NotificationPage)
async def list_my_notifications(
    window: Annotated[NotificationWindow, Query()],
    service: Service,
):
    res = await service.notifications(
        "list",
        {
            "limit": window.limit,
            "before": window.before.isoformat() if window.before else None,
            "before_id": str(window.before_id) if window.before_id else None,
            "unread_only": window.unread_only,
            "locale": window.locale,
        },
    )
    page = _page_result(res["items"], window, "created_at", "notification_id")
    return page | {"unread_count": res["unread_count"]}


@router.post("/me/notifications/read-all", response_model=NotificationReadAllResult)
async def mark_all_notifications_read(service: Service):
    return await service.notifications("read_all", {}, write=True)


@router.post("/me/notifications/{notification_id}/reads", response_model=NotificationReadResult)
async def set_notification_read(notification_id: UUID, body: NotificationReadUpdate, service: Service):
    return await service.notifications(
        "set_read", {"notification_id": str(notification_id), "read": body.read}, write=True
    )


# ---------- Producer Notices & Event Reminders (FR-COM-006, FR-COM-007) ----------


@router.post("/communications/producer-notices", response_model=ProducerNoticeResult)
async def stage_producer_notice(body: ProducerNoticeRequest, service: Service):
    return await service.stage_producer_notice(body.model_dump(mode="json", exclude_none=True))


@router.put(
    "/events/{event_id}/schedules/{schedule_id}/reminder-rules",
    response_model=ReminderRulesResult,
)
async def configure_reminder_rules(
    event_id: UUID,
    schedule_id: UUID,
    body: ReminderRulesConfigure,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION, COMMS_PUBLISH_PERMISSION))],
):
    payload = body.model_dump(mode="json", exclude_none=True) | {"event_schedule_id": str(schedule_id)}
    return await service.reminder("configure_rules", payload)


@router.post(
    "/events/{event_id}/schedules/{schedule_id}/reminders/stage",
    response_model=ReminderStageResult,
)
async def stage_event_reminders(
    event_id: UUID,
    schedule_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_EDIT_PERMISSION, COMMS_PUBLISH_PERMISSION))],
):
    return await service.reminder("stage_occurrences", {"event_schedule_id": str(schedule_id)})


@router.post(
    "/events/{event_id}/schedules/{schedule_id}/reminders/invalidate",
    response_model=ReminderInvalidateResult,
)
async def invalidate_schedule_reminders(
    event_id: UUID,
    schedule_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    return await service.reminder("invalidate_schedule", {"event_schedule_id": str(schedule_id)})


@router.post("/events/{event_id}/reminders/invalidate", response_model=ReminderInvalidateResult)
async def invalidate_event_reminders(
    event_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    return await service.reminder("invalidate_event", {"event_id": str(event_id)})


@router.post(
    "/event-registrations/{registration_id}/reminders/invalidate",
    response_model=ReminderInvalidateResult,
)
async def invalidate_registration_reminders(
    registration_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(COMMS_PUBLISH_PERMISSION))],
):
    return await service.reminder("invalidate_registration", {"event_registration_id": str(registration_id)})


# ---------- Public Contact Inquiry (FR-COM-008) ----------


@router.post("/contact-inquiries", response_model=ContactInquiryAck, status_code=201)
async def submit_contact_inquiry(request: Request, body: ContactInquiryCreate, conn: AnonConnection):
    client = request.client.host if request.client else "unknown"
    if not _contact_limiter.allow(client):
        raise ApiError(429, "rate_limited", "Too many contact inquiries. Please try again later.")
    svc = CommunicationsService(request.app.state.database, conn, request.state.request_id)
    return await svc.submit_contact_inquiry(body.model_dump(mode="json"))


# ---------- Staff Inbox & Correspondence (FR-COM-009) ----------


@router.get("/staff/contact-conversations", response_model=Page[StaffConversationSummary])
async def list_contact_conversations(
    window: Annotated[ConversationWindow, Query()],
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_READ_PERMISSION))],
):
    items = await service.contact(
        "list",
        {
            "stage": window.stage,
            "limit": window.limit,
            "before": window.before.isoformat() if window.before else None,
            "before_id": str(window.before_id) if window.before_id else None,
        },
    )
    return _page_result(items, window, "opened_at", "conversation_id")


@router.get("/staff/contact-conversations/manual-reviews", response_model=list[ManualReviewItem])
async def list_manual_reviews(
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_READ_PERMISSION))],
):
    return await service.contact("list_manual_reviews")


@router.get("/staff/contact-conversations/{conversation_id}", response_model=StaffConversationDetail)
async def get_contact_conversation(
    conversation_id: UUID,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_READ_PERMISSION))],
):
    return await service.contact("get", {"conversation_id": str(conversation_id)})


@router.post("/staff/contact-conversations/{conversation_id}/reads")
async def mark_conversation_read(
    conversation_id: UUID,
    body: StaffReadProgressUpdate,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_READ_PERMISSION))],
):
    return await service.contact(
        "mark_read",
        {"conversation_id": str(conversation_id), "last_read_item_id": str(body.last_read_item_id)},
        write=True,
    )


@router.patch("/staff/contact-conversations/{conversation_id}/status")
async def update_conversation_status(
    conversation_id: UUID,
    body: ConversationStatusUpdate,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_REPLY_PERMISSION))],
):
    payload = body.model_dump(mode="json", exclude_none=True) | {"conversation_id": str(conversation_id)}
    return await service.contact("update_status", payload, write=True)


@router.post("/staff/contact-conversations/{conversation_id}/replies", response_model=StaffReplyResult)
async def reply_contact_conversation(
    conversation_id: UUID,
    body: StaffReplyCreate,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_REPLY_PERMISSION))],
):
    payload = body.model_dump(mode="json", exclude_none=True) | {"conversation_id": str(conversation_id)}
    return await service.contact("reply", payload, write=True)


@router.post("/staff/contact-conversations/inbound-evidence")
async def record_inbound_evidence(
    body: InboundEvidenceCreate,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_REPLY_PERMISSION))],
):
    return await service.contact(
        "record_inbound", body.model_dump(mode="json", exclude_none=True), write=True
    )


@router.post("/staff/contact-conversations/manual-reviews/{attempt_id}/resolve")
async def resolve_manual_review(
    attempt_id: UUID,
    body: ManualReviewResolve,
    service: Service,
    _actor: Annotated[Actor, Depends(_requires_any(INBOX_REPLY_PERMISSION))],
):
    payload = body.model_dump(mode="json", exclude_none=True) | {"attempt_id": str(attempt_id)}
    return await service.contact("resolve_manual_match", payload, write=True)
