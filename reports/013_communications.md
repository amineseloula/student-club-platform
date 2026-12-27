# Work Package C — Communication & Notifications Report

Branch: `feature/communication-notifications` (based on `origin/main` at `406cb8db66561a8119a72ff3809117461dc75fde`)
Migration range used: **`050–053`** (`054–059` reserved and unused)
Mode: **Local synthetic only — no real email, SMTP, inbound webhooks, real Storage uploads, or hosted worker activation**

---

## 1. Scope Implemented

Implemented the complete Communication & Notifications work package across PostgreSQL migrations, FastAPI backend module, local synthetic worker, React frontend integration, and test suites without modifying Work Packages A, B, D, or E business logic.

---

## 2. FR-COM-001 through FR-COM-009 Completion Status

| Requirement | Status | Summary |
| --- | --- | --- |
| **FR-COM-001** Announcement lifecycle | Complete (synthetic) | Create/revise/copy/pin/archive drafts; EN/FR/AR translations; immutable approved editions (criteria/attachment edits and approved-edition revisions fork a new draft); C17 schedule approval; obsolete approval/job cancellation; atomic TX-08 publish with publisher permission & attachment clearance recheck. |
| **FR-COM-002** Audience resolution | Complete (WP-B/D via DB fixture/contract) | D031 union across `public`, `verified_student`, `active_member`, `role`, `event_participants` (confirmed only); recipient deduplication; all qualifying grounds preserved in `recipient_match`, `recipient_role_match` (real `role_grant_id` UUIDs via narrow read grant), and `recipient_event_match`; mixed-public attachment denial. |
| **FR-COM-003** Feed & attachments | Complete (synthetic files) | Anonymous public feed (cleared public editions only), authenticated feed with `unread_only` & cursor pagination, D031 read-time reauthorization (original snapshot inclusion + current match on ≥1 original ground, requalification allowed, late joiners denied), per-request attachment check, personal read state (C06). |
| **FR-COM-004** Preferences | Complete (Q23 synthetic catalogue) | `GET/PUT /api/v1/me/notification-preferences`; owner-only; essential classes locked server-side; optimistic `expected_updated_at` check; serialized per `(person, template_edition, channel)` via `pg_advisory_xact_lock` (handles C08 having no unique constraint). |
| **FR-COM-005** Notification history | Complete | `GET /api/v1/me/notifications` with cursor pagination, unread count, `unread_only` filter, idempotent mark read/unread, mark-all-read; strict owner isolation; linked reference returned without bypassing destination authorization. |
| **FR-COM-006** Delivery & producer intake | Complete (synthetic capture) | `stage_producer_notice` validates actual committed rows across A/B/E (`verification_decision`, `membership_decision`, `payment_verification`, `waiver_decision`, `refund_review`, `event_registration`, `seat_reservation`, `waitlist_entry`); derives real recipient & factual wording (refund review never claims repayment; rejected payment never claims verified); dedupe via `delivery_deduplication`; retries/uncertain preserved via `CommsWorker` + `CaptureTransport`. |
| **FR-COM-007** Event reminders | Complete (WP-B schedule/reg read contract) | C11/C12 reminder rules (default `86400s` = 24h and `3600s` = 1h); `Africa/Algiers` → UTC conversion helper (`adapters.py`); occurrence staging for confirmed registrations only; invalidation on reschedule, registration change, and whole-event cancellation; live recheck before delivery. |
| **FR-COM-008** Public contact inquiry | Complete (synthetic local guard) | Anonymous `POST /api/v1/contact-inquiries` with dedicated bounded endpoint-scoped `ContactRateLimiter`, explicit `consent: true`, hashed requester scope in `idempotency_record`, privacy-safe acknowledgement (`{reference, status, replayed}` only), no staff data returned. |
| **FR-COM-009** Staff inbox & correspondence | Complete (Q24/Q44 synthetic evidence) | Scoped `inbox.read` / `inbox.reply` (+ AAL2); list/filter/detail; shared `handling_stage` with optimistic check; independent per-staff `staff_read_progress` with same-conversation enforcement (`LC-RC39`); ordered `correspondence_item` under conversation lock; queued synthetic reply attempts (`C16`); trusted-reference-only inbound matching (never subject-only); ambiguous evidence routed to manual review. |

---

## 3. Database Migrations Added (`050–053`)

