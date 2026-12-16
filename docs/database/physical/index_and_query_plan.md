# Index and query plan

Primary keys and unconditional unique constraints already define indexes. Choose secondary B-tree indexes from the access paths below and verify whether their leading columns duplicate existing keys. Spaces between operands indicate composite order. No index is a substitute for transaction invariants. Matching sort direction and keyset continuation will be validated on representative PostgreSQL fixtures.

| ID | Table | Leading operands | Query served | Review and limits |
| --- | --- | --- | --- | --- |
| IDX-01 | ldc_identity.academic_identifier_assignment | comparison_value valid_from academic_identifier_assignment_id | Find active or overlapping assignments under approved equivalence test. Supplement with earlier history by student. | Q01 blocks reliance on comparison_value alone across editions. Candidate GiST exclusion only after confirmed canonical class. |
| IDX-02 | ldc_identity.academic_identifier_assignment | student_identity_id valid_from academic_identifier_assignment_id | History for one student. Compare effective/reference edges. | Verify stable as-of and no current status cache. |
| IDX-03 | ldc_identity.verification_request | student_identity_id verification_purpose submitted_at verification_request_id | Look up pending verification and review history. | Guard pending uniqueness through decision and withdrawal facts. Do not use a cross-table index predicate. |
| IDX-04 | ldc_identity.membership_request | student_identity_id academic_year_id request_kind submitted_at membership_request_id | Locate one annual request scope and render history. | Test repeat submission, late window and gaps. |
| IDX-05 | ldc_identity.role_grant | person_id starts_at role_grant_id | Resolve effective roles and typed review at a time. | Check revoked_at and ends_at in query. Index is separate from authority verification. |
| IDX-06 | ldc_event.event_registration | event_id registration_standing event_registration_id | Live claims and confirmed participants for one event. | Check authorized offer and seat predicates under event lock. |
| IDX-07 | ldc_event.event_registration | student_identity_id event_id event_registration_id | Find person/event attempts and one live claim. | Compose same-scope guard using trusted identity. |
| IDX-08 | ldc_event.seat_reservation | payment_due seat_reservation_id | Find expiry work efficiently for paid holds. | Optional partial predicate for unreleased rows when workload warrants. Recheck clock and state after acquiring guard. |
| IDX-09 | ldc_event.waitlist_entry | arrival_order waitlist_entry_id | Queue ordering after filtering by event through registration. | Verify plan on event-local query with parent join. If too costly, propose a separately reviewed composite event-scope projection without changing the durable order. |
| IDX-10 | ldc_comms.announcement_edition | scheduled_for announcement_edition_id | Schedule lookup and bounded expiry scan. | Require scope/state in query. Do not use volatile clock expressions as index predicates. |
| IDX-11 | ldc_comms.recipient_snapshot | person_id announcement_edition_id | List an authorized reader’s addressed editions. | Verify against the existing reverse-order unique key. Current original rights checked separately. |
| IDX-12 | ldc_comms.contact_conversation | handling_stage opened_at contact_conversation_id | Staff work queue by controlled scope and stage. | Use authorized contact scope. Limit free-text indexing pending need. |
| IDX-13 | ldc_content.content_release | content_item_id published_at content_release_id | Find published and older pinned releases of one item. | Check whether partial publication-only index is useful after testing. |
| IDX-14 | ldc_content.depiction | media_subject_id media_asset_id | Find affected depictions for consent disposition. | Review reverse relationships through album and release uses. This index grants no access. |
| IDX-15 | ldc_content.media_asset | source_asset_id media_asset_id | Enumerate authorized derivative chain. | Use bounded traversal with cycle defense. Never allow direct URL visibility from index information. |
| IDX-16 | ldc_finance.payment_allocation | obligation_id assigned_at payment_allocation_id | Compute exact operational coverage and original portion lineage. | Verify accounting count once independent from allocation count. |
| IDX-17 | ldc_finance.payment_allocation | payment_receipt_id assigned_at payment_allocation_id | Reconcile receipt availability and holds. | Use scoped parent lock and deterministic ordering. |
| IDX-18 | ldc_finance.refund_reviewed_portion | original_allocation_id refund_review_id refund_reviewed_portion_id | Conserve remaining refundable amount across cases. | Guard the allocation across payouts and reserved decisions. |
| IDX-19 | ldc_finance.ledger_posting | posted_at ledger_posting_id | Build a frozen statement with local-to-UTC boundaries and stable order. | Match actual posted-only relation. Freeze selected keys and verify corrections. |
| IDX-20 | ldc_finance.expense_distribution | category_allocation_id attributed_at expense_distribution_id | Read scoped approved budget parts and reconciliation. | Use event child path when applicable. No summing separate parent and child totals. |
| IDX-21 | ldc_shared.privacy_disposition | review_due privacy_disposition_id | Look up a bounded worklist of policy reviews. | Avoid exposing identities or forcing irreversible disposal. |
| IDX-22 | ldc_ops.background_job | state eligible_at job_id | Claim due independent worker jobs. | Infrastructure candidate. Exclude FIFO booking decisions from skip-locked job semantics. Recheck durable lease at completion. |

## Workload and query evidence

- Check member and event feeds at ordinary and busy-season cardinality. Use stable keyset paging with scope and state filtering. Test role, membership and entitlement checks on every fetch.
- Check S01 attribution and E reconciliation in restricted operator scopes. Compare access plans for receipt, obligation, refund, movement and ledger paths in both useful directions. Check report selection, ledger sums and historical cutoff over representative periods.
- Inspect referencing tuples needed for join performance and parent-safe disposition. Record index usage, size and write overhead. Use representative skew and concurrency. Add supporting FK and covering indexes where profiling demonstrates benefit. Avoid whole-record or person-evidence indexes without a proven requirement.
- Consider partial indexes only when local stored predicates are stable under updates and queries can match them. An expires-now expression would introduce a changing predicate. Validate both ordinary and prepared statements if the selected provider supports them. [PostgreSQL partial indexes](https://www.postgresql.org/docs/17/indexes-partial.html)
- Defer partitioning, table-specific storage tuning, materialized counters and new full-text search until workload and access evidence warrants them. Record a later EXPLAIN plan and comparative query timing. There is currently no measured performance baseline.
