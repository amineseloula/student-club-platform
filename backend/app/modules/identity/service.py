"""Authoritative identity projections and access to the guarded owner commands."""

import json
from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import ApiError, forbidden, unavailable
from app.db.database import Database
from app.security.authentication import VerifiedIdentity
from app.security.authorization import REVIEW_PERMISSION as REVIEW_PERMISSION
from app.security.authorization import Actor, ActorFacts
from app.shared.operations import Operations

COMMAND = text("""
    SELECT ldc_identity_api.command(CAST(:identity AS jsonb), :operation,
                                    CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
MEMBERSHIP_COMMAND = text("""
    SELECT ldc_identity_api.membership_command(CAST(:identity AS jsonb), :operation,
                                               CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
GOVERNANCE_COMMAND = text("""
    SELECT ldc_identity_api.governance_command(CAST(:identity AS jsonb), :operation,
                                               CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
LIFECYCLE_COMMAND = text("""
    SELECT ldc_identity_api.lifecycle_command(CAST(:identity AS jsonb), :operation,
                                              CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
WORKSPACE_COMMAND = text("""
    SELECT ldc_identity_api.workspace_command(CAST(:identity AS jsonb), :operation,
                                              CAST(:body AS jsonb), CAST(:correlation AS uuid))
""")
OWNER_COMMANDS = {
    "membership": MEMBERSHIP_COMMAND,
    "governance": GOVERNANCE_COMMAND,
    "lifecycle": LIFECYCLE_COMMAND,
    "privacy": LIFECYCLE_COMMAND,
    "workspace": WORKSPACE_COMMAND,
}

ERRORS = {
    "not_found": (404, "The verification request could not be found."),
    "conflict": (409, "The record or command has changed. Reload before trying again."),
    "pending_review": (409, "A verification request is already pending."),
    "identifier_conflict": (409, "The identifier cannot be assigned. Review the evidence independently."),
    "identifier_required": (422, "An institutional identifier is required to finish enrollment."),
    "invalid_vocabulary": (422, "Choose a current academic program and study level."),
    "invalid_input": (422, "The supplied information is invalid."),
    "membership_not_found": (404, "The membership record could not be found."),
    "membership_pending": (409, "An application is already pending for the academic year."),
    "membership_kind_conflict": (409, "The application type conflicts with the membership history."),
    "term_exists": (409, "A membership term already exists for the academic year."),
    "intake_closed": (409, "Membership intake is closed for the academic year."),
    "membership_year_ended": (409, "The academic year has ended."),
    "calendar_in_use": (409, "The calendar dates are in use by existing applications or academic intervals."),
    "invalid_calendar": (422, "The dates or intake windows conflict with the academic calendar."),
    "late_justification_required": (422, "A justification is required for a late application."),
    "membership_terms_required": (409, "Reload and accept the current membership terms."),
    "membership_evidence_required": (422, "The current membership policy requires additional evidence."),
    "governance_not_found": (404, "The governance record could not be found."),
    "governance_grant_overlap": (409, "The person already has that role during the requested dates."),
    "account_lifecycle_not_found": (404, "The account record could not be found."),
    "privacy_not_found": (404, "The privacy request could not be found."),
    "privacy_pending": (409, "An account deletion request is already open."),
}


class EffectivePermission(BaseModel):
    permission: str
    operation: str
    scope: str


class IdentityContract(BaseModel):
    person_id: UUID | None = None
    account_authenticated: bool = True
    institutional_email_verified: bool = True
    availability: Literal["unbound", "active", "suspended", "revoked", "unavailable"]
    student_verified: bool = False
    club_identity: bool = False
    active_membership: bool = False
    dues_satisfied: bool | None = None
    permissions: tuple[EffectivePermission, ...] = ()
    management_available: bool = False
    review_mfa_required: bool = False


class CurrentEligibility(IdentityContract):
    person_id: UUID
    evaluated_at: datetime
    annual_membership_id: UUID | None


class ParticipantEligibility(BaseModel):
    person_id: UUID
    student_identity_id: UUID | None
    student_verified: bool
    active_membership: bool
    annual_membership_id: UUID | None
    dues_satisfied: bool | None
    evaluated_at: datetime


class IdentityService:
    def __init__(
        self, database: Database, connection: AsyncConnection, identity: VerifiedIdentity, correlation: str
    ):
        self.database = database
        self.connection = connection
        self.identity = identity
        self.correlation = correlation

    async def command(self, operation: str, body: dict | None = None):
        proof = await self.database.actor_parameters(self.connection, self.identity, operation=operation)
        result = await Operations.execute(
            self.connection,
            OWNER_COMMANDS.get(operation.partition(".")[0], COMMAND),
            {
                "identity": json.dumps(proof),
                "operation": operation,
                "body": json.dumps(body or {}),
                "correlation": self.correlation,
            },
        )
        if isinstance(result, dict) and "error" in result:
            code = result["error"]
            if code == "forbidden":
                raise forbidden()
            if code not in ERRORS:
                raise unavailable()
            status, message = ERRORS[code]
            raise ApiError(status, code, message)
        return result

    async def current(self) -> IdentityContract:
        result = await self.command("status")
        return self.project(result)

    async def authorize_profile_image_parent(self, person_id: UUID) -> UUID:
        """Authorize D17 self-service for this parent in the consumer's transaction."""
        return (await self.eligibility(person_id)).person_id

    async def participant(self, person_id: UUID | None = None) -> ParticipantEligibility:
        """Resolve signed self-service eligibility before taking consumer write locks.

        Package B supplies a protected resource owner when rechecking an existing booking.
        This holds the current identity workflow guard through the consuming transaction.
        """
        await self.connection.execute(text("SELECT pg_advisory_xact_lock_shared(1303, 1)"))
        result = await self.command("status")
        if result["availability"] != "active":
            raise forbidden()
        participant = ParticipantEligibility.model_validate(result["facts"])
        if person_id is not None and participant.person_id != person_id:
            raise forbidden()
        return participant

    async def eligibility(
        self, person_id: UUID, *, permission: tuple[str, str, str] | None = None
    ) -> CurrentEligibility:
        """Recheck a consumer-resolved owner and any required grant in the shared transaction."""
        result = await self.command("status")
        current = self.project(result)
        if current.availability != "active" or current.person_id != person_id:
            raise forbidden()
        if permission is not None and not any(
            (grant.permission, grant.operation, grant.scope) == permission for grant in current.permissions
        ):
            raise forbidden()
        return CurrentEligibility(
            **current.model_dump(),
            evaluated_at=result["facts"]["evaluated_at"],
            annual_membership_id=result["facts"]["annual_membership_id"],
        )

    def project(self, result: dict) -> IdentityContract:
        if result["facts"] is None:
            return IdentityContract(availability=result["availability"])
        facts = ActorFacts.model_validate(result["facts"])
        actor = Actor(self.identity, facts)
        permissions = set()
        review_mfa_required = False
        for grant in facts.grants:
            if not (grant.permission and grant.operation and grant.scope):
                continue
            permission = grant.permission, grant.operation, grant.scope
            if permission == REVIEW_PERMISSION and self.identity.aal != "aal2":
                review_mfa_required = True
                continue
            try:
                actor.require_permission(*permission)
            except ApiError:
                continue
            permissions.add(permission)
        return IdentityContract(
            availability="active",
            person_id=facts.person_id,
            student_verified=facts.student_verified,
            club_identity=facts.club_identity,
            active_membership=facts.active_membership,
            dues_satisfied=facts.dues_satisfied,
            management_available=self.identity.aal == "aal2"
            and any(
                grant.privileged and grant.role in {"board", "president", "treasurer"}
                for grant in facts.grants
            ),
            permissions=tuple(
                EffectivePermission(permission=permission, operation=operation, scope=scope)
                for permission, operation, scope in sorted(permissions)
            ),
            review_mfa_required=review_mfa_required,
        )