1. `supabase/migrations/20261226005000_comms_owner_and_announcements.sql`
   - `ldc_comms_owner` (`NOLOGIN NOINHERIT NOBYPASSRLS`), `ldc_comms_api` schema, `comms_fixture_activation` + fail-closed `fixture_enabled()` guard.
   - Least-privilege grants & RLS on C01–C06, C17, RC05–RC07, RC11–RC13, and producer/work-kind-scoped RLS on `ldc_ops` (`transactional_outbox`, `background_job`, `job_attempt`, `worker_lease`, `idempotency_record`).
   - Narrow read-only grants on `ldc_identity.role_grant`, `role`, `role_permission`, `permission`, `person`, `student_identity`, `ldc_event.event`, `event_registration`, `ldc_content.media_asset`, `ldc_shared.historical_actor`.
   - Functions: `public_announcements`, `public_announcement_detail`, `announcement_command`, `claim_job`, `execute_scheduled_publish`, `person_matches_original_edition`, `publish_edition_internal`.
2. `supabase/migrations/20261226005100_comms_preferences_inbox_and_notices.sql`
   - Grants & RLS on C07–C10, `delivery_deduplication` (`dispatch_key LIKE 'comms:%'`), narrow read-only grants on A/B/E producer decision tables.
   - Functions: `preference_enabled`, `eligible_delivery`, `factual_notice_summary`, `preference_command`, `notification_command`, `stage_producer_notice`, `prepare_comms_delivery`, `finish_job`.
3. `supabase/migrations/20261226005200_comms_event_reminders.sql`
   - Grants & RLS on C11–C12 and read-only `ldc_event.event_schedule`.
   - Functions: `reminder_occurrence_valid`, updated `eligible_delivery`, `cancel_reminder_jobs_for_rules`, `reminder_command`.
4. `supabase/migrations/20261226005300_comms_contact_and_correspondence.sql`
   - Grants & RLS on C13–C16, anonymous audit attribution insert policy, unique external provider ref index (`uk_comms_attempt_provider_ref`).
   - Functions: `submit_contact_inquiry`, `contact_command`, `prepare_reply_attempt`, `finish_reply_attempt`.

Migrations `054–059` remain unused and reserved. Zero existing migrations were modified or reordered.

---

## 4. Backend Routes Added (`backend/app/modules/communications/`)

Registered under `/api/v1` in `backend/app/api/v1/routes.py`:

- **Announcements:** `GET /announcements`, `GET /announcements/{edition_id}`, `GET /announcements/{edition_id}/attachments/{asset_id}`, `POST /announcements/{edition_id}/reads`, `GET /staff/announcements`, `GET /staff/announcements/{edition_id}`, `POST /announcements`, `PATCH /announcements/{edition_id}`, `POST /announcements/{edition_id}/copies`, `POST /announcements/{edition_id}/pin`, `POST /announcements/{edition_id}/archive`, `POST /announcements/{edition_id}/schedule-approvals`, `POST /announcements/{edition_id}/releases`.
- **Notifications & preferences:** `GET /me/notification-preferences`, `PUT /me/notification-preferences`, `GET /me/notifications`, `POST /me/notifications/{notification_id}/reads`, `POST /me/notifications/read-all`.
- **Producer notices & reminders:** `POST /communications/producer-notices`, `PUT /events/{event_id}/schedules/{schedule_id}/reminder-rules`, `POST /events/{event_id}/schedules/{schedule_id}/reminders/stage`, `POST /events/{event_id}/schedules/{schedule_id}/reminders/invalidate`, `POST /events/{event_id}/reminders/invalidate`, `POST /event-registrations/{registration_id}/reminders/invalidate`.
- **Contact & staff inbox:** `POST /contact-inquiries`, `GET /staff/contact-conversations`, `GET /staff/contact-conversations/manual-reviews`, `GET /staff/contact-conversations/{conversation_id}`, `POST /staff/contact-conversations/{conversation_id}/reads`, `PATCH /staff/contact-conversations/{conversation_id}/status`, `POST /staff/contact-conversations/{conversation_id}/replies`, `POST /staff/contact-conversations/inbound-evidence`, `POST /staff/contact-conversations/manual-reviews/{attempt_id}/resolve`.

---

## 5. Frontend Integration (`ldc-app/`)

