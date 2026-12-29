"""HTTP router tests for Package B: Events & Reservations."""

from uuid import uuid4

from fastapi.testclient import TestClient

from app.core.errors import ApiError
from app.main import create_app
from app.modules.events.router import events_service


class FakeEventsService:
    def __init__(self, fail_with: ApiError | None = None) -> None:
        self.fail_with = fail_with
        self.calls: list[tuple[str, dict]] = []

    async def public_events(self, **kwargs):
        self.calls.append(("public_events", kwargs))
        return {"items": []}

    async def staff_events(self, **kwargs):
        if self.fail_with:
            raise self.fail_with
        self.calls.append(("staff_events", kwargs))
        return {"items": []}

    async def catalog_command(self, operation: str, body: dict):
        if self.fail_with:
            raise self.fail_with
        self.calls.append((operation, body))
        return {"event_id": body.get("event_id", str(uuid4())), "standing": "draft"}

    async def registration_command(self, operation: str, body: dict):
        if self.fail_with:
            raise self.fail_with
        self.calls.append((operation, body))
        return {"registration_id": str(uuid4()), "standing": "confirmed"}

    async def attendance_command(self, operation: str, body: dict):
        if self.fail_with:
            raise self.fail_with
        self.calls.append((operation, body))
        return {"attendance_id": str(uuid4()), "finding": "present"}


def test_events_router_requires_auth_for_protected_routes():
    app = create_app()
    client = TestClient(app)
    resp = client.post("/api/v1/events", json={"title": "Test"})
    assert resp.status_code in (401, 503)


def test_events_router_commands_and_error_mapping():
    app = create_app()
    fake = FakeEventsService()
    app.dependency_overrides[events_service] = lambda: fake
    client = TestClient(app)

    resp = client.post("/api/v1/events", json={"title": "Hackathon", "language": "en"})
    assert resp.status_code == 201
    assert resp.json()["standing"] == "draft"

    event_id = str(uuid4())
    resp = client.post(f"/api/v1/events/{event_id}/registrations", json={})
    assert resp.status_code == 201
    assert resp.json()["standing"] == "confirmed"

    resp = client.post(
        f"/api/v1/events/{event_id}/attendance",
        json={"method": "qr", "credential_reference": "TKT-ABC"},
    )
    assert resp.status_code == 200
    assert resp.json()["finding"] == "present"

    app.dependency_overrides[events_service] = lambda: FakeEventsService(
        ApiError(409, "capacity_full", "No seats remain.")
    )
    resp = client.post(f"/api/v1/events/{event_id}/registrations", json={})
    assert resp.status_code == 409
    assert resp.json()["error"]["code"] == "capacity_full"
