"""FastAPI router for Package B: Events, reservations, attendance, feedback, and certificates."""

from datetime import datetime
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request

from app.dependencies.auth import AuthenticatedIdentity, IdentityConnection
from app.modules.events.schemas import (
    AdmissionPolicyUpsert,
    AttendanceCorrectionRequest,
    AttendanceRecordRequest,
    CancelEventRequest,
    CancelRegistrationRequest,
    CategoryCreate,
    CertificateIssueRequest,
    CertificateStatusUpdateRequest,
    ConfirmRegistrationRequest,
    EventCreate,
    FeedbackSubmitRequest,
    PublishRequest,
    RegisterRequest,
    ScheduleUpsert,
    TranslationUpsert,
)
from app.modules.events.service import EventsService
from app.shared.values import Language

router = APIRouter(tags=["events"])


def events_service(
    request: Request,
    connection: IdentityConnection,
    identity: AuthenticatedIdentity,
) -> EventsService:
    return EventsService(request.app.state.database, connection, identity, request.state.request_id)


Service = Annotated[EventsService, Depends(events_service)]


# --- Public Discovery ---


@router.get("/events")
async def list_public_events(
    request: Request,
    language: Annotated[Language, Query()] = "en",
    category_id: Annotated[UUID | None, Query()] = None,
    window: Annotated[Literal["all", "upcoming", "past"], Query()] = "all",
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    before: Annotated[datetime | None, Query()] = None,
    before_id: Annotated[UUID | None, Query()] = None,
):
    async with request.app.state.database.transaction() as conn:
        svc = EventsService(request.app.state.database, conn, None, request.state.request_id)
        return await svc.public_events(
            language=language,
            category_id=category_id,
            window=window,
            limit=limit,
            before=before,
            before_id=before_id,
        )


@router.get("/events/staff")
async def list_staff_events(
    svc: Service,
    language: Annotated[Language, Query()] = "en",
):
    return await svc.staff_events(language=language)


@router.get("/events/{event_id}")
async def get_public_event(
    event_id: UUID,
    request: Request,
    language: Annotated[Language, Query()] = "en",
):
    async with request.app.state.database.transaction() as conn:
        svc = EventsService(request.app.state.database, conn, None, request.state.request_id)
        return await svc.public_event_detail(event_id, language=language)


# --- Staff Authoring, Schedule, Policy & Publication ---


@router.post("/events/categories", status_code=201)
async def create_category(body: CategoryCreate, svc: Service):
    return await svc.catalog_command("events.create_category", body.model_dump(mode="json"))


@router.post("/events", status_code=201)
async def create_event(body: EventCreate, svc: Service):
    return await svc.catalog_command("events.create_event", body.model_dump(mode="json", exclude_none=True))


@router.put("/events/{event_id}/translations")
async def upsert_translation(event_id: UUID, body: TranslationUpsert, svc: Service):
    payload = body.model_dump(mode="json")
    payload["event_id"] = str(event_id)
    return await svc.catalog_command("events.upsert_translation", payload)


@router.put("/events/{event_id}/schedule")
async def upsert_schedule(event_id: UUID, body: ScheduleUpsert, svc: Service):
    payload = body.model_dump(mode="json")
    payload["event_id"] = str(event_id)
    return await svc.catalog_command("events.upsert_schedule", payload)


@router.put("/events/{event_id}/policy")
async def upsert_policy(event_id: UUID, body: AdmissionPolicyUpsert, svc: Service):
    payload = body.model_dump(mode="json")
    payload["event_id"] = str(event_id)
    return await svc.catalog_command("events.upsert_policy", payload)


@router.post("/events/{event_id}/publications")
async def publish_event(event_id: UUID, svc: Service, body: PublishRequest | None = None):
    payload = (body or PublishRequest()).model_dump(mode="json", exclude_none=True)
    payload["event_id"] = str(event_id)
    return await svc.catalog_command("events.publish_event", payload)


