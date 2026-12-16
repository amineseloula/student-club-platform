# PostgreSQL extension evaluation

The settled physical proposal requires **no extension**. Target Supabase engine version and installed/available flags remain unverified under Q37. Supabase documents supported extensions, but an observed list for another version or project is insufficient for an implementation commitment. Verify capabilities against the approved project and isolated fixture before any required extension migration. [Supabase extension overview](https://supabase.com/docs/guides/database/extensions)

| Capability | Baseline choice | Extension disposition |
| --- | --- | --- |
| UUID | App-generated v4. PostgreSQL 17 documents gen_random_uuid as a native function if a later fallback is approved. | No pgcrypto or uuid-ossp requirement for this design. [PostgreSQL 17 UUID functions](https://www.postgresql.org/docs/17/functions-uuid.html) |
| Overlapping effective periods | Authoritative guarded write plus typed timestamps. | btree_gist is optional if a confirmed canonical equality key and range can enforce the exact scope. Test on actual Supabase project with source data and documented compatible operators. [PostgreSQL btree_gist](https://www.postgresql.org/docs/17/btree-gist.html) |
| Case-insensitive comparison | Deterministic exact keys and explicit institution-confirmed equivalence definitions. | No citext requirement. Changing collation or comparison would not by itself resolve Q01. Review if actual display search needs it. [PostgreSQL citext](https://www.postgresql.org/docs/17/citext.html) |
| Wording search | Structured read/query scope. No full-text index baseline. | Core text search may suffice after language and authorization review. pg_trgm remains an unselected workload optimization. [PostgreSQL full-text search](https://www.postgresql.org/docs/17/textsearch.html) |
| Flexible metadata and scheduling | Typed base relations and approved scoped query, optional checked JSONB payload only when justified. | JSONB is native and no scheduler, worker extension or external broker is required. [PostgreSQL JSON types](https://www.postgresql.org/docs/17/datatype-json.html) |