- `src/shared/api/client.js`: minimal 2-line backward-compatible fallback to unwrap FastAPI's `{ error: { code, message } }` envelope.
- `src/shared/api/communications.js`: real API client for all WP-C endpoints (no mock fallback).
- `src/features/communications/communications.css`: responsive styles reusing design tokens + RTL support.
- `src/features/communications/components/NotificationBell.jsx`: live unread count, dropdown preview, mark read/unread, mark all read, links to history & preferences (replaces static placeholder in `DashboardLayout.jsx`).
- `src/features/communications/pages/AnnouncementsPage.jsx`: public/authorized feed, EN/FR/AR switcher with `dir`, unread filter, on-demand attachment check, staff draft/revise/copy/schedule/publish/pin/archive management.
- `src/features/communications/pages/NotificationsPage.jsx`: notification history + preferences tab (essential classes locked, optional toggles with optimistic concurrency).
- `src/features/communications/pages/ContactPage.jsx`: public `/contact` form with consent, idempotency key, safe reference receipt.
- `src/features/communications/pages/StaffInboxPage.jsx`: shared staff inbox with filtering, ordered thread, independent per-staff read progress, status updates, reply composer, and manual-review resolution tab.
- Wired routes in `src/App.jsx`, `src/features/communications/routes.jsx`, `src/features/dashboard/nav.js`, and `src/features/dashboard/routes.jsx`.

---

## 6. Worker Jobs (`backend/app/modules/communications/worker.py`)

`CommsWorker` processes C-owned synthetic jobs only via `ldc_comms_api.claim_job` (`SKIP LOCKED`, bounded leases), `execute_scheduled_publish`, `prepare_comms_delivery`, `prepare_reply_attempt`, `finish_job`, and `finish_reply_attempt`:

- `announcement.publish.synthetic.v1`
- `notification.comms.synthetic.v1`
- `reminder.synthetic.v1`
- `comms.reply.synthetic.v1`

Reuses `CaptureTransport`, `RetryableDelivery`, `UncertainDelivery`, and `retry_delay`. Uncertain outcomes are never retried blindly or converted to success.

---

## 7. Security & Authorization Decisions

- Dedicated login-less `ldc_comms_owner` with zero `DELETE` grants and no bypass RLS.
- All `SECURITY DEFINER` functions pin `search_path = pg_catalog`.
- Every `ldc_comms_api` entry point requires `fixture_enabled()` (disposable socket-only `ldc_008_009_validation` cluster + activation row matching `pg_postmaster_start_time()`).
- Write commands require signed transaction-scoped `ldc_access.valid_identity_command` proofs + AAL2 for privileged roles; reads require `ldc_access.current_actor`.
- `require_critical_authentication()` remains closed (Q27).
- `ldc_service.*` and `ldc_access.*` guards remain unmodified.
- No real email, SMTP, webhooks, real Storage uploads, or hosted worker activation introduced.
- Fixed during review: `publish_edition_internal` & `revise_draft` now acquire locks in `announcement -> announcement_edition` order; `revise_draft` forks draft criteria/attachment changes cleanly without `DELETE`; `execute_scheduled_publish` checks live `communications.publish` permission grants instead of hardcoded role names; `stage_producer_notice` deduplicates repeated channels in a single request.

---

## 8. Cross-Package Dependencies & Adapters

- **WP-A (Identity):** Reused `current_actor`, `valid_identity_command`, `institutional_account_available_v1`, `announcement_identity_matches_v1`, `announcement_recipient_available_v1`. Added narrow read-only grant on `role_grant` (plus `role_permission`/`permission`) to resolve real `role_grant_id` UUIDs for RC12 without modifying WP-A.
- **WP-E (Finance):** Read-only source lookup on `payment_verification`, `payment_receipt`, `waiver_decision`, `waiver_proposal`, `refund_review`, `financial_obligation`. Zero writes or changes to WP-E.
- **WP-B (Events):** Not yet implemented in `backend/app/modules/`. Read-only SQL joins + `adapters.py` (`EventScheduleProjection`, `compute_reminder_due_times_utc`) + fixture rows (`050c_communications_fixture.sql`).
- **WP-D (CMS & Media):** Not yet implemented in `backend/app/modules/`. Narrow `is_asset_cleared` SQL contract + synthetic `FileService` adapter (`check_synthetic_attachment`) + fixture `media_asset` rows.
- **`shared/events.py`:** Unchanged. `adapters.py` maps existing `DomainEventV1` kinds read-only.

