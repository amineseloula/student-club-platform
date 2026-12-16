# Ownership and cross-module dependencies

An authorized consumer reads a scoped result or protected reference. Only the named owner records the authoritative fact. Cross-domain foreign keys preserve identity and provenance. The [transaction contracts](transaction_boundaries.md) define the required coordinated operation boundaries.

| Owner | Authorized consumers by contract | Committed business events or facts | Derived or permitted projection | Key transactions |
| --- | --- | --- | --- | --- |
| A | B C D E S | verification, term, role, succession, revocation | effective identity and membership, approved roles, leadership projection | TX-01 TX-02 TX-03 TX-13 |
| B | A C D E S | offer, booking, promotion, cancellation, attendance, proof | eligibility, capacity, queue and certificate state | TX-04 TX-05 TX-06 TX-07 |
| C | S | release, notices, protected delivery and contact correspondence | eligible original matches, authorized read and reminder timing | TX-06 TX-08 TX-15 |
| D | B C E S | approved, published or withdrawn asset use | authorized content and asset projection | TX-08 TX-12 |
| E | A B C D S | dues, charge, verification, posted effect, waiver, return, budget, statement | obligation coverage, budget availability and distinct recognized totals | TX-02 TX-04 TX-05 TX-06 TX-09 TX-10 TX-11 TX-14 |
| S | A B C D E | authority, protected audit, disposition and work intent | approved scope, effective authority support and action evidence | TX-03 TX-12 TX-13 |

A supplies evidence for student, membership and authority checks. E supplies scoped satisfaction separately from recognized income. B owns the seat and attendance. C consumes committed outcomes. D provides controlled content and media. S coordinates bounded work and accountable dispositions. Readers listed below identify foreign-key consumers. Additional service reads follow the contracts and current resource permission.

