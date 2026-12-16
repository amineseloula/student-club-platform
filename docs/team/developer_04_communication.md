# Developer 04 · Communication and notifications

Own announcement policy and delivery state, recipient isolation, reminders, contact intake and staff correspondence. Reuse the shared PostgreSQL delivery primitives and synthetic capture adapter. Keep actual email closed.

## Functional requirements and approved rules

- Implement FR-COM-001–009 and BR-COM-001–003. D031 unions supported criteria, deduplicates people and preserves all qualifying grounds. At release pin an approved edition and eligible recipient snapshot using A/B queries. Include only confirmed participants for participant targets. Read and delivery require original inclusion plus a current original match. Requalification may allow access. A new audience requires a new edition. Give public notices only cleared public content and assets.
- Keep localized wording versioned, and separate announcements, notification intent, dispatch attempt and read state. Distinguish mandatory from optional under approved policy. Optional channels respect preference. Even mandatory recipients must still be eligible. Re-authorize at sensitive read and delivery.
- Reminders are versioned and scheduled against the current event and approved timing. Rescheduling, changed registration or cancellation invalidates stale intent. Consume authoritative domain references. A payment verification notice, posting notice and possible refund outcomes mean distinct facts.
- D033 requires a shared staff conversation, per-staff read state and ordered correspondence attempts. Match trusted provider evidence to the same thread or route to authorized manual resolution. Keep uncertain attempts and duplicate reconciliation distinct. Accept public inquiry only with bounded abuse controls and privacy-safe responses.

## Database ownership and guarded operations

Own `ldc_comms`. C01–C06/C17 and supporting associations cover editions, translations, criteria, snapshot grounds, read state and schedule approval. C07–C12 cover notifications, templates, delivery, preference and event reminders. C13–C16 cover conversations, correspondence, progress and attempts. Reuse `ldc_ops` for authorized intents, leases and dispatch dedupe. The synthetic interfaces under `ldc_service` remain local capabilities. D07 owns assets and applicable clearance.

Implement controlled draft/edit/release and reschedule, snapshot and authorized feed queries, owned inbox/history/preferences, template selection, reminder staging and guarded contact/reply/attempt progress. Atomically store release targets and dispatch intent under the approved version. Capture provider evidence outside business transactions with durable dedupe and safe uncertain resolution.

## Proposed API and authorization contract

| Proposed v1 route | Request and response | Authority |
| --- | --- | --- |
| `GET /api/v1/announcements` | Cursor, locale and allowed filters → authorized release summaries and read state | Public clearance for public editions. Signed eligible recipient for restricted editions. |
| `POST /api/v1/announcements` and `POST /api/v1/announcements/{id}/releases` | Edition, language and asset refs, or version, audience and time → draft/release refs and state | Current authorized editor and publisher respectively |
| `GET /api/v1/me/notifications` and `POST /api/v1/me/notifications/{id}/reads` | Cursor or owned notification ref → own items or read state | Current entitled recipient, deduplicated mark |
| `GET/PUT /api/v1/me/notification-preferences` | Reviewed category/channel selections and version → resolved preferences | Owner. Mandatory rules are applied server-side. |
| `POST /api/v1/contact-inquiries` | Bounded contact details and message → safe acknowledgement without staff content | Public rate-limited intake |
| `GET /api/v1/staff/contact-conversations` and `POST /api/v1/staff/contact-conversations/{id}/replies` | Scoped window or message/revision → authorized thread summary or queued reply ref | Current assigned staff with separate read/reply authorities |

Develop only reviewed v1 slices. Avoid exposing raw audience membership, contact details, provider evidence or state-changing callbacks before authorization and provider design are approved.

## Interfaces, milestones and acceptance

Consume A/B original audience facts, E and A decisions and B schedule/registration status. D authorizes attachment and localized release references. Provide reference-only intent intake or consume existing events through the owner adapter. Reuse signed actor, operations, audit, dates/locales, idempotency, restricted worker leases and synthetic capture.

1. Deliver drafts, localized edition and original-audience fixture. Verify union, dedupe, revoked access, requalification, version replacement and mixed-public leakage denial.
2. Deliver preferences, recipient UI contract and reminder lifecycle using synthetic jobs. Verify mandatory/optional cases, no recipient crossing, outdated schedules and retries/uncertain handoff.
3. Deliver public intake and shared staff progress and correspondence. Verify abuse limits, safe errors, concurrent same-thread attempts, unmatched evidence and no real email.

Accept AT-COM coverage, cross-module event and attachment tests, two users and two staff scopes, and retry evidence. Implement the approved Q22 audience rules. Keep Q23 notification matrix, Q24 provider and Q44 matching evidence, Q25 worker hosting, Q28/Q29 files and Q31/Q33/Q47 retention and escalation gated. Consult the [requirements](../requirements/functional_requirements.md), [decision register](../decisions/decision_register.md), [open questions](../decisions/open_questions.md) and [physical catalog](../database/physical/table_catalog.md).

## Files and delivery

Own proposed `backend/app/modules/communications/` and `backend/tests/modules/communications/`. Coordinate the shared worker adapter, routes, event and notification envelopes, migrations, D attachment contract and all A/B/E consumers. Use `feature/ldc-communications`. Deliver `reports/013_communications.md` with audience and privacy controls, synthetic provider evidence and unresolved real-delivery gates. Follow the [team plan](integration_plan.md) and [conventions](backend_conventions.md).
