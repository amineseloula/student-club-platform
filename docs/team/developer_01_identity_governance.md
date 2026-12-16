# Developer 01 · Identity, membership and governance

You are the project owner and technical lead. Own the authoritative person, student, membership and authority records and the integration of all five modules. Start with local synthetic evidence. The hosted Auth and operational gates in the handoff apply to every slice.

## Functional requirements and approved rules

- Implement FR-ID-001–009 and FR-GOV-001–009 with BR-ID-001–004 and BR-GOV-001–004. Supabase handles signup, confirmation, passwords, recovery and sessions. The backend enforces an exact confirmed institutional domain and a separately reviewed academic identity. Treat account access, student verification, membership and dues satisfaction as separate facts.
- D022–D024 preserve submitted identifier text and leading zeros, approved rule editions, non-overlapping assignments, program and study-level history and board evidence. Keep one pending attempt per applicable purpose and preserve outcomes and terms. An eligible nonmember can request verification.
- Under D012/D025, only approval establishes one annual membership per student and year. Keep the permanent LDC number across years, identity changes and gaps. Respect configured inclusive opening and exclusive closing. Activate no earlier than both year start and approval. Keep the E assessment associated with the approved term. Unpaid dues alone leave annual standing in place.
- Under D026/D027, the incumbent controls scoped management grants within current authority. Presidency uses the succession process. Check current eligibility at proposal, acceptance and installation. Preserve failed offers, mandate dates and authority evidence. Vacancy or suspension closes affected authority. Keep extraordinary recovery gated.
- D041/D042 govern authorized privacy disposition and protected attribution separately from live account revocation. D045 allows one effective profile image association, versioned by Developer 05, with parent authorization from this module.

## Database ownership and guarded operations

Own `ldc_identity`. Use A01–A06 for person, account, identifier and review, A07–A12 plus A19–A23 for vocabulary, calendar, applications and membership, and A13–A18/A24 for grants, mandates, succession and evidence. Use the complete physical inventory for association tables and keys. Coordinate shared S01/S02 historical actor and audit, S03–S07 privacy, E01 assessment and D17 image association.

Implement versioned, guarded evidence submission and decision, identifier turnover, membership review with an E assessment in the same transaction, dated grant changes and mandate transitions, and authorization projections. Lock stable subjects and competing applications or mandates when changing current state. Recheck authority and append required evidence atomically. Scope privacy commands by requester and retain the authority decision before any disposition.

## API and authorization contract

Apart from the existing `GET /api/v1/me`, these are **proposed v1 routes**. Use the shared command, pagination and error conventions.

| Operation and proposed route | Request and response | Authority |
| --- | --- | --- |
| `GET /api/v1/me` · implemented | No body → independent student, club identity, active membership and nullable dues facts | Authenticated and currently linked institutional account under the existing dependency |
| `GET/PATCH /api/v1/me/profile` | Safe profile fields and expected revision on update → scoped profile and effective image reference | Self. Staff access requires explicit purpose and scope. |
| `POST /api/v1/verification-requests` and `POST /api/v1/verification-requests/{id}/decisions` | Rule/evidence and vocabulary refs, or finding and basis → request/decision ref, version and status | Self submits. Current scoped board reviews. |
| `POST /api/v1/membership-requests` and `POST /api/v1/membership-requests/{id}/decisions` | Year, admission/renewal, terms and evidence, or outcome and basis → request and term refs when approved | Self submits. Current scoped board reviews. |
| `POST /api/v1/role-grants` and `POST /api/v1/role-grants/{id}/revocations` | Target, role/dates or revocation basis → effective grant ref/version | Current authorized president with required assurance |
| `POST /api/v1/succession-requests` and `POST /api/v1/succession-requests/{id}/responses` | Candidate and proposed dates, or candidate response and approved assurance evidence → scoped state | Incumbent and named eligible nominee respectively. Installation separately guarded. |
| `POST /api/v1/me/privacy-requests` | Requested scope → case ref and safe status | Self or properly verified representative under the approved process |

Use the existing actor and MFA dependencies. Resolve owners and grants from protected state. Keep Q27-critical effects disabled. Publish only explicitly approved leadership fields to CMS. Provide audience predicates and current authorization through scoped operations. Raw directories, historical actors and claims never become generic APIs.

## Interfaces, milestones and acceptance

Use the shared transaction, signed actor, audit, time, validation, idempotency and outbox contracts. Provide `eligibility`, current scoped grants, audience candidate sources and public leadership projections. Consume E's term assessment and scoped coverage and D's purpose-limited image references. C owns delivery of committed decisions. No financial posting, event capacity or media clearance lives here.

1. Deliver synthetic Auth/actor and vocabulary fixtures, scoped eligibility and profile contracts. Verify invalid claims, domain, revocation, subject isolation and stale role denial.
2. Deliver identity review and tested annual admission/renewal, then integrate E. Verify leading zeros, overlapping/reassigned identifiers, independent evidence, deadline equality, one term with concurrent review, dues independence and rollback if E fails.
3. Deliver grant and mandate history with synthetic assurance cases, then review privacy and controlled succession. Verify overlap/failed acceptance, MFA, vacancy, conflict, audit attribution, detachment and restoration denial. Hosted Auth requires its separate positive and negative evidence.

Acceptance requires AT-ID/GOV traceability, two-person isolation and negative scopes, reviewed A–B/A–E/A–C/A–D contracts and atomic signed writes. Q01/Q02/Q08/Q10 institutional evidence, Q04–Q07 governance parameters and recovery, Q26/Q27/Q37 hosted trust, Q31/Q33/Q47 qualified privacy and Q43 calendar settings remain gated to their documented extent. Preserve approved portions of resolved questions. See the [approved register](../decisions/decision_register.md), [open confirmations](../decisions/outstanding_confirmations.md) and [physical catalog](../database/physical/table_catalog.md).

## Files and delivery

- Own proposed `backend/app/modules/identity/` and `backend/tests/modules/identity/`. Coordinate the existing `/me` route, `security/`, runtime settings and shared registration, all migrations, shared fixtures and cross-module contracts through the integration PR.
- Use `feature/ldc-identity-governance` as the module branch naming stem. Final report `reports/013_identity_governance.md` must record implemented scope, tests, migration/ACL changes, consumer integration and remaining gates.
- Follow the [team handoff](integration_plan.md), [conventions](backend_conventions.md) and [functional requirements](../requirements/functional_requirements.md).
