# System architecture

**Target for V1** — One unified React application, one FastAPI modular monolith, Supabase Auth, PostgreSQL and Storage, a shared persistent worker and a transactional email provider. The worker is a separate process using the same application modules and release contracts. No business microservices. This is a future design. Express and all three clients remain untouched. See [stack status](technology_stack.md), [module contracts](module_boundaries.md), [security](security_architecture.md) and [delivery gates](development_roadmap.md).

## 1. System context

```mermaid
flowchart LR
    PublicVisitor --> LDCPlatform
    ESTINStudent --> LDCPlatform
    ClubMember --> LDCPlatform
    AuthorizedStaff --> LDCPlatform
    LDCPlatform --> SupabaseAuth
    LDCPlatform --> SupabaseDataAndFiles
    LDCPlatform --> TransactionalEmailProvider
    TransactionalEmailProvider --> Recipient
```

Visitors read public releases and submit inquiries. Students and members use their own profiles, applications and eligible activities. Staff permissions govern administrative workflows. External trust boundaries are the browser, identity provider, data and object services, email and any future scanner. No frontend role selector is authoritative.

## 2. Container architecture

```mermaid
flowchart LR
    ReactClient --> SupabaseAuth
    ReactClient --> FastAPI
    FastAPI --> SupabaseAuth
    FastAPI --> PostgreSQL
    FastAPI --> StorageGateway
    StorageGateway --> SupabaseStorage
    SharedWorker --> PostgreSQL
    SharedWorker --> StorageGateway
    SharedWorker --> Scanner
    SharedWorker --> EmailProvider
```

The client uses the Supabase JavaScript SDK for credentials, challenges, recovery and session refresh. It sends access tokens to the API for business requests. FastAPI verifies trust using configured provider keys and current identity state. Business data access passes through scoped backend operations. The storage gateway is a shared adapter inside the API and worker. Use controlled transfers or tightly scoped object grants. PostgreSQL contains business facts, metadata, outbox and job history. Storage contains bytes. Domain changes commit without waiting for email, scanning or file conversion. No distributed atomicity is assumed across providers.

## 3. Authentication and authorization request flow

```mermaid
sequenceDiagram
    participant Browser
    participant Auth
    participant API
    participant Policy
    participant Database
    Browser->>Auth: Sign in and complete required challenges
    Auth-->>Browser: Managed session and access token
    Browser->>API: Business request and bearer token
    API->>Policy: Verify signature issuer audience expiry and assurance
    Policy->>Database: Resolve verified subject grants standing and scope
    Database-->>Policy: Current facts under restricted access
    alt Invalid identity or insufficient permission
        Policy-->>API: Deny or require fresh challenge
        API-->>Browser: Safe error with correlation ID
    else Authorized request
        Policy-->>API: Verified request context
        API->>Database: Recheck locked facts and commit effects audit and intent
        Database-->>API: Authorized result or conflict
        API-->>Browser: Scoped response
    end
```

Invalid tokens short-circuit before user-scoped data access. Public routes declare anonymous scope explicitly. Step-up uses Auth, followed by a new verified request. Never accept a client-provided role or a client clock as proof. Q26 and Q27 gate context propagation and recency verification.

## 4. Module dependencies

```mermaid
flowchart TD
    FastAPI --> SharedFoundation
    SharedWorker --> SharedFoundation
    SharedFoundation --> UseCaseCoordinator
    UseCaseCoordinator --> IdentityA
    UseCaseCoordinator --> EventsB
    UseCaseCoordinator --> CommunicationC
    UseCaseCoordinator --> ContentD
    UseCaseCoordinator --> FinanceE
    EventsB --> IdentityA
    EventsB --> FinanceE
    CommunicationC --> IdentityA
    CommunicationC --> EventsB
    CommunicationC --> ContentD
    ContentD --> IdentityA
    ContentD --> FinanceE
```

Arrows denote entry or use of a published interface. A coordinator composes annual approval with E assessment and E’s operational satisfaction decision with B’s confirmation checks. Shared dispatch lets producers request C delivery without importing its workflow. File users depend on an asset interface and resource-specific policy. Return information through results or versioned intents, avoiding reciprocal persistence dependencies. See the [full ownership map](module_boundaries.md).

### Task 002B transaction boundaries

The arrows above remain unchanged. D011–D039 refine how the modules use those interfaces. The [ownership contract](module_boundaries.md) defines the controlling facts.

