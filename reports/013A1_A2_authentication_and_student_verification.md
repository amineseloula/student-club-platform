# Task 013A.1 and 013A.2 · Authentication and student verification

**ESTIN Leisure & Discovery Club** · **Module A · Identity and governance**

## Objective and baseline

Deliver account onboarding, self-service profiles and independent board verification through the unified React application, FastAPI and PostgreSQL. Review the Module A handoff, backend conventions and integration plan, the approved decision register, and the conceptual, logical and physical identity models. [Module A handoff](../docs/team/developer_01_identity_governance.md) · [Integration plan](../docs/team/integration_plan.md) · [Decision register](../docs/decisions/decision_register.md) · [Physical design](../docs/database/physical/domains/identity_and_governance.md)

The 13-migration baseline already provided protected identity tables, a Supabase JWT and live-user validator, a PostgreSQL transaction signature, the restricted FastAPI role and an authorization projection at `GET /api/v1/me`. The unified frontend still accepted mock logins and displayed mock profile data. The local Supabase configuration kept signup closed.

## Account onboarding and profile management

1. The browser uses Supabase Auth for email-and-password signup, password login, recovery, current-session logout and session refresh. Signup and recovery use PKCE and exact callback URLs. A recovery session stays in the reset flow until the password is changed and the session is signed out. The SDK restores sessions, and the API client retries a request once after a successful refresh.
2. The prepared Supabase **Before User Created** hook allows only the email provider and the exact `@estin.dz` suffix, case insensitively. The local configuration requires email confirmation and keeps new signup disabled. FastAPI independently verifies the token and checks the current confirmed institutional mailbox through the provider's user endpoint before signing a database operation. [Before User Created hook](https://supabase.com/docs/guides/auth/auth-hooks/before-user-created-hook) · [PKCE flow](https://supabase.com/docs/guides/auth/sessions/pkce-flow)
3. PostgreSQL binds the trusted issuer and subject to A02 and creates A01 and audit evidence in the same transaction. Concurrent or repeated calls resolve the same person. A live mailbox cannot be claimed by a second subject in the same issuer. Verified address changes on an existing binding return unavailable pending an approved reconciliation process.
4. The account projection distinguishes unbound, active, suspended, revoked and unavailable. Suspended and revoked accounts can see their standing after valid provider authentication. Profile and verification actions require active access. Self-service profile edits support preferred name, biography, profile contact and preferred language, with a revision check for concurrent edits.

## Student verification lifecycle

- An active account can file a student verification request independently of club membership. The request preserves the submitted identifier as text, including leading zeros, and records the evidence description, rule and policy editions, and selected program and study level. Current academic choices come from the catalog.
- The guarded workflow admits one pending request per student and applicable purpose. Shared idempotency receipts bind each submission or decision key to its operation, requester and canonical payload. Request and decision IDs are separate from retry keys. Students can withdraw their pending requests and submit corrected evidence, while retaining the original request and its dates.
- An authorized reviewer presents a live scoped grant and an AAL2 session. The SQL command rechecks the permission, rejects self-review and checks the target account before committing. The approving or rejecting reviewer supplies a justification. The decision, reviewer attribution, audit, idempotency receipt and a reference-only `student_verification.decided` outbox intent commit together. Developer 04 can consume the intent through the communication adapter when that integration is ready.
- Approval creates the identifier assignment and links the review to it. Transaction and row locks serialize checks for competing claims. An approved correction closes the previous assignment and opens the replacement at the same instant. Rejection preserves the earlier verification and assignment. Historical same-text reuse is allowed after the previous assignment ends and keeps its original ownership and history. Own request and identifier history use keyset pagination.
- The local test rule makes exact case-sensitive text comparisons. The identifier grammar, evidence descriptions, policy editions and reviewer permission assignment used in tests are synthetic. Verification submission, review and academic options are gated to the verified socket-only synthetic database and fixture issuer. The hosted trust gate remains closed.

