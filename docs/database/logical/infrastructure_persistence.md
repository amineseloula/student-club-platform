# Infrastructure persistence candidates

Business relations remain authoritative for eligibility, approvals, releases, postings and disposition. The following candidates support reliability at the implementation gate. They do not grant additional powers or establish provider and retention choices.

| Proposal | Owner | Why persistence may be needed | Integrity and boundary |
| --- | --- | --- | --- |
| L-I01 transactional_outbox | S | Commit a work intent with its domain effect | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I02 background_job | S | Schedule and invoke idempotent work using a source intent | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I03 job_attempt | S | Preserve retries and errors independently of job scheduling | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I04 delivery_deduplication | C | Record one logical channel request for a delivery despite retry or timeout | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I05 idempotency_record | S | Correlate bounded retries with committed commands | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I06 worker_lease | S | Coordinate work claims and fence stale workers | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I07 object_inventory | D | Bind a vetted logical asset to external version and verified technical metadata | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I08 export_job_link | E | Track scheduled rendering and projection delivery separately from E27 | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |
| L-I09 security_operation_record | S | Retain authorized short-lived operational evidence for recovery and isolation | Scope service access and deduplicate by the catalog keys. Keep command payloads minimal, do not introduce author linkage through feedback. Recover original domain evidence from its owner. |

| External managed data | Local reference and boundary |
| --- | --- |
| Supabase Auth | A02 keeps provider namespace and verified external subject with local standing. Passwords, hashes, factor secrets, refresh tokens and sessions are managed by the provider. Validate issuer and rights using the approved trust configuration. |
| Supabase Storage | D07 carries business asset/version metadata. A candidate D-owned object inventory supports location, version and scan evidence. Binary contents, provider metadata and signed delivery enforcement stay external. Check parent and resource authorization before delivery. |
| Email and callbacks | C10 and C16 preserve domain-visible outcomes and reviewed correspondence. Q24 governs delivery and inbound matching capabilities. Provider credentials remain outside business data. |
| Background processing and export renderers | Export E27 retains request and outcome. Leases, jobs and attempts coordinate work. Exact rendition and approved private artifact retention remain separate concerns. |

No provider technique or worker deployment is selected. Actual retention depends on confirmed purpose, including transport and copies. See the [ownership matrix](cross_module_dependencies.md) and [security classification](security_and_privacy_classification.md).