- **Identity** — Resolve a stable person and account. Academic assignment periods, board attestation, annual membership and annual satisfaction are separate. A publishes verification decisions independently of admission. B requests only the predicates required for the event.
- **Coverage** — E verifies the treasurer’s authority and records the receipt check and same-student allocation details. Approved waivers enter coverage through an independent presidential decision. Coordinate the new result for every affected obligation with A and B. On a live paid reservation B must check eligibility, deadline and capacity before committing a single confirmation or enabling a ticket.
- **Expiry** — Serialize competing coverage updates, cancellation and expiry. For an unsatisfied expired hold, commit one release, E review of received portions where present, retained payment evidence, audit, FIFO promotion or protected promotion intent and notification work together. Failed work cannot leave a released seat with missing review or duplicate the effect. Late receipts cannot reinstate a reservation.
- **Posting** — A separate presidential decision controls official financial posting in E. Distinguish pending, rejected and approved postings from verification. Post approved economic effects only once. On rejection preserve evidence and operational outcomes and flag an exception for controlled review. No implicit refund or attendance change.
- **Communication and privacy** — C consumes committed A, E and B events including verification, admission, waivers, confirmation, expiry, promotion and refund review changes. Its history cannot become the source for eligibility or accounting. A coordinates deletion, D handles withdrawals and publication review and shared services prevent new unauthorized access and preserve justified history.

### Shared foundation before parallel work

| Layer | Responsibilities | Boundary |
|---|---|---|
| Middleware and edge | Trust only configured forwarding headers. Establish bounded correlation ID and redacted structured request log, allowlisted CORS and preflight, security headers, size and streaming protections and early rate limits. Record duration and safe errors on all paths. | Transport-wide. Apply origin rules without granting identity. Add principal-aware limits after authentication. No membership or resource policy here. |
| FastAPI dependencies | Resolve authenticated user, validate JWT, current email and student verification as applicable, MFA assurance and freshness, permissions, active term, dues result and resource-level authority. Provide scoped connection, transaction context and cleanup. | Compose named checks per operation. Public endpoints have explicit field and traffic policies. Dues and membership dependencies are conditional. Deny missing required facts. |
| Domain services | Apply transition rules, version checks, current conflicts and locked eligibility. Coordinate capacity, financial effects, audience, publication or history with owner modules. | One use case controls final commit or rollback. No per-repository commits. Repeat mutable authorization at the decisive write. |
| Shared services | Append protected audit, dispatch notifications, persist outbox work, process jobs, authorize storage, validate and quarantine uploads, normalize dates, handle idempotency and exact monetary inputs, pagination, filtering and consistent errors. | Shared adapters support each module. Owners retain semantic decisions such as audience, refund and rights to evidence. |
| Database and Storage | Durable relationships, uniqueness, valid amounts and periods, immutable history, non-overlap, job claims, transaction isolation, restricted grants, RLS and object policies. | Defense in depth across authorized entry points. Aggregate and time-dependent invariants also require coordinated domain operations. |
| Background runner | Lease due work, invoke narrow domain handlers with stable keys, recheck current state, track outcomes and control retries. | No blanket administrator identity. No reliance on an API process remaining alive after a response. |

### Proposed REST conventions

- Use `/api/v1` through a shared typed client. Publish OpenAPI contracts for operation, authentication, permissions, scope, fields, statuses, concurrency, idempotency, pagination, error codes and examples before dividing tasks. Version incompatible changes with consumer review. Keep routes and schemas for later contract work.
- Validate request bodies and output projections separately. Reject unknown privileged fields, invalid references and unrecognized filters. Use stable ordering with a unique tie break and bounded opaque cursors scoped to query and subject. Authorize before totals, paging and serialization.
- Use consistent status semantics. Successful reads return 200, creations 201, accepted asynchronous work 202 with an authorized status reference and empty successes 204. Use 401 for invalid credentials, 403 for insufficient rights or assurance, 404 for absent or consistently concealed objects, 409 for version or state conflicts, 413 for size, 422 for validation, 429 for throttling and 503 for temporary dependency failure. Omit private existence details, stack traces and raw provider payloads.
- Error fields proposed are `code`, safe `message`, optional field issues, `request_id` and retry guidance. Localize by code. Log only justified operational indicators. Do not correlate eligibility use with feedback content through identifiers, timing or traces. Restrict operational metrics, traces and audit separately.
- Bind an idempotency key to authenticated principal or bounded public submission scope, operation and canonical input digest. Commit key and result reference with effects. Reauthorize a matching replay, reject mismatched input, handle in-progress requests consistently. Keep durable economic uniqueness independent of key expiry. Require version preconditions for contested updates.
- Exchange monetary values as exact decimal text in DZD, rejecting non-finite, imprecise or unsupported values. Use timezone-aware UTC instants with explicit offsets at interfaces and `Africa/Algiers` for local scheduling and display. Preserve original calendar terms, scheduled zone and date-only fields. Test deadline equality and month boundaries. D029 makes an exact payment tie expire. D036 rejects monetary input beyond two decimal places and binary floating point. Apply half-even rounding to calculated shares and reconcile exactly. The specific remainder order is pending Q41. Recognize effects in the local posting period from inclusive start to exclusive next start. Keep economic dates distinct.

## 5. Background job processing

