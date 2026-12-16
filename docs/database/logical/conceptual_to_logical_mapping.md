# Conceptual-to-logical transformation

This matrix follows the 003C [entity catalog](../conceptual/entity_catalog.md), [association catalog](../conceptual/association_catalog.md) and [conceptual dictionary](../conceptual/data_dictionary.md). Counts use distinct source identifiers. Each stated conditional minimum applies when its business state is reached. The [integrity catalog](integrity_constraints.md) identifies responsibility and future implementation gates.

## All conceptual entities

| Entity | Disposition | Representation | Preservation |
| --- | --- | --- | --- |
| A01 Person | Independent relation | [L-A01 person](relation_catalog.md#l-a01) | May precede access and survive only as a minimized historical identity. Review all links on deletion. |
| A02 Account identity | Independent relation with external identity reference | [L-A02 account_identity](relation_catalog.md#l-a02) | Pending through verified or restricted to revoked. Detach unnecessary provider links under approved disposal. |
| A03 Student identity | Independent relation | [L-A03 student_identity](relation_catalog.md#l-a03) | Keep verification history separately from applications. Review before relying on changed evidence. |
| A04 Academic identifier assignment | Independent relation | [L-A04 academic_identifier_assignment](relation_catalog.md#l-a04) | Keep original text, comparison edition, equivalence evidence and periods. No reassignment of rights. |
| A05 Verification request | Independent relation | [L-A05 verification_request](relation_catalog.md#l-a05) | Scope pending verification by person and purpose. Preserve withdrawals, evidence and allowed resubmissions. |
| A06 Verification decision | Independent relation | [L-A06 verification_decision](relation_catalog.md#l-a06) | Retain outcomes independently. Subsequent changes cannot rewrite the original finding. |
| A07 Academic program | Independent relation | [L-A07 academic_program_edition](relation_catalog.md#l-a07) | Preserve historical labels for reviewed claims. Values await ESTIN confirmation. |
| A08 Academic year | Independent relation | [L-A08 academic_year](relation_catalog.md#l-a08) | Retain approved year boundaries and regular and late windows, inclusive at opening and exclusive at closing. |
| A09 Club membership identity | Independent relation | [L-A09 membership_identity](relation_catalog.md#l-a09) | Issue on first admission, reuse on renewal. Protect historical links during detachment. |
| A10 Membership request | Independent relation | [L-A10 membership_request](relation_catalog.md#l-a10) | Preserve statement, evidence, applicable terms, policy and target year across refusals and withdrawals. One pending attempt per person, purpose and year. |
| A11 Membership decision | Independent relation | [L-A11 membership_decision](relation_catalog.md#l-a11) | One winning decision per attempt. Retain rejected history without disabling access. |
| A12 Annual membership | Independent relation | [L-A12 annual_membership](relation_catalog.md#l-a12) | After a gap retain the same club number. Begin only at the later of year start and approval. Pending requests confer no rights. |
| A13 Role | Independent relation | [L-A13 role](relation_catalog.md#l-a13) | Retire definitions without losing historical interpretation. |
| A14 Permission | Independent relation | [L-A14 permission](relation_catalog.md#l-a14) | Preserve the meaning of capabilities used in past decisions. |
| A15 Role assignment | Independent relation | [L-A15 role_grant](relation_catalog.md#l-a15) | Retain issuer and each grant interval including revocation. Presidency follows controlled mandates only. |
| A16 Leadership mandate | Independent relation | [L-A16 presidential_mandate](relation_catalog.md#l-a16) | Keep terms and actual ends. Suspend authority on lost eligibility. A vacancy confers no authority. |
| A17 Succession request | Independent relation | [L-A17 succession_request](relation_catalog.md#l-a17) | Preserve checkpoints and failure evidence. Decline, expiry, failed MFA or lost eligibility closes the offer without installing a successor. |
| A18 Succession response | Independent relation | [L-A18 succession_response](relation_catalog.md#l-a18) | Preserve time, decision and assurance finding even if transfer does not complete. |
| A19 Club configuration edition | Independent relation | [L-A19 club_configuration_edition](relation_catalog.md#l-a19) | Retain superseded editions with actor and period. Public wording belongs to D. |
| A20 Calendar interval | Independent relation | [L-A20 calendar_interval](relation_catalog.md#l-a20) | Retain prior effective intervals. Impact on existing bookings remains open. |
| A21 Study level | Independent relation | [L-A21 study_level_edition](relation_catalog.md#l-a21) | Retire values without changing the level seen on earlier attempts. |
| B01 Event | Independent relation | [L-B01 event](relation_catalog.md#l-b01) | A copy starts independently in draft. Retain cancellation and publication evidence. |
| B02 Event category | Independent relation | [L-B02 event_category](relation_catalog.md#l-b02) | Retain past use when a label is retired. |
| B03 Event translation | Independent relation | [L-B03 event_translation](relation_catalog.md#l-b03) | Keep the wording applicable to a published offer. Never expose an unpublished variant. |
| B04 Event schedule | Independent relation | [L-B04 event_schedule](relation_catalog.md#l-b04) | Preserve versions used by reservations, reminders and cancellation decisions. |
| B05 Itinerary item | Independent relation | [L-B05 itinerary_item](relation_catalog.md#l-b05) | Retain original ordering for a superseded plan. |
| B06 Admission policy | Independent relation | [L-B06 admission_policy](relation_catalog.md#l-b06) | Keep applicable editions. Changes cannot silently rewrite accepted quotes or remove occupied seats. |
| B07 Event requirement | Independent relation | [L-B07 event_requirement](relation_catalog.md#l-b07) | Preserve the requirements presented with each offer. |
| B08 Registration | Independent relation | [L-B08 event_registration](relation_catalog.md#l-b08) | Preserve attempts and decisions. Never count queued, expired or cancelled attempts as active seats. |
| B09 Seat reservation | Independent relation | [L-B09 seat_reservation](relation_catalog.md#l-b09) | Keep the quote, deadline and release basis. Completion at the deadline expires the claim. A promoted paid hold needs a positive capped interval. |
| B10 Waiting entry | Independent relation | [L-B10 waitlist_entry](relation_catalog.md#l-b10) | Keep stable order across skips. Permitted reentry goes to the tail. Stop promotion on whole-event cancellation. |
| B11 Ticket | Independent relation | [L-B11 ticket](relation_catalog.md#l-b11) | Keep issue and invalidation history. At most one valid ticket per registration and no reuse after admission. |
| B12 Attendance record | Independent relation | [L-B12 attendance_record](relation_catalog.md#l-b12) | Preserve original operator, time and method. Corrections never create another admission. |
| B13 Attendance correction | Independent relation | [L-B13 attendance_correction](relation_catalog.md#l-b13) | Retain each authorized amendment and the unmodified original. Authority remains open. |
| B14 Event feedback | Independent relation | [L-B14 event_feedback](relation_catalog.md#l-b14) | Prefer detached content without a persistent author link. Limit correlation via text and time. Editing and justified retention remain subject to Q21. |
| B15 Event certificate | Independent relation | [L-B15 event_certificate](relation_catalog.md#l-b15) | Retain issue, suspension, revocation and replacement evidence. Permit only one effective proof per attendance. |
| B16 Feedback eligibility use | Independent relation | [L-B16 feedback_eligibility_use](relation_catalog.md#l-b16) | Preserve single use across retries and attendance corrections. Do not retain a response reference or shared correlation value. |
| C01 Announcement | Independent relation | [L-C01 announcement](relation_catalog.md#l-c01) | Copies begin as drafts without carrying audience snapshots or read history. |
| C02 Announcement edition | Independent relation | [L-C02 announcement_edition](relation_catalog.md#l-c02) | Pin publication to a version. Keep archived and superseded editions distinct. |
| C03 Announcement translation | Independent relation | [L-C03 announcement_translation](relation_catalog.md#l-c03) | Preserve the published variant. Use authorized fallback only. |
| C04 Audience selection | Independent relation | [L-C04 audience_criterion](relation_catalog.md#l-c04) | Combine valid criteria by union. Preserve all original matches for each identified recipient. |
| C05 Recipient snapshot | Independent relation | [L-C05 recipient_snapshot](relation_catalog.md#l-c05) | Freeze at actual publication. Restricted access requires a current match to an original ground. Requalification is possible. |
| C06 Announcement reading | Independent relation | [L-C06 announcement_read](relation_catalog.md#l-c06) | Keep changes scoped to the reader and edition. Anonymous viewing requires no account. |
| C07 Notification | Independent relation | [L-C07 notification](relation_catalog.md#l-c07) | Keep occurrence and presentation history. Never replay the source action through a notice. |
| C08 Notification preference | Independent relation | [L-C08 notification_preference](relation_catalog.md#l-c08) | Recheck at dispatch. A preference change cannot alter past delivery outcomes. |
| C09 Notification template | Independent relation | [L-C09 notification_template_edition](relation_catalog.md#l-c09) | Retain the version used. Essential account and registration notices remain protected. |
| C10 Notification delivery | Independent relation | [L-C10 notification_delivery](relation_catalog.md#l-c10) | Track the logical dispatch and uncertain or failed outcomes. Technical attempts are separate. |
| C11 Reminder rule | Independent relation | [L-C11 reminder_rule](relation_catalog.md#l-c11) | Keep applicable rule when schedules change. Default offsets are 24 hours and 1 hour. |
| C12 Scheduled reminder | Independent relation | [L-C12 reminder_occurrence](relation_catalog.md#l-c12) | Suppress or supersede on cancellation or rescheduling. Preserve issued results. |
| C13 Contact conversation | Independent relation | [L-C13 contact_conversation](relation_catalog.md#l-c13) | Maintain shared handling independently of each staff reader’s progress. Require trusted references or authorized review. |
| C14 Correspondence item | Independent relation | [L-C14 correspondence_item](relation_catalog.md#l-c14) | Retain ordered original and replies with outcomes. First item is the public submission. |
| C15 Staff reading progress | Independent relation | [L-C15 staff_read_progress](relation_catalog.md#l-c15) | Absence means no recorded progress. Recheck staff rights for every access and keep the position in its own thread. |
| C16 Correspondence attempt | Independent relation | [L-C16 correspondence_attempt](relation_catalog.md#l-c16) | Keep each retry and decision. Unmatched inbound evidence remains restricted until an authorized match or disposition. |
| D01 Content item | Independent relation | [L-D01 content_item](relation_catalog.md#l-d01) | One disjoint kind per item. Archive without losing published history. Leadership reads A instead of creating another office. |
| D02 Content translation | Independent relation | [L-D02 content_locale](relation_catalog.md#l-d02) | Keep each locale through multiple edits. No requirement that all three exist. |
| D03 Content revision | Independent relation | [L-D03 content_revision](relation_catalog.md#l-d03) | One locale change per revision. Restoration creates a new revision with provenance. |
| D04 Localized version | Part of another relation | [L-D03 content_revision](relation_catalog.md#l-d03) | Keep the distinct localized version identifier as an alternate key on the combined one-locale revision. Releases still select these immutable versions. |
| D05 Content release | Independent relation | [L-D05 content_release](relation_catalog.md#l-d05) | Retain exact selected versions after replacement. Publishing one permitted language suffices. |
| D06 Album placement | Independent relation | [L-D06 album_placement](relation_catalog.md#l-d06) | Retire an affected placement without losing other lawful uses. A cover must belong to the release. |
| D07 Media asset | Independent relation | [L-D07 media_asset](relation_catalog.md#l-d07) | Quarantine before use. Retain lineage, soft deletion, holds and authorized cleanup evidence. Bytes are external. |
| D08 Media subject | Independent relation | [L-D08 media_subject](relation_catalog.md#l-d08) | Use the minimum protected designation. Restrict linkage and review when a person withdraws or leaves. |
| D09 Depiction | Independent relation | [L-D09 depiction](relation_catalog.md#l-d09) | Preserve necessary evidence through withdrawal. Never infer consent from album visibility. |
| D10 Consent grant | Independent relation | [L-D10 consent_grant](relation_catalog.md#l-d10) | Keep grant terms, supporting evidence and dated changes under justified retention. Scope can cover several assets or uses. |
| D11 Consent withdrawal | Independent relation | [L-D11 consent_withdrawal](relation_catalog.md#l-d11) | Preserve original grant and affected scope. Other subjects’ records remain independent. |
| D12 Publication review | Independent relation | [L-D12 publication_review](relation_catalog.md#l-d12) | Retain reviewed references, authority and disposition, including derivative and cache exposure. |
| D13 Partner | Independent relation | [L-D13 partner](relation_catalog.md#l-d13) | Preserve authorized sponsorship history independently of publication. |
| D14 Sponsorship | Independent relation | [L-D14 sponsorship](relation_catalog.md#l-d14) | Keep terms through their effective period. Public presentation excludes private finance. |
| E01 Financial obligation | Independent relation | [L-E01 financial_obligation](relation_catalog.md#l-e01) | Keep original quote, effective coverage and decisions after release. Do not discard a balance on cancellation. |
| E02 Annual fee edition | Independent relation | [L-E02 annual_fee_edition](relation_catalog.md#l-e02) | Keep prior effective rates and preserve terms already assessed. |
| E03 Payment receipt | Independent relation | [L-E03 payment_receipt](relation_catalog.md#l-e03) | Retain original funds and evidence. Reconcile available, reserved, allocated and returned portions without double counting. |
| E04 Payment allocation | Independent relation | [L-E04 payment_allocation](relation_catalog.md#l-e04) | Preserve original amount, time and authorized changes. Several installments may serve one debt. |
| E05 Payment verification | Independent relation | [L-E05 payment_verification](relation_catalog.md#l-e05) | Keep each check, evidence, actor and outcome. Repeated checks cannot multiply a portion. |
| E06 Waiver proposal | Independent relation | [L-E06 waiver_proposal](relation_catalog.md#l-e06) | Retain every proposal including rejected and pending requests. |
| E07 Waiver decision | Independent relation | [L-E07 waiver_decision](relation_catalog.md#l-e07) | Retain decision actor, time and amount by immutable proposal. New terms require a new proposal. |
| E08 Refund review | Independent relation | [L-E08 refund_review](relation_catalog.md#l-e08) | At unsatisfied expiry with received funds open once against affected allocations. Keep all later outcomes. |
| E09 Reviewed portion | Independent relation | [L-E09 refund_reviewed_portion](relation_catalog.md#l-e09) | Preserve examined money and its original allocation even while verification is pending. Never refund relief. |
| E10 Refund decision | Independent relation | [L-E10 refund_decision](relation_catalog.md#l-e10) | Retain successive independent presidential decisions, exact amounts and traced authority. Preserve refusals. |
| E11 Refund execution | Independent relation | [L-E11 refund_execution](relation_catalog.md#l-e11) | Require a distinct authorized treasury executor, evidence and original shares for each partial or full payout. |
| E12 Financial transaction | Independent relation | [L-E12 financial_movement](relation_catalog.md#l-e12) | Preserve terms reviewed and original history. A validated effect cannot be overwritten or deleted. |
| E13 Financial category | Independent relation | [L-E13 financial_category](relation_catalog.md#l-e13) | Retire without rewriting past classification. Keep applicable income proof requirements. |
| E14 Supporting document | Independent relation | [L-E14 supporting_document](relation_catalog.md#l-e14) | Preserve reviewed proof versions and supersession history under justified controls. |
| E15 Posting decision | Independent relation | [L-E15 posting_decision](relation_catalog.md#l-e15) | Preserve every decision, its terms and actor. Rejection after verification requires discrepancy review. |
| E16 Ledger posting | Independent relation | [L-E16 ledger_posting](relation_catalog.md#l-e16) | Immutable history. Correct only through separately approved compensating effects. |
| E17 Financial correction | Independent relation | [L-E17 financial_correction](relation_catalog.md#l-e17) | Keep original and corrective authorizations. Pending corrections leave official totals unchanged. |
| E18 Annual budget | Independent relation | [L-E18 annual_budget](relation_catalog.md#l-e18) | Keep past plans and revisions separate from annual membership policy. |
| E19 Category allocation | Independent relation | [L-E19 category_allocation](relation_catalog.md#l-e19) | Retain allocations and revised limits without adding to the plan. |
| E20 Event allocation | Independent relation | [L-E20 event_allocation](relation_catalog.md#l-e20) | Preserve one parent per allocation. The same event may draw concurrently from multiple categories. |
| E21 Budget revision | Independent relation | [L-E21 budget_revision](relation_catalog.md#l-e21) | One applicable edition per scope at evaluation. Keep history of every previous amount. |
| E22 Financial commitment | Independent relation | [L-E22 financial_commitment](relation_catalog.md#l-e22) | Reserve on qualifying cleared submission. Release on refusal or withdrawal, or convert once at posting. |
| E23 Expense distribution | Independent relation | [L-E23 expense_distribution](relation_catalog.md#l-e23) | Allow multiple reconciled shares. Preserve each approved breakdown and applicable revisions and recheck material changes. |
| E24 Overrun request | Independent relation | [L-E24 overrun_request](relation_catalog.md#l-e24) | Preserve exact basis and amount. Changed terms cannot reuse a decision. |
| E25 Overrun decision | Independent relation | [L-E25 overrun_decision](relation_catalog.md#l-e25) | Retain approval or refusal, reviewed limit and scope. |
| E26 Financial report | Independent relation | [L-E26 financial_statement](relation_catalog.md#l-e26) | Retain issued statement parameters and exact as-of basis where required. Live dashboards remain calculations. |
| E27 Report export | Independent relation | [L-E27 report_export](relation_catalog.md#l-e27) | Pending may have no output. Retain outcome and recheck download rights even after generation. |
| E28 Receipt reconciliation | Independent relation | [L-E28 receipt_reconciliation](relation_catalog.md#l-e28) | Retain instructions, classification and prior actions. Wholly unmatched money remains outside the payout path. |
| S01 Historical actor | Independent relation | [L-S01 historical_actor](relation_catalog.md#l-s01) | Use a stable minimal attribution. A service never satisfies a human approval. Unlink only under qualified disposition. |
| S02 Audit event | Independent relation | [L-S02 audit_event](relation_catalog.md#l-s02) | Preserve authorized and denied attempts with protected attribution, subject to justified retention. |
| S03 Privacy request | Independent relation | [L-S03 privacy_request](relation_catalog.md#l-s03) | Retain case evidence as justified. Media subjects may request removal without accounts. |
| S04 Privacy disposition | Independent relation | [L-S04 privacy_disposition](relation_catalog.md#l-s04) | Apply the purpose-specific policy to a request scope or a scheduled disposition. Record holds, copies and evidence of completion. |
| S05 Language | Controlled value domain and derived projection | LanguageCode and language_direction | Controlled en, fr, ar. Direction derives from delivered language. Foreign-language interpretations remain tied to each exact wording. |
| S06 Retention policy edition | Independent relation | [L-S06 retention_policy_edition](relation_catalog.md#l-s06) | Preserve the applicable edition and evidence of authority. No effective rule without qualified confirmation. |
| S07 Retention hold | Independent relation | [L-S07 retention_hold](relation_catalog.md#l-s07) | Review each exception and preserve release evidence. A hold on one scope cannot revive access or extend other scopes. |

## All conceptual associations

The left and right counts below are per source occurrence. A column reference implements the upper bound of one on its row. A unique referencing column enforces the opposite maximum of one. Positive inverse minima, typed pairs, protected history and coordinated rules use the association condition as a named invariant. Choosing a physical mechanism is deferred.

| Association | Per occurrence | Representation | Relational reference | Integrity condition |
| --- | --- | --- | --- | --- |
| RA01 holds | A01 0..N ↔ A02 0..1 | Foreign key | [L-A02 account_identity](relation_catalog.md#l-a02) · person_id | One live holder is required during access. Replacements and detachment must never expose prior access. |
| RA02 presents | A01 0..1 ↔ A03 1..1 | Foreign key | [L-A03 student_identity](relation_catalog.md#l-a03) · person_id | Student identity belongs to one stable person across number changes. A minimal retained actor need not have a student profile. |
| RA03 uses | A03 0..N ↔ A04 1..1 | Foreign key | [L-A04 academic_identifier_assignment](relation_catalog.md#l-a04) · student_identity_id | A verified identity needs a current verified assignment. Exclude overlapping equivalent numbers for different people across rule versions and route ambiguity to authorized review. |
| RA04 authorized by | A04 1..1 ↔ S01 0..N | Foreign key | [L-A04 academic_identifier_assignment](relation_catalog.md#l-a04) · authorized_actor_id | Each verified assignment preserves its authorized reviewer even after replacement. |
| RA05 requests | A03 0..N ↔ A05 1..1 | Foreign key | [L-A05 verification_request](relation_catalog.md#l-a05) · student_identity_id | Keep historical submissions. Permit one pending verification per person and purpose with no membership prerequisite. |
| RA06 concludes with | A05 0..1 ↔ A06 1..1 | Foreign key | [L-A06 verification_decision](relation_catalog.md#l-a06) · verification_request_id | A closed board review preserves one outcome. Pending or withdrawn attempts can have none. Resubmit with a separate history. |
| RA07 decided by | A06 1..1 ↔ S01 0..N | Foreign key | [L-A06 verification_decision](relation_catalog.md#l-a06) · reviewer_actor_id | An authorized board verifier must act at decision time. No service approval. |
| RA08 declares | A05 0..1 ↔ A07 0..N | Foreign key | [L-A05 verification_request](relation_catalog.md#l-a05) · program_edition_id | Preserve the applicable reviewed program edition alongside the level for each completed verification. An unreviewed or withdrawn submission can lack a finding. |
| RA09 substantiates | A05 0..N ↔ A04 0..N | Association relation | [L-RA09 verification_assignment](relation_catalog.md#l-ra09) · verification_request_id + academic_identifier_assignment_id | Trace assignments to the evidence actually examined, including changes. Apply the confirmed requirements for the purpose and policy edition. |
| RA10 prefers | A01 0..1 ↔ S05 0..N | Controlled value | [L-A01 person](relation_catalog.md#l-a01) · preferred_language_code | A person may select one display language. Absence leaves the English default. |
| RA11 obtains | A03 0..1 ↔ A09 1..1 | Foreign key | [L-A09 membership_identity](relation_catalog.md#l-a09) · student_identity_id | First approved admission establishes a permanent club identity. Independent verification alone establishes none. |
| RA12 submits | A03 0..N ↔ A10 1..1 | Foreign key | [L-A10 membership_request](relation_catalog.md#l-a10) · student_identity_id | One pending membership attempt per person, purpose and target year. Preserve withdrawals and refusals and allow fresh eligible attempts. |
| RA13 targets | A10 1..1 ↔ A08 0..N | Foreign key | [L-A10 membership_request](relation_catalog.md#l-a10) · academic_year_id | Fix the target year and apply regular or qualifying late windows at submission. A timely request can be decided after close within that year. |
| RA14 receives | A10 0..1 ↔ A11 1..1 | Foreign key | [L-A11 membership_decision](relation_catalog.md#l-a11) · membership_request_id | Pending and withdrawn attempts need no decision. Keep at most one terminal outcome. A corrected resubmission is a new attempt. |
| RA15 reviewed by | A11 1..1 ↔ S01 0..N | Foreign key | [L-A11 membership_decision](relation_catalog.md#l-a11) · reviewer_actor_id | Record authorized board actor. Self-review restrictions await policy. |
| RA16 establishes | A11 0..1 ↔ A12 1..1 | Foreign key | [L-A12 annual_membership](relation_catalog.md#l-a12) · membership_decision_id | Approval establishes one term for the same applicant, club identity and year. Begin at the later of approval and year start. Refusals confer no rights. |
| RA17 continues through | A09 1..N ↔ A12 1..1 | Foreign key | [L-A12 annual_membership](relation_catalog.md#l-a12) · membership_identity_id | First approval establishes the first annual term with the number. Keep this historical anchor even after lapse. |
| RA18 falls in | A12 1..1 ↔ A08 0..N | Derived join | [L-A12 annual_membership](relation_catalog.md#l-a12) · membership_decision → membership_request.academic_year_id | At most one annual membership for the same club identity in a year. Never infer a new term from payment. |
| RA19 renews | A10 0..1 ↔ A09 0..N | Foreign key | [L-A10 membership_request](relation_catalog.md#l-a10) · renewing_membership_id | Renewals require the same prior identity even after a gap. Initial requests have none. Pending requests never extend standing. |
| RA20 contains | A08 0..N ↔ A20 1..1 | Foreign key | [L-A20 calendar_interval](relation_catalog.md#l-a20) · academic_year_id | Calendar intervals lie within their year. Closure exceptions await review. |
| RA21 issued by | A19 1..1 ↔ S01 0..N | Foreign key | [L-A19 club_configuration_edition](relation_catalog.md#l-a19) · issuer_actor_id | Retain the authorized editor for each effective edition. Club settings do not confer permissions. |
| RA22 receives grant | A01 0..N ↔ A15 1..1 | Foreign key | [L-A15 role_grant](relation_catalog.md#l-a15) · person_id | Concurrent roles are allowed. A specific grant applies only during its effective interval. |
| RA23 confers | A15 1..1 ↔ A13 0..N | Foreign key | [L-A15 role_grant](relation_catalog.md#l-a15) · role_id | One grant selects one defined role. Reassignment preserves prior periods. |
| RA24 authorizes | A13 0..N ↔ A14 0..N | Association relation | [L-RA24 role_permission](relation_catalog.md#l-ra24) · role_designation + permission_designation | One role can confer several capabilities and roles can share them. Retain the applicable version through audit history. |
| RA25 issued by | A15 1..1 ↔ S01 0..N | Foreign key | [L-A15 role_grant](relation_catalog.md#l-a15) · grantor_actor_id | President alone grants management authority. Keep controlled bootstrap and transfer evidence for presidential authority. |
| RA26 embodies | A15 0..1 ↔ A16 1..1 | Foreign key | [L-A16 presidential_mandate](relation_catalog.md#l-a16) · role_grant_id | One matching presidential grant per mandate. Suspend presidential operations on lost eligibility until authorized adjudication. No silent extension. |
| RA27 initiates | A16 0..N ↔ A17 1..1 | Foreign key | [L-A17 succession_request](relation_catalog.md#l-a17) · outgoing_mandate_id | Only the incumbent can propose a transfer. Preserve failed offers. Only one effective handover per outgoing term. |
| RA28 nominates | A17 1..1 ↔ A09 0..N | Foreign key | [L-A17 succession_request](relation_catalog.md#l-a17) · nominee_membership_id | Require the same verified active member at nomination, acceptance and installation. Invalidate stale or ineligible offers. |
| RA29 answered by | A17 0..1 ↔ A18 1..1 | Foreign key | [L-A18 succession_response](relation_catalog.md#l-a18) · succession_request_id | Only the nominee can respond to exact dates and terms. Decline closes the proposal. Silence or failed MFA cannot fabricate acceptance. |
| RA30 given by | A18 1..1 ↔ S01 0..N | Foreign key | [L-A18 succession_response](relation_catalog.md#l-a18) · responder_actor_id | Check candidate identity and required MFA evidence. A proxy cannot accept. |
| RA31 installs | A17 0..1 ↔ A16 0..1 | Foreign key | [L-A16 presidential_mandate](relation_catalog.md#l-a16) · installed_by_request_id | Install only after acceptance and revalidation of standing, authority and MFA. Retain failed requests. A vacancy blocks presidential operations until authorized recovery. No overlap. |
| RA32 declares level | A05 0..1 ↔ A21 0..N | Foreign key | [L-A05 verification_request](relation_catalog.md#l-a05) · study_level_edition_id | For each completed academic review preserve the level examined, including any later retired value. |
| RA33 submits program | A10 1..1 ↔ A07 0..N | Foreign key | [L-A10 membership_request](relation_catalog.md#l-a10) · program_edition_id | Freeze the applicable program edition for the submitted application or renewal. |
| RA34 submits level | A10 1..1 ↔ A21 0..N | Foreign key | [L-A10 membership_request](relation_catalog.md#l-a10) · study_level_edition_id | Keep the reviewed study level independently of the target club year. |
| RA35 names program in | A07 1..N ↔ S05 0..N | Association relation | [L-RA35 program_edition_label](relation_catalog.md#l-ra35) · academic_program_edition_id + language_code | Keep the approved translated label per program edition and language. Do not require publication in every language. |
| RA36 records eligibility | A17 0..N ↔ S02 0..1 | Foreign key | [L-S02 audit_event](relation_catalog.md#l-s02) · succession_request_id | Attribute checks at nomination, acceptance and installation. Installation requires all three and the required MFA evidence. |
| RB01 classified as | B01 0..1 ↔ B02 0..N | Foreign key | [L-B01 event](relation_catalog.md#l-b01) · event_category_id | Draft may lack category. Require valid classification on the published offer. |
| RB02 described in | B01 0..N ↔ B03 1..1 | Foreign key | [L-B03 event_translation](relation_catalog.md#l-b03) · event_id | A publication requires an approved display variant. Changes preserve earlier wording as needed. |
| RB03 localized in | B03 1..1 ↔ S05 0..N | Controlled value | [L-B03 event_translation](relation_catalog.md#l-b03) · language_code | At most one current wording per language and event. Never fall back to a draft. |
| RB04 scheduled by | B01 0..N ↔ B04 1..1 | Foreign key | [L-B04 event_schedule](relation_catalog.md#l-b04) · event_id | Draft may be incomplete. Exactly one applicable plan for an active offer. Retain superseded plans. |
| RB05 orders | B04 0..N ↔ B05 1..1 | Foreign key | [L-B05 itinerary_item](relation_catalog.md#l-b05) · event_schedule_id | Keep positions unambiguous inside the applicable plan. |
| RB06 governed by | B01 0..N ↔ B06 1..1 | Foreign key | [L-B06 admission_policy](relation_catalog.md#l-b06) · event_id | Publish and admit only against an applicable policy. Preserve prior offers including quoted fees. |
| RB07 specifies | B06 0..N ↔ B07 1..1 | Foreign key | [L-B07 event_requirement](relation_catalog.md#l-b07) · admission_policy_id | Retain instructions with the policy presented to participants. |
| RB08 illustrated by | B01 0..1 ↔ D07 0..N | Foreign key | [L-B01 event](relation_catalog.md#l-b01) · cover_asset_id | Only cleared, appropriately published covers may appear. Prior versions remain subject to D review. |
| RB09 published by | B01 0..1 ↔ S01 0..N | Foreign key | [L-B01 event](relation_catalog.md#l-b01) · publisher_actor_id | Require an authorized board publisher or president on publication. Earlier releases remain attributable through audit. |
| RB10 registers | A01 0..N ↔ B08 1..1 | Derived join | [L-B08 event_registration](relation_catalog.md#l-b08) · student_identity.person_id | One stable student per attempt. History can include cancelled attempts. Never move it to a new holder of an academic number. |
| RB11 requests place | B08 1..1 ↔ B01 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · event_id | One event per registration, at most one live seat or queue claim per person and event. Historical attempts remain. |
| RB12 evaluated under | B08 1..1 ↔ B06 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · admission_policy_id | Use the event’s applicable policy and recheck on promotion or confirmation. Preserve original decision context. |
| RB13 uses schedule | B08 1..1 ↔ B04 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · event_schedule_id | Match the event and preserve its governing schedule. Require completion strictly before the payment deadline. Recheck changed plans. |
| RB14 qualifies through | B08 1..1 ↔ A03 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · student_identity_id | Require the verified identity of the same person for all three modes. Being verified does not grant member access. |
| RB15 relies on | B08 0..1 ↔ A12 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · annual_membership_id | Require the relevant active term for member or dues modes. Verified-only events need no membership. E checks its annual charge for the dues mode. |
| RB16 claims | B08 0..1 ↔ B09 1..1 | Foreign key | [L-B09 seat_reservation](relation_catalog.md#l-b09) · event_registration_id | One seat per allocated attempt, none while waiting. A hold and its confirmed continuation represent one seat. |
| RB17 queues | B08 0..N ↔ B10 1..1 | Foreign key | [L-B10 waitlist_entry](relation_catalog.md#l-b10) · event_registration_id | Full finite enabled queue only. Preserve durable order and skipped positions. Permitted reentry after withdrawal or expiry goes to the tail while open. One live claim. |
| RB18 promotes into | B10 0..1 ↔ B09 0..1 | Foreign key | [L-B09 seat_reservation](relation_catalog.md#l-b09) · promoted_waitlist_entry_id | Recheck the earliest eligible waiter and allocate once for that registration. A paid promotion needs a positive window capped by the final admissible deadline. |
| RB19 entitles | B08 0..N ↔ B11 1..1 | Foreign key | [L-B11 ticket](relation_catalog.md#l-b11) · event_registration_id | Confirmed registration only. One valid credential at most. Historical replacement multiplicity is provisional. |
| RB20 admits | B08 0..1 ↔ B12 1..1 | Foreign key | [L-B12 attendance_record](relation_catalog.md#l-b12) · event_registration_id | Check-in requires confirmation. Manual and QR evidence converge on one original attendance record. |
| RB21 redeemed for | B11 0..1 ↔ B12 0..1 | Foreign key | [L-B12 attendance_record](relation_catalog.md#l-b12) · redeemed_ticket_id | A QR redemption requires a matching valid ticket. Manual fallback can omit the scan but exhausts admission rights. |
| RB22 observed by | B12 1..1 ↔ S01 0..N | Foreign key | [L-B12 attendance_record](relation_catalog.md#l-b12) · observer_actor_id | Authorized event operator is required at admission. Preserve original operator. |
| RB23 amended by | B12 0..N ↔ B13 1..1 | Foreign key | [L-B13 attendance_correction](relation_catalog.md#l-b13) · attendance_record_id | Each correction concerns one original finding. Preserve previous facts. Authority and repeat procedure provisional. |
| RB24 corrected by | B13 1..1 ↔ S01 0..N | Foreign key | [L-B13 attendance_correction](relation_catalog.md#l-b13) · correcting_actor_id | Retain the authorized human actor and reason with each change. |
| RB25 consumes feedback eligibility | B12 0..1 ↔ B16 1..1 | Foreign key | [L-B16 feedback_eligibility_use](relation_catalog.md#l-b16) · attendance_record_id | One use at most per qualifying attendance. Verify confirmed presence and consume once with submission. Separate eligibility evidence from content without a response key. |
| RB26 qualifies proof | B12 0..N ↔ B15 1..1 | Foreign key | [L-B15 event_certificate](relation_catalog.md#l-b15) · attendance_record_id | Require confirmed presence at an enabled event. At most one effective certificate. Suspend during dispute, revoke confirmed losses and revalidate replacements independently of feedback. |
| RB27 represented by | B15 0..1 ↔ D07 0..N | Foreign key | [L-B15 event_certificate](relation_catalog.md#l-b15) · rendition_asset_id | Retain a restricted rendition only as justified. Reproducible on-demand PDFs require current entitlement and the approved retention treatment. |
| RB28 evaluates event | B14 1..1 ↔ B01 0..N | Foreign key | [L-B14 event_feedback](relation_catalog.md#l-b14) · event_id | A detached response concerns one event. No attendee, ticket, eligibility-use or identity reference is carried on the response. |
| RB29 cancelled by | B01 0..1 ↔ S01 0..N | Foreign key | [L-B01 event](relation_catalog.md#l-b01) · cancellation_actor_id | Require the president or explicit event authority on whole-event cancellation. Retain grounds, time and terms. |
| RB30 withdrawn by | B08 0..1 ↔ S01 0..N | Foreign key | [L-B08 event_registration](relation_catalog.md#l-b08) · cancellation_actor_id | Record the authenticated owner before cutoff or the accountable event cancellation actor. Preserve the published terms. |
| RB31 replaces proof | B15 0..1 ↔ B15 0..N | Foreign key | [L-B15 event_certificate](relation_catalog.md#l-b15) · replaced_certificate_id | The preceding issue must concern the same attendance. Revalidate before replacement, preserve history without cycles and allow at most one effective issue. |
| RC01 has edition | C01 1..N ↔ C02 1..1 | Foreign key | [L-C02 announcement_edition](relation_catalog.md#l-c02) · announcement_id | Create the first draft with its announcement. Copying creates a separate identity. |
| RC02 expressed in | C02 0..N ↔ C03 1..1 | Foreign key | [L-C03 announcement_translation](relation_catalog.md#l-c03) · announcement_edition_id | Require approved wording before publication. Retain the exact released edition. |
| RC03 uses language | C03 1..1 ↔ S05 0..N | Controlled value | [L-C03 announcement_translation](relation_catalog.md#l-c03) · language_code | Keep one variant per language within the edition. |
| RC04 selects | C02 0..N ↔ C04 1..1 | Foreign key | [L-C04 audience_criterion](relation_catalog.md#l-c04) · announcement_edition_id | Require at least one valid criterion at publication. Combine selections by union. A public marker is distinct from identified delivery targets. |
| RC05 selects role | C04 0..N ↔ A13 0..N | Association relation | [L-RC05 audience_role](relation_catalog.md#l-rc05) · audience_criterion_id + role_id | A role criterion names one or more roles. Resolve dated assignments at release, never grant roles from selection. |
| RC06 selects event | C04 0..N ↔ B01 0..N | Association relation | [L-RC06 audience_event](relation_catalog.md#l-rc06) · audience_criterion_id + event_id | An event criterion selects confirmed participants only. Exclude waiting, temporary and cancelled attempts. |
| RC07 attaches | C02 0..N ↔ D07 0..N | Association relation | [L-RC07 announcement_attachment](relation_catalog.md#l-rc07) · announcement_edition_id + media_asset_id | Use approved images or PDFs only. Reauthorize against the parent and asset on every restricted request. |
| RC08 released by | C02 0..1 ↔ S01 0..N | Foreign key | [L-C02 announcement_edition](relation_catalog.md#l-c02) · published_by_actor_id | Require president or authorized communications publisher at actual release. Preserve authority even for scheduled editions. |
| RC09 freezes | C02 0..N ↔ C05 1..1 | Foreign key | [L-C05 recipient_snapshot](relation_catalog.md#l-c05) · announcement_edition_id | Freeze each identified recipient once at actual publication. Public visibility requires cleared public content and assets without a visitor inventory. |
| RC10 identifies | C05 1..1 ↔ A01 0..N | Foreign key | [L-C05 recipient_snapshot](relation_catalog.md#l-c05) · person_id | One occurrence per release and selected person, even across several matching criteria. Minimize retained identifiers. |
| RC11 matched via | C05 1..N ↔ C04 0..N | Association relation | [L-RC11 recipient_match](relation_catalog.md#l-rc11) · recipient_snapshot_id + audience_criterion_id | Preserve every matching criterion on that edition. Restricted reads require original inclusion and current qualification under at least one original match. Requalification is allowed. |
| RC12 matched grant | C05 0..N ↔ A15 0..N | Association relation | [L-RC12 recipient_role_match](relation_catalog.md#l-rc12) · recipient_snapshot_id + role_grant_id | For role-based selection cite qualifying dated grants, with multiple matches deduplicated. These are evidence only. |
| RC13 matched participation | C05 0..N ↔ B08 0..N | Association relation | [L-RC13 recipient_event_match](relation_catalog.md#l-rc13) · recipient_snapshot_id + event_registration_id | Participant matches cite confirmed registrations in selected events at release. Preserve past evidence independently of current authorization. |
| RC14 tracks edition | C06 1..1 ↔ C02 0..N | Foreign key | [L-C06 announcement_read](relation_catalog.md#l-c06) · announcement_edition_id | One personal current reading state per edition. Publication and current access still required. |
| RC15 read by | C06 1..1 ↔ A01 0..N | Foreign key | [L-C06 announcement_read](relation_catalog.md#l-c06) · person_id | Only authenticated readers carry personal state. No reading is required from a public visitor. |
| RC16 announces to | C07 0..1 ↔ C05 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · recipient_snapshot_id | An individually targeted edition notice must match the snapshotted person. Public browsing needs none. |
| RC17 addresses | C07 1..1 ↔ A01 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · person_id | One identified recipient for an individual notice. Apply personal choices without weakening essential routes. |
| RC18 uses template | C07 1..1 ↔ C09 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · template_edition_id | Retain purpose and classification applicable at issue. Review changes before dispatch. |
| RC19 chosen by | C08 1..1 ↔ A01 0..N | Foreign key | [L-C08 notification_preference](relation_catalog.md#l-c08) · person_id | Only the owner may set an optional preference. |
| RC20 governs | C08 1..1 ↔ C09 0..N | Foreign key | [L-C08 notification_preference](relation_catalog.md#l-c08) · template_edition_id | At most one effective choice per person, purpose and channel. Essential routes cannot be suppressed. |
| RC21 delivered through | C07 0..N ↔ C10 1..1 | Foreign key | [L-C10 notification_delivery](relation_catalog.md#l-c10) · notification_id | One logical outcome per intended channel. A queued notice need not have reached a provider. |
| RC22 defines offsets | B04 0..N ↔ C11 1..1 | Foreign key | [L-C11 reminder_rule](relation_catalog.md#l-c11) · event_schedule_id | Use configured defaults unless changed. Superseding a plan invalidates obsolete timing. |
| RC23 generates reminder | C11 0..N ↔ C12 1..1 | Foreign key | [L-C12 reminder_occurrence](relation_catalog.md#l-c12) · reminder_rule_id | Each reminder uses the applicable timing rule. Do not repeat a logical occurrence. |
| RC24 reminds | C12 1..1 ↔ B08 0..N | Foreign key | [L-C12 reminder_occurrence](relation_catalog.md#l-c12) · event_registration_id | Match the registration to the same event. Cancellation suppresses obsolete reminders. |
| RC25 materializes as | C12 0..1 ↔ C07 0..1 | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · reminder_occurrence_id | An eligible occurrence produces at most one logical notice, with separate channel outcomes. Suppressed reminders create none. |
| RC26 written in | C07 1..1 ↔ S05 0..N | Controlled value | [L-C07 notification](relation_catalog.md#l-c07) · language_code | Resolve the safe locale when composing an individual message. |
| RC27 reports verification | C07 0..1 ↔ A06 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · verification_decision_id | When triggered by a student decision, reference that committed outcome. No membership inference. |
| RC28 reports membership | C07 0..1 ↔ A11 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · membership_decision_id | For membership notices use the reviewed decision for the relevant attempt. |
| RC29 reports payment | C07 0..1 ↔ E05 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · payment_verification_id | Report verification without suggesting posting approval. No proof disclosure. |
| RC30 reports waiver | C07 0..1 ↔ E07 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · waiver_decision_id | Report the actual decision, including refusal. No income or authority is created. |
| RC31 reports booking | C07 0..1 ↔ B08 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · event_registration_id | Confirmations, schedule changes and cancellations report the actual registration outcome at issue. |
| RC32 reports expiry | C07 0..1 ↔ B09 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · seat_reservation_id | Only a committed release can trigger the expiry notice. It does not promise repayment. |
| RC33 reports promotion | C07 0..1 ↔ B10 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · waitlist_entry_id | Publish promotion only after allocation to the intended waiter. |
| RC34 reports review | C07 0..1 ↔ E08 0..N | Foreign key | [L-C07 notification](relation_catalog.md#l-c07) · refund_review_id | Track successive updates as distinct occurrences. Never infer execution from review opening. |
| RC35 contains correspondence | C13 1..N ↔ C14 1..1 | Foreign key | [L-C14 correspondence_item](relation_catalog.md#l-c14) · conversation_id | Keep the opening inquiry and ordered follow-ups within one stable conversation. Require trusted reply references and provider evidence or authorized manual review. |
| RC36 handled by | C14 0..1 ↔ S01 0..N | Foreign key | [L-C14 correspondence_item](relation_catalog.md#l-c14) · handler_actor_id | Outbound replies require authorized staff. Incoming public messages need no account. |
| RC37 tracks conversation | C15 1..1 ↔ C13 0..N | Foreign key | [L-C15 staff_read_progress](relation_catalog.md#l-c15) · conversation_id | At most one progress position per staff reader and conversation, independent of handling status. |
| RC38 belongs to reader | C15 1..1 ↔ A01 0..N | Foreign key | [L-C15 staff_read_progress](relation_catalog.md#l-c15) · reader_person_id | Use the same authorized reader even across grants. Losing authority blocks access irrespective of the old position. |
| RC39 last read item | C15 1..1 ↔ C14 0..N | Foreign key | [L-C15 staff_read_progress](relation_catalog.md#l-c15) · last_read_item_id | The item must belong to the conversation tracked through RC37. No position exists until an authorized read. |
| RC40 concerns message | C16 0..1 ↔ C14 0..N | Foreign key | [L-C16 correspondence_attempt](relation_catalog.md#l-c16) · correspondence_item_id | Every outbound attempt concerns one message. An incoming match can remain pending without a message until trusted evidence or authorized manual resolution. |
| RC41 assessed by | C16 0..1 ↔ S01 0..N | Foreign key | [L-C16 correspondence_attempt](relation_catalog.md#l-c16) · staff_actor_id | Attribute authorized manual resolution and outbound attempts. Record provider evidence separately from staff authority. |
| RD01 offers locale | D01 0..N ↔ D02 1..1 | Foreign key | [L-D02 content_locale](relation_catalog.md#l-d02) · content_item_id | At most one track per supported language for each item. Draft may initially lack wording. |
| RD02 uses language | D02 1..1 ↔ S05 0..N | Controlled value | [L-D02 content_locale](relation_catalog.md#l-d02) · language_code | Keep language stable across edits. Direction follows the chosen variant. |
| RD03 preserves revision | D01 0..N ↔ D03 1..1 | Derived join | [L-D03 content_revision](relation_catalog.md#l-d03) · content_locale.content_item_id | Keep original change history for each item. A release needs at least one recorded revision. |
| RD04 contains wording | D03 1..1 ↔ D04 1..1 | Co-located identities | [L-D03 content_revision](relation_catalog.md#l-d03) · localized_version_id | One revision contains exactly one complete localized version for one track. Restoring prior wording creates a new attributed change. |
| RD05 belongs to track | D04 1..1 ↔ D02 0..N | Foreign key | [L-D03 content_revision](relation_catalog.md#l-d03) · content_locale_id | One version is in one language track of the same item as its revision. |
| RD06 restores from | D03 0..1 ↔ D03 0..N | Foreign key | [L-D03 content_revision](relation_catalog.md#l-d03) · restored_from_revision_id | A new revision may restore one earlier revision of that item. A prior revision may be restored repeatedly. Never create a cycle. |
| RD07 edited by | D03 1..1 ↔ S01 0..N | Foreign key | [L-D03 content_revision](relation_catalog.md#l-d03) · editor_actor_id | Retain the authorized writer’s attribution for the recorded change. |
| RD08 released through | D01 0..N ↔ D05 1..1 | Foreign key | [L-D05 content_release](relation_catalog.md#l-d05) · content_item_id | A draft may lack a public release. Retain withdrawn and superseded releases. |
| RD09 selects wording | D05 0..N ↔ D04 0..N | Association relation | [L-RD09 release_wording](relation_catalog.md#l-rd09) · content_release_id + content_revision_id | Pin approved same-item versions, at most one per language and at least one at publication. Replacing a scheduled selection invalidates obsolete work and requires renewed approval. |
| RD10 published by | D05 0..1 ↔ S01 0..N | Foreign key | [L-D05 content_release](relation_catalog.md#l-d05) · publisher_actor_id | President or authorized CMS editor required at publication. Validate authority again for scheduled material. |
| RD11 relates article | D05 0..N ↔ D01 0..N | Association relation | [L-RD11 release_related_article](relation_catalog.md#l-rd11) · content_release_id + content_item_id | Only article releases can select other articles. No self-link. Show authorized published targets only. |
| RD12 illustrates event | D01 0..1 ↔ B01 0..N | Foreign key | [L-D01 content_item](relation_catalog.md#l-d01) · event_id | An optional event association confers no rights. Restricted albums require current explicit authorization independently of event access and individual consent. |
| RD13 orders photos | D05 0..N ↔ D06 1..1 | Foreign key | [L-D06 album_placement](relation_catalog.md#l-d06) · content_release_id | Only an album release can have placements. Cover must be one of its photos. Repair on removal. |
| RD14 uses photo | D06 1..1 ↔ D07 0..N | Foreign key | [L-D06 album_placement](relation_catalog.md#l-d06) · media_asset_id | Several placements may use the same approved photograph. Withdrawal review spans every use. |
| RD15 embeds | D05 0..N ↔ D07 0..N | Association relation | [L-RD15 release_embed](relation_catalog.md#l-rd15) · content_release_id + media_asset_id | Non-gallery uses include covers and logos. Check eligibility on each use. Never widen private purpose. |
| RD16 derived from | D07 0..1 ↔ D07 0..N | Foreign key | [L-D07 media_asset](relation_catalog.md#l-d07) · source_asset_id | A derivative may have a source asset. Track each generated version and its restrictions without cycles. Composite editing is outside scope. |
| RD17 presents | D01 0..1 ↔ D13 0..N | Foreign key | [L-D01 content_item](relation_catalog.md#l-d01) · partner_id | Partner profile items identify one partner. An unpublished partner can exist without a public profile. |
| RD18 contributes through | D13 0..N ↔ D14 1..1 | Foreign key | [L-D14 sponsorship](relation_catalog.md#l-d14) · partner_id | A partner need not sponsor. Every arrangement identifies its contributor. |
| RD19 acknowledges support | D14 0..N ↔ E12 0..N | Association relation | [L-RD19 sponsorship_movement](relation_catalog.md#l-rd19) · sponsorship_id + financial_movement_id | Only authorized links to existing financial effects. Optional in both directions. Grouping of associations remains provisional. No posting from a CMS action. |
| RD20 supplied by | D07 0..1 ↔ S01 0..N | Foreign key | [L-D07 media_asset](relation_catalog.md#l-d07) · supplier_actor_id | Retain appropriate attribution for staff uploads. System renditions can use service attribution. |
| RD21 links identity | D08 0..1 ↔ A01 0..1 | Foreign key | [L-D08 media_subject](relation_catalog.md#l-d08) · person_id | Use a protected person link only where justified. External or represented subjects need no login. Matching and detachment are provisional. |
| RD22 depicts | D09 1..1 ↔ D08 0..N | Foreign key | [L-D09 depiction](relation_catalog.md#l-d09) · media_subject_id | Each appearance identifies one subject. Distinct subjects have separate review paths. |
| RD23 appears in | D09 1..1 ↔ D07 0..N | Foreign key | [L-D09 depiction](relation_catalog.md#l-d09) · media_asset_id | A photograph may show several people. Other media may have no depicted subject. |
| RD24 consented for | D10 1..1 ↔ D08 0..N | Foreign key | [L-D10 consent_grant](relation_catalog.md#l-d10) · media_subject_id | One grant concerns one individual. Evidence from a representative must establish scope and authority. |
| RD25 covers asset | D10 0..N ↔ D07 0..N | Association relation | [L-RD25 consent_asset_scope](relation_catalog.md#l-rd25) · consent_grant_id + media_asset_id | A grant can cover several assets or an explicit publication scope. Check the correct subject, use, date and withdrawal on each publication. |
| RD26 covers release | D10 0..N ↔ D05 0..N | Association relation | [L-RD26 consent_release_scope](relation_catalog.md#l-rd26) · consent_grant_id + content_release_id | Use when a grant is bounded to named releases. Broad scope requires evidence and applicability review, never just album rights. |
| RD27 withdrawn through | D10 0..N ↔ D11 1..1 | Foreign key | [L-D11 consent_withdrawal](relation_catalog.md#l-d11) · consent_grant_id | Each withdrawal identifies the affected grant. Repeated or partial withdrawal scope is provisional. Preserve dates. |
| RD28 supported by | D10 0..N ↔ D07 0..N | Association relation | [L-RD28 consent_evidence](relation_catalog.md#l-rd28) · consent_grant_id + media_asset_id | Optional restricted proof document for an individual grant. Evidence is mandatory even if no separate proof file exists. |
| RD29 triggers review | D11 0..N ↔ D12 0..1 | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · consent_withdrawal_id | Open reviews for every affected publication or reference. No release in scope may mean no published use to review. |
| RD30 reviews asset | D12 1..1 ↔ D07 0..N | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · reviewed_asset_id | Trace removed or restricted references and derivatives. Preserve necessary evidence after withdrawal. |
| RD31 examines release | D12 0..1 ↔ D05 0..N | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · content_release_id | Bind each affected CMS use to its release. Other uses require review in their owning domain. |
| RD32 permits replacement | D12 0..1 ↔ D07 0..N | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · replacement_asset_id | Only authorized, reviewed privacy treatment may yield a replacement. A removal requires no replacement. |
| RD33 resolved by | D12 0..1 ↔ S01 0..N | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · reviewer_actor_id | The authorized reviewer is required for final disposition. Preserve the actor and reason. |
| RD34 handles request | D12 0..1 ↔ S03 0..N | Foreign key | [L-D12 publication_review](relation_catalog.md#l-d12) · privacy_request_id | A removal request may concern several uses. A withdrawal review may arise without a separate request. |
| RE01 assesses dues | E01 0..1 ↔ A12 1..1 | Foreign key | [L-E01 financial_obligation](relation_catalog.md#l-e01) · annual_membership_id | Annual charges require their matching approved term. One original assessment per term. No event source on this kind. |
| RE02 charges booking | E01 0..1 ↔ B08 0..1 | Foreign key | [L-E01 financial_obligation](relation_catalog.md#l-e01) · event_registration_id | Paid allocated registrations require exactly one matching charge. Free or still queued attempts have none. Never duplicate the annual source. |
| RE03 prices year | E02 1..1 ↔ A08 0..N | Foreign key | [L-E02 annual_fee_edition](relation_catalog.md#l-e02) · academic_year_id | Set applicable annual terms before assessment. Retain each approved edition. |
| RE04 applies fee | E01 0..1 ↔ E02 0..N | Foreign key | [L-E01 financial_obligation](relation_catalog.md#l-e01) · annual_fee_edition_id | Annual assessments reference their original rate for the same year. Never apply a later change retroactively. |
| RE05 received from | E03 1..1 ↔ A01 0..N | Foreign key | [L-E03 payment_receipt](relation_catalog.md#l-e03) · payer_person_id | Every receipt identifies one student independently of mutable academic numbers. Preserve only justified historical links. |
| RE06 recorded by | E03 1..1 ↔ S01 0..N | Foreign key | [L-E03 payment_receipt](relation_catalog.md#l-e03) · recorder_actor_id | Treasurer records the actual receipt. The recorder cannot approve their own posting. |
| RE07 distributed as | E03 0..N ↔ E04 1..1 | Foreign key | [L-E04 payment_allocation](relation_catalog.md#l-e04) · payment_receipt_id | Zero or more portions are valid. Account for residual, reserved and returned money once. Effective allocations cannot exceed actual funds. |
| RE08 applied to | E04 1..1 ↔ E01 0..N | Foreign key | [L-E04 payment_allocation](relation_catalog.md#l-e04) · obligation_id | Match the same student, allow installments and cap routine credit at the remaining amount due. |
| RE09 adjusts portion | E04 0..1 ↔ E04 0..N | Foreign key | [L-E04 payment_allocation](relation_catalog.md#l-e04) · adjusted_allocation_id | Retain each compensating adjustment against its original portion. Permit multiple attributable adjustments within the remaining balance. No cycles, repeated credit or reuse of returns. |
| RE10 attributed by | E04 1..1 ↔ S01 0..N | Foreign key | [L-E04 payment_allocation](relation_catalog.md#l-e04) · attributed_actor_id | Treasury preserves instructions and attribution. Require independent authority for material redistribution and fresh verification on replacements. |
| RE11 checks receipt | E05 1..1 ↔ E03 0..N | Foreign key | [L-E05 payment_verification](relation_catalog.md#l-e05) · payment_receipt_id | Verify method, amount and evidence. Retain discrepancies and repeated checks, counting eligible funds once. |
| RE12 checks allocation | E05 0..N ↔ E04 0..N | Association relation | [L-RE12 verification_allocation](relation_catalog.md#l-re12) · payment_verification_id + payment_allocation_id | The check covers actual portions of that receipt. Only positively verified effective portions count. Reverify every replacement. |
| RE13 checked by | E05 1..1 ↔ S01 0..N | Foreign key | [L-E05 payment_verification](relation_catalog.md#l-e05) · verifier_actor_id | At execution the human verifier must hold treasury authority. Record outcome and time. |
| RE14 seeks relief | E06 1..1 ↔ E01 0..N | Foreign key | [L-E06 waiver_proposal](relation_catalog.md#l-e06) · obligation_id | Proposals target only the remaining obligation, whether annual or event. Pending terms reduce nothing. |
| RE15 proposed by | E06 1..1 ↔ S01 0..N | Foreign key | [L-E06 waiver_proposal](relation_catalog.md#l-e06) · proposer_actor_id | Treasurer must preserve the proposal and justification. |
| RE16 decided through | E06 0..1 ↔ E07 1..1 | Foreign key | [L-E07 waiver_decision](relation_catalog.md#l-e07) · waiver_proposal_id | Only a final approval contributes the proposed amount. A new proposal preserves prior outcomes. |
| RE17 decided by | E07 1..1 ↔ S01 0..N | Foreign key | [L-E07 waiver_decision](relation_catalog.md#l-e07) · decision_actor_id | Require a current independent president. Deny self-approval across all roles. |
| RE18 reviews debt | E08 1..1 ↔ E01 0..N | Foreign key | [L-E08 refund_review](relation_catalog.md#l-e08) · obligation_id | Review the affected obligation on applicable cancellation, expiry or late receipt. Reconcile new evidence into an existing applicable case without duplication. |
| RE19 reviews expiry | E08 0..1 ↔ B09 0..1 | Foreign key | [L-E08 refund_review](relation_catalog.md#l-e08) · expired_reservation_id | For unsatisfied expiry with funds require one linked case. Other grounds may have none. Validate same registration and source. |
| RE20 examines portions | E08 1..N ↔ E09 1..1 | Foreign key | [L-E09 refund_reviewed_portion](relation_catalog.md#l-e09) · refund_review_id | Use only affected received portions, including pending verification. Require treasury reconciliation. Unmatched receipts cannot bypass original allocation evidence. |
| RE21 traces allocation | E09 1..1 ↔ E04 0..N | Foreign key | [L-E09 refund_reviewed_portion](relation_catalog.md#l-e09) · original_allocation_id | Preserve exact original portion. Never duplicate returns across reviews or include unrelated dues. |
| RE22 receives decision | E08 0..N ↔ E10 1..1 | Foreign key | [L-E10 refund_decision](relation_catalog.md#l-e10) · refund_review_id | Permit successive documented decisions. A case can await decision. Prevent repeated authorization of the same refundable amount. |
| RE23 authorized actor | E10 1..1 ↔ S01 0..N | Foreign key | [L-E10 refund_decision](relation_catalog.md#l-e10) · authorizer_actor_id | Require an independent current president for each refund ruling. Preserve maker exclusions. Block action when eligible authority is absent. |
| RE24 permits payout | E10 0..N ↔ E11 1..1 | Foreign key | [L-E11 refund_execution](relation_catalog.md#l-e11) · refund_decision_id | An affirmative decision permits multiple partial executions within remaining authority. Pauses and overdue escalation never create execution. |
| RE25 returns portion | E11 1..N ↔ E09 0..N | Association relation | [L-RE25 refund_execution_share](relation_catalog.md#l-re25) · refund_execution_id + reviewed_portion_id | Trace each actual payout to one or more authorized reviewed shares. Shares sum exactly to that execution. Bound cumulative returns across cases. |
| RE26 executed by | E11 1..1 ↔ S01 0..N | Foreign key | [L-E11 refund_execution](relation_catalog.md#l-e11) · executor_actor_id | An authorized treasury executor distinct from the refund authorizer records time and evidence. Preserve independent posting approval. |
| RE27 recognizes receipt | E12 0..1 ↔ E03 0..N | Foreign key | [L-E12 financial_movement](relation_catalog.md#l-e12) · receipt_source_id | One original income source per receipt-backed proposal. Rejected submissions may remain. Only one original income effect may post for a receipt. |
| RE28 recognizes return | E12 0..1 ↔ E11 0..N | Foreign key | [L-E12 financial_movement](relation_catalog.md#l-e12) · refund_execution_source_id | Each refund posting cites the executed return. Prevent repeated posting of one execution, including after resubmission. |
| RE29 originated by | E12 1..1 ↔ S01 0..N | Foreign key | [L-E12 financial_movement](relation_catalog.md#l-e12) · originator_actor_id | Preserve maker through role changes, resubmission and identity detachment. Approver must differ. |
| RE30 categorized as | E12 0..1 ↔ E13 0..N | Foreign key | [L-E12 financial_movement](relation_catalog.md#l-e12) · financial_category_id | A draft may lack final classification. Require appropriate category for submission and reconcile expense distributions under Q51. |
| RE31 documents submission | E12 0..N ↔ E14 0..1 | Foreign key | [L-E14 supporting_document](relation_catalog.md#l-e14) · financial_movement_id | Expense requires cleared private proof before submission. Income evidence follows applicable policy. A document may initially support a receipt. |
| RE32 documents receipt | E03 0..N ↔ E14 0..1 | Foreign key | [L-E14 supporting_document](relation_catalog.md#l-e14) · payment_receipt_id | When used for a payment, evidence identifies the relevant receipt. Require at least a receipt or transaction owner, consistent if both. |
| RE33 uses evidence | E14 1..1 ↔ D07 0..N | Foreign key | [L-E14 supporting_document](relation_catalog.md#l-e14) · media_asset_id | Link the reviewed asset version under private purpose, independent of general library access. Preserve protected historical proof. |
| RE34 examines evidence | E05 0..N ↔ E14 0..N | Association relation | [L-RE34 verification_document](relation_catalog.md#l-re34) · payment_verification_id + supporting_document_id | Only relevant cleared evidence is usable. A manual check with no required file still records its basis. |
| RE35 receives ruling | E12 0..N ↔ E15 1..1 | Foreign key | [L-E15 posting_decision](relation_catalog.md#l-e15) · financial_movement_id | A pending submission may have none. Decisions bind exact submitted terms. Rejection preserves evidence. Reconsideration path is provisional. |
| RE36 ruled by | E15 1..1 ↔ S01 0..N | Foreign key | [L-E15 posting_decision](relation_catalog.md#l-e15) · approver_actor_id | Independent president only. Review current authority and all originating conflicts. |
| RE37 authorizes posting | E15 0..1 ↔ E16 1..1 | Foreign key | [L-E16 ledger_posting](relation_catalog.md#l-e16) · posting_decision_id | Only approval permits one posting. No duplicate original effect across approvals. An approval can precede recognition. |
| RE38 corrected through | E16 0..N ↔ E17 1..1 | Foreign key | [L-E17 financial_correction](relation_catalog.md#l-e17) · original_posting_id | One original posting per case. Prevent duplicate reversal of an already reversed effect. |
| RE39 requests reversal | E17 0..1 ↔ E12 0..1 | Foreign key | [L-E17 financial_correction](relation_catalog.md#l-e17) · reversal_movement_id | A completed reversal requires a separately authorized opposite effect. Distinguish from return of cash. |
| RE40 requests replacement | E17 0..1 ↔ E12 0..1 | Foreign key | [L-E17 financial_correction](relation_catalog.md#l-e17) · replacement_movement_id | The replacement is a different reviewed effect. A pending case may have neither effect. No correction cycles. |
| RE41 opened by | E17 1..1 ↔ S01 0..N | Foreign key | [L-E17 financial_correction](relation_catalog.md#l-e17) · opened_by_actor_id | Treasurer records justification and links, preserving independent approval of each effect. |
| RE42 allocates category | E18 0..N ↔ E19 1..1 | Foreign key | [L-E19 category_allocation](relation_catalog.md#l-e19) · annual_budget_id | Annual plan can precede subdivision. Each child consumes part of its parent’s allocation. |
| RE43 names category | E19 1..1 ↔ E13 0..N | Foreign key | [L-E19 category_allocation](relation_catalog.md#l-e19) · financial_category_id | One financial category per category allocation within the plan. Preserve effective versions. |
| RE44 subdivides | E19 0..N ↔ E20 1..1 | Foreign key | [L-E20 event_allocation](relation_catalog.md#l-e20) · category_allocation_id | Each event allocation has one category parent. Never increase the annual plan by adding child limits. |
| RE45 funds event | E20 1..1 ↔ B01 0..N | Foreign key | [L-E20 event_allocation](relation_catalog.md#l-e20) · event_id | Several category allocations may fund the same event concurrently. Every event allocation retains one category parent. |
| RE46 distributes expense | E23 1..1 ↔ E12 0..N | Foreign key | [L-E23 expense_distribution](relation_catalog.md#l-e23) · movement_id | A controlled expense can have multiple authorized shares totaling exactly its amount. Preserve the approved breakdown and recheck material changes. |
| RE47 draws on category | E23 1..1 ↔ E19 0..N | Foreign key | [L-E23 expense_distribution](relation_catalog.md#l-e23) · category_allocation_id | One category per share. Propagate the same amount to annual controls once. |
| RE48 draws on event | E23 0..1 ↔ E20 0..N | Foreign key | [L-E23 expense_distribution](relation_catalog.md#l-e23) · event_allocation_id | An event share must match the category parent. Category-only shares need no event. Check all affected limits. |
| RE49 reserves share | E22 1..1 ↔ E23 0..N | Foreign key | [L-E22 financial_commitment](relation_catalog.md#l-e22) · expense_distribution_id | Reserve the qualifying share on submission after clearance. Release on rejection or withdrawal and convert once at posting without overlapping spend. |
| RE50 revises plan | E21 0..1 ↔ E18 1..N | Foreign key | [L-E21 budget_revision](relation_catalog.md#l-e21) · annual_budget_id | Every plan starts with a limit edition. One scope only per revision. Keep superseded editions. |
| RE51 revises category | E21 0..1 ↔ E19 1..N | Foreign key | [L-E21 budget_revision](relation_catalog.md#l-e21) · category_allocation_id | Each allocation starts with a category limit. Do not count subsequent edits as additional amounts. |
| RE52 revises event | E21 0..1 ↔ E20 1..N | Foreign key | [L-E21 budget_revision](relation_catalog.md#l-e21) · event_allocation_id | Each event allocation starts with a limit. Earlier editions remain evidence, never simultaneous additive limits. |
| RE53 recorded by | E21 1..1 ↔ S01 0..N | Foreign key | [L-E21 budget_revision](relation_catalog.md#l-e21) · recorder_actor_id | Preserve authority and attribution of the edition. A revision cannot stand in for an overrun decision. |
| RE54 exceeds limit | E24 1..1 ↔ E21 0..N | Foreign key | [L-E24 overrun_request](relation_catalog.md#l-e24) · budget_revision_id | Tie the request to the exact applicable revision and excess. Re-evaluate changed terms. |
| RE55 covers expenditure | E24 1..1 ↔ E12 0..N | Foreign key | [L-E24 overrun_request](relation_catalog.md#l-e24) · financial_movement_id | Request concerns a specific planned or submitted expense. Independent checks may be needed for each exceeded scope. |
| RE56 requested by | E24 1..1 ↔ S01 0..N | Foreign key | [L-E24 overrun_request](relation_catalog.md#l-e24) · requester_actor_id | Preserve applicant identity for separation of duties. |
| RE57 receives exception | E24 0..1 ↔ E25 1..1 | Foreign key | [L-E25 overrun_decision](relation_catalog.md#l-e25) · overrun_request_id | A pending or refused request grants no excess. Only the covered amount and terms qualify. |
| RE58 approved actor | E25 1..1 ↔ S01 0..N | Foreign key | [L-E25 overrun_decision](relation_catalog.md#l-e25) · approver_actor_id | Only an independent president can permit excess. Separate this ruling from posting approval. |
| RE59 includes posting | E26 0..N ↔ E16 0..N | Association relation | [L-RE59 statement_posting](relation_catalog.md#l-re59) · financial_statement_id + ledger_posting_id | Select distinct official postings at cutoff by posting period, including corrections in their own periods. Keep economic dates separate and preserve issued scope. |
| RE60 rendered as | E26 0..N ↔ E27 1..1 | Foreign key | [L-E27 report_export](relation_catalog.md#l-e27) · financial_statement_id | Several exports may use the same as-of statement. Retain each authorized request outcome. |
| RE61 requested by | E27 1..1 ↔ S01 0..N | Foreign key | [L-E27 report_export](relation_catalog.md#l-e27) · requester_actor_id | Verify scope again before access even after a successful export. |
| RE62 delivers artifact | E27 0..1 ↔ D07 0..N | Foreign key | [L-E27 report_export](relation_catalog.md#l-e27) · artifact_asset_id | Generated files use private media policies. A pending, failed or streamed output may leave no retained asset. |
| RE63 summarized in | E26 0..N ↔ D05 0..N | Association relation | [L-RE63 statement_public_summary](relation_catalog.md#l-re63) · financial_statement_id + content_release_id | Optional aggregate release only if enabled and separately reviewed. Never expose evidence or raw private totals. Grouping provisional. |
| RE64 reconciles receipt | E28 1..1 ↔ E03 0..N | Foreign key | [L-E28 receipt_reconciliation](relation_catalog.md#l-e28) · payment_receipt_id | Scope the reviewed amount to this actual receipt, even with zero allocated portions. Repeated findings never create money. |
| RE65 reconciles portions | E28 0..N ↔ E04 0..N | Association relation | [L-RE65 reconciliation_allocation](relation_catalog.md#l-re65) · receipt_reconciliation_id + payment_allocation_id | Match the original receipt, debtor and correction chain. No portion is invented for a residual without a charge. |
| RE66 reconciled by | E28 1..1 ↔ S01 0..N | Foreign key | [L-E28 receipt_reconciliation](relation_catalog.md#l-e28) · reconciler_actor_id | Record the treasury reviewer and instructions. Require documented instructions before redistribution. |
| RE67 redistribution authorized by | E28 0..1 ↔ S01 0..N | Foreign key | [L-E28 receipt_reconciliation](relation_catalog.md#l-e28) · redistribution_authorizer_id | Material redistribution requires independent authorization before applying any change. No authority for unmatched payouts follows. |
| RE68 checked against | E23 1..N ↔ E21 0..N | Association relation | [L-RE68 distribution_budget_revision](relation_catalog.md#l-re68) · expense_distribution_id + budget_revision_id | Preserve each applicable annual, category and event revision for the approved distribution. Recheck changes before consumption. |
| RE69 authorizes portions | E10 0..N ↔ E09 0..N | Association relation | [L-RE69 refund_authorized_share](relation_catalog.md#l-re69) · refund_decision_id + reviewed_portion_id | Each positive decision authorizes specific examined shares in its own review. Refusals grant nothing. Revisions cannot duplicate prior authority. |
| RE70 records case action | E08 0..N ↔ S02 0..1 | Foreign key | [L-S02 audit_event](relation_catalog.md#l-s02) · refund_review_id | Preserve treasury reconciliation, evidence, pauses, review dates, resumptions and escalations. Identify the actor and affected case for each step. |
| RS01 attributes person | S01 0..1 ↔ A01 0..1 | Foreign key | [L-S01 historical_actor](relation_catalog.md#l-s01) · person_id | Where justified retain a protected minimal human link. Services have none. Detachment confers no login rights. Exact surviving fields require qualified confirmation. |
| RS02 records actor | S02 0..1 ↔ S01 0..N | Foreign key | [L-S02 audit_event](relation_catalog.md#l-s02) · historical_actor_id | Require attribution for known administrative and service actions. Unknown rejected attempts may lack an identified actor. |
| RS03 concerns account | S03 0..1 ↔ A02 0..N | Foreign key | [L-S03 privacy_request](relation_catalog.md#l-s03) · account_identity_id | Verify the requester and record the account while needed for deletion. Preserve justified case continuity after detachment. No restored access. |
| RS04 represents subject | S03 0..1 ↔ D08 0..N | Foreign key | [L-S03 privacy_request](relation_catalog.md#l-s03) · media_subject_id | Where a person requests photo removal, verify the subject or representation. No account required. |
| RS05 identifies media | S03 0..N ↔ D07 0..N | Association relation | [L-RS05 privacy_request_asset](relation_catalog.md#l-rs05) · privacy_request_id + media_asset_id | Removal requires media in scope once identified. A case may cover multiple uses. No deletion by mere reference. |
| RS06 resolved in parts | S03 0..N ↔ S04 0..1 | Foreign key | [L-S04 privacy_disposition](relation_catalog.md#l-s04) · privacy_request_id | Each request can require several scoped actions. A routine scheduled disposition may have no individual request. Require evidence per affected class before closing a request. |
| RS07 decided by | S04 1..1 ↔ S01 0..N | Foreign key | [L-S04 privacy_disposition](relation_catalog.md#l-s04) · decider_actor_id | Retain authorized disposition actor. Minimize direct identifiers. |
| RS08 preserves finance | S04 0..N ↔ E16 0..N | Association relation | [L-RS08 disposition_posting](relation_catalog.md#l-rs08) · privacy_disposition_id + ledger_posting_id | When necessary document the justified posting history retained for this disposition. Exact granularity provisional. |
| RS09 preserves mandate | S04 0..N ↔ A16 0..N | Association relation | [L-RS09 disposition_mandate](relation_catalog.md#l-rs09) · privacy_disposition_id + presidential_mandate_id | Where justified keep governance and term continuity after access ends. Exact granularity provisional. |
| RS10 preserves evidence | S04 0..N ↔ S02 0..N | Association relation | [L-RS10 disposition_audit](relation_catalog.md#l-rs10) · privacy_disposition_id + audit_event_id | Retain justified administrative and decision evidence only. Exact scope and exceptions require review. |
| RS11 applies schedule | S04 1..1 ↔ S06 0..N | Foreign key | [L-S04 privacy_disposition](relation_catalog.md#l-s04) · retention_policy_edition_id | The purpose, category, trigger and affected copies must match the justified policy edition. |
| RS12 defers disposition | S07 1..1 ↔ S04 0..N | Foreign key | [L-S07 retention_hold](relation_catalog.md#l-s07) · privacy_disposition_id | Only this justified scope is deferred. Reassess disposition on review or release of each applicable hold. |
| RS13 hold authorized by | S07 1..1 ↔ S01 0..N | Foreign key | [L-S07 retention_hold](relation_catalog.md#l-s07) · authorizer_actor_id | Require documented authority, grounds and a review condition for each exception. |

## All conceptual dictionary entries

Frozen occurrences preserve the value observed at the relevant event. Values marked derived use the historical inputs at the applicable instant. An association share is a separate fact with the composite key of its pair.

| Source | Attribute | Logical representation | Treatment |
| --- | --- | --- | --- |
| A01 | Person reference | person.person_id | Stored fact |
| A01 | Preferred name | person.preferred_name | Stored fact |
| A01 | Biography | person.biography | Stored fact |
| A01 | Profile contact | person.profile_contact | Stored fact |
| A02 | Account identity reference | account_identity.account_identity_id | Stored fact |
| A02 | Institutional email | account_identity.institutional_email | Stored fact |
| A02 | Mailbox confirmed at | account_identity.mailbox_confirmed_at | Stored fact |
| A02 | Access standing | account_identity.access_standing | Stored fact |
| A02 | Revoked at | account_identity.revoked_at | Stored fact |
| A03 | Student identity reference | student_identity.student_identity_id | Stored fact |
| A03 | Study year | student_identity.declared_study_level_id | Configured study-level reference. Preserve reviewed editions on submissions. |
| A03 | Verified student | student_identity → verified_student | Derived projection |
| A04 | Academic identifier assignment reference | academic_identifier_assignment.academic_identifier_assignment_id | Stored fact |
| A04 | Academic number | academic_identifier_assignment.academic_number | Stored fact |
| A04 | Valid from | academic_identifier_assignment.valid_from | Stored fact |
| A04 | Valid until | academic_identifier_assignment.valid_until | Stored fact |
| A04 | Verification evidence | academic_identifier_assignment.verification_evidence | Stored fact |
| A04 | Authorized at | academic_identifier_assignment.authorized_at | Stored fact |
| A04 | Comparison value | academic_identifier_assignment.comparison_value | Stored fact |
| A04 | Rule edition | academic_identifier_assignment.identifier_rule_edition_id | Stored fact |
| A05 | Verification request reference | verification_request.verification_request_id | Stored fact |
| A05 | Submitted at | verification_request.submitted_at | Stored fact |
| A05 | Evidence description | verification_request.evidence_description | Stored fact |
| A05 | Review progress | verification_request.review_progress | Stored fact |
| A05 | Verification purpose | verification_request.verification_purpose | Stored fact |
| A05 | Submitted identifier | verification_request.submitted_identifier | Stored fact |
| A05 | Policy edition | verification_request.review_policy_edition_id | Stored fact |
| A05 | Withdrawn at | verification_request.withdrawn_at | Stored fact |
| A06 | Verification decision reference | verification_decision.verification_decision_id | Stored fact |
| A06 | Finding | verification_decision.finding | Stored fact |
| A06 | Decided at | verification_decision.decided_at | Stored fact |
| A06 | Finding basis | verification_decision.finding_basis | Stored fact |
| A07 | Academic program reference | academic_program_edition.academic_program_edition_id | Stored fact |
| A07 | Program label | academic_program_edition.program_label | Stored fact |
| A07 | Effective from | academic_program_edition.effective_from | Stored fact |
| A07 | Retired on | academic_program_edition.retired_on | Stored fact |
| A07 | Program code | academic_program_edition.program_code | Stored fact |
| A08 | Academic year reference | academic_year.academic_year_id | Stored fact |
| A08 | Year designation | academic_year.year_designation | Stored fact |
| A08 | Starts on | academic_year.starts_on | Stored fact |
| A08 | Ends on | academic_year.ends_on | Stored fact |
| A08 | Applications open | academic_year.applications_open | Stored fact |
| A08 | Applications close | academic_year.applications_close | Stored fact |
| A08 | Late opening | academic_year.late_opening | Stored fact |
| A08 | Late closing | academic_year.late_closing | Stored fact |
| A08 | Late criteria | academic_year.late_criteria | Stored fact |
| A09 | Permanent LDC number | membership_identity.permanent_ldc_number | Alternate business key |
| A09 | First admitted at | membership_identity.first_admitted_at | Stored fact |
| A10 | Membership request reference | membership_request.membership_request_id | Stored fact |
| A10 | Request kind | membership_request.request_kind | Stored fact |
| A10 | Submitted at | membership_request.submitted_at | Stored fact |
| A10 | Academic statement | membership_request.academic_statement | Stored fact |
| A10 | Terms reviewed | membership_request.terms_reviewed | Stored fact |
| A10 | Terms accepted at | membership_request.terms_accepted_at | Stored fact |
| A10 | Review stage | membership_request.review_stage | Stored fact |
| A10 | Policy edition | membership_request.review_policy_edition_id | Stored fact |
| A10 | Late basis | membership_request.late_basis | Stored fact |
| A10 | Withdrawn at | membership_request.withdrawn_at | Stored fact |
| A11 | Membership decision reference | membership_decision.membership_decision_id | Stored fact |
| A11 | Outcome | membership_decision.outcome | Stored fact |
| A11 | Decision time | membership_decision.decision_time | Stored fact |
| A11 | Review reason | membership_decision.review_reason | Stored fact |
| A12 | Annual membership reference | annual_membership.annual_membership_id | Stored fact |
| A12 | Effective from | annual_membership.effective_from | Stored fact |
| A12 | Effective until | annual_membership.effective_until | Stored fact |
| A12 | Standing | annual_membership → standing | Derived projection |
| A13 | Role designation | role.role_designation | Stored fact |
| A13 | Role name | role.role_name | Stored fact |
| A13 | Responsibility | role.responsibility | Stored fact |
| A13 | Privileged | role.privileged | Stored fact |
| A14 | Permission designation | permission.permission_designation | Stored fact |
| A14 | Capability name | permission.capability_name | Stored fact |
| A14 | Permitted operation | permission.permitted_operation | Stored fact |
| A14 | Resource scope | permission.resource_scope | Stored fact |
| A15 | Role assignment reference | role_grant.role_grant_id | Stored fact |
| A15 | Starts at | role_grant.starts_at | Stored fact |
| A15 | Ends at | role_grant.ends_at | Stored fact |
| A15 | Granted at | role_grant.granted_at | Stored fact |
| A15 | Revocation reason | role_grant.revocation_reason | Stored fact |
| A15 | Effective now | role_grant → effective_now | Derived projection |
| A16 | Leadership mandate reference | presidential_mandate.presidential_mandate_id | Stored fact |
| A16 | Term start | presidential_mandate.term_start | Stored fact |
| A16 | Term end | presidential_mandate.term_end | Stored fact |
| A16 | Mandate standing | presidential_mandate.mandate_standing | Stored fact |
| A16 | Actual end | presidential_mandate.actual_end | Stored fact |
| A17 | Succession request reference | succession_request.succession_request_id | Stored fact |
| A17 | Proposed at | succession_request.proposed_at | Stored fact |
| A17 | Proposed start | succession_request.proposed_start | Stored fact |
| A17 | Proposed end | succession_request.proposed_end | Stored fact |
| A17 | Proposal outcome | succession_request.proposal_outcome | Stored fact |
| A17 | Offer expires | succession_request.offer_expires | Stored fact |
| A18 | Succession response reference | succession_response.succession_response_id | Stored fact |
| A18 | Response | succession_response.response | Stored fact |
| A18 | Responded at | succession_response.responded_at | Stored fact |
| A18 | Assurance finding | succession_response.assurance_finding | Stored fact |
| A19 | Club configuration edition reference | club_configuration_edition.club_configuration_edition_id | Stored fact |
| A19 | Club name | club_configuration_edition.club_name | Stored fact |
| A19 | Effective from | club_configuration_edition.effective_from | Stored fact |
| A19 | Effective until | club_configuration_edition.effective_until | Stored fact |
| A19 | Calendar policy | club_configuration_edition.calendar_policy | Stored fact |
| A20 | Calendar interval reference | calendar_interval.calendar_interval_id | Stored fact |
| A20 | Interval kind | calendar_interval.interval_kind | Stored fact |
| A20 | Label | calendar_interval.label | Stored fact |
| A20 | Start date | calendar_interval.start_date | Stored fact |
| A20 | End date | calendar_interval.end_date | Stored fact |
| A21 | Study level reference | study_level_edition.study_level_edition_id | Stored fact |
| A21 | Level code | study_level_edition.level_code | Stored fact |
| A21 | Level label | study_level_edition.level_label | Stored fact |
| A21 | Effective from | study_level_edition.effective_from | Stored fact |
| A21 | Retired on | study_level_edition.retired_on | Stored fact |
| B01 | Event reference | event.event_id | Stored fact |
| B01 | Publication standing | event.publication_standing | Stored fact |
| B01 | Published at | event.published_at | Stored fact |
| B01 | Cancelled at | event.cancelled_at | Stored fact |
| B01 | Cancellation reason | event.cancellation_reason | Stored fact |
| B01 | Registration availability | event → registration_availability | Derived projection |
| B01 | Cancellation terms applied | event.cancellation_terms_applied | Stored fact |
| B02 | Event category reference | event_category.event_category_id | Stored fact |
| B02 | Category label | event_category.category_label | Stored fact |
| B02 | Retired on | event_category.retired_on | Stored fact |
| B03 | Event translation reference | event_translation.event_translation_id | Stored fact |
| B03 | Title | event_translation.title | Stored fact |
| B03 | Description | event_translation.description | Stored fact |
| B03 | Presentation standing | event_translation.presentation_standing | Stored fact |
| B04 | Event schedule reference | event_schedule.event_schedule_id | Stored fact |
| B04 | Effective from | event_schedule.effective_from | Stored fact |
| B04 | Start | event_schedule.start | Stored fact |
| B04 | Finish | event_schedule.finish | Stored fact |
| B04 | Location | event_schedule.location | Stored fact |
| B04 | Registration opens | event_schedule.registration_opens | Stored fact |
| B04 | Registration closes | event_schedule.registration_closes | Stored fact |
| B04 | Cancellation cutoff | event_schedule.cancellation_cutoff | Stored fact |
| B04 | Payment deadline rule | event_schedule.payment_deadline_rule | Stored fact |
| B04 | Latest admissible payment | event_schedule.latest_admissible_payment | Stored fact |
| B04 | Promotion window | event_schedule.promotion_window | Stored fact |
| B05 | Itinerary item reference | itinerary_item.itinerary_item_id | Stored fact |
| B05 | Position | itinerary_item.position | Stored fact |
| B05 | Stage description | itinerary_item.stage_description | Stored fact |
| B05 | Meeting place | itinerary_item.meeting_place | Stored fact |
| B05 | Planned time | itinerary_item.planned_time | Stored fact |
| B06 | Admission policy reference | admission_policy.admission_policy_id | Stored fact |
| B06 | Effective from | admission_policy.effective_from | Stored fact |
| B06 | Eligibility | admission_policy.eligibility | Stored fact |
| B06 | Capacity mode | admission_policy.capacity_mode | Stored fact |
| B06 | Seat limit | admission_policy.seat_limit | Stored fact |
| B06 | Waiting enabled | admission_policy.waiting_enabled | Stored fact |
| B06 | Price | admission_policy.price | Stored fact |
| B06 | Certificate enabled | admission_policy.certificate_enabled | Stored fact |
| B06 | Remaining seats | admission_policy → remaining_seats | Derived projection |
| B06 | Cancellation terms | admission_policy.cancellation_terms | Stored fact |
| B06 | Reentry permitted | admission_policy.reentry_permitted | Stored fact |
| B07 | Event requirement reference | event_requirement.event_requirement_id | Stored fact |
| B07 | Instruction | event_requirement.instruction | Stored fact |
| B07 | Requirement kind | event_requirement.requirement_kind | Stored fact |
| B08 | Registration reference | event_registration.event_registration_id | Stored fact |
| B08 | Requested at | event_registration.requested_at | Stored fact |
| B08 | Registration standing | event_registration.registration_standing | Stored fact |
| B08 | Eligibility finding | event_registration.eligibility_finding | Stored fact |
| B08 | Confirmed at | event_registration.confirmed_at | Stored fact |
| B08 | Cancelled at | event_registration.cancelled_at | Stored fact |
| B08 | Cancellation basis | event_registration.cancellation_basis | Stored fact |
| B09 | Seat reservation reference | seat_reservation.seat_reservation_id | Stored fact |
| B09 | Allocated at | seat_reservation.allocated_at | Stored fact |
| B09 | Quoted amount | seat_reservation.quoted_amount | Stored fact |
| B09 | Payment due | seat_reservation.payment_due | Stored fact |
| B09 | Released at | seat_reservation.released_at | Stored fact |
| B09 | Release basis | seat_reservation.release_basis | Stored fact |
| B09 | Consumes capacity | seat_reservation → consumes_capacity | Derived projection |
| B10 | Waiting entry reference | waitlist_entry.waitlist_entry_id | Stored fact |
| B10 | Joined at | waitlist_entry.joined_at | Stored fact |
| B10 | Arrival order | waitlist_entry.arrival_order | Stored fact |
| B10 | Queue standing | waitlist_entry.queue_standing | Stored fact |
| B10 | Last eligibility finding | waitlist_entry.last_eligibility_finding | Stored fact |
| B10 | Promoted at | waitlist_entry.promoted_at | Stored fact |
| B11 | Ticket reference | ticket.ticket_id | Stored fact |
| B11 | Issued at | ticket.issued_at | Stored fact |
| B11 | Invalidated at | ticket.invalidated_at | Stored fact |
| B11 | Redeemed at | ticket.redeemed_at | Stored fact |
| B11 | Validity | ticket → validity | Derived projection |
| B12 | Attendance record reference | attendance_record.attendance_record_id | Stored fact |
| B12 | Observed at | attendance_record.observed_at | Stored fact |
| B12 | Method | attendance_record.method | Stored fact |
| B12 | Manual reason | attendance_record.manual_reason | Stored fact |
| B12 | Original finding | attendance_record.original_finding | Stored fact |
| B12 | Current attendance | attendance_record → current_attendance | Derived projection |
| B13 | Attendance correction reference | attendance_correction.attendance_correction_id | Stored fact |
| B13 | Recorded at | attendance_correction.recorded_at | Stored fact |
| B13 | Revised finding | attendance_correction.revised_finding | Stored fact |
| B13 | Reason | attendance_correction.reason | Stored fact |
| B14 | Event feedback reference | event_feedback.event_feedback_id | Stored fact |
| B14 | Submitted at | event_feedback.submitted_at | Stored fact |
| B14 | Rating | event_feedback.rating | Stored fact |
| B14 | Recommendation | event_feedback.recommendation | Stored fact |
| B14 | Comment | event_feedback.comment | Stored fact |
| B15 | Event certificate reference | event_certificate.event_certificate_id | Stored fact |
| B15 | Issued at | event_certificate.issued_at | Stored fact |
| B15 | Issue standing | event_certificate.issue_standing | Stored fact |
| B15 | Revoked at | event_certificate.revoked_at | Stored fact |
| B15 | Issue basis | event_certificate.issue_basis | Stored fact |
| B16 | Feedback eligibility use reference | feedback_eligibility_use.feedback_eligibility_use_id | Stored fact |
| B16 | Eligibility finding | feedback_eligibility_use.eligibility_finding | Stored fact |
| C01 | Announcement reference | announcement.announcement_id | Stored fact |
| C01 | Created at | announcement.created_at | Stored fact |
| C01 | Editorial title | announcement.editorial_title | Stored fact |
| C02 | Announcement edition reference | announcement_edition.announcement_edition_id | Stored fact |
| C02 | Release stage | announcement_edition.release_stage | Stored fact |
| C02 | Scheduled for | announcement_edition.scheduled_for | Stored fact |
| C02 | Published at | announcement_edition.published_at | Stored fact |
| C02 | Archived at | announcement_edition.archived_at | Stored fact |
| C02 | Pinned | announcement_edition.pinned | Stored fact |
| C03 | Announcement translation reference | announcement_translation.announcement_translation_id | Stored fact |
| C03 | Subject | announcement_translation.subject | Stored fact |
| C03 | Message | announcement_translation.message | Stored fact |
| C04 | Audience selection reference | audience_criterion.audience_criterion_id | Stored fact |
| C04 | Audience kind | audience_criterion.audience_kind | Stored fact |
| C05 | Recipient snapshot reference | recipient_snapshot.recipient_snapshot_id | Stored fact |
| C05 | Captured at | recipient_snapshot.captured_at | Stored fact |
| C05 | Selection basis | recipient_snapshot.selection_basis | Stored fact |
| C06 | Announcement reading reference | announcement_read.announcement_read_id | Stored fact |
| C06 | Read | announcement_read.read | Stored fact |
| C06 | Changed at | announcement_read.changed_at | Stored fact |
| C07 | Notification reference | notification.notification_id | Stored fact |
| C07 | Created at | notification.created_at | Stored fact |
| C07 | Outcome description | notification.outcome_description | Stored fact |
| C07 | Read | notification.read | Stored fact |
| C07 | Read changed at | notification.read_changed_at | Stored fact |
| C08 | Notification preference reference | notification_preference.notification_preference_id | Stored fact |
| C08 | Channel | notification_preference.channel | Stored fact |
| C08 | Optional delivery enabled | notification_preference.optional_delivery_enabled | Stored fact |
| C08 | Changed at | notification_preference.changed_at | Stored fact |
| C09 | Notification template reference | notification_template_edition.notification_template_edition_id | Stored fact |
| C09 | Purpose | notification_template_edition.purpose | Stored fact |
| C09 | Essential | notification_template_edition.essential | Stored fact |
| C09 | Effective from | notification_template_edition.effective_from | Stored fact |
| C09 | Wording guidance | notification_template_edition.wording_guidance | Stored fact |
| C10 | Notification delivery reference | notification_delivery.notification_delivery_id | Stored fact |
| C10 | Channel | notification_delivery.channel | Stored fact |
| C10 | Delivery outcome | notification_delivery.delivery_outcome | Stored fact |
| C10 | Submitted at | notification_delivery.submitted_at | Stored fact |
| C10 | Outcome time | notification_delivery.outcome_time | Stored fact |
| C11 | Reminder rule reference | reminder_rule.reminder_rule_id | Stored fact |
| C11 | Advance interval | reminder_rule.advance_interval | Stored fact |
| C11 | Enabled | reminder_rule.enabled | Stored fact |
| C12 | Scheduled reminder reference | reminder_occurrence.reminder_occurrence_id | Stored fact |
| C12 | Due at | reminder_occurrence → due_at | Derived projection |
| C12 | Reminder standing | reminder_occurrence.reminder_standing | Stored fact |
| C13 | Contact conversation reference | contact_conversation.contact_conversation_id | Stored fact |
| C13 | Opened at | contact_conversation.opened_at | Stored fact |
| C13 | Subject | contact_conversation.subject | Stored fact |
| C13 | Contact name | contact_conversation.contact_name | Stored fact |
| C13 | Reply address | contact_conversation.reply_address | Stored fact |
| C13 | Handling stage | contact_conversation.handling_stage | Stored fact |
| C13 | Consent indication | contact_conversation.consent_indication | Stored fact |
| C14 | Correspondence item reference | correspondence_item.correspondence_item_id | Stored fact |
| C14 | Direction | correspondence_item.direction | Stored fact |
| C14 | Message | correspondence_item.message | Stored fact |
| C14 | Recorded at | correspondence_item.recorded_at | Stored fact |
| C14 | Delivery finding | correspondence_item.delivery_finding | Stored fact |
| C14 | External correspondent | correspondence_item.external_correspondent | Stored fact |
| C14 | Message order | correspondence_item.message_order | Stored fact |
| C15 | Staff reading progress reference | staff_read_progress.staff_read_progress_id | Stored fact |
| C15 | Updated at | staff_read_progress.updated_at | Stored fact |
| C16 | Correspondence attempt reference | correspondence_attempt.correspondence_attempt_id | Stored fact |
| C16 | Attempt time | correspondence_attempt.attempt_time | Stored fact |
| C16 | Direction | correspondence_attempt.direction | Stored fact |
| C16 | Correlation evidence | correspondence_attempt.correlation_evidence | Stored fact |
| C16 | Outcome | correspondence_attempt.outcome | Stored fact |
| D01 | Content item reference | content_item.content_item_id | Stored fact |
| D01 | Content kind | content_item.content_kind | Stored fact |
| D01 | Created at | content_item.created_at | Stored fact |
| D01 | Section purpose | content_item.section_purpose | Stored fact |
| D02 | Content translation reference | content_locale.content_locale_id | Stored fact |
| D02 | First prepared at | content_locale.first_prepared_at | Stored fact |
| D03 | Content revision reference | content_revision.content_revision_id | Stored fact |
| D03 | Recorded at | content_revision.recorded_at | Stored fact |
| D03 | Change summary | content_revision.change_summary | Stored fact |
| D03 | Restoration note | content_revision.restoration_note | Stored fact |
| D04 | Localized version reference | content_revision.localized_version_id | Stored fact |
| D04 | Title | content_revision.title | Stored fact |
| D04 | Body | content_revision.body | Stored fact |
| D04 | Summary | content_revision.summary | Stored fact |
| D04 | Display caption | content_revision.display_caption | Stored fact |
| D05 | Content release reference | content_release.content_release_id | Stored fact |
| D05 | Stage | content_release.stage | Stored fact |
| D05 | Scheduled for | content_release.scheduled_for | Stored fact |
| D05 | Published at | content_release.published_at | Stored fact |
| D05 | Archived at | content_release.archived_at | Stored fact |
| D05 | Featured | content_release.featured | Stored fact |
| D05 | Visibility | content_release.visibility | Stored fact |
| D06 | Album placement reference | album_placement.album_placement_id | Stored fact |
| D06 | Display order | album_placement.display_order | Stored fact |
| D06 | Is cover | album_placement.is_cover | Stored fact |
| D06 | Caption | album_placement.caption | Stored fact |
| D07 | Media asset reference | media_asset.media_asset_id | Stored fact |
| D07 | Purpose | media_asset.purpose | Stored fact |
| D07 | Media kind | media_asset.media_kind | Stored fact |
| D07 | Measured size | media_asset.measured_size | Stored fact |
| D07 | Classification | media_asset.classification | Stored fact |
| D07 | Clearance | media_asset.clearance | Stored fact |
| D07 | Approval standing | media_asset.approval_standing | Stored fact |
| D07 | Submitted at | media_asset.submitted_at | Stored fact |
| D07 | Withdrawn at | media_asset.withdrawn_at | Stored fact |
| D07 | Soft deleted at | media_asset.soft_deleted_at | Stored fact |
| D07 | Purged at | media_asset.purged_at | Stored fact |
| D08 | Media subject reference | media_subject.media_subject_id | Stored fact |
| D08 | Protected designation | media_subject.protected_designation | Stored fact |
| D08 | Representation basis | media_subject.representation_basis | Stored fact |
| D09 | Depiction reference | depiction.depiction_id | Stored fact |
| D09 | Identified at | depiction.identified_at | Stored fact |
| D09 | Identification basis | depiction.identification_basis | Stored fact |
| D10 | Consent grant reference | consent_grant.consent_grant_id | Stored fact |
| D10 | Granted at | consent_grant.granted_at | Stored fact |
| D10 | Evidence description | consent_grant.evidence_description | Stored fact |
| D10 | Authorized purpose | consent_grant.authorized_purpose | Stored fact |
| D10 | Publication scope | consent_grant.publication_scope | Stored fact |
| D10 | Valid until | consent_grant.valid_until | Stored fact |
| D11 | Consent withdrawal reference | consent_withdrawal.consent_withdrawal_id | Stored fact |
| D11 | Withdrawn at | consent_withdrawal.withdrawn_at | Stored fact |
| D11 | Affected scope | consent_withdrawal.affected_scope | Stored fact |
| D11 | Evidence description | consent_withdrawal.evidence_description | Stored fact |
| D12 | Publication review reference | publication_review.publication_review_id | Stored fact |
| D12 | Opened at | publication_review.opened_at | Stored fact |
| D12 | Affected use | publication_review.affected_use | Stored fact |
| D12 | Disposition | publication_review.disposition | Stored fact |
| D12 | Action time | publication_review.action_time | Stored fact |
| D12 | Residual exposure | publication_review.residual_exposure | Stored fact |
| D13 | Partner reference | partner.partner_id | Stored fact |
| D13 | Recognized name | partner.recognized_name | Stored fact |
| D13 | Relationship description | partner.relationship_description | Stored fact |
| D13 | Partner standing | partner.partner_standing | Stored fact |
| D14 | Sponsorship reference | sponsorship.sponsorship_id | Stored fact |
| D14 | Contribution description | sponsorship.contribution_description | Stored fact |
| D14 | Starts on | sponsorship.starts_on | Stored fact |
| D14 | Ends on | sponsorship.ends_on | Stored fact |
| E01 | Financial obligation reference | financial_obligation.financial_obligation_id | Stored fact |
| E01 | Assessed amount | financial_obligation.assessed_amount | Stored fact |
| E01 | Assessed at | financial_obligation.assessed_at | Stored fact |
| E01 | Outstanding | financial_obligation → outstanding | Derived projection |
| E01 | Satisfied | financial_obligation → satisfied | Derived projection |
| E02 | Annual fee edition reference | annual_fee_edition.annual_fee_edition_id | Stored fact |
| E02 | Dues amount | annual_fee_edition.dues_amount | Stored fact |
| E02 | Effective from | annual_fee_edition.effective_from | Stored fact |
| E02 | Effective until | annual_fee_edition.effective_until | Stored fact |
| E03 | Receipt identity | payment_receipt.payment_receipt_id | Stored fact |
| E03 | Received amount | payment_receipt.received_amount | Stored fact |
| E03 | Received at | payment_receipt.received_at | Stored fact |
| E03 | Method | payment_receipt.method | Stored fact |
| E03 | Receipt reference | payment_receipt.receipt_reference | Stored fact |
| E03 | Recording time | payment_receipt.recording_time | Stored fact |
| E03 | Unallocated amount | payment_receipt → unallocated_amount | Derived projection |
| E03 | Available remainder | payment_receipt → available_remainder | Derived projection |
| E03 | Reserved for review | payment_receipt → reserved_for_review | Derived projection |
| E03 | Returned total | payment_receipt → returned_total | Derived projection |
| E04 | Payment allocation reference | payment_allocation.payment_allocation_id | Stored fact |
| E04 | Allocated amount | payment_allocation.allocated_amount | Stored fact |
| E04 | Assigned at | payment_allocation.assigned_at | Stored fact |
| E04 | Allocation standing | payment_allocation.allocation_standing | Stored fact |
| E04 | Correction reason | payment_allocation.correction_reason | Stored fact |
| E05 | Payment verification reference | payment_verification.payment_verification_id | Stored fact |
| E05 | Checked at | payment_verification.checked_at | Stored fact |
| E05 | Finding | payment_verification.finding | Stored fact |
| E05 | Evidence assessment | payment_verification.evidence_assessment | Stored fact |
| E05 | Discrepancy reason | payment_verification.discrepancy_reason | Stored fact |
| E06 | Waiver proposal reference | waiver_proposal.waiver_proposal_id | Stored fact |
| E06 | Proposed relief | waiver_proposal.proposed_relief | Stored fact |
| E06 | Justification | waiver_proposal.justification | Stored fact |
| E06 | Proposed at | waiver_proposal.proposed_at | Stored fact |
| E07 | Waiver decision reference | waiver_decision.waiver_decision_id | Stored fact |
| E07 | Decision | waiver_decision.decision | Stored fact |
| E07 | Decision time | waiver_decision.decision_time | Stored fact |
| E07 | Reason | waiver_decision.reason | Stored fact |
| E08 | Refund review reference | refund_review.refund_review_id | Stored fact |
| E08 | Opened at | refund_review.opened_at | Stored fact |
| E08 | Review basis | refund_review.review_basis | Stored fact |
| E08 | Review standing | refund_review.review_standing | Stored fact |
| E08 | Amount under review | refund_review.amount_under_review | Stored fact |
| E08 | Review due | refund_review.review_due | Stored fact |
| E08 | Decision due | refund_review.decision_due | Stored fact |
| E08 | Pause review date | refund_review.pause_review_date | Stored fact |
| E09 | Reviewed portion reference | refund_reviewed_portion.refund_reviewed_portion_id | Stored fact |
| E09 | Reviewed amount | refund_reviewed_portion.reviewed_amount | Stored fact |
| E09 | Review finding | refund_reviewed_portion.review_finding | Stored fact |
| E10 | Refund decision reference | refund_decision.refund_decision_id | Stored fact |
| E10 | Decided at | refund_decision.decided_at | Stored fact |
| E10 | Decision | refund_decision.decision | Stored fact |
| E10 | Authorized amount | refund_decision.authorized_amount | Stored fact |
| E10 | Reason | refund_decision.reason | Stored fact |
| E10 | Payout due | refund_decision.payout_due | Stored fact |
| E11 | Refund execution reference | refund_execution.refund_execution_id | Stored fact |
| E11 | Returned amount | refund_execution.returned_amount | Stored fact |
| E11 | Returned at | refund_execution.returned_at | Stored fact |
| E11 | Payout evidence | refund_execution.payout_evidence | Stored fact |
| E11 | Return method | refund_execution.return_method | Stored fact |
| E12 | Financial transaction reference | financial_movement.financial_movement_id | Stored fact |
| E12 | Direction | financial_movement.direction | Stored fact |
| E12 | Nature | financial_movement.nature | Stored fact |
| E12 | Amount | financial_movement.amount | Stored fact |
| E12 | Description | financial_movement.description | Stored fact |
| E12 | Effective date | financial_movement.effective_date | Stored fact |
| E12 | Review standing | financial_movement.review_standing | Stored fact |
| E13 | Financial category reference | financial_category.financial_category_id | Stored fact |
| E13 | Classification label | financial_category.classification_label | Stored fact |
| E13 | Income proof required | financial_category.income_proof_required | Stored fact |
| E13 | Active from | financial_category.active_from | Stored fact |
| E13 | Retired on | financial_category.retired_on | Stored fact |
| E14 | Supporting document reference | supporting_document.supporting_document_id | Stored fact |
| E14 | Evidence purpose | supporting_document.evidence_purpose | Stored fact |
| E14 | Attached at | supporting_document.attached_at | Stored fact |
| E14 | Evidence standing | supporting_document.evidence_standing | Stored fact |
| E15 | Posting decision reference | posting_decision.posting_decision_id | Stored fact |
| E15 | Decision | posting_decision.decision | Stored fact |
| E15 | Decided at | posting_decision.decided_at | Stored fact |
| E15 | Basis | posting_decision.basis | Stored fact |
| E15 | Discrepancy disposition | posting_decision.discrepancy_disposition | Stored fact |
| E16 | Ledger posting reference | ledger_posting.ledger_posting_id | Stored fact |
| E16 | Posted at | ledger_posting.posted_at | Stored fact |
| E16 | Accounting date | ledger_posting.accounting_date | Stored fact |
| E17 | Financial correction reference | financial_correction.financial_correction_id | Stored fact |
| E17 | Opened at | financial_correction.opened_at | Stored fact |
| E17 | Reason | financial_correction.reason | Stored fact |
| E17 | Correction stage | financial_correction.correction_stage | Stored fact |
| E18 | Annual budget reference | annual_budget.annual_budget_id | Stored fact |
| E18 | Period designation | annual_budget.period_designation | Stored fact |
| E18 | Period start | annual_budget.period_start | Stored fact |
| E18 | Period end | annual_budget.period_end | Stored fact |
| E18 | Plan standing | annual_budget.plan_standing | Stored fact |
| E19 | Category allocation reference | category_allocation.category_allocation_id | Stored fact |
| E19 | Allocation purpose | category_allocation.allocation_purpose | Stored fact |
| E19 | Undistributed | category_allocation → undistributed | Derived projection |
| E20 | Event allocation reference | event_allocation.event_allocation_id | Stored fact |
| E20 | Purpose | event_allocation.purpose | Stored fact |
| E21 | Budget revision reference | budget_revision.budget_revision_id | Stored fact |
| E21 | Allocated limit | budget_revision.allocated_limit | Stored fact |
| E21 | Effective at | budget_revision.effective_at | Stored fact |
| E21 | Reason | budget_revision.reason | Stored fact |
| E21 | Committed | budget_revision → committed | Derived projection |
| E21 | Posted spend | budget_revision → posted_spend | Derived projection |
| E21 | Available | budget_revision → available | Derived projection |
| E22 | Financial commitment reference | financial_commitment.financial_commitment_id | Stored fact |
| E22 | Committed amount | financial_commitment.committed_amount | Stored fact |
| E22 | Reserved at | financial_commitment.reserved_at | Stored fact |
| E22 | Released at | financial_commitment.released_at | Stored fact |
| E22 | Disposition | financial_commitment.disposition | Stored fact |
| E23 | Expense distribution reference | expense_distribution.expense_distribution_id | Stored fact |
| E23 | Applied amount | expense_distribution.applied_amount | Stored fact |
| E23 | Attributed at | expense_distribution.attributed_at | Stored fact |
| E23 | Distribution basis | expense_distribution.distribution_basis | Stored fact |
| E24 | Overrun request reference | overrun_request.overrun_request_id | Stored fact |
| E24 | Requested excess | overrun_request.requested_excess | Stored fact |
| E24 | Submitted at | overrun_request.submitted_at | Stored fact |
| E24 | Justification | overrun_request.justification | Stored fact |
| E25 | Overrun decision reference | overrun_decision.overrun_decision_id | Stored fact |
| E25 | Finding | overrun_decision.finding | Stored fact |
| E25 | Decided at | overrun_decision.decided_at | Stored fact |
| E25 | Decision basis | overrun_decision.decision_basis | Stored fact |
| E26 | Financial report reference | financial_statement.financial_statement_id | Stored fact |
| E26 | Period kind | financial_statement.period_kind | Stored fact |
| E26 | From date | financial_statement.from_date | Stored fact |
| E26 | Through date | financial_statement.through_date | Stored fact |
| E26 | As of | financial_statement.as_of | Stored fact |
| E26 | Report scope | financial_statement.report_scope | Stored fact |
| E26 | Official net | financial_statement → official_net | Derived projection |
| E27 | Report export reference | report_export.report_export_id | Stored fact |
| E27 | Requested at | report_export.requested_at | Stored fact |
| E27 | Format | report_export.format | Stored fact |
| E27 | Outcome | report_export.outcome | Stored fact |
| E27 | Produced at | report_export.produced_at | Stored fact |
| E28 | Receipt reconciliation reference | receipt_reconciliation.receipt_reconciliation_id | Stored fact |
| E28 | Reviewed amount | receipt_reconciliation.reviewed_amount | Stored fact |
| E28 | Fund status | receipt_reconciliation.fund_status | Stored fact |
| E28 | Reviewed at | receipt_reconciliation.reviewed_at | Stored fact |
| E28 | Instructions | receipt_reconciliation.instructions | Stored fact |
| E28 | Authorization evidence | receipt_reconciliation.authorization_evidence | Stored fact |
| RA35 | Translated program label | program_edition_label.translated_program_label | Stored on the association pair |
| RE25 | Returned share | refund_execution_share.returned_share | Stored on the association pair |
| RE69 | Authorized share | refund_authorized_share.authorized_share | Stored on the association pair |
| S01 | Historical actor reference | historical_actor.historical_actor_id | Stored fact |
| S01 | Actor kind | historical_actor.actor_kind | Stored fact |
| S01 | Authority description | historical_actor.authority_description | Stored fact |
| S02 | Audit event reference | audit_event.audit_event_id | Stored fact |
| S02 | Occurred at | audit_event.occurred_at | Stored fact |
| S02 | Action | audit_event.action | Stored fact |
| S02 | Result | audit_event.result | Stored fact |
| S02 | Reason | audit_event.reason | Stored fact |
| S02 | Subject description | audit_event.subject_description | Stored fact |
| S02 | Authority exercised | audit_event.authority_exercised | Stored fact |
| S03 | Privacy request reference | privacy_request.privacy_request_id | Stored fact |
| S03 | Request kind | privacy_request.request_kind | Stored fact |
| S03 | Received at | privacy_request.received_at | Stored fact |
| S03 | Requested scope | privacy_request.requested_scope | Stored fact |
| S03 | Authority evidence | privacy_request.authority_evidence | Stored fact |
| S03 | Case standing | privacy_request.case_standing | Stored fact |
| S03 | Closed at | privacy_request.closed_at | Stored fact |
| S04 | Privacy disposition reference | privacy_disposition.privacy_disposition_id | Stored fact |
| S04 | Information class | privacy_disposition.information_class | Stored fact |
| S04 | Decision basis | privacy_disposition.decision_basis | Stored fact |
| S04 | Action | privacy_disposition.action | Stored fact |
| S04 | Decided at | privacy_disposition.decided_at | Stored fact |
| S04 | Applied at | privacy_disposition.applied_at | Stored fact |
| S04 | Review due | privacy_disposition.review_due | Stored fact |
| S04 | Affected scope | privacy_disposition.affected_scope | Stored fact |
| S04 | Trigger time | privacy_disposition.trigger_time | Stored fact |
| S04 | Completion evidence | privacy_disposition.completion_evidence | Stored fact |
| S05 | Language designation | LanguageCode | Controlled value domain |
| S05 | Direction | language_direction | Derived projection |
| S06 | Retention policy edition reference | retention_policy_edition.retention_policy_edition_id | Stored fact |
| S06 | Policy version | retention_policy_edition.policy_version | Stored fact |
| S06 | Purpose | retention_policy_edition.purpose | Stored fact |
| S06 | Information class | retention_policy_edition.information_class | Stored fact |
| S06 | Trigger | retention_policy_edition.trigger | Stored fact |
| S06 | Duration or end condition | retention_policy_edition.duration_or_end_condition | Stored fact |
| S06 | Authority evidence | retention_policy_edition.authority_evidence | Stored fact |
| S06 | Disposition rule | retention_policy_edition.disposition_rule | Stored fact |
| S07 | Retention hold reference | retention_hold.retention_hold_id | Stored fact |
| S07 | Grounds | retention_hold.grounds | Stored fact |
| S07 | Effective from | retention_hold.effective_from | Stored fact |
| S07 | Review due | retention_hold.review_due | Stored fact |
| S07 | Released at | retention_hold.released_at | Stored fact |
