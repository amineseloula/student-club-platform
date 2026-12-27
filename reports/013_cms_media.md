# Report 013 — Package D: CMS, Media, Consent & Profile Image

**Branch:** `feature/ldc-content-media`
**Baseline:** `origin/main` (`406cb8d`)
**Migration range:** `060–069` (used `060–062`)

---

## 1. Database Migrations (060–062)

All migrations were created within the assigned `060–069` range without modifying any previously applied migrations (`001–034`). **Hosted Supabase migrations were NOT applied** (awaiting explicit user approval).

- `supabase/migrations/20261226006000_content_foundation_and_cms.sql`
  - Repairs `fk_d03_1` on `ldc_content.content_revision` so `content_locale_id` references `ldc_content.content_locale(content_locale_id)` (previously pointed to `content_revision`).
  - Adds editorial `slug`/`updated_at` on `content_item`, `version_number` on `content_revision`, and media lifecycle/quarantine/retention metadata columns on `media_asset`.
  - Seeds `content.edit`, `content.publish`, `media.manage`, and `consent.manage` permissions in `ldc_identity.permission`.
  - Creates `ldc_content_owner` and `ldc_content_api` with least-privilege RLS policies and guarded functions: `public_content`, `public_partners`, `public_leadership` (delegating to `ldc_identity_api.public_leadership()`), and `command` (items, single-locale revisions, restoration with provenance, pinned releases, independent schedule approval, publish, archive, partners, and sponsorships).
- `supabase/migrations/20261226006100_content_gallery_consent_media.sql`
  - Implements `asset_is_usable`, `subject_consent_valid`, `album_read` (checking release visibility, `album_access_grant`, clearance, and active subject consent), and `media_command` (quarantine registration, scan recording, release, soft delete, guarded cleanup blocked by references/legal hold, album placements & access grants, subjects, depictions, consent grants, withdrawals opening `publication_review`, and review resolution).
- `supabase/migrations/20261226006200_content_profile_image_and_contracts.sql`
  - Implements `profile_command` (D17 atomic `profile_image.get` and `profile_image.set` ending prior open assignments in one transaction) and `authorize_asset_reference` for cross-module consumers (A/B/C/E).

---

## 2. FastAPI Backend (`backend/app/modules/content/`)

Registered in `backend/app/api/v1/routes.py` under `/api/v1`:

| Route | Purpose | Authority |
| --- | --- | --- |
| `GET /api/v1/content/{slug}` | Published fragment with EN/FR/AR fallback & RTL/LTR | Public |
| `GET /api/v1/partners` | Active partners & sponsorships (read-only movement refs) | Public |
| `GET /api/v1/content/leadership` | Current authorized leadership projection | Public |
| `GET /api/v1/albums/{release_id}` | Album items with clearance, consent & access grant check | Public / Restricted |
| `POST /api/v1/content/items` | Upsert predefined section, article, news, FAQ, album, partner | `content.edit` |
| `POST /api/v1/content/{id}/revisions` & `GET` | Add/list single-locale revisions | `content.edit` |
| `POST /api/v1/content/revisions/{id}/restorations` | Restore prior revision as new versioned revision | `content.edit` |
| `POST /api/v1/content/{id}/releases` | Create draft release with pinned revisions & embeds | `content.edit` |
| `POST /api/v1/content/releases/{id}/schedule` | Schedule release & invalidate prior approvals | `content.publish` + MFA |
| `POST /api/v1/content/releases/{id}/schedule-approvals` | Independent schedule approval (denies self-approval) | `content.publish` + MFA |
| `POST /api/v1/content/releases/{id}/publish` & `archive` | Publish / archive release | `content.publish` + MFA |
| `POST /api/v1/partners` & `.../sponsorships` | Manage partner & sponsorship presentation | `content.edit` |
| `PUT /api/v1/albums/{id}/placements` | Ordered album placements & cover | `content.edit` |
| `POST /api/v1/albums/{id}/access-grants` & `.../revocations` | Grant / revoke restricted album access | `content.edit` |
| `POST /api/v1/media-assets` | Synthetic upload with magic-byte sniffing into quarantine | `CurrentActor` |
| `POST /api/v1/media-assets/{id}/scans` & `releases` | Record scan outcome & release from quarantine | `media.manage` + MFA |
| `POST /api/v1/media-assets/{id}/access-requests` | Issue bounded short-lived synthetic handle (`1..60s`) | `CurrentActor` + clearance |
| `POST /api/v1/media-assets/{id}/soft-deletes` & `cleanup` | Soft delete & guarded cleanup | `media.manage` + MFA |
| `POST /api/v1/media-subjects`, `.../depictions`, `media-consents` | Manage subjects, depictions & consent grants | `consent.manage` |
| `POST /api/v1/media-consents/{id}/withdrawals` | Record withdrawal & open publication reviews | Subject or `consent.manage` |
| `POST /api/v1/publication-reviews/{id}/resolutions` | Resolve affected media removal / replacement | `consent.manage` + MFA |
| `GET` & `PUT /api/v1/me/profile-image` | Get / atomically replace current profile image (D17) | `CurrentActor` |
| `POST /api/v1/media-assets/{id}/reference-checks` | Cross-module purpose/clearance/consent check | `CurrentActor` |

---

## 3. React Frontend Integration

- `frontend/src/services/contentApi.js`: Typed API client + `resolveLocaleOrder` and `directionForLanguage` helpers.
- `frontend/src/pages/board/ContentMedia/ContentMediaWorkspace.jsx`: Board workspace (`/bureau/contenu-media` in `frontend/src/App.jsx`) for multilingual CMS editing (EN/FR/AR with RTL support), releases, quarantine/scan/release, consent withdrawal, and publication review resolution.
- `frontend/src/pages/member/Profile/ProfilePage.jsx`: Wired to `GET /api/v1/me/profile-image` and `PUT /api/v1/me/profile-image` for D17 profile image assignment.

---

## 4. Verification Results

- **Backend lint & format:** `.cache/ldc-fastapi-venv/bin/ruff check backend/app backend/tests` and `ruff format --check` — **passed** (`81 files already formatted`).
- **Backend unit & HTTP tests:** `.cache/ldc-fastapi-venv/bin/python -B -m pytest -q -p no:cacheprovider -m 'not postgres'` — **62 passed** (`172 deselected` postgres-marked tests).
- **Frontend lint, build & unit tests:** `npm run lint` (`eslint .`), `npm run build` (`vite build`), and `node --test tests/contentApi.test.js` — **all passed** (`3/3` unit tests passed).

---

## 5. Gates and Pending Approvals

1. **Hosted Supabase Migrations (`060–062`):** Not applied. Requires explicit user approval before running against `https://yhbjjjychqcbmghokjku.supabase.co`.
2. **Local PostgreSQL Suite (`@pytest.mark.postgres`):** Neither Docker nor local PostgreSQL (`psql`/`initdb`) is installed in the current environment, so `test_content_postgres.py` and the isolated PostgreSQL suite were not executed locally.
3. **Hosted File Delivery & Scanner (Q28/Q29, Q31/Q33/Q47):** Synthetic file adapter (`app/shared/files.py`) is active for local/test use; hosted Storage upload/delivery and unapproved profile image serving remain gated.
