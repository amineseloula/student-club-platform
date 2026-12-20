# LDC decision register

Task 002 · Requirements baseline for one Leisure & Discovery Club at ESTIN · 15 December 2026

**Authority.** D001–D008 preserve the eight validated decisions in Task 002. D009 and D010 index additional instructions in the same brief. They replace conflicting assumptions in the [Task 001 audit](../../reports/001_frontend_audit_and_backend_requirements.md), demos and older technical plan. They describe the target. No implementation or resource change follows from the existence of this register.

**Reading this history after Task 002B.** The original rows remain verbatim. D011–D012 now settle academic identifier history and independent verification. In particular, the original D005 note about open sequencing has been superseded by D013–D019. D020–D021 clarify individual consent and account deletion. The approved resolutions follow the original table.

| Key | Area | Validated direction | Implications and qualifications |
| --- | --- | --- | --- |
| D001 | Consolidation | The supported frontend is `frontend/`. Keep both other clients intact, select useful designs, features and workflows and require explicit review of any loss. Leave Express untouched here and replace it with FastAPI later. | Carry over behavior only after parity and security review. A backup tag is recommended before changes. |
| D002 | Student and permissions | Only ESTIN students with confirmed `@estin.dz` email and unique student identity can qualify. Authorized board members verify student identity and approve applications. Separate account, verification, annual membership and multiple concurrent permissions through roles. Rejection alone leaves the account intact. | Use event-specific eligibility. Confirm the distinction between mailbox verification and institutional identity at admission. |
| D003 | Annual governance | One club, successive leadership mandates, explicit annual requests and board-approved renewals, permanent unique club number. Preserve applications and renewal history. Configure annual fees. Unpaid alone never ends membership. Specific activities may require satisfied dues. | Date every role grant. President grants and revokes management roles. Configure mandate boundaries. Require controlled succession to an eligible accepting member with MFA, no overlapping active presidencies and auditable history. |
| D004 | Events | Individual enrollment only. Event chooses verified ESTIN students, active members or active members with required dues satisfied. Capacity finite or unlimited. Optional automatic eligible FIFO queue. Cancellation before a configured cutoff. Free or manually paid, verified reservations with configurable payment deadlines and automatic release of expired unpaid holds. | President and authorized board may publish. Unique QR and manual attendance fallback. Optional feedback and event-enabled certificates for confirmed attendees only. Keep the eight state dimensions distinct. |
| D005 | Finance | DZD only, exact decimals, cash, bank transfer and other manually recorded methods. Treasurer operates, president oversees and validates, never self-approve even with several roles. Expense proof mandatory, income proof configurable. Annual category and event allocations, explicit presidential authorization of overruns. | Immutable validated movements. Preserve approval, reversal and correction chains. Partial payments, authorized waivers, refunds, dashboards, monthly and annual reports, PDF and Excel. Staff-only details, public summary optional. Ledger is proposed, sequencing is open. |
| D006 | Communications | In-app and email. Announcements can be drafts, scheduled, published or archived. President and authorized communication staff publish for public, verified students, active members, selected roles or event participants. Snapshot recipients at publication and recheck restricted reads. Protect images and PDFs. | Optional opt-out, essential account and registration messages protected. Configurable reminders default 24 h and 1 h before start. Preserve history and per-user read state. Public contact, staff inbox and tracked replies. Persistent retries and deduplication. Provider and worker host open. |
| D007 | CMS and media | Structured sections, articles/news, featured/related items, mission, objectives, FAQs, contact, galleries, leadership from mandates and grants, partners and sponsors with optional finance links. President and authorized editors publish. Draft, scheduled, published, archived, revision history and non-destructive restore. | English default, French and Arabic with RTL. Single-language publication allowed, prefer English fallback. Public or restricted albums may link events. Consent and removal requests. Shared media, PostgreSQL metadata and Storage bytes, public/restricted/private separation, controlled cleanup after soft deletion. |
| D008 | Security and privacy | Supabase Auth email/password, verification and sessions, privileged MFA and critical reauthentication/step-up. Ordinary member MFA optional. FastAPI checks JWT and permissions. Least privilege, PostgreSQL RLS, audit, privacy by default, account deletion requests, anonymization and required history. | Validate type, size and content, quarantine and scan. Separate local, staging and production. Configurable category retention, automated DB backups, Storage backup plan, tested recovery and automated authorization, RLS, cross-user and validation tests. |
| D009 | Shared constraints | Task 002 final decisions and sections 5–8 specify one React client, a FastAPI modular monolith with five business modules, Supabase, shared services, persistent worker and transactional email. Local schedules and display use `Africa/Algiers`. Persist timezone-aware instants in UTC. | D009 is a local trace key for these explicit instructions. `/api/v1`, PostgreSQL outbox design and individual library selections are recommendations. |
| D010 | Delivery and exclusions | Task 002 sections 13, 16 and 17 fix V1 exclusions, the sequence through Task 012 and the prerequisite of tested shared foundations before parallel work. | D010 is a local trace key. The five-person distribution is provisional and must be reassessed. |