```mermaid
sequenceDiagram
    participant Domain
    participant PostgreSQL
    participant Worker
    participant Provider
    Domain->>PostgreSQL: Commit change audit and outbox intent together
    Worker->>PostgreSQL: Atomically lease due work
    PostgreSQL-->>Worker: Job key lease version and current references
    Worker->>PostgreSQL: Check relevance authorization and prior outcome
    alt Obsolete or already handled
        Worker->>PostgreSQL: Mark suppressed or completed
    else External delivery eligible
        Worker->>Provider: Submit using stable delivery key where supported
        Provider-->>Worker: Success failure or uncertain result
        Worker->>PostgreSQL: Record outcome retry or operator review
    else Internal operation eligible
        Worker->>PostgreSQL: Commit idempotent effects and job outcome
    end
```

**Proposed PostgreSQL outbox and persistent jobs**

1. Persist business mutation, audit and work intent together. A rollback produces no work. Persist due time, source identity and revision, operation, unique effect key and minimal data references. If a relay expands work into separate jobs, create them and mark transfer in one database transaction. Derive scheduled work from durable state.
2. At actual release resolve one immutable audience snapshot under a consistent view and deduplicate overlapping recipients. Retain every matching ground using union semantics and only confirmed participants. Restricted access requires original selection plus a current original match. Record snapshot and durable fan-out intent with release. Derive one work key per publication or event revision, recipient, channel and reminder offset or template purpose. Use resumable batches and unique in-app effects. Keep snapshot membership distinct from read permission and delivery outcome.
3. Claim due jobs in bounded batches with nonblocking row locks and a committed, expiring lease containing worker identity and attempt version. Only the current claimant can extend or finish the lease. Recover abandoned work, prevent stale completions and never hold locks during provider I/O.
4. Before dispatch recheck revision, cancellation, publication, current restricted access, intended recipient, valid destination, essential classification and current optional preferences. Do not reveal restricted content in unsecured mail. Use a minimal notice and authenticated link. Default reminder offsets are 24 hours and 1 hour. On changes cancel or supersede old jobs transactionally, recompute future work and check again at use. Already submitted mail cannot be recalled reliably.
5. Use bounded exponential backoff with jitter and provider retry guidance for transient failures. Set per-purpose caps, age limits and lease durations after Q24–Q25 and Q39. Permanent rejection or exhausted retry goes to a restricted failed queue with sanitized reason, timestamps and alert. Audit authorized replay under the original effect key and recheck relevance. Separate genuinely new sends from retries.
6. Record provider identifiers and reconcile ambiguous timeout or crash outcomes before resubmission where possible. Email delivery cannot be guaranteed exactly once. Prevent duplicate logical sends locally, surface uncertain outcomes to operations and verify provider callbacks before relying on them. Track queue age, lease loss, suppressed work, attempts and terminal failures.
7. Apply the runner to reservation expiration, waiting-list promotion and repair, scheduled releases, scans, export generation and controlled cleanup. Time-critical decisions recheck present state even if the worker is delayed. Q24, Q25 and Q47 leave email provider, hosting and escalation ownership open.

## 6. Private file access

```mermaid
sequenceDiagram
    participant User
    participant API
    participant Owner
    participant Storage
    User->>API: Request protected asset by logical reference
    API->>Owner: Verify subject purpose parent rights and current version
    Owner-->>API: Classification scan consent and access decision
    alt Missing or denied
        API-->>User: Safe denial without object location
    else Allowed
        API->>Storage: Fetch permitted immutable private object
        Storage-->>API: Bytes for selected version
        API-->>User: Protected response with restricted caching
    end
```

Proxy delivery is preferred for revocation-sensitive material. A short-lived signed grant is a conditional alternative where residual access until expiry is accepted. The [security design](security_architecture.md) covers capability leakage, object publication, public caches, quarantine and takedown.

## 7. Deployment environments

```mermaid
flowchart LR
    ReviewedSource --> LocalBuild
    ReviewedSource --> TestedArtifact
    LocalBuild --> LocalAPI
    LocalAPI --> LocalData
    LocalWorker --> LocalData
    LocalWorker --> LocalMailSink
    TestedArtifact --> StagingAPI
    StagingAPI --> StagingData
    StagingWorker --> StagingData
    StagingWorker --> StagingMailSink
    TestedArtifact --> ApprovalGate
    ApprovalGate --> ProductionAPI
    ProductionAPI --> ProductionData
    ProductionWorker --> ProductionData
    ProductionWorker --> ProductionMail
```

Each deployment unit includes the matched client, API and worker release. Each data boundary has its own Auth issuer and keys, PostgreSQL, Storage, queues, policies, identities, allowed origins, redirects, telemetry and backup controls. Never share secrets or let test workers claim production jobs. Intercept local and staging mail. Use synthetic fixtures, reviewed schema promotion, policy tests, controlled rollback or forward repair and recovery rehearsal before production approval. Hosting, topology, service targets and actual Supabase configuration are open. This diagram describes planned isolation only.
