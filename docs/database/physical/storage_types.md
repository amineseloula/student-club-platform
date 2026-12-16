# PostgreSQL types and value domains

The proposal assumes a supported PostgreSQL environment with the features documented here. PostgreSQL 17 documentation serves as the compatibility reference. Q37 still needs the actual engine version, extension availability and environment settings. Physical types preserve the [logical domains](../logical/modeling_conventions.md). [PostgreSQL type documentation](https://www.postgresql.org/docs/17/datatype.html)

| Logical domain | Proposed physical type | Input, identity and precision rules |
| --- | --- | --- |
| Identifier | uuid | Application-generated UUIDv4 for a new local occurrence. Imported IDs stay stable where authorized. Keep composite association keys and existing semantic code keys. No provider IDs reused as local IDs. |
| Code | text | Case-sensitive, exact matching for controlled identifiers. Fixed sets use named checks where actually approved. Dynamic domains use their dated authority or reference rows. Do not infer code lists from examples. |
| LanguageCode | text | Required where the logical column requires it. Restrict the domain to en, fr, ar. Preserve fallback and direction logic in the named projection. |
| Text | text | Preserve reviewed wording. Validate encoding and purpose-specific limits at the input boundary. No blanket trim of original evidence or submitted academic numbers. |
| Evidence | text | Persist protected original value, reviewed version or opaque evidence reference according to the specific column. Use typed existing relations when an explicit link is required. No credential value or generic unvalidated rule execution. |
| ExternalAuth | text | Exact opaque subject paired with the trusted provider namespace. Confirm external account binding and current access through Auth. Both columns absent or both present. No database FK to a provider table. |
| ExternalObject | text | Opaque reference to a controlled object version, resolved against trusted provider and validated metadata with current authorization. |
| OpaqueReference | text | Exact reference scoped to its authoritative operation or business occurrence. Ticket credential references use a protected verifier when the raw token is a bearer credential. |
| Boolean | boolean | Use explicit values. Optional presence remains distinct from false. |
| Count | bigint | Require a nonnegative integer, including byte measures. Confirm purpose-specific maximum and input ranges. |
| Ordinal | bigint | Require positive integer with uniqueness and scope from the relation catalog. Keep ordering independent of UUID sort order. |
| Date | date | Civil date. Preserve approved regional calendar semantics without automatic time shift. |
| Instant | timestamptz | Require timezone-aware inputs and compare exact instants. Use UTC for transport and Africa/Algiers for approved local period/deadline boundaries. Reject unsupported infinite instants. Preserve recorded and effective times separately. |
| Duration | bigint | Exact nonnegative elapsed microseconds. Convert from a validated integral duration. Calendar periods are civil dates or approved end conditions, so no months in elapsed offsets. |
| Money | numeric, validated domain | Finite exact two-place DZD. Require scale at most two, then apply the specific nonnegative or strictly positive business bound. |
| SignedMoney | numeric, validated domain | Finite exact two-place DZD with sign permitted by the named accounting fact. Preserve signed attribution and reversals. |

## Monetary storage and calculation

Use a domain over unconstrained numeric with finite-value and scale checks so precision remains visible when validating stored writes. A fixed-scale numeric target can round an overprecision value before a later check sees it. Accept exact decimal strings at the service boundary and reject exponent notation or more than two fractional digits for user-entered DZD. Reject special numeric values as well. Apply signed, nonnegative or strictly positive checks according to the named fact. Finance must confirm business limits and reproduce input-boundary rejection for all eventual command entry points. [PostgreSQL numeric types](https://www.postgresql.org/docs/17/datatype-numeric.html)

Calculated shares use exact decimal/rational inputs and explicit half-even rounding. PostgreSQL’s numeric round operation breaks ties away from zero, so it is unsuitable as the authoritative half-even operation. Keep intermediate calculations exact and reconcile the approved final shares before confirming a distribution. Q41 still controls the proposed tie and residual procedure. [PostgreSQL math functions](https://www.postgresql.org/docs/17/functions-math.html)

Preserve economic date, actual posting instant and the statement’s frozen local interval separately. Compute approved reporting windows with inclusive starts and exclusive next starts and preserve both resolved instants. Display the instant in the applicable time zone. Replay the stored bounds on report regeneration. [PostgreSQL date and time types](https://www.postgresql.org/docs/17/datatype-datetime.html)

## Fixed precision and supported range

A fixed-scale numeric(p, 2) column could enforce a documented storage magnitude after validated input. For example, numeric(18, 2) has 16 integral digits and two decimal places, which is a candidate envelope only. There is no approved business maximum or project range evidence justifying that particular cap. For this proposal preserve finite exact numeric values with explicit scale validation before any future fixed-scale conversion, and define operation-specific maxima after representative fiscal and import requirements are confirmed. Use the existing cardinality and approval checks independent of type range. Scope signed only to the fields whose source fact permits it. Prefer bigint counts and sequence primitives until a narrower bound is justified. Use structured relational values where required, with JSONB only as a later reviewed non-authoritative metadata envelope. [PostgreSQL numeric behavior](https://www.postgresql.org/docs/17/datatype-numeric.html) · [PostgreSQL JSON handling](https://www.postgresql.org/docs/17/datatype-json.html)

## Keys and text normalization

UUIDv4 is proposed for local Identifier values. Generation at creation lets retry and import paths preserve an already assigned value. If selected later, a single agreed UUID default can provide a fallback for trusted insert paths. All FK columns match the referenced key type. Institutional equivalence is a versioned business comparison, separate from textual equality, with format, collation and cross-edition fixtures supplied by Q01. Do not convert original assigned numbers to numeric values. [PostgreSQL UUID functions](https://www.postgresql.org/docs/17/functions-uuid.html)

Key codes and opaque references use deterministic exact comparison. Time-sort pages by a relevant instant and a stable key, with explicit tie rules where domain policy has stronger ordering. Review lengths for particular keys and indexed values when evidence or selected providers establish limits.
