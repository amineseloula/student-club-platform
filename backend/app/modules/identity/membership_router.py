from datetime import date
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query

from app.dependencies.auth import privileged_mfa
from app.modules.identity.membership_schemas import (
    BoardMembershipCase,
    MembershipCase,
    MembershipDecision,
    MembershipRecusal,
    MembershipStanding,
    MembershipSubmission,
    MembershipTerm,
    MembershipWithdrawal,
    MembershipYear,
    MembershipYearPage,
    MembershipYearSave,
    MembershipYearUpdate,
)
from app.modules.identity.router import Service, Window, page_result
from app.shared.values import Page

router = APIRouter(tags=["membership"])
privileged = [Depends(privileged_mfa)]


@router.get("/membership-years", response_model=MembershipYearPage)
async def years(
    service: Service, limit: Annotated[int, Query(ge=1, le=100)] = 20, before: date | None = None
):
    items = await service.command(
        "membership.years", {"limit": limit, "before": before.isoformat() if before else None}
    )
    return {
        "items": items[:limit],
        "next_before": items[limit - 1]["starts_on"] if len(items) > limit else None,
    }


@router.get("/membership-years/{year_id}", response_model=MembershipYear)
async def year(year_id: UUID, service: Service):
    return await service.command("membership.year", {"year_id": str(year_id)})


@router.post("/membership-years", response_model=MembershipYear, dependencies=privileged)
async def create_year(body: MembershipYearSave, service: Service):
    return await service.command("membership.year.save", body.model_dump(mode="json"))


@router.put("/membership-years/{year_id}", response_model=MembershipYear, dependencies=privileged)
async def update_year(year_id: UUID, body: MembershipYearUpdate, service: Service):
    return await service.command(
        "membership.year.save", body.model_dump(mode="json") | {"year_id": str(year_id)}
    )


@router.get("/membership-requests", response_model=Page[MembershipCase])
async def application_history(window: Window, service: Service):
    items = await service.command("membership.history", window.model_dump(mode="json"))
    return page_result(items, window, "submitted_at")


@router.post("/membership-requests", response_model=MembershipCase)
async def submit_application(body: MembershipSubmission, service: Service):
    return await service.command("membership.submit", body.model_dump(mode="json"))


@router.get(
    "/membership-requests/review-queue", response_model=Page[BoardMembershipCase], dependencies=privileged
)
async def review_queue(window: Window, service: Service):
    items = await service.command("membership.queue", window.model_dump(mode="json"))
    return page_result(items, window, "submitted_at")


@router.get(
    "/membership-requests/review-cases/{request_id}",
    response_model=BoardMembershipCase,
    dependencies=privileged,
)
async def review_case(request_id: UUID, service: Service):
    return await service.command("membership.review_case", {"request_id": str(request_id)})


@router.post(
    "/membership-requests/{request_id}/decisions", response_model=BoardMembershipCase, dependencies=privileged
)
async def decide_application(request_id: UUID, body: MembershipDecision, service: Service):
    return await service.command(
        "membership.decide", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.post(
    "/membership-requests/{request_id}/recusals", response_model=BoardMembershipCase, dependencies=privileged
)
async def recuse_reviewer(request_id: UUID, body: MembershipRecusal, service: Service):
    return await service.command(
        "membership.recuse", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.post("/membership-requests/{request_id}/withdrawals", response_model=MembershipCase)
async def withdraw_application(request_id: UUID, body: MembershipWithdrawal, service: Service):
    return await service.command(
        "membership.withdraw", body.model_dump(mode="json") | {"request_id": str(request_id)}
    )


@router.get("/me/membership", response_model=MembershipStanding)
async def standing(service: Service):
    return await service.command("membership.standing")


@router.get("/me/membership/terms", response_model=Page[MembershipTerm])
async def term_history(window: Window, service: Service):
    items = await service.command("membership.terms", window.model_dump(mode="json"))
    return page_result(items, window, "decided_at")