| Relation | Authoritative and authorized writer | Cross-module FK readers | Outbound dependency | Restricted source or service dependency |
| --- | --- | --- | --- | --- |
| L-A01 person | A · controlled domain command | C D E S | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A02 account_identity | A · controlled domain command | S | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A03 student_identity | A · controlled domain command | B | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A04 academic_identifier_assignment | A · controlled domain command | — | authorized_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A05 verification_request | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A06 verification_decision | A · controlled domain command | C | reviewer_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A07 academic_program_edition | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A08 academic_year | A · controlled domain command | E | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A09 membership_identity | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A10 membership_request | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A11 membership_decision | A · controlled domain command | C | reviewer_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A12 annual_membership | A · controlled domain command | B E | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A13 role | A · controlled domain command | C | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A14 permission | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A15 role_grant | A · controlled domain command | C | grantor_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A16 presidential_mandate | A · controlled domain command | S | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A17 succession_request | A · controlled domain command | S | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A18 succession_response | A · controlled domain command | — | responder_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A19 club_configuration_edition | A · controlled domain command | — | issuer_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A20 calendar_interval | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A21 study_level_edition | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A22 identifier_rule_edition | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A23 review_policy_edition | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-A24 mandate_authority_event | A · controlled domain command | — | audit_event_id → audit_event<br>approver_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B01 event | B · controlled domain command | D E C | cover_asset_id → media_asset<br>publisher_actor_id → historical_actor<br>cancellation_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B02 event_category | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B03 event_translation | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B04 event_schedule | B · controlled domain command | C | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B05 itinerary_item | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B06 admission_policy | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B07 event_requirement | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B08 event_registration | B · controlled domain command | C E | student_identity_id → student_identity<br>annual_membership_id → annual_membership<br>cancellation_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B09 seat_reservation | B · controlled domain command | C E | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B10 waitlist_entry | B · controlled domain command | C | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B11 ticket | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B12 attendance_record | B · controlled domain command | — | observer_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B13 attendance_correction | B · controlled domain command | — | correcting_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B14 event_feedback | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B15 event_certificate | B · controlled domain command | — | rendition_asset_id → media_asset | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B16 feedback_eligibility_use | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B17 event_publication | B · controlled domain command | — | publisher_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B18 event_publication_wording | B · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-B19 certificate_status_event | B · controlled domain command | — | decider_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C01 announcement | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C02 announcement_edition | C · controlled domain command | — | published_by_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C03 announcement_translation | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C04 audience_criterion | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C05 recipient_snapshot | C · controlled domain command | — | person_id → person | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C06 announcement_read | C · controlled domain command | — | person_id → person | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C07 notification | C · controlled domain command | — | person_id → person<br>verification_decision_id → verification_decision<br>membership_decision_id → membership_decision<br>payment_verification_id → payment_verification<br>waiver_decision_id → waiver_decision<br>event_registration_id → event_registration<br>seat_reservation_id → seat_reservation<br>waitlist_entry_id → waitlist_entry<br>refund_review_id → refund_review | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C08 notification_preference | C · controlled domain command | — | person_id → person | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C09 notification_template_edition | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C10 notification_delivery | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C11 reminder_rule | C · controlled domain command | — | event_schedule_id → event_schedule | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C12 reminder_occurrence | C · controlled domain command | — | event_registration_id → event_registration | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C13 contact_conversation | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C14 correspondence_item | C · controlled domain command | — | handler_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C15 staff_read_progress | C · controlled domain command | — | reader_person_id → person | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C16 correspondence_attempt | C · controlled domain command | — | staff_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-C17 announcement_schedule_approval | C · controlled domain command | — | approver_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D01 content_item | D · controlled domain command | — | event_id → event | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D02 content_locale | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D03 content_revision | D · controlled domain command | — | editor_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D05 content_release | D · controlled domain command | E | publisher_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D06 album_placement | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D07 media_asset | D · controlled domain command | B E C S | supplier_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D08 media_subject | D · controlled domain command | S | person_id → person | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D09 depiction | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D10 consent_grant | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D11 consent_withdrawal | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D12 publication_review | D · controlled domain command | — | reviewer_actor_id → historical_actor<br>privacy_request_id → privacy_request | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D13 partner | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D14 sponsorship | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D15 album_access_grant | D · controlled domain command | — | person_id → person<br>issuer_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-D16 release_schedule_approval | D · controlled domain command | — | approver_actor_id → historical_actor | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-E01 financial_obligation | E · controlled domain command | — | annual_membership_id → annual_membership<br>event_registration_id → event_registration | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E02 annual_fee_edition | E · controlled domain command | — | academic_year_id → academic_year | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E03 payment_receipt | E · controlled domain command | — | payer_person_id → person<br>recorder_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E04 payment_allocation | E · controlled domain command | — | attributed_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E05 payment_verification | E · controlled domain command | C | verifier_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E06 waiver_proposal | E · controlled domain command | — | proposer_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E07 waiver_decision | E · controlled domain command | C | decision_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E08 refund_review | E · controlled domain command | C S | expired_reservation_id → seat_reservation | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E09 refund_reviewed_portion | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E10 refund_decision | E · controlled domain command | — | authorizer_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E11 refund_execution | E · controlled domain command | — | executor_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E12 financial_movement | E · controlled domain command | D | originator_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E13 financial_category | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E14 supporting_document | E · controlled domain command | — | media_asset_id → media_asset | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E15 posting_decision | E · controlled domain command | — | approver_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E16 ledger_posting | E · controlled domain command | S | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E17 financial_correction | E · controlled domain command | — | opened_by_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E18 annual_budget | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E19 category_allocation | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E20 event_allocation | E · controlled domain command | — | event_id → event | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E21 budget_revision | E · controlled domain command | — | recorder_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E22 financial_commitment | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E23 expense_distribution | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E24 overrun_request | E · controlled domain command | — | requester_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E25 overrun_decision | E · controlled domain command | — | approver_actor_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E26 financial_statement | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E27 report_export | E · controlled domain command | — | requester_actor_id → historical_actor<br>artifact_asset_id → media_asset | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E28 receipt_reconciliation | E · controlled domain command | — | reconciler_actor_id → historical_actor<br>redistribution_authorizer_id → historical_actor | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E29 receipt_fund_hold | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E30 posting_budget_use | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-E31 refund_review_origin | E · controlled domain command | — | cancelled_event_id → event<br>cancelled_registration_id → event_registration | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-I01 transactional_outbox | S · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I02 background_job | S · controlled operational service | E | — | Authorized workers or internal service context. Scoped source validation. |
| L-I03 job_attempt | S · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I04 delivery_deduplication | C · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I05 idempotency_record | S · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I06 worker_lease | S · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I07 object_inventory | D · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-I08 export_job_link | E · controlled operational service | — | job_id → background_job | Authorized workers or internal service context. Scoped source validation. |
| L-I09 security_operation_record | S · controlled operational service | — | — | Authorized workers or internal service context. Scoped source validation. |
| L-RA09 verification_assignment | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RA24 role_permission | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RA35 program_edition_label | A · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC05 audience_role | C · controlled domain command | — | role_id → role | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC06 audience_event | C · controlled domain command | — | event_id → event | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC07 announcement_attachment | C · controlled domain command | — | media_asset_id → media_asset | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC11 recipient_match | C · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC12 recipient_role_match | C · controlled domain command | — | role_grant_id → role_grant | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RC13 recipient_event_match | C · controlled domain command | — | event_registration_id → event_registration | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD09 release_wording | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD11 release_related_article | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD15 release_embed | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD19 sponsorship_movement | D · controlled domain command | — | financial_movement_id → financial_movement | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD25 consent_asset_scope | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD26 consent_release_scope | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RD28 consent_evidence | D · controlled domain command | — | — | Current A authority and any applicable publication, event, consent or disclosure constraint. |
| L-RE12 verification_allocation | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE25 refund_execution_share | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE34 verification_document | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE59 statement_posting | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE63 statement_public_summary | E · controlled domain command | — | content_release_id → content_release | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE65 reconciliation_allocation | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE68 distribution_budget_revision | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RE69 refund_authorized_share | E · controlled domain command | — | — | Verified applicable authority and protected evidence. Consumers receive scoped results. |
| L-RS05 privacy_request_asset | S · controlled domain command | — | media_asset_id → media_asset | Authorized purpose, historical evidence and coordinated work. |
| L-RS08 disposition_posting | S · controlled domain command | — | ledger_posting_id → ledger_posting | Authorized purpose, historical evidence and coordinated work. |
| L-RS09 disposition_mandate | S · controlled domain command | — | presidential_mandate_id → presidential_mandate | Authorized purpose, historical evidence and coordinated work. |
| L-RS10 disposition_audit | S · controlled domain command | — | — | Authorized purpose, historical evidence and coordinated work. |
| L-S01 historical_actor | S · controlled domain command | A B C D E | person_id → person | Authorized purpose, historical evidence and coordinated work. |
| L-S02 audit_event | S · controlled domain command | A | succession_request_id → succession_request<br>refund_review_id → refund_review | Authorized purpose, historical evidence and coordinated work. |
| L-S03 privacy_request | S · controlled domain command | D | account_identity_id → account_identity<br>media_subject_id → media_subject | Authorized purpose, historical evidence and coordinated work. |
| L-S04 privacy_disposition | S · controlled domain command | — | — | Authorized purpose, historical evidence and coordinated work. |
| L-S06 retention_policy_edition | S · controlled domain command | — | — | Authorized purpose, historical evidence and coordinated work. |
| L-S07 retention_hold | S · controlled domain command | — | — | Authorized purpose, historical evidence and coordinated work. |
