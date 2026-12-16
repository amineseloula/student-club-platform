# Schema architecture

**Selected for the proposal:** one PostgreSQL database with six private business ownership schemas and a shared private operations schema. Cross-module SQL remains qualified. Supabase’s managed Auth and Storage namespaces remain under provider ownership.

| Alternative | Strength | Cost and treatment |
| --- | --- | --- |
| One private application schema | Simple discovery and naming, one migration namespace, ordinary FKs | Coarser grant boundaries and ownership conventions carry more weight. Requires careful least-privilege grants inside the common namespace. |
| Private schema per module with shared accountability and operations | Clear owners, named privilege boundaries, reviews understandable across five developers | Cross-schema references and explicit SQLAlchemy metadata/schema names add ordering and mapping work. Use one migration sequence with targeted fixtures and no unqualified fallback. |

| Namespace | Owner and contents |
| --- | --- |
| ldc_identity | A identity, eligibility, membership and mandate history |
| ldc_event | B event, seat, ticket, attendance, certificate and detached feedback |
| ldc_comms | C release/snapshot evidence, individual notices and contact conversations |
| ldc_content | D CMS, localized release, media and subject-scoped review |
| ldc_finance | E obligations, actual money, approvals, ledger, budget and statements |
| ldc_shared | S attribution, audit and policy/disposition foundations |
| ldc_ops | Private infrastructure work owned by each listed domain, coordinated by shared services |
| auth and storage | Managed external subsystems |

Use a coordinator-owned schema migration path and restricted non-owner runtime roles. Use allowlisted schemas and require explicit review before exposing any Data API relation. FastAPI maps to qualified tables and scoped queries or reviewed command boundaries. A domain owns its own state while specific application transactions coordinate cross-module invariants under agreed guards. Q26 and Q37 govern connection/claim verification. The [RLS matrix](rls_preparation.md) carries per-table conditions to Task 007. [Supabase API exposure and connection options](https://supabase.com/docs/guides/database/connecting-to-postgres)