@router.post("/events/{event_id}/archive")
async def archive_event(event_id: UUID, svc: Service):
    return await svc.catalog_command("events.archive_event", {"event_id": str(event_id)})


@router.post("/events/{event_id}/cancellations")
async def cancel_event(event_id: UUID, body: CancelEventRequest, svc: Service):
    payload = body.model_dump(mode="json")
    payload["event_id"] = str(event_id)
    return await svc.registration_command("events.cancel_event", payload)


# --- Student Registration, Confirmation, Cancellation & Tickets ---


@router.post("/events/{event_id}/registrations", status_code=201)
async def register_for_event(event_id: UUID, svc: Service, body: RegisterRequest | None = None):
    payload = (body or RegisterRequest()).model_dump(mode="json", exclude_none=True)
    payload["event_id"] = str(event_id)
    return await svc.registration_command("events.register", payload)


@router.get("/me/event-registrations")
async def my_registrations(svc: Service, language: Annotated[Language, Query()] = "en"):
    return await svc.my_registrations(language=language)


@router.post("/event-registrations/{registration_id}/confirmations")
async def confirm_registration(
    registration_id: UUID, svc: Service, body: ConfirmRegistrationRequest | None = None
):
    payload = (body or ConfirmRegistrationRequest()).model_dump(mode="json", exclude_none=True)
    payload["registration_id"] = str(registration_id)
    return await svc.registration_command("events.confirm_registration", payload)


@router.post("/event-registrations/{registration_id}/cancellations")
async def cancel_registration(
    registration_id: UUID, svc: Service, body: CancelRegistrationRequest | None = None
):
    payload = (body or CancelRegistrationRequest()).model_dump(mode="json", exclude_none=True)
    payload["registration_id"] = str(registration_id)
    return await svc.registration_command("events.cancel_registration", payload)


@router.get("/event-registrations/{registration_id}/ticket")
async def my_ticket(registration_id: UUID, svc: Service):
    return await svc.my_ticket(registration_id)


# --- Attendance, Corrections, Feedback & Certificates ---


@router.get("/events/{event_id}/attendees")
async def list_event_attendees(event_id: UUID, svc: Service):
    return await svc.event_attendees(event_id)


@router.post("/events/{event_id}/attendance")
async def record_attendance(event_id: UUID, body: AttendanceRecordRequest, svc: Service):
    payload = body.model_dump(mode="json", exclude_none=True)
    payload["event_id"] = str(event_id)
    return await svc.attendance_command("events.record_attendance", payload)


@router.post("/events/{event_id}/attendance/corrections")
async def correct_attendance(event_id: UUID, body: AttendanceCorrectionRequest, svc: Service):
    payload = body.model_dump(mode="json")
    payload["event_id"] = str(event_id)
    return await svc.attendance_command("events.correct_attendance", payload)


@router.post("/events/{event_id}/feedback", status_code=201)
async def submit_feedback(event_id: UUID, body: FeedbackSubmitRequest, svc: Service):
    payload = body.model_dump(mode="json", exclude_none=True)
    payload["event_id"] = str(event_id)
    return await svc.attendance_command("events.submit_feedback", payload)


@router.get("/event-registrations/{registration_id}/certificate")
async def get_my_certificate(registration_id: UUID, svc: Service):
    return await svc.my_certificate(registration_id)


@router.post("/events/{event_id}/certificates", status_code=201)
async def issue_certificate(event_id: UUID, body: CertificateIssueRequest, svc: Service):
    payload = body.model_dump(mode="json", exclude_none=True)
    payload["event_id"] = str(event_id)
    return await svc.attendance_command("events.issue_certificate", payload)


@router.post("/event-certificates/{certificate_id}/status")
async def update_certificate_status(
    certificate_id: UUID, body: CertificateStatusUpdateRequest, svc: Service
):
    payload = body.model_dump(mode="json")
    payload["certificate_id"] = str(certificate_id)
    return await svc.attendance_command("events.update_certificate_status", payload)
