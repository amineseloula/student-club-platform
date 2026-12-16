# Developer 02 · Events and reservations

Own the event, its schedule and admissions, registrations, reservations, attendance, event feedback and certificate lifecycle. Work against synthetic A eligibility, E coverage and D asset contracts before dependent modules are integrated.

## Functional requirements and approved rules

- Implement FR-EVT-001–013 and BR-EVT-001–006. Only the president or an authorized board publisher releases events. Preserve wording, schedule and eligibility versions. Discovery exposes approved published fields.
- Verified students qualify under event terms without a membership application. Where configured require active membership and relevant dues satisfaction. A finite event counts holds plus confirmed seats against capacity. Queue positions consume zero seats. Prevent duplicate live allocation across queue and bookings.
- D029 requires durable FIFO and deterministic tie breaking, current eligibility and temporary-skip rank preservation. Honor waiting priority before a newcomer. An unavailable dependency causes retry without forfeiture. Paid promotion has a positive configured interval capped by final payment admissibility. Equality at cutoff expires. Confirm only a live, still eligible booking with full verified E coverage or approved relief before cutoff.
- D028 preserves participant cancellation terms and allows whole-event cancellation by the president or explicitly authorized operator. On expiry/cancellation invalidate tickets and pending work, preserve receipts, release capacity and create the appropriate single finance review when due. Keep late funds from reviving a booking. No payout route belongs here.
- Use one attendance transition for opaque QR and manual fallback. D030/D040 preserve a single consumed feedback eligibility with independently detached, non-editable V1 content. Certificate eligibility remains distinct. Retain explicit suspension, revocation and replacement history.

## Database ownership and guarded operations

Own `ldc_event` B01–B19. B01–B07 and B17–B18 cover event, rules, wording and publication. B08–B11 cover registration, hold, queue and tickets. B12–B16/B19 retain attendance, detached feedback and certificate evidence and state. Coordinate A person/student state, E01 charges and E08/E31 refund review origins, C reminder effects and D07 media. Verify table names and guarded constraints in the physical catalog.

Implement guarded publish/change/cancel, acquire/queue, confirm, expire/release/promote, ticket issue/redeem, attendance and correction, feedback eligibility consumption and certificate issue/review. Resolve eligible actors and current terms under the same protection as seat and queue writes. Order locks with A/E. Join finance assessment or review, required audit and durable outbox in the use case transaction.

## Proposed API and authorization contract

| Proposed v1 route | Request and response | Authority |
| --- | --- | --- |
| `GET /api/v1/events` and `GET /api/v1/events/{id}` | Locale/window/category filters → cursor page or released edition and eligibility requirements | Only approved published projection. Scoped staff drafts use a separately guarded operation. |
| `POST /api/v1/events` and `POST /api/v1/events/{id}/publications` | Draft data, schedule and policy refs, or expected revision → event/release refs, status | Authorized authors and current scoped publisher respectively |
| `POST /api/v1/events/{id}/registrations` | Reviewed terms revision → self registration ref, queue/hold/confirmed state and any due time | Current verified student satisfying applicable terms |
| `GET /api/v1/me/event-registrations` and `POST /api/v1/event-registrations/{id}/cancellations` | Window, or expected version and reason → scoped bookings or updated state | Owner with current terms and before cutoff for cancellation |
| `POST /api/v1/events/{id}/cancellations` | Version and reason → cancellation ref/time | President or current explicitly authorized operator |
| `GET /api/v1/events/{id}/attendees` and `POST /api/v1/events/{id}/attendance` | Roster filters, or QR/manual evidence → scoped roster or existing/new outcome | Current assigned attendance authority. Manual path requires identity check and reason. |
| `POST /api/v1/events/{id}/feedback` and `GET /api/v1/event-registrations/{id}/certificate` | Feedback content, or no body → detached acknowledgement or safe certificate status/reference | Eligible attendee, with protected single-use feedback and certificate ownership |

Ticket retrieval belongs to the current scoped booking and uses an opaque credential. Certificates remain purpose-limited asset references. Keep device policy and delivery gated. These routes are proposals backed by requirements, with no new endpoint shipped by this task.

## Interfaces, milestones and acceptance

Consume A's facts and E's assessment/coverage, request E reviews, expose current participant and schedule references to C and eligible presentation refs to D. Own attendance-derived certificate eligibility. Use shared time, transaction, idempotency, audit, assets, event envelope and worker fencing. Use real persistent local integration tests for confirmation/expiry and promotion races when the guarded module operations exist.

1. Deliver event draft, validated schedule, publication and read projections. Verify invalid versions, public visibility, publish authority and locale.
2. Deliver free bookings, capacity and FIFO. Add paid holds and E coordination, then expiry, promotion and cancellation. Verify last-seat races, duplicate retries, no newcomer leapfrog, temporary and unavailable eligibility, exact cutoff, partial payment review, late money and audit/assessment rollback.
3. Deliver owned tickets, scoped attendance, detached feedback and certificate state. Verify replays, wrong event/actor, QR/manual double count, concurrent feedback, correlation leakage denial and revoked attendance effect.

Acceptance requires AT-EVT traceability, one ordered funding/expiry result with E, current roster authority and attendance/certificate recovery tests. Confirm Q18 cancellation parameters, Q20 attendance correction, Q21 privacy, Q43 calendar and change policy, and Q49 discrepancy handling. Q19 fixes queue and cutoff semantics. Supply offer-specific intervals. Review approved ticket handling and Q28/Q29 file prerequisites before issuing real artifacts. Read the [requirements](../requirements/functional_requirements.md), [decisions](../decisions/decision_register.md), [question register](../decisions/open_questions.md) and [physical catalog](../database/physical/table_catalog.md).

## Files and delivery

Own proposed `backend/app/modules/events/` and `backend/tests/modules/events/`. Coordinate router registration, migrations, event additions, workers and all A/E/C/D adapters in reviewed integration changes. Use `feature/ldc-events`. Deliver `reports/013_events.md` with progress, security and race evidence, schema changes, cross-module test results and gated effects. Follow the [team plan](integration_plan.md) and [conventions](backend_conventions.md).
