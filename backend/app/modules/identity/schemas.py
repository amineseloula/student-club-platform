from datetime import datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

from app.shared.values import Language

Name = Annotated[str, StringConstraints(strip_whitespace=True, max_length=120, pattern=r"^[^\x00]*$")]
Biography = Annotated[str, StringConstraints(strip_whitespace=True, max_length=2000, pattern=r"^[^\x00]*$")]
Contact = Annotated[str, StringConstraints(strip_whitespace=True, max_length=254, pattern=r"^[^\x00]*$")]
Evidence = Annotated[
    str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000, pattern=r"^[^\x00]*$")
]


class Command(BaseModel):
    model_config = ConfigDict(extra="forbid", hide_input_in_errors=True)


class Enrollment(Command):
    institutional_identifier: Annotated[
        str, StringConstraints(min_length=1, max_length=120, pattern=r"^[^\x00]+$")
    ]


class Profile(BaseModel):
    preferred_name: str | None
    biography: str | None
    profile_contact: str | None
    preferred_language_code: Language | None
    revision: int
    profile_image_ref: UUID | None = None


class ProfileUpdate(Command):
    expected_revision: int = Field(ge=1, lt=2**63 - 1)
    preferred_name: Name | None = None
    biography: Biography | None = None
    profile_contact: Contact | None = None
    preferred_language_code: Language | None = None

    @model_validator(mode="after")
    def has_changes(self) -> "ProfileUpdate":
        if self.model_fields_set == {"expected_revision"}:
            raise ValueError("At least one profile field is required")
        return self


class VerificationSubmission(Command):
    idempotency_key: UUID
    submitted_identifier: Annotated[
        str, StringConstraints(min_length=1, max_length=120, pattern=r"^[^\x00]+$")
    ]
    evidence_description: Evidence
    program_id: UUID | None = None
    study_level_id: UUID | None = None


class VerificationDecision(Command):
    idempotency_key: UUID
    finding: Literal["verified", "rejected"]
    finding_basis: Evidence


class VerificationCase(BaseModel):
    id: UUID
    purpose: Literal["identity", "identifier_correction"]
    submitted_at: datetime
    submitted_identifier: str
    evidence_description: str
    program_id: UUID | None
    study_level_id: UUID | None
    program_label: str | None
    study_level_label: str | None
    status: str
    revision: Literal[1, 2]
    decision_id: UUID | None
    decided_at: datetime | None
    withdrawn_at: datetime | None
    finding_basis: str | None


class BoardVerificationCase(VerificationCase):
    reviewer_ref: UUID | None


class IdentifierAssignment(BaseModel):
    id: UUID
    identifier: str
    valid_from: datetime
    valid_until: datetime | None


class VocabularyValue(BaseModel):
    id: UUID
    label: str


class VerificationOptions(BaseModel):
    programs: list[VocabularyValue]
    study_levels: list[VocabularyValue]