## Task 002B — Owner clarification round “Decision 009”

**Approved by the project owner in the Task 002B brief, section 5. Recorded 15 December 2026.** The round name is external to the numbering scheme. D009 and D010 retain their Task 002 meanings. The table above preserves the original record, including matters open at that time. D011–D021 govern those points, further refined below by D022–D039. See the [original question history](open_questions.md) and [acceptance scenarios](../requirements/traceability_matrix.md).

| Register ID | Resolved question | Topic | Approved policy | Consequences and remaining scope |
| --- | --- | --- | --- | --- |
| D011 | Q03 | Academic identifier history | Keep a stable person and account identity, independent permanent LDC number and dated ESTIN identifier assignments. Require verified, authorized changes with evidence, actor and retained periods. Prevent simultaneous assignment of one identifier to different people. Permit legitimate verified non-overlapping reuse without assuming it occurs. | A protects history and keeps membership links stable. Q01 and Q10 cover matching and verification details. |
| D012 | Q09 | Independent student verification | A confirmed institutional account holder can request authorized board identity review without applying for membership. Record verification history separately. A verified nonmember may register for all-student events. Active membership still requires board approval. | A supplies verification and annual standing independently. B enforces the selected event gate, including relevant dues where required. |
| D013 | Q11 | Fee waivers | Treasurer proposes a partial or full annual or event waiver with amount and justification. An independent president approves or rejects. Retain both actors, timestamps and history. Only approved relief reduces debt. It creates no cash. | E enforces separation across roles. No self-approval or substitute grant. Q16 covers absence or conflict. |
| D014 | Q12 | Verification and financial posting | Treasurer verifies amount, method, evidence and allocations. President separately decides posting. Preserve independent histories. Only approved, posted effects enter the official ledger, once. Keep pending and rejected items distinct. | E flags rejection after verification for controlled review with evidence intact. No automatic loss of entitlement, attendance change or refund. Q49 covers procedure. |
| D015 | Q13 | Paid event confirmation | B confirms when verified allocations plus approved waivers fully cover E’s obligation and the reservation is valid, timely, eligible and within capacity. No posting approval is needed. Partial or unverified payment and pending relief cannot trigger confirmation. | Only one confirmation and valid ticket. Late money cannot revive expired or cancelled reservations. |
| D016 | Q14 | Annual dues | Apply verified allocated payments and approved waivers to the relevant annual obligation. Partial coverage reduces the balance. Full coverage satisfies dues independently of posting approval. Pending or rejected relief and unverified receipts do not count. | A preserves approved membership even if unpaid. Satisfaction cannot grant membership. B checks the appropriate annual result. |
| D017 | Q15 | Expiry and refund review | At expiry without full satisfaction, release capacity once and coordinate eligible FIFO promotion. Retain receipts, verification and allocations. For money already received, open one review linked to the reservation and affected allocations for that amount. | B and E coordinate with confirmation. Review neither authorizes nor executes a refund. Retain each stage and prevent duplicate returns. Q19 and Q52 cover remaining boundaries. |
| D018 | Q17 | Nested budgets | Category allocations subdivide the approved annual plan. Event allocations subdivide their corresponding categories. Track revisions, linked expenses, allocated, committed, posted and available amounts without adding child limits to parents. | E checks each applicable limit. Overrun needs explicit independent presidential authorization. Q51 leaves multi-category treatment open. |
| D019 | Q45 | Same-student allocations | One actual receipt may cover several obligations of one student. One obligation may receive multiple installments. Preserve allocated amounts and authorized correction history. Total allocations cannot exceed the receipt. Reject cross-student allocation. | E links refunds to original allocations and counts each income effect once. Unallocated balances, overpayments and reversal mechanics remain Q50. |
| D020 | Q30 | Individual photo consent | Preserve evidence, scope and grant and withdrawal dates per identifiable or appropriately represented subject. A photo may concern several people and one grant may cover several assets or a defined publication scope. Album consent alone is insufficient. | D reviews every affected publication after withdrawal. Remove or apply authorized privacy treatment. Preserve other subjects’ records and account for copies, caches and issued URLs. |
| D021 | Q32 | Account deletion and continuity | Revoke access and anonymize or detach personal data, including profile and media as appropriate. Keep only necessary, legally justified financial, governance, mandate, approval and audit history with consistent references and minimal identifiers. | A coordinates D, E and shared privacy services. No indefinite retention assumption or compliance finding. Q31, Q33 and Q47 require further review. |

