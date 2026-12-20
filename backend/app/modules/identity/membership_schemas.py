from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, Field

from app.modules.identity.schemas import Command, Evidence

MembershipKind = Literal["initial", "renewal"]
IntakeKind = Literal["regular", "late"]


class MembershipSubmission(Command):
    idempotency_key: UUID
    year_id: UUID
    kind: MembershipKind
    program_id: UUID
    study_level_id: UUID
    academic_statement: Evidence | None = None
    additional_evidence: Evidence | None = None
    policy_edition_id: UUID
    terms_version: Evidence
    accept_terms: Literal[True]
    late_justification: Evidence | None = None


class MembershipWithdrawal(Command):
    idempotency_key: UUID


class MembershipRecusal(MembershipWithdrawal):
    reason: Evidence


class MembershipDecision(MembershipRecusal):
    outcome: Literal["approved", "rejected"]


class MembershipCase(BaseModel):
    id: UUID
    year_id: UUID
    kind: MembershipKind
    submitted_at: AwareDatetime
    withdrawn_at: AwareDatetime | None
    academic_statement: str | None
    additional_evidence: str | None
    program_id: UUID
    study_level_id: UUID
    policy_edition_id: UUID
    terms_version: str | None
    terms_accepted_at: AwareDatetime | None
    late_justification: str | None
    status: str
    decision_id: UUID | None
    decided_at: AwareDatetime | None
    decision_reason: str | None
    annual_membership_id: UUID | None


class BoardMembershipCase(MembershipCase):
    person_id: UUID
    verification_request_id: UUID | None
    reviewer_ref: UUID | None
    recused: bool


class MembershipYearSave(Command):
    idempotency_key: UUID
    year_designation: Annotated[Evidence, Field(max_length=120)]
    starts_on: date
    ends_on: date
    applications_open: AwareDatetime | None = None
    applications_close: AwareDatetime | None = None
    late_opening: AwareDatetime | None = None
    late_closing: AwareDatetime | None = None
    late_criteria: Evidence | None = None
    membership_policy_edition_id: UUID


class MembershipYearUpdate(MembershipYearSave):
    expected_revision: int = Field(ge=1, lt=2**63 - 1)


class MembershipYear(BaseModel):
    id: UUID
    designation: str
    starts_on: date
    ends_on: date
    revision: int
    applications_open: AwareDatetime | None
    applications_close: AwareDatetime | None
    late_opening: AwareDatetime | None
    late_closing: AwareDatetime | None
    late_criteria: str | None
    policy_edition_id: UUID | None
    terms_version: str | None
    terms_text: str | None
    evidence_rules: str | None
    requires_additional_evidence: bool | None
    current_intake: IntakeKind | None


class MembershipYearPage(BaseModel):
    items: list[MembershipYear]
    next_before: date | None = None


class MembershipTerm(BaseModel):
    id: UUID
    year_id: UUID
    year_designation: str
    decision_id: UUID
    decided_at: AwareDatetime
    effective_from: AwareDatetime
    effective_until: AwareDatetime
    status: Literal["scheduled", "active", "expired"]


class ClubMembershipIdentity(BaseModel):
    id: UUID
    permanent_number: str
    first_admitted_at: AwareDatetime


class MembershipStanding(BaseModel):
    identity: ClubMembershipIdentity | None
    student_verified: bool
    active_membership: bool
    current_term_id: UUID | None
    dues_satisfied: bool | None
    evaluated_at: AwareDatetime
