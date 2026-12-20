"""Authorization decisions use live database facts and server-resolved target evidence."""

from dataclasses import dataclass
from datetime import datetime, timedelta
from uuid import UUID

from pydantic import BaseModel, ConfigDict

from app.core.errors import forbidden
from app.security.authentication import VerifiedIdentity

REVIEW_PERMISSION = ("identity.verification.review", "review", "student_verification")
MFA_PERMISSIONS = frozenset(
    {
        REVIEW_PERMISSION,
        ("account.lifecycle.manage", "manage", "account_lifecycle"),
        ("account.lifecycle.read", "read", "account_lifecycle"),
        ("privacy.account.review", "review", "account_deletion"),
    }
)


class Grant(BaseModel):
    model_config = ConfigDict(frozen=True, hide_input_in_errors=True)
    role: str
    privileged: bool
    permission: str | None = None
    operation: str | None = None
    scope: str | None = None


class ActorFacts(BaseModel):
    model_config = ConfigDict(frozen=True, hide_input_in_errors=True)
    person_id: UUID
    student_verified: bool
    club_identity: bool
    active_membership: bool
    dues_satisfied: bool | None
    grants: tuple[Grant, ...]


@dataclass(frozen=True)
class Actor:
    identity: VerifiedIdentity
    facts: ActorFacts

    def require_mfa(self) -> None:
        if self.identity.aal != "aal2":
            raise forbidden()

    def require_permission(self, permission: str, operation: str, scope: str) -> None:
        if not self.facts.student_verified:
            raise forbidden()
        # A privileged account lacking assurance cannot fall back to another role.
        capability = (permission, operation, scope)
        if capability in MFA_PERMISSIONS or any(grant.privileged for grant in self.facts.grants):
            self.require_mfa()
        if not any((g.permission, g.operation, g.scope) == capability for g in self.facts.grants):
            raise forbidden()

    def require_owner(self, owner_id: UUID) -> None:
        # The caller must resolve owner_id from the protected resource, never the client.
        if self.facts.person_id != owner_id:
            raise forbidden()

    def require_financial_independence(self, originators: tuple[UUID, ...]) -> None:
        if not originators or self.facts.person_id in originators:
            raise forbidden()

    def has_recent_mfa(self, now: datetime, maximum_age: timedelta) -> bool:
        proof = self.identity.mfa_at
        return (
            self.identity.aal == "aal2" and proof is not None and timedelta(0) <= now - proof <= maximum_age
        )

    def require_critical_authentication(self) -> None:
        # A validated AMR timestamp describes past authentication only. Q27 still needs
        # an approved freshness window and operation-bound, single-use step-up evidence.
        self.require_mfa()
        raise forbidden()