## Task 003C — Owner-approved logical directions

**Accepted by the project owner on 15 December 2026** in the Task 003C brief, section 3, following the [Task 003B review](../../reports/003B_logical_modeling_decisions.md). The explicit choices below control over earlier recommendations, including detached feedback, cancellation terms and scheduled versions. D001–D021 retain their scope. The statements below record the owner’s instructions. No institutional, provider, accounting or legal evidence has been supplied by this acceptance.

The [question register](open_questions.md) distinguishes design approval from closure. The [confirmation register](outstanding_confirmations.md) identifies responsible reviewers, evidence and latest safe gates. A blocked or pending label qualifies only the identified remainder. The approved direction applies now.

### D022 · Q01 — Student identifier format and normalization

**Owner approved** · External confirmation required · FR-ID-001 FR-ID-003 FR-ID-009

**Rationale** — Matching the wrong holder could transfer rights across academic periods.

- Store student identifiers as text.
- Preserve leading zeros and submitted values.
- Support configurable, institution-approved validation and normalization.
- Preserve historical identifier assignments and their effective periods.
- Prevent overlapping assignments of equivalent identifiers to different people.
- Route ambiguous matches to authorized review.
- Support documented legacy formats when necessary.
- Do not invent the official ESTIN identifier format or equivalence rules.

### D023 · Q02 — Academic programs and study years

**Owner approved** · External confirmation required · FR-ID-003 FR-GOV-001 FR-GOV-002

**Rationale** — A later program change must leave a reviewed submission intelligible.

- Maintain configurable academic programs and study levels.
- Support effective-dated program codes and translated labels.
- Preserve the program and study level examined during each verification or application.
- Support program changes and retirement without corrupting historical records.
- Do not hardcode academic categories from frontend mock data.
- Keep the official ESTIN vocabulary pending institutional confirmation.

### D024 · Q10 — Verification, terms and repeat attempts

**Owner approved** · External confirmation required · FR-ID-003 FR-ID-009 FR-GOV-001 FR-GOV-002 FR-GOV-003

**Rationale** — Concurrent attempts and later edits must not create two authoritative outcomes.

- Allow independent student verification without requiring membership.
- Allow one pending request per person and verification purpose.
- For membership applications and renewals, include the target academic year in the pending-request scope.
- Preserve submitted evidence, reviewer, decision, reason, applicable policy version and timestamps.
- Record acceptance of applicable membership terms.
- Allow corrected resubmissions following rejection or withdrawal, subject to applicable windows.
- Do not impose an arbitrary lifetime application limit.
- Prevent duplicate approved annual memberships.
- Keep exact institutional evidence requirements configurable and pending confirmation.

### D025 · Q07 — Membership renewal and gaps

