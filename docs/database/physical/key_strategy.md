# Physical key strategy and referential actions

| Key class | Proposed mechanism | Review need |
| --- | --- | --- |
| Local occurrence | UUIDv4 generated in trusted application creation path. Preserve existing IDs under authorized import, retry or restoration. | No project extension needed for app-generated v4. Benchmark index write cost if workload later warrants evaluation. |
| Association occurrence | Composite PK in participant/edition order specified in the catalog. Preserve labels or shares on the exact pair. | RA35, RE25 and RE69 require complete pair scope and authoritative amount or wording. |
| Sole logical identifier is a stable code | Validated text with deterministic exact equality. | Language, role and permission code semantics require approved definitions. Institutional formats and equivalence are a separately versioned comparison. |
| Required alternate key | Unique constraint in specified order. | Review overlapping unique keys and supported PK/FK references without redundant indexes. |
| Complete optional tuple | Partial unique index for intentionally stable explicit local predicate, or an equivalent ordinary unique structure whose NULL behavior is proven. | Never use an optional conditional index as a target key unless an actual unconditional unique scope supports the FK. |
| Composite FK | Typed tuple matches an existing candidate key, with matching operand order and scope. | A pair such as recipient+criterion must be coherent. Some rules require authorized transaction checks even after a valid FK. |
| External account | Provider namespace plus verified opaque subject reference. | Managed auth.users is external to app migrations. Verify trust and account binding. Q26/Q37 still open. |

Every individual FK and its proposed actions appear in the [catalog](table_catalog.md). Default actions are immediate NO ACTION for app-owned parent deletion and key update. Changes to a nullable protected link require an authorized update of that link; cascaded erasure would discard protected evidence. Referenced IDs are immutable. Where a genuine insertion cycle has a verified need, delay constraint creation until both tables and targets exist and evaluate deferrable checks only for that operation. [PostgreSQL keys and referential actions](https://www.postgresql.org/docs/17/ddl-constraints.html)

## Scope constraints beyond typed key existence

- **Same student:** E04 resolves the original payer through E03 and the debtor through E01’s exclusive annual or event path. Recheck equality, current usable balance and amounts while guarding both financial roots.
- **Conversation:** C15 points to its conversation and item. The item’s conversation must match. Check in the staff progress transaction. Evaluate an added composite target candidate only if evidence justifies it.
- **Release and attendance:** Notify/publish only the exact pinned same-item wording and authorized use. Ticket, registration and attendee facts must resolve to the same event on compensation, attendance record or redemption. Use [transaction guards](transaction_design.md).
- **Unique through lifecycle:** Guard year and student on pending applications and term creation. Guard event and student on live claims. Guard attendance on issue, suspension or replacement. An ordinary unique history column cannot express one active occurrence across all cases.
- **Temporal exclusion:** Keep actual half-open bounds. After registrar validation and confirmed effective scope, compare exclusion constraints over stored canonical equality and overlapping intervals with guarded transaction enforcement. PostgreSQL ranges support overlap checks. Any multi-column GiST option is contingent on project support and stable comparison. [PostgreSQL range types](https://www.postgresql.org/docs/17/rangetypes.html)