## API and shared contracts

All routes below are under `/api/v1`. The existing error envelope and request correlation apply.

| Method and route | Operates on |
| --- | --- |
| `GET /me` | Existing account, verification, club identity, active membership and nullable dues summary |
| `POST /me/onboarding` | The trusted subject's idempotent application account binding and current status |
| `GET /me/account` | Own institutional-email, account availability, verification, membership and effective permission facts |
| `GET /me/profile` · `PATCH /me/profile` | Own approved profile fields, optimistic revision and a nullable D17 reference |
| `GET /me/student-identifiers` | Own current and historical identifier assignments |
| `GET /verification-requests/options` | Current academic program and study level selections |
| `GET /verification-requests` · `POST /verification-requests` | Own paginated history and new verification or correction submission |
| `GET /verification-requests/review-queue` | Scoped board queue of pending cases |
| `POST /verification-requests/{case_id}/decisions` | Scoped approval or rejection with justification, decision ID, revision and historical reviewer reference |
| `POST /verification-requests/{case_id}/withdrawals` | Owner-only withdrawal of a pending case, with preserved history and safe retry |

`IdentityService.current()` resolves the current account, institutional email, independent student verification, availability and assurance-appropriate permissions in the caller's transaction. `IdentityService.eligibility()` checks a consumer-resolved person and optional permission/operation/scope and returns the database evaluation time and the active annual term reference when one exists. Consumers still enforce authority on their own resource. Existing `CurrentActor`, `GET /me` and membership fixture shapes continue to work. Tests cover a verified nonmember, an active unpaid member and a revoked account. [Integration plan](../docs/team/integration_plan.md)

`IdentityService.authorize_profile_image_parent(person_id)` checks the active, signed-in owner and returns the stable person reference in the caller's transaction. It accepts an active nonmember and denies cross-person or revoked access. Developer 05 owns clearance, asset use, D17 replacement and the effective-assignment projection. Profile responses carry `profile_image_ref: null` until that projection is integrated. [Developer 05 handoff](../docs/team/developer_05_cms_media.md)

## Database and privileges

Migration `20261217001400_account_and_student_verification.sql` extends the baseline with a profile revision and the rule edition pinned to a verification request. It adds indexes for live mailbox and open identity workflows, a restricted identity function owner, scoped RLS policies, a supplemental MAC for verified email confirmation and AAL, and the Auth signup hook. The runtime executes a guarded interface and retains its restricted role. Auth admin receives only the schema usage and execute grant needed for the hook. The existing actor projection now retains standing across a rejected correction and provides current evaluation time and annual term reference to server consumers. Git comparison verified all 13 baseline migration files against `HEAD`.

The shared service owner writes audit records and historical actors for account binding, profile updates, submission, withdrawal, queue inspection and decisions. Verification commands use the shared idempotency and outbox tables. The identity function owner executes narrowly granted shared functions, while the application runtime can execute only the signed command interface. Restrictions and external Auth validation use the established FastAPI security boundary.

## Frontend and file inventory