**Owner approved** · Parameter pending · FR-GOV-001 FR-GOV-002 FR-GOV-003 FR-GOV-004 FR-GOV-005

**Rationale** — Eligibility after a gap depends on the correct year and affirmative decision.

- Configure regular and late application windows for each academic year.
- Allow former members to return after a membership gap.
- Require fresh board approval for renewal.
- Preserve the permanent club membership identifier.
- Use inclusive opening and exclusive closing boundaries.
- Allow timely pending applications to be decided after the application window closes, within the applicable academic year.
- Activate membership at the later of approval time and academic-year start.
- Never extend membership automatically.
- Pending applications do not confer active membership rights.
- Keep actual dates and late-application criteria configurable.

### D026 · Q46 — Presidential eligibility and mandate boundaries

**Owner approved** · External confirmation required · FR-GOV-005 FR-GOV-008 FR-GOV-009 FR-SHR-004

**Rationale** — A nomination can outlive the candidate’s eligibility.

- Require verified student identity and active membership at nomination, acceptance and installation.
- Bind acceptance to the exact successor and proposed mandate dates.
- Revalidate eligibility and required MFA assurance at installation.
- Prevent overlapping effective presidential mandates.
- Invalidate stale or no-longer-eligible succession proposals.
- Suspend privileged presidential operations when eligibility is lost, pending an authorized decision.
- Unpaid membership dues alone do not invalidate membership.
- Preserve historical mandates and eligibility evidence.
- Keep additional charter qualifications and mid-term adjudication authority pending confirmation.

### D027 · Q05 — Failed succession and vacancy

**Owner approved** · External confirmation required · FR-GOV-008 FR-GOV-009 FR-ID-005 FR-SHR-007

**Rationale** — Silence and loss of access cannot justify a transfer of office.

- Close declined, expired or failed succession requests with the appropriate evidence.
- Never fabricate acceptance or successful installation.
- Preserve the incumbent's mandate until its configured end unless formally terminated.
- Support controlled account recovery.
- Never automatically promote another board member.
- Block presidential operations during a vacancy until an authorized recovery procedure is completed.
- Never silently extend a mandate or bypass succession acceptance and MFA.
- Preserve recovery and failure audit evidence.
- Keep emergency recovery authority pending explicit club and institutional confirmation.

### D028 · Q18 — Cancellation and refunds

**Owner approved** · Parameter pending · FR-EVT-006 FR-EVT-009 FR-FIN-011 FR-COM-007

**Rationale** — One cancellation may affect many seats but only the affected money.

- Allow whole-event cancellation by the president or an explicitly authorized event operator.
- Preserve cancellation actor, reason, timestamp and applicable terms.
- Stop registration, waiting-list promotion and relevant reminders for cancelled events.
- Invalidate affected tickets.
- For club-initiated cancellation, review the full remaining event payment for refund by default.
- For permitted participant cancellation, determine the refundable amount according to published terms.
- Allow deductions only under approved and documented terms.
- Deny ordinary participant self-service cancellation at or after the cutoff.
- Do not refund waived amounts as cash.
- Keep cancellation, refund review, authorization, execution and accounting posting separate.
- Preserve unrelated obligations covered by mixed receipts.
- Keep exact deductions and exceptional cancellation terms pending approval.

### D029 · Q19 — Waiting-list order and payment deadlines

**Owner approved** · Fully resolved · FR-EVT-004 FR-EVT-005 FR-EVT-007 FR-EVT-008 FR-FIN-018

**Rationale** — A single place cannot both expire and confirm or bypass a qualified waiter.

- Apply FIFO among eligible waiting students.
- Preserve a durable arrival order and deterministic tie-breaking.
- Give promoted students a configurable payment window capped by the final admissible event deadline.
- Require full verified payment coverage or approved waivers strictly before the deadline.
- If completion occurs exactly at the deadline, expire the reservation.
- Recheck eligibility before promotion and confirmation.
- Skip temporarily ineligible students while preserving their queue position if they remain queued.
- Permit withdrawn or expired students to rejoin at the tail when registration remains open and reentry is permitted.
- Prevent duplicate live claims and duplicate seat allocation.
- Stop paid promotion when no valid payment interval remains.
- Create exactly one mandatory expiry review when received money requires reconciliation.
- Preserve late and unverified payment evidence.

