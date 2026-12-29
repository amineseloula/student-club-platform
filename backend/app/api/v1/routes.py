"""Initial authenticated API routes."""

from fastapi import APIRouter
from pydantic import BaseModel

from app.dependencies.auth import CurrentActor
from app.modules.communications.router import router as communications_router
from app.modules.content.router import router as content_router
from app.modules.events.router import router as events_router
from app.modules.finance.router import router as finance_router
from app.modules.identity.governance_router import router as governance_router
from app.modules.identity.lifecycle_router import router as lifecycle_router
from app.modules.identity.membership_router import router as membership_router
from app.modules.identity.router import router as identity_router
from app.modules.identity.workspace_router import router as workspace_router

router = APIRouter(prefix="/api/v1")
router.include_router(identity_router)
router.include_router(membership_router)
router.include_router(governance_router)
router.include_router(lifecycle_router)
router.include_router(workspace_router)
router.include_router(finance_router)
router.include_router(communications_router)
router.include_router(content_router)
router.include_router(events_router)


class IdentitySummary(BaseModel):
    account_authenticated: bool = True
    institutional_email_verified: bool = True
    student_verified: bool
    club_identity: bool
    active_membership: bool
    dues_satisfied: bool | None


@router.get("/me", response_model=IdentitySummary, tags=["identity"])
async def me(actor: CurrentActor) -> IdentitySummary:
    return IdentitySummary(
        student_verified=actor.facts.student_verified,
        club_identity=actor.facts.club_identity,
        active_membership=actor.facts.active_membership,
        dues_satisfied=actor.facts.dues_satisfied,
    )