| Files | Change |
| --- | --- |
| `backend/app/modules/identity/{__init__,router,schemas,service}.py` | Identity routes, validated payloads and reusable current eligibility |
| `backend/app/api/v1/routes.py`, `backend/app/{core/config,db/database,dependencies/auth,security/authentication}.py` | Registration in the existing API, reusable authenticated transactions, verified confirmation and signed assurance |
| `backend/app/workers/__main__.py` | Selector event loop for the existing psycopg worker entry point, including native Windows regression runs |
| `supabase/migrations/20261217001400_account_and_student_verification.sql`, `supabase/config.jsonc` | Guarded operations, Auth restriction, confirmation and exact local callbacks |
| `backend/app/shared/events.py` | Versioned, reference-only verification decision contract for Developer 04 |
| `backend/tests/modules/identity/{013a_identity_fixture.sql,test_account_and_student_verification.py}` | Module-owned synthetic vocabulary, verification and profile tests |
| `backend/tests/{conftest,run_isolated_postgres,run_native_postgres}.py` and `backend/tests/integration/{008_009_fixture.sql,test_postgres_identity.py,test_shared_services.py}` | Shared guarded PostgreSQL and Auth fixtures, Windows socket support and foundation regressions |
| `frontend/src/services/{authService,identityApi}.js`, `frontend/src/context/{AuthContext.jsx,useIdentityCopy.js}` and `frontend/.env.example` | Publishable SDK configuration, shared authentication, bearer API, and English, French and Arabic copy |
| `frontend/src/App.jsx`, `frontend/src/components/{AuthModal,BoardLayout,MemberHeader,MemberSidebar,Navbar,RequireAccount,RequireBoardAuth}/*.jsx` | Signup and recovery routes, real logout, shared route guards and account-aware navigation |
| `frontend/src/pages/Auth/{AuthForm,AuthPage}.jsx`, `frontend/src/pages/member/Profile/ProfilePage.jsx`, `frontend/src/pages/Identity/VerificationPages.{jsx,module.css}` | Sign-in, signup, confirmation, recovery, profile, student verification and board review screens |
| `frontend/{package.json,package-lock.json,playwright.config.js,tests/identity.spec.js}` | Pinned Supabase SDK and Playwright browser scenarios |
| `reports/013A1_A2_authentication_and_student_verification.md` and `.gitignore` | Delivery, local evidence, activation gates and a Git ignore exception for this report |

## AT-ID traceability

The acceptance IDs below use the project's requirement definitions. Evidence is from the local suite and browser provider doubles. [Functional requirements and acceptance cases](../docs/requirements/functional_requirements.md#a--identity) · [Traceability matrix](../docs/requirements/traceability_matrix.md)

| Acceptance case | Evidence in this slice | Remaining coverage |
| --- | --- | --- |
| AT-ID-001 · Institutional signup | Signup hook and live mailbox checks reject off-domain addresses. Concurrent onboarding yields one person and audit event. Concurrent identifier approval yields one active assignment and preserves leading zeros. | ESTIN-sanctioned formats, legacy equivalence and ambiguity handling need Q01. Account binding and independent identifier review use separate steps. |
| AT-ID-002 · Mailbox confirmation | Confirmed sessions bind successfully. Unverified, off-domain, expired and issuer/audience-invalid requests are denied. A changed verified mailbox closes access to the old binding until reconciled. | Live provider confirmation, resend and mailbox reassignment evidence. |
| AT-ID-003 · Student attestation | Verified nonmember, mailbox-only denial, concurrent retry, one pending request per purpose, withdrawal and resubmission, retired academic editions, board review scope, reviewer attribution and atomic outbox intent. | Official vocabulary and evidence rules, reviewer conflict escalation and Developer 04 delivery integration. |
| AT-ID-004 · Session lifecycle | Browser sign-in, restoration, refresh, sign-out and account switching. JWT and database tests cover invalid tokens, subject isolation, suspension, revocation and effective grants. | Live Supabase session and refresh behavior. Bookings belong to the event module. |
| AT-ID-005 · Password recovery | Browser tests cover neutral acknowledgment for known and unknown emails, PKCE reset, sign-out after change and rejection of a consumed callback. | Live sender delivery and hosted redirect verification. |
| AT-ID-006 · Assurance | Ordinary account access succeeds at AAL1. A privileged review without AAL2 fails. An enrolled factor can raise assurance for synthetic board review. The foundation keeps critical operations closed. | Approved factor enrollment/recovery and operation-bound fresh proof under Q27. |
| AT-ID-007 · Self-service profile | Owner-only read/write, field allowlist, denial of another person's update, revision conflicts and D17 parent ownership checks for active and revoked accounts. | Developer 05's authorized effective-image projection and replace flow. |
| AT-ID-008 · Deletion and restore | Signed reads deny revoked accounts and existing foundation tests cover access denial. | Privacy cases, qualified retention, disposition, detachment and restore reconciliation belong to the privacy workflow under Q31/Q33/Q47. |
| AT-ID-009 · Identifier changes | Correction closes the prior period, rejection preserves standing, fresh review permits later non-overlapping reuse, and both students retain their own stable references and history. | Cross-edition equivalence and authoritative assignment evidence require Q01/Q10. |