### D030 · Q21 — Certificates and feedback

**Owner approved** · Logical constraint blocked · FR-EVT-011 FR-EVT-012 FR-EVT-013

**Rationale** — Feedback eligibility must be enforceable without disclosing who wrote a response.

- Preserve certificate issuance, revocation and replacement history.
- Allow at most one effective certificate per qualifying attendance.
- Suspend certificate access during an applicable attendance dispute.
- Revoke certificates when loss of eligibility is confirmed.
- Allow replacement after authorized revalidation.
- Generate certificate PDFs on demand where reproducibility and retention requirements permit.
- Allow one optional feedback submission per qualifying attendance.
- Prefer anonymous feedback with separately tracked, single-use eligibility.
- Do not expose feedback author identity to ordinary staff.
- Do not claim true anonymity without assessing free text, timing, identifiers and other correlation risks.
- Keep feedback editing rules and justified retention details pending confirmation.
- Never require feedback to obtain a certificate.

### D031 · Q22 — Announcement audiences

**Owner approved** · Fully resolved · FR-COM-001 FR-COM-002 FR-COM-003 FR-COM-006

**Rationale** — A release snapshot can outlive the audience rights that justified it.

- Combine selected audience criteria using union semantics.
- Deduplicate recipients.
- Freeze the recipient snapshot at actual publication.
- Preserve all matching audience criteria for each selected recipient.
- Represent public visibility separately without enumerating anonymous visitors.
- Include confirmed event participants only for participant-targeted announcements.
- Exclude waiting, cancelled and temporary reservation states.
- Require original recipient inclusion and current qualification for an original matching criterion when accessing restricted announcements.
- Permit requalification when the original eligibility condition becomes valid again.
- Do not automatically grant historical restricted access to new members.
- Publish a new edition when targeting new audiences.
- Allow public content with targeted notifications only when all public wording and assets are cleared for public access.
- Keep audience selection, notification delivery and read state distinct.

### D032 · Q42 — Translations, revisions and album access

**Owner approved** · Fully resolved · FR-CMS-001 FR-CMS-002 FR-CMS-003 FR-CMS-007 FR-COM-001

**Rationale** — Independent translations can change after scheduling.

- Use English as the default website language.
- Support English, French and Arabic.
- Apply RTL according to the displayed language.
- Apply this fallback order.
  1. Requested language.
  2. English.
  3. French.
  4. Arabic.
- Skip duplicate and unavailable released variants.
- Record one locale change per CMS revision.
- Pin the exact approved localized versions selected for publication.
- Keep unpublished edits separate from approved scheduled releases.
- Require renewed scheduling approval when replacing a scheduled selection.
- Invalidate obsolete scheduled work.
- Recheck publishing authority and asset clearance at release.
- Require explicit current authorization for restricted albums.
- Preserve individual photograph consent requirements independently of album or event access.
- Preserve revision restoration provenance.

### D033 · Q44 — Staff inbox and correspondence

**Owner approved** · Deferred to Q24 · FR-COM-008 FR-COM-009

**Rationale** — Shared handling cannot establish personal reading or reliable reply history.

- Maintain shared conversation handling status.
- Maintain individual authorized staff reading progress.
- Use stable conversation identifiers.
- Preserve ordered inbound and outbound correspondence.
- Record reply attempts, failures and retry outcomes.
- Match incoming replies using trusted conversation references and provider evidence.
- Route ambiguous matches to authorized manual review.
- Never merge conversations based only on subject text.
- Prevent cross-conversation reader-position references.
- Keep contact correspondence separate from announcements and personal notifications.
- Keep provider-specific correlation capabilities pending implementation verification.

### D034 · Q31 — Data retention

**Owner approved** · Logical constraint blocked · FR-ID-008 FR-CMS-008 FR-CMS-009 FR-SHR-007 FR-SHR-010

**Rationale** — A blanket retention policy would obscure purpose, holds and derivative copies.