---

## 9. Tests Added & Verification Status

### Files Added (`backend/tests/modules/communications/`)
- `050c_communications_fixture.sql`
- `conftest.py`
- `test_communications_unit.py` (schemas, rate limiter, `Africa/Algiers` → UTC, localization/RTL, `DomainEventV1` adapter, `FileService` quarantine/clearance)
- `test_announcements_and_audience.py` (AT-COM-001, AT-COM-002, AT-COM-003)
- `test_notifications_and_reminders.py` (AT-COM-004, AT-COM-005, AT-COM-006, AT-COM-007)
- `test_contact_and_correspondence.py` (AT-COM-008, AT-COM-009)
- Minimal additions in `backend/tests/run_isolated_postgres.py` and `backend/tests/run_native_postgres.py` to register migrations `050–053` and load `050c_communications_fixture.sql`.

### Executed and Passed in This Environment (Real Toolchains)

| Check | Tool / Command | Result |
| --- | --- | --- |
| **Backend lint** | `.cache\ldc-fastapi-venv\Scripts\python.exe -B -m ruff check backend/app backend/tests` | **PASSED** (`All checks passed!`) |
| **Backend format** | `.cache\ldc-fastapi-venv\Scripts\python.exe -B -m ruff format --check backend/app backend/tests` | **PASSED** (`86 files already formatted`) |
| **Non-PostgreSQL pytest** | `pytest -q -p no:cacheprovider -m 'not postgres'` (Python `3.13.17`) | **PASSED** (`62 passed, 177 deselected in 2.04s`) |
| **Full PostgreSQL 17.12 suite** | `.cache\ldc-fastapi-venv\Scripts\python.exe -B backend\tests\run_native_postgres.py --bin .cache\pg17\pgsql\bin` | **PASSED** (`239 passed in 136.91s` — all 38 migrations `001–053` + WP-A, WP-C `AT-COM-001..009`, WP-E, contracts, security, shared services, unit) |
| **Frontend install** | `fnm exec --using=22 npm.cmd ci` (Node `v22.24.0`, npm `10.9.9`) | **PASSED** (`added 67 packages`; 4 pre-existing `npm audit` notices left untouched) |
| **Frontend production build** | `fnm exec --using=22 npm.cmd run build` (`vite v5.4.21`) | **PASSED** (`1645 modules transformed`, `built in 1.28s`) |

### Bugs Caught & Fixed During Verification
1. **`050c_communications_fixture.sql` column mismatches (`42703`):**
   - `ldc_identity.permission`: replaced `description` → `capability_name`.
   - `ldc_identity.role`: replaced `description, authority_basis` → `role_name, responsibility`.
   - `ldc_event.admission_policy`: replaced `eligibility_tier` → `eligibility` and added missing NOT NULL columns (`effective_from`, `capacity_mode`, `seat_limit`, `waiting_enabled`, `certificate_enabled`, `reentry_permitted`).
2. **WP-A regression isolation (`050c_communications_fixture.sql`):**
   - Earlier fixture granted WP-C roles to existing persons `101`/`104`/`106`, which would have broken `test_authoritative_roles_and_financial_independence` (`assert grants == {"treasurer", "editor"}` / `{"president"}`).
   - Replaced with dedicated synthetic WP-C staff accounts (`subject 501` → `person 50100`, `504` → `50400`, `506` → `50600`).
3. **Test-fixture inspection & toggle permissions (`050c_communications_fixture.sql`):**
   - Added `SELECT` grant/policy on `ldc_comms.reminder_occurrence` and narrow `comms_test.set_recipient_revoked(boolean)` helper for `ldc_fixture_test`.
4. **Migration `050` — `revise_draft` & `copy` PL/pgSQL `22P02` bug (caught on PostgreSQL 17.12):**
   - `FOR v_crit IN SELECT * FROM ldc_comms.audience_criterion` reused `v_crit jsonb`, failing with `invalid input syntax for type json`. Fixed by declaring `v_crit_row ldc_comms.audience_criterion%ROWTYPE` for both loops.
   - Aligned lock order `announcement → announcement_edition`, forked draft criteria/attachment edits without `DELETE`, and checked live `communications.publish` permission grants instead of hardcoded role names in `execute_scheduled_publish`.
