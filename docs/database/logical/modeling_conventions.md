# Logical modeling conventions

Relation and attribute names use singular English snake_case. Logical identifiers begin with L- and follow the originating concept or association where practical. Additional business evidence uses the next available number in its domain. L-I identifiers designate infrastructure candidates. Stable identity and authenticated access use separate keys.

| Convention | Application |
| --- | --- |
| Primary key | One declared stable identity or a minimum composite participant tuple. Surrogates preserve independent life and safe references. Role and permission designations are stable controlled codes. |
| Alternate and candidate key | A declared nonnullable minimum determinant with a real uniqueness rule. Optional tuples become conditional uniqueness cases, including a live external binding where present. |
| Foreign key | References an established key of one named relation in a compatible logical domain. Composite references are validated together. Explicit cross-scope constraints supplement typed keys. |
| Presence | A mandatory column exists on every valid row. An optional value can be required by state or scope. Omission, unknown, zero and declined have distinct meanings. |
| Cardinality | FK on the dependent side handles one-to-many. The dependent's mandatory participation uses required presence. A unique FK handles opposite maximum one. A required inverse minimum is checked at the corresponding lifecycle transition. |
| Association relation | Many-to-many membership uses a composite participant key. A contextual relation can extend it with criterion or effective edition. Preserve amount and label facts on the proper pair. |
| Exclusive source | Use typed references to the alternative sources, with exactly one allowed at the appropriate state. Each independent use has its own authority and lineage. |
| Temporal relationship | Use inclusive start and exclusive end where established, especially terms, assignment comparisons and reporting periods. Preserve recorded and effective times separately. Old versions stay distinguishable. |
| Historical fact | Business identity, source version, actor, effective time and reviewed content are preserved. Authorized disposition and immutable financial evidence govern their retention. |
| Derived fact | Evaluate against effective inputs and an explicit as-of instant. A stored decision, original evidence or selected statement remains a historical fact. No stored independent current counter is proposed. |
| Module ownership | One writer of canonical facts per relation, with cross-module reads and coordinated transactions through explicit domain boundaries. |
| External identity | Provider namespace plus external subject binds to a revocable local account. Stable persons and protected actors keep separate keys. Credential material stays in Supabase Auth. |
| Provisional constraint | Name the unresolved question, precise rule and safe behavior. No unsupported authority or retention rule follows from presence in a diagram. |

## Logical data domains

| Domain | Meaning |
| --- | --- |
| Identifier | Immutable, opaque local occurrence reference, comparable only in its named relation and compatible references. |
| ExternalAuth | Provider-scoped stable subject value verified by trusted context. |
| ExternalObject | Provider-scoped version locator for controlled object handling. A locator grants no access. |
| OpaqueReference | Nonpublic reference to a business fact, correlation purpose or credential. Use the named family's authorized scope and disclosure rules. |
| Code | Attribute-specific controlled categorical value. Validated against the approved terms, lifecycle or active reference edition. |
| LanguageCode | en, fr, ar. The released variant determines direction and locale. |
| Text, Evidence | Text is meaningful scoped wording. Evidence denotes a protected reviewed value or a durable reference to its exact retained version. |
| Boolean, Ordinal, Count | Boolean expresses a verified distinction or setting. Ordinals are positive ordered positions within the stated scope. Counts are nonnegative integers. |
| Instant, Date, Duration | UTC timezone-aware instant semantics, civil calendar date or nonnegative elapsed interval. Local deadline and posting bounds use Africa/Algiers. |
| Money, SignedMoney | Exact DZD at two decimal places. Base inputs reject excess precision. Use signed amounts only where the named fact permits them. Half-even for calculated shares and exact conservation. |

## Controlled value families

| Scope | Controlled meaning |
| --- | --- |
| Identity and governance | Independent verification purpose, initial application or renewal, approved/rejected/withdrawn/pending as applicable, dated role and permission designations, institutional academic program and level codes. Use confirmed ESTIN editions. Never use a number or email as a person key. |
| Events | Verified student, active member, active member with satisfied dues. Finite versus unlimited. Distinguish queued, held, confirmed, released, expired and cancelled claims. QR and authorized manual attendance converge on one observation. Certificate state includes disputed/suspended, revoked and valid reissue. |
| Communication and CMS | Draft, scheduled, published, archived and superseded where applicable. Public, verified student, active member, specified role, confirmed participant criteria. Public visibility and identified notification targets have separate meanings. Provider outcomes can include success, failure or uncertainty. |
| Finance | Exact manual receipts, verified applicable funds, noncash approved relief, review/authorization/actual return and separate recognized effects. Version categories, fee and budget rules and preserve the reviewed values. |
| Shared | Human or service attribution, verified privacy request and authorized scope-specific disposition, justified hold and review. Select confirmed purposes and rules from the retention edition. |

A categorical example documents meaning. Approved transitions and values remain governed by the [decisions](../../decisions/decision_register.md), [integrity rules](integrity_constraints.md) and [outstanding confirmations](../../decisions/outstanding_confirmations.md).