- Support configurable retention policies by purpose and data category.
- Represent policy version, trigger, duration or end condition, authorized holds, review dates and disposition.
- Support distinct treatment of identity evidence, membership records, financial records, audit events, communications, media, exports and backups.
- Preserve evidence of authorized disposition.
- Support exceptional holds only with justified authority and review conditions.
- Account for original assets, derivatives, published references and restored copies.
- Do not invent retention durations or legal bases.
- Do not treat prototype privacy statements as authoritative.
- Keep qualified legal and ESTIN confirmation explicitly outstanding.
- Do not claim legal compliance.

### D035 · Q33 — Account deletion and historical attribution

**Owner approved** · Logical constraint blocked · FR-ID-008 FR-ID-009 FR-CMS-008 FR-SHR-004 FR-SHR-007 FR-SHR-010

**Rationale** — Account removal must preserve accountability without leaving unnecessary identifying links.

- Verify the authority of the deletion requester.
- Revoke account access when required by the approved deletion procedure.
- Classify affected data by purpose, dependency and justified retention requirement.
- Remove unnecessary personal information.
- Anonymize or detach eligible historical relationships.
- Preserve only justified and protected historical attribution.
- Maintain separation between historical actors and live account permissions.
- Preserve necessary financial, governance and audit evidence.
- Prevent reassignment of historical rights when a student identifier is reused.
- Coordinate disposition across Auth, database records, storage, derivatives, messages and exports.
- Prevent restored backups from reactivating revoked access.
- Treat recoverable identity links as protected personal information.
- Keep exact surviving fields, anonymization methods and retention obligations pending qualified confirmation.

### D036 · Q41 — Monetary precision, reporting and commitments

**Owner approved** · Logical constraint blocked · FR-FIN-003 FR-FIN-004 FR-FIN-009 FR-FIN-012 FR-FIN-013 FR-FIN-014 FR-FIN-015 FR-FIN-017 FR-SHR-006

**Rationale** — Rounded shares and posting boundaries must still produce one reproducible total.

- Use DZD exclusively.
- Use exact decimal monetary semantics with two decimal places.
- Reject input amounts exceeding the approved precision.
- Use half-even rounding for calculated shares.
- Apply an explicit deterministic remainder allocation rule so distributions reconcile exactly.
- Never use binary floating-point arithmetic for authoritative financial calculations.
- Store timestamps in UTC.
- Use Africa/Algiers for local reporting boundaries.
- Use inclusive period starts and exclusive next-period starts.
- Preserve economic dates separately from posting timestamps.
- Recognize official financial effects in their posting periods.
- Recognize corrections in their own posting periods without silently rewriting previous postings.
- Reserve funds on qualifying expense submission after applicable budget clearance.
- Release commitments on rejection or withdrawal.
- Convert commitments into posted expenditure exactly once.
- Preserve reproducibility of issued financial reports.
- Keep the exact reporting-year calendar and applicable accounting requirements pending confirmation.

### D037 · Q50 — Unallocated funds, overpayments and corrections

**Owner approved** · Logical constraint blocked · FR-FIN-003 FR-FIN-004 FR-FIN-009 FR-FIN-017 FR-FIN-018

**Rationale** — Real cash may arrive without a matching charge and must never be counted twice.

- Allow actual receipts to exist before complete allocation.
- Support zero or more allocations per receipt.
- Allow allocation to multiple obligations belonging to the same student.
- Cap routine obligation credit at the remaining amount due.
- Track unallocated funds separately.
- Distinguish available, reserved-for-review, allocated and returned funds.
- Require treasury reconciliation and documented instructions for redistribution.
- Require appropriate independent authorization for material redistribution.
- Preserve original allocations and use attributable compensating adjustments.
- Verify replacement allocations again.
- Prevent duplicate credit, cyclic adjustments and reuse of returned money.
- Recalculate affected obligation coverage.
- Flag affected entitlements for controlled review.
- Never automatically erase attendance or cancel confirmed registrations solely because an allocation or posting is disputed.
- Preserve the original receipt amount and evidence.
- Keep the authorization procedure for returning wholly unmatched money explicitly pending.
- Do not invent a refund path that bypasses the approved financial model.

