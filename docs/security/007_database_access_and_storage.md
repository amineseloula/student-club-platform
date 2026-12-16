# Task 007 · Database access and private Storage

The business database remains behind FastAPI. All 151 application relations are private, have RLS enabled and have no directly usable client policies. The Data API exposure list for staging is `public` and `graphql_public`. [Per-table classification](../database/physical/rls_preparation.md) · [Physical access and Storage](../database/physical/access_and_storage.md)

## Database roles

| Responsibility | Current database boundary |
| --- | --- |
| Migration and ownership | The staged migration executes as `postgres` through the Supabase CLI's authorized administrative connection. It owns the seven application schemas and 151 tables. Use individually authorized operator access for future schema changes. |
| FastAPI | `ldc_app_runtime` is a NOLOGIN privilege group with no schema, table or sequence access today. A future credential is a separately provisioned runtime login with only the reviewed capability grants. |
| Workers | `ldc_worker_runtime` is a separate NOLOGIN privilege group. Assign only reviewed job-specific interfaces after transaction boundaries, lease ownership, allowed effects and expiring claims are verified. |
| Read-only operations | No login or group is provisioned because a permitted query set and audience have yet to be approved. Use narrowly scoped vetted reads when justified. |
| Privileged administration | Supabase platform and migration roles are distinct from application roles. Hosted `service_role` bypasses RLS and must not be the general business or file-access identity. |

The runtime groups have no ownership, administrative flags or parent role memberships. Neither receives general DML access. Retain the per-table ownership, current membership and permission checks in the RLS matrix. Tables intentionally unavailable to clients remain without ordinary policies. The two proposed security-invoker projections await approved public fields, release conditions, consent handling and underlying authorization. [Derived projections](../database/physical/derived_views.md)

## Trusted transaction context

Q26 and Q37 remain open. For the first reviewed connection, evaluate a non-owner direct or session-pooled PostgreSQL identity. The server authenticates the request and verifies issuer, audience, signature, expiry, assurance and staging project binding. Inside one database transaction, resolve the verified provider subject to its current revocable account and permitted resource scope. Reject requests with missing, expired or ambiguous evidence. A browser or caller must have no arbitrary SQL interface or ability to choose an authorization context consumed by a privileged query. Direct PostgreSQL does not supply verified Supabase claims. Any later database policy must consume a trusted context whose provenance is enforced by credential and command boundaries, not an arbitrary caller-controlled session value.

At transaction end, commit or roll back and return the connection only after checking state cleanup. Before enabling pooling, run two-user reuse tests after commit, rollback, exception and cancellation. Preserve maker-checker approval, receipt and budget conservation, event eligibility, publication time and consent checks as guarded commands. Keep stable person records, live accounts and historical actors separate. [FastAPI database access strategy](../database/implementation/database_access_strategy.md) · [Deferred invariants](../database/implementation/006b_deferred_invariants.md)

## Storage

| Bucket | Future delivery condition |
| --- | --- |
| `ldc-profile` | Current person-to-image authorization, uploader, visibility, cleared current asset and replacement or removal state |
| `ldc-event-media` | Verified event or released media scope and current asset clearance |
| `ldc-site-media` | Current published release, approved fields, consent and authorized rendition |
| `ldc-announcement-files` | Current original audience eligibility and approved attachment revision |
| `ldc-gallery-private` | Current album grant, object clearance and applicable consent |
| `ldc-finance-proof` | Active finance authority, purpose and evidence scope |
| `ldc-certificates` | Current authorized owner or purpose and non-revoked issuance |
| `ldc-report-exports` | Current approved reporting scope and authorized download |
| `ldc-quarantine` | Isolated scanner or authorized review; no ordinary delivery |

Both `storage.buckets` and `storage.objects` have a restrictive `FOR ALL` policy for the nine IDs. Non-bypass users cannot list, read, insert, replace or delete protected bucket or object metadata. `WITH CHECK` also prevents writing an allowable object into a protected path. Unrelated buckets remain outside those predicates. Private buckets and these policies deny ordinary client delivery while upload bounds, scanning and trusted authorization remain unresolved. No public bucket or signed delivery flow is enabled. Use server-issued opaque paths carrying only environment, opaque asset and version identifiers. Recheck live authorization, clearance and consent before any future file delivery or replacement. [Storage design](../database/physical/storage_design.md) · [Supabase Storage authorization](https://supabase.com/docs/guides/storage/security/access-control)

The version-controlled bucket inventory contains privacy flags only. The staging provisioner checks the verified project, existing bucket privacy and deployed restrictive policies. It uses the pinned CLI Storage API and creates only missing buckets. No object path, upload size, MIME rule, or scanner is supplied. [Bucket inventory](../../supabase/storage/007_private_buckets.json) · [Provisioner](../../supabase/storage/provision_007_buckets.py)

## Authorization verification

Run the scoped hosted catalog query through `db query --read-only`. Run the synthetic SQL fixture only in the verified network-disabled disposable PostgreSQL cluster. Its Storage tables stand in for metadata so the fixture can prove the restrictive predicates even when a synthetic permissive policy exists. It does not call Supabase Storage endpoints. The fixture tests default-denial conditions on every business table and confirms that an unrelated test object remains readable and protected object writes, replacement and removal are denied. [Hosted checks](../../supabase/tests/007_hosted_security_catalog.sql) · [Disposable fixture](../../supabase/tests/007_disposable_security_checks.sql)

Positive and actor-specific access paths require FastAPI, trusted context, reviewed guarded operations and approved fixtures. Track the unverified student, verified nonmember, active and expired member, board, treasurer, president, revoked administrator and multi-role scenarios with event, finance, communication, CMS and worker cases before enabling the corresponding operations.
