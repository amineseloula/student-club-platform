# Database access and storage design

Keep canonical tables in private application schemas. Separate application runtime identities, migration ownership, and worker privileges. An ordinary request needs a verified subject, current account access and resource-specific authority. Q26 and Q37 govern the actual identity transport and exposure configuration. Task 007 implements and tests policies.

| Access path | Design candidate | Required evidence |
| --- | --- | --- |
| Migration | Separate coordinator, environment verification and reviewed migration connection. | Engine capabilities, connection mode, schema ownership, backup checkpoint and staged replay. |
| FastAPI direct or session pooled | Restricted non-owner role with explicitly verified per-request identity and narrow domain commands. | Connection availability and scope, rollback/pool reset, stale grants, ownership, MFA and authorization after reuse. |
| FastAPI transaction pooled | Restricted role with verified context set and tested within each transaction. | Check configuration, driver compatibility, reused connections and safe failure after cancellation or rollback. |
| Selected Data API | JWT-scoped user access only for reviewed routes and resources. | Confirm exposed schemas, current policy behavior, ownership, actual token context and path-specific authorization. Direct connection does not supply a user JWT context on its own. |
| Worker | Purpose-specific service identity for assigned work and authorized source facts. | Check scope and job lease generation. No alternate financial or governance action authority. |
| Managed services | External Auth and Storage retain credential and binary object responsibility. | Verify provider project trust, account binding, clearance, object use, current authorization and recovery behavior. |

Supabase documents direct, session and transaction modes and prepared-statement limitations for shared transaction pooling. Test selected mode with the actual driver. Keep ordinary domain requests separate from migration ownership and service-role bypass capability. [Supabase PostgreSQL connection modes](https://supabase.com/docs/guides/database/connecting-to-postgres) · [Supabase row level security](https://supabase.com/docs/guides/database/postgres/row-level-security)

## Object classes

| Use | Delivery | Required checks |
| --- | --- | --- |
| Cleared public rendition | Explicit reviewed public release. Use controlled delivery where withdrawal-sensitive access must be rechecked. | Current publication and applicable consent. Evaluate caches and derivative use. |
| Restricted attachment, gallery or certificate | Private object with current reader authorization. | Review parent and exact object rights, approved consent, clearance, revocation and expiry. |
| Financial and identity evidence, private exports | Private purpose-scoped access and minimal permitted metadata. | Account entitlement, designated staff grant, report scope and proof purpose. |
| Quarantine | Isolated object pending review, no ordinary delivery. | Q28 approved bounds and Q29 verified inspection process. Record clearance before release. |
| Withdrawn or retained | Revoke new access where required and preserve authorized evidence under applicable policy. | Trace originals and derivatives. Coordinate protected copy and restore treatment with confirmed Q31/Q33 rules. |

Private delivery may use approved scoped time-limited links. A link can remain usable until its expiry. Avoid issuing long-lived or broad links for material that needs rapid revocation. Publicly downloaded bytes and cached views need separate review. Avoid embedding identity in object keys. Q28 remains open for actual size, media type, batch, dimensions, page and quota values. [Supabase Storage buckets](https://supabase.com/docs/guides/storage/buckets/fundamentals) · [Supabase Storage access control](https://supabase.com/docs/guides/storage/security/access-control)

Prove own/unrelated user access, staff and worker scope, anonymous private denial, revocation, current original audience, maker/approver exclusion, derivative withdrawal, authorization on restore and sequential requests by two users through a reused connection. See [MLD security](../logical/security_and_privacy_classification.md) and the [later validation plan](validation_plan.md).