### D038 · Q51 — Budget categories and expense distribution

**Owner approved** · Fully resolved · FR-FIN-012 FR-FIN-013 FR-FIN-014

**Rationale** — Parallel views of the same expense could consume a budget twice.

- Allow one event to receive funding from multiple category allocations.
- Preserve exactly one parent category for each event allocation.
- Allow one underlying expense to be distributed across multiple authorized shares.
- Require the shares to equal the original expense amount exactly.
- Check every affected annual, category and event limit.
- Apply independent overrun approval to each exceeded applicable limit.
- Preserve the applicable budget revision and approved breakdown.
- Recheck materially changed distributions.
- Convert or release commitments exactly once.
- Prevent double counting across annual, category and event levels.
- Keep transaction classification separate from budget consumption.

### D039 · Q52 — Refund review, authorization and execution

**Owner approved** · Parameter pending · FR-FIN-011 FR-FIN-018 FR-EVT-008 FR-EVT-009

**Rationale** — A review or authorization is insufficient evidence of payment.

- Open mandatory refund reviews when applicable cancellation, expiry or late-payment conditions occur.
- Preserve actual received funds even when verification is pending.
- Reconcile newly discovered evidence against existing cases without duplicating reviews.
- Require treasury reconciliation of refundable portions.
- Require an independent presidential refund decision.
- Require an authorized treasury executor distinct from the refund authorizer.
- Require separate independent presidential accounting approval for the resulting posting.
- Preserve all maker and self-approval exclusions.
- Allow multiple documented refund decisions and partial executions where authorized.
- Bound cumulative refunds by original refundable funds and remaining authorization.
- Preserve execution evidence, actors, timestamps and traced portions.
- Prevent duplicate execution and posting.
- Never restore an expired reservation merely because late money arrives.
- Support configurable review, decision and payout deadlines.
- Support documented pauses for missing evidence, with review dates.
- Escalate overdue cases rather than automatically forfeiting funds.
- Block actions when no eligible independent approver is available.
- Keep exact deadline values, escalation authority and exceptional procedures pending confirmation.

## Task 006B — Owner approvals and local execution gate

The project owner expressly approved these decisions on 16 December 2026. They refine D001–D039. Outstanding external confirmation requirements remain. See the [physical amendment](../database/physical/006b_approved_amendments.md).

| ID | Question | Subject | Approved decision | Remaining boundary |
| --- | --- | --- | --- | --- |
| D040 | Q21 | V1 detached feedback | Non-editable through ordinary self-service. Keep independent single-use eligibility and no repeat after authorized removal. Certificate remains independent. | Retained-link, correlation risk and qualified disposition remain under Q21/Q31. |
| D041 | Q31 | Configurable retention with qualified authorization | Version categories and purposes, capture holds, review and authorized disposition. Block irreversible deletion without confirmed policy and authority. | Exact schedules, legal bases and permitted surviving evidence require qualified institutional confirmation. |
| D042 | Q33 | Protected historical attribution | Separate live revocation from historical attribution and retention. Preserve necessary evidence, restrict identifying links, record explicit authorized detachment and restore safeguards. | Qualified surviving-field and anonymization methods remain pending. No broad cascades. |
| D043 | Q41 | Deterministic residual reconciliation | Exact input and sum, half-even initial rounding, reject first-pass bound violations, order residual adjustments by eligible rounding error, explicit order and stable identifier, recompute after each cent, reject infeasible results. Preserve input, bounds, policy and outcome. | Reporting calendar, applicable financial limits and real accounting evidence remain configurable and unconfirmed. No custom SQL helper is authorized by policy approval alone. |
| D044 | Q50 | Receipt-only refund structures | Approve three separate review, decision and execution relations and an exclusive typed accounting source, preserving allocation-based returns. | Actual payout remains gated pending operational authority and guarded commands. |
| D045 | Profile images | Versioned profile use | Approve one person-to-media association with at most one effective assignment, uploader provenance, replacement history, rights and clearance. | No public files, buckets or upload/delivery policy is authorized here. |
| D046 | Local execution | Workstation-only gate | Local migration execution authorized only with verified host isolation and confirmed ldc-local target. | No hosted access, real data or OS security changes. |