5. **Migration `051` — `pg_advisory_xact_lock` signature mismatch `42883` (caught on PostgreSQL 17.12):**
   - Replaced `pg_advisory_xact_lock(51, hashtextextended(..., 0))` with `pg_advisory_xact_lock(51, hashtext(...))` (`integer, integer`).
   - Deduplicated repeated channels in `stage_producer_notice`.
6. **Migration `052` — least-privilege column grant mismatches `42501` (caught on PostgreSQL 17.12):**
   - Selected only the 5 granted columns on `ldc_event.event_schedule` (`event_schedule_id, event_id, start, finish, effective_from`).
   - Added narrow `GRANT SELECT (event_schedule_id) ON ldc_event.event_registration TO ldc_comms_owner` for reminder staging.
7. **Ruff formatting & line-length compliance:** Formatted all WP-C Python files (`backend/app/modules/communications/` and `backend/tests/modules/communications/`).
8. **Native Windows runner wiring (`backend/tests/run_native_postgres.py`):** Added `(53, [COMMS_FIXTURE])` so the project's Windows AF_UNIX PostgreSQL 17 runner loads `050c_communications_fixture.sql` after migration `053`.

### Docker Desktop Note (Not Installed)
WSL2 is not enabled on this machine (`The Windows Subsystem for Linux is not installed`), so **Docker Desktop** requires administrator elevation and a Windows restart. PostgreSQL **17.12** binaries were extracted locally into `.cache/pg17/` (gitignored, no admin/reboot needed) and the full 239-test suite ran and passed via the repository's native Windows AF_UNIX runner (`run_native_postgres.py`). Docker container isolation (`run_isolated_postgres.py --build`) can be run in CI or after enabling WSL2 + Docker Desktop.

### Reproduction Commands

```powershell
# Backend lint & format
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff check backend/app backend/tests
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff format --check backend/app backend/tests

# Backend unit / contract / security tests (non-Postgres)
Set-Location backend
& ../.cache/ldc-fastapi-venv/Scripts/python.exe -B -m pytest -q -p no:cacheprovider -m 'not postgres'
Set-Location ..

# Complete PostgreSQL 17.12 suite (native Windows AF_UNIX runner; no Docker required)
& .cache/ldc-fastapi-venv/Scripts/python.exe -B backend/tests/run_native_postgres.py --bin .cache/pg17/pgsql/bin

# Optional: Docker isolated runner (requires WSL2 + Docker Desktop)
python -B backend/tests/run_isolated_postgres.py --build

# Frontend build (Node.js 22 LTS via fnm)
$env:PATH = "$env:LOCALAPPDATA\Microsoft\WinGet\Links;$env:PATH"
Set-Location ldc-app
fnm exec --using=22 npm.cmd ci
fnm exec --using=22 npm.cmd run build
Set-Location ..
```

---

## 10. Unresolved Decisions & Follow-Up for Team Lead

- **Q23 (Notification matrix):** Fixture seeds 9 representative templates (8 essential, 1 optional reminder). Confirm final production classification matrix.
- **Q24 / Q44 (Email provider & inbound correlation):** Keep synthetic capture until verified domain/provider/callback contract is approved.
- **Q25 (Worker hosting):** Local supervised `CommsWorker` only.
- **Q27 (Critical step-up auth):** `require_critical_authentication()` remains closed.
- **Q28 / Q29 (Upload bounds & malware scan):** Synthetic `FileService` only.
- **Q31 / Q33 (Retention & anonymization):** No destructive deletes or retention periods invented.
- **Q47 (Exhausted delivery escalation):** Exhausted/uncertain deliveries preserved cleanly; escalation policy pending.
- **Global permission seeding:** `communications.edit`, `communications.publish`, `notifications.self`, `inbox.read`, `inbox.reply` are seeded **only in `050c_communications_fixture.sql`**. Team lead must approve global/production seeding under WP-A governance.
- **WP-B / WP-D live integration:** Replace fixture event/schedule/media contracts once WP-B and WP-D ship their APIs.
- **Missing `EventName` entries:** Extend `shared/events.py` with lead/consumer review for refund-review-opened/updated, payment-rejected, and waitlist-promoted events.
- **Note outside WP-C:** Existing migration `20261216000600_foreign_keys.sql:203` (`fk_d03_1`) in WP-D points to `content_revision` instead of `content_locale`; left untouched.