## Local test evidence

- **Backend · 91 passed on each full run.** Replayed all 14 migrations on a clean database and separately applied migration 014 to a populated 13-migration baseline. Both runs used native PostgreSQL 18.7 with TCP disabled, a private Unix socket, SCRAM and disposable data. The suite included Foundation API, shared service and worker tests. A final targeted upgrade run passed all 16 Module A cases, including withdrawal, identifier reuse, D17 parent authorization, and audit or outbox rollback. Docker Desktop's Linux engine was unavailable on this workstation.
- **Browser · 6 passed.** Chrome and Playwright exercised the Supabase SDK and React against synthetic provider and API responses. The scenarios covered signup confirmation, neutral recovery and consumed-link denial, refresh and restoration, profile editing and English/French/Arabic display, account switching, verification submission and withdrawal, scoped MFA review, logout and suspension. The workstation needed explicit shutdown of the test-owned Vite process after the cases finished.
- **Static checks.** Ruff lint and format checks passed. Frontend ESLint and the Vite production build passed. Vite reported that the main production chunk exceeded its size-warning threshold.

Reproduce the local suite from the repository root with the existing Python environment.

```powershell
& .cache/ldc-fastapi-venv/Scripts/python.exe -B backend/tests/run_native_postgres.py --bin 'C:/Program Files/PostgreSQL/18/bin'
& .cache/ldc-fastapi-venv/Scripts/python.exe -B backend/tests/run_native_postgres.py --bin 'C:/Program Files/PostgreSQL/18/bin' --upgrade
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff check backend/app backend/tests
& .cache/ldc-fastapi-venv/Scripts/python.exe -B -m ruff format --check backend/app backend/tests
```

Run these from `frontend/` with the package lock installed and Chrome available.

```powershell
npm.cmd run test:identity
npm.cmd run lint
npm.cmd run build
```

## Hosted verification and owner decisions

Hosted activation is pending. Actual Supabase hook invocation, asymmetric signing and live-user/session behavior, sender delivery, redirect allowlists and hosted permission checks require provider-side verification. Confirm Q26, Q27 and Q37 before enabling hosted Auth. Approval must cover the installed Auth hook, confirmation, synthetic positive and negative probes, and approved callback origins and mail delivery. PKCE confirmation and recovery links use the browser that initiated each flow. [Supabase Auth configuration](https://supabase.com/docs/guides/auth/general-configuration) · [Supabase email delivery](https://supabase.com/docs/guides/auth/auth-smtp)

ESTIN and the owner still need to confirm identifier formats and cross-edition equivalence (Q01), official academic vocabulary (Q02), required evidence and submission rules (Q10), and reviewer conflict escalation beyond self-review (Q08). The owner also needs to confirm the production review permission and authorized reviewer scope, institutional mailbox reconciliation or reassignment, and the critical MFA freshness, operation binding and recovery procedures (Q27). Review historical mailbox, pending-request and open-assignment consistency before a hosted upgrade adds the unique indexes. [Outstanding confirmations](../docs/decisions/outstanding_confirmations.md) · [Open questions](../docs/decisions/open_questions.md)

## Membership readiness and verdict

**PASS WITH BLOCKERS.** Membership development can use the local identity and eligibility contracts with synthetic data. Hosted onboarding and real student verification depend on the provider, institutional and governance confirmations above.