## Task 013A.3 · Owner-approved local development policy

These decisions refine D012, D024 and D025 for implementation and synthetic testing. Hosted membership intake, calendar administration and board decisions stay disabled pending institutional and operational approval.

| Area | Development decision |
| --- | --- |
| Eligibility and evidence | Require an active account, confirmed institutional mailbox and current approved student verification. Reuse the verified academic evidence and preserve its reference. Keep supplemental evidence requirements configurable and subject to institutional confirmation. |
| Intake and terms | Configure regular and late windows for each academic year. Opening is inclusive and closing is exclusive. Late applicants supply a justification for board review. Every initial and renewal application records acceptance of the current terms edition and the acceptance time. |
| Pending scope and repeat attempts | Allow one pending application per person and target year across application kinds. After rejection or withdrawal, allow a fresh application during an applicable intake window if the student remains eligible. |
| Review and conflicts | Require an active board member, current scoped membership-review authority and the required assurance. Prohibit self-review. Record the recusal of a conflicted reviewer and prevent that reviewer from deciding the case. Leave the application pending for governance escalation when no independent authorized reviewer is available. |
| Decisions and annual standing | Decide timely applications before the target year ends, including after intake closes. Record the decision, reviewer, justification and relevant times. Approval starts standing at the later of the decision and year start. Renewals require a new application and fresh approval. Reuse the permanent LDC identifier and preserve terms and gaps. |

Actual dates, terms, evidence policy, production permission assignments, conflict escalation authority and institutional approval remain open for hosted use. Production assurance and activation remain subject to Q27 and the existing hosted trust gates.

**Owner decision pending · Club identifier format.** D003, D011 and D025 require a unique, permanent identifier. A09 models the value as opaque text. The local implementation uses `LDC-<UUID>` for new identifiers and preserves existing values. Confirm the production display format before issuing real identifiers.

## Interpretation and change control

- A **decision** above is authoritative within its scope. For Task 002B, an approved resolution supersedes any earlier note that the corresponding question was open. A **proposed** design, test fixture, priority, permission label or recommendation is subject to review. An **open** entry in the [question register](open_questions.md) cannot be settled by an example, test case or mock. Tests for open branches become executable after the choice is recorded.
- Use [scope and vocabulary](../requirements/scope.md) for actors and state, [business rules](../requirements/business_rules.md) for enforcement and the [traceability matrix](../requirements/traceability_matrix.md) for proof. The [roadmap](../architecture/development_roadmap.md) distinguishes design gates from delivery tasks.
- Preserve the team agreement's review and delivery process where compatible. Its Express stack, older client naming, broad role examples and technical allocations do not override the LDC target. Neither a sample login nor a pre-existing GitHub project role confers a club permission.
- Proposed change process — record the question, options, affected requirements, reviewers, decision owner, date and consequences in a reviewed documentation PR. Add a dated superseding decision, update linked tests and gates, retain previous rationale. Club representatives settle policy. Technical leads own architecture proposals. Obtain appropriate advice on legal retention before fixing periods.

## Proposed choices awaiting review

| Proposal | Rationale and guardrail |
|---|---|
| One coordinated SQL migration stream with SQLAlchemy mappings | Avoid independent ORM and Supabase histories. No migration generated here. |
| One posting ledger maintained by E | Dues and event views reference the same economic facts. D014–D016 fix the separate verification, posting authority and operational milestones. The implementation of the ledger remains a design choice. |
| One shared PostgreSQL outbox and job runner | Commit domain intent with work and tolerate retried delivery. Treat email delivery as potentially repeated. |
| Permission codes and narrow module interfaces | Keep resource and negative constraints in force across roles and workers. The [security matrix](../architecture/security_architecture.md) is preliminary. |
| Versioned private media delivery | D032 fixes fallback. Protect unreleased bytes and revocation-sensitive downloads. |

Provider selections, prices, performance objectives, retention schedules and recovery targets are unapproved.
