from typing import Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel

from app.modules.identity.schemas import Command, Evidence

Standing = Literal["active", "suspended", "revoked"]


class AccountTransitionRequest(Command):
    idempotency_key: UUID
    standing: Standing
    expected_transition_id: UUID | None
    reason: Evidence


class AccountLifecycleStatus(BaseModel):
    account_id: UUID
    standing: str
    last_transition_id: UUID | None


class AccountTransition(BaseModel):
    id: UUID
    account_id: UUID
    previous_standing: Standing
    new_standing: Standing
    decided_at: AwareDatetime
    actor_ref: UUID
    reason: str


class PrivacySubmission(Command):
    idempotency_key: UUID
    scope: Literal["account"]


class PrivacyWithdrawal(Command):
    idempotency_key: UUID
    reason: Evidence


class PrivacyDecision(PrivacyWithdrawal):
    outcome: Literal["approve", "reject"]


class OwnPrivacyCase(BaseModel):
    id: UUID
    scope: Literal["account"]
    status: Literal["pending", "withdrawn", "rejected", "policy_blocked"]
    received_at: AwareDatetime
    resolved_at: AwareDatetime | None
    closed_at: AwareDatetime | None
    disposition_blocked: bool


class StaffPrivacyCase(OwnPrivacyCase):
    account_id: UUID
    requester_ref: UUID
    resolver_ref: UUID | None
    resolution_reason: str | None
