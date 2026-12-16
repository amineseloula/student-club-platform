# Entity catalog

See the [Task 006B conceptual amendment](006b_approved_amendments.md) for D15 and E29–E31. The prior identifiers remain unchanged.

Canonical definitions for the [global MCD](global_mcd.md). The reference is a business identity convention. Its representation is deferred. Each attribute below is defined in the [dictionary](data_dictionary.md). Read together with [associations](association_catalog.md), [constraints](conceptual_constraints.md) and [decision status](logical_modeling_prerequisites.md). A domain heading names the single owner. Classification applies by default even where a limited projection may be released.

## A — Identity and governance

### A01 Person

**Business entity · Personal** · Individual recognized by the club across roles and years. Anchor one continuous history independently of login or external numbers.

- **Conceptual identifier** — Person reference
- **Required facts beyond identifier** · —
- **Optional or conditional facts** · Preferred name, Biography, Profile contact
- **Derived** · —
- **History** — May precede access and survive only as a minimized historical identity. Review all links on deletion.
- **Trace** — FR-ID-001 FR-ID-007 FR-ID-008 FR-ID-009 FR-GOV-006 · BR-GOV-003 BR-ID-001 BR-ID-003 BR-ID-004 · Q31 Q33

### A02 Account identity

**Business entity · Restricted** · Local recognition of an institutional authentication subject. Control access and mailbox confirmation separately from student status.

- **Conceptual identifier** — Account identity reference
- **Required facts beyond identifier** · Access standing
- **Optional or conditional facts** · Institutional email, Mailbox confirmed at, Revoked at
- **Derived** · —
- **History** — Pending through verified or restricted to revoked. Detach unnecessary provider links under approved disposal.
- **Trace** — FR-ID-001 FR-ID-002 FR-ID-004 FR-ID-006 FR-ID-008 · BR-ID-001 BR-ID-002 BR-ID-003 · Q27 Q33 Q37

### A03 Student identity

**Business entity · Personal** · Academic identity of a person presenting ESTIN credentials. Establish independent eligibility across changing academic evidence.

- **Conceptual identifier** — Student identity reference
- **Required facts beyond identifier** · —
- **Optional or conditional facts** · Study year
- **Derived** · Verified student
- **History** — Keep verification history separately from applications. Review before relying on changed evidence.
- **Trace** — FR-ID-003 FR-ID-009 FR-EVT-003 · BR-EVT-002 BR-ID-001 BR-ID-004 · Q01 Q02 Q10 Q33

### A04 Academic identifier assignment

**Association entity · Restricted** · Period in which an academic identifier is attributable to a student. Verify legitimate changes and distinguish possible reuse.

- **Conceptual identifier** — Academic identifier assignment reference
- **Required facts beyond identifier** · Academic number, Valid from, Verification evidence, Authorized at, Comparison value, Rule edition
- **Optional or conditional facts** · Valid until
- **Derived** · —
- **History** — Keep original text, comparison edition, equivalence evidence and periods. No reassignment of rights.
- **Trace** — FR-ID-009 FR-ID-001 · BR-ID-001 BR-ID-004 · Q01 Q08 Q10 Q33

### A05 Verification request

**Business entity · Restricted** · Student request for a board identity review. Allow verification without seeking membership.

- **Conceptual identifier** — Verification request reference
- **Required facts beyond identifier** · Submitted at, Evidence description, Review progress, Verification purpose, Submitted identifier, Policy edition
- **Optional or conditional facts** · Withdrawn at
- **Derived** · —
- **History** — Scope pending verification by person and purpose. Preserve withdrawals, evidence and allowed resubmissions.
- **Trace** — FR-ID-003 · BR-ID-001 · Q08 Q10 Q31

### A06 Verification decision

**Business entity · Restricted** · Board finding on a particular student request. Prove who verified which claim and when.

- **Conceptual identifier** — Verification decision reference
- **Required facts beyond identifier** · Finding, Decided at, Finding basis
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain outcomes independently. Subsequent changes cannot rewrite the original finding.
- **Trace** — FR-ID-003 · BR-ID-001 · Q08 Q10 Q33

### A07 Academic program

**Reference concept · Internal** · Institutionally recognized field of study. Supply consistent academic descriptions.

- **Conceptual identifier** — Academic program reference
- **Required facts beyond identifier** · Program label, Program code
- **Optional or conditional facts** · Effective from, Retired on
- **Derived** · —
- **History** — Preserve historical labels for reviewed claims. Values await ESTIN confirmation.
- **Trace** — FR-ID-003 FR-GOV-001 · BR-GOV-001 BR-ID-001 · Q02

### A08 Academic year

**Reference concept · Internal** · Club year for admission, renewal and dues. Scope membership and annual assessments.

- **Conceptual identifier** — Academic year reference
- **Required facts beyond identifier** · Year designation, Starts on, Ends on
- **Optional or conditional facts** · Applications open, Applications close, Late opening, Late closing, Late criteria
- **Derived** · —
- **History** — Retain approved year boundaries and regular and late windows, inclusive at opening and exclusive at closing.
- **Trace** — FR-GOV-004 FR-GOV-003 FR-FIN-001 · BR-FIN-001 BR-GOV-001 BR-GOV-002 · Q07 Q41 Q43

### A09 Club membership identity

**Business entity · Personal** · Permanent LDC identity of an admitted student. Unify membership across approved years.

- **Conceptual identifier** — Permanent LDC number
- **Required facts beyond identifier** · First admitted at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Issue on first admission, reuse on renewal. Protect historical links during detachment.
- **Trace** — FR-GOV-002 FR-GOV-003 FR-ID-009 · BR-GOV-001 BR-ID-004 · Q07 Q33

### A10 Membership request

**Association entity · Personal** · One application or renewal attempt for a target year. Preserve every admission attempt and its reviewed terms.

- **Conceptual identifier** — Membership request reference
- **Required facts beyond identifier** · Request kind, Submitted at, Review stage, Policy edition
- **Optional or conditional facts** · Academic statement, Terms reviewed, Terms accepted at, Late basis, Withdrawn at
- **Derived** · —
- **History** — Preserve statement, evidence, applicable terms, policy and target year across refusals and withdrawals. One pending attempt per person, purpose and year.
- **Trace** — FR-GOV-001 FR-GOV-002 FR-GOV-003 · BR-GOV-001 · Q02 Q07 Q08 Q10

### A11 Membership decision

**Business entity · Restricted** · Board disposition of a submitted application or renewal. Authorize the term or document rejection.

- **Conceptual identifier** — Membership decision reference
- **Required facts beyond identifier** · Outcome, Decision time, Review reason
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — One winning decision per attempt. Retain rejected history without disabling access.
- **Trace** — FR-GOV-002 FR-GOV-003 · BR-GOV-001 · Q08 Q10 Q33

### A12 Annual membership

**Association entity · Personal** · Approved membership for one club identity and academic year. Provide standing separately from annual dues.

- **Conceptual identifier** — Annual membership reference
- **Required facts beyond identifier** · Effective from, Effective until
- **Optional or conditional facts** · —
- **Derived** · Standing
- **History** — After a gap retain the same club number. Begin only at the later of year start and approval. Pending requests confer no rights.
- **Trace** — FR-GOV-002 FR-GOV-003 FR-GOV-005 FR-FIN-001 · BR-FIN-001 BR-GOV-001 BR-GOV-002 · Q07 Q43

### A13 Role

**Reference concept · Internal** · Named responsibility carrying capabilities. Reuse authority definitions across dated grants and audience targets.

- **Conceptual identifier** — Role designation
- **Required facts beyond identifier** · Role name, Responsibility, Privileged
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retire definitions without losing historical interpretation.
- **Trace** — FR-GOV-006 FR-COM-002 · BR-COM-001 BR-GOV-003 · Q06 Q39

### A14 Permission

**Reference concept · Internal** · Defined capability on a class of operations. Describe what a role can authorize before resource checks.

- **Conceptual identifier** — Permission designation
- **Required facts beyond identifier** · Capability name, Permitted operation, Resource scope
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve the meaning of capabilities used in past decisions.
- **Trace** — FR-GOV-006 FR-SHR-004 · BR-GOV-003 BR-SHR-002 · Q39

### A15 Role assignment

**Association entity · Restricted** · Dated grant of a role to a person. Support simultaneous roles with independent periods.

- **Conceptual identifier** — Role assignment reference
- **Required facts beyond identifier** · Starts at, Granted at
- **Optional or conditional facts** · Ends at, Revocation reason
- **Derived** · Effective now
- **History** — Retain issuer and each grant interval including revocation. Presidency follows controlled mandates only.
- **Trace** — FR-GOV-006 FR-GOV-007 FR-GOV-009 · BR-GOV-003 BR-GOV-004 · Q04 Q06 Q27 Q46

### A16 Leadership mandate

**Association entity · Restricted** · A configured presidential term for the single club. Establish the accountable president at a given time.

- **Conceptual identifier** — Leadership mandate reference
- **Required facts beyond identifier** · Term start, Term end, Mandate standing
- **Optional or conditional facts** · Actual end
- **Derived** · —
- **History** — Keep terms and actual ends. Suspend authority on lost eligibility. A vacancy confers no authority.
- **Trace** — FR-GOV-008 FR-GOV-009 FR-CMS-004 · BR-CMS-002 BR-GOV-004 · Q04 Q05 Q46

### A17 Succession request

**Association entity · Restricted** · An incumbent’s proposal naming an eligible successor and proposed dates. Bind transition to a specific candidate and version of terms.

- **Conceptual identifier** — Succession request reference
- **Required facts beyond identifier** · Proposed at, Proposed start, Proposed end, Proposal outcome
- **Optional or conditional facts** · Offer expires
- **Derived** · —
- **History** — Preserve checkpoints and failure evidence. Decline, expiry, failed MFA or lost eligibility closes the offer without installing a successor.
- **Trace** — FR-GOV-009 · BR-GOV-004 · Q05 Q27 Q46

### A18 Succession response

**Business entity · Restricted** · Explicit candidate response to a succession proposal. Evidence acceptance or refusal separately from installation.

- **Conceptual identifier** — Succession response reference
- **Required facts beyond identifier** · Response, Responded at, Assurance finding
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve time, decision and assurance finding even if transfer does not complete.
- **Trace** — FR-GOV-009 · BR-GOV-004 · Q05 Q27 Q46

### A19 Club configuration edition

**Business entity · Internal** · Effective approved settings for the single club. Keep club identity and calendar policy distinct from leadership.

- **Conceptual identifier** — Club configuration edition reference
- **Required facts beyond identifier** · Club name, Effective from
- **Optional or conditional facts** · Effective until, Calendar policy
- **Derived** · —
- **History** — Retain superseded editions with actor and period. Public wording belongs to D.
- **Trace** — FR-GOV-004 · BR-GOV-002 · Q07 Q43

### A20 Calendar interval

**Association entity · Internal** · Named academic term or closure within the annual calendar. Distinguish teaching periods and availability exceptions.

- **Conceptual identifier** — Calendar interval reference
- **Required facts beyond identifier** · Interval kind, Label, Start date, End date
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain prior effective intervals. Impact on existing bookings remains open.
- **Trace** — FR-GOV-004 FR-EVT-001 · BR-EVT-001 BR-GOV-002 · Q07 Q43

### A21 Study level

**Reference concept · Internal** · One approved academic level for a period. Distinguish study progression from the membership year.

- **Conceptual identifier** — Study level reference
- **Required facts beyond identifier** · Level code, Level label, Effective from
- **Optional or conditional facts** · Retired on
- **Derived** · —
- **History** — Retire values without changing the level seen on earlier attempts.
- **Trace** — FR-ID-003 FR-GOV-001 · BR-ID-001 BR-GOV-001 · Q02 Q10

## B — Events and reservations

### B01 Event

**Business entity · Internal** · One club activity from planning to closure. Anchor its public identity, reservations and event history.

- **Conceptual identifier** — Event reference
- **Required facts beyond identifier** · Publication standing
- **Optional or conditional facts** · Published at, Cancelled at, Cancellation reason, Cancellation terms applied
- **Derived** · Registration availability
- **History** — A copy starts independently in draft. Retain cancellation and publication evidence.
- **Trace** — FR-EVT-001 FR-EVT-002 FR-EVT-009 · BR-EVT-001 BR-EVT-004 · Q18 Q43

### B02 Event category

**Reference concept · Internal** · Classification for discovering activities. Group similar events independently of accounting categories.

- **Conceptual identifier** — Event category reference
- **Required facts beyond identifier** · Category label
- **Optional or conditional facts** · Retired on
- **Derived** · —
- **History** — Retain past use when a label is retired.
- **Trace** — FR-EVT-001 · BR-EVT-001 · Q43

### B03 Event translation

**Association entity · Internal** · Event presentation in one language. Support localized catalog and detail content.

- **Conceptual identifier** — Event translation reference
- **Required facts beyond identifier** · Title, Presentation standing
- **Optional or conditional facts** · Description
- **Derived** · —
- **History** — Keep the wording applicable to a published offer. Never expose an unpublished variant.
- **Trace** — FR-EVT-001 FR-EVT-002 FR-CMS-003 · BR-CMS-001 BR-EVT-001 · Q42

### B04 Event schedule

**Business entity · Internal** · One dated plan for activity times and booking cutoffs. Distinguish rescheduling from a different event.

- **Conceptual identifier** — Event schedule reference
- **Required facts beyond identifier** · Effective from, Start, Finish, Location, Registration closes, Cancellation cutoff
- **Optional or conditional facts** · Registration opens, Payment deadline rule, Latest admissible payment, Promotion window
- **Derived** · —
- **History** — Preserve versions used by reservations, reminders and cancellation decisions.
- **Trace** — FR-EVT-001 FR-EVT-006 FR-EVT-007 FR-COM-007 · BR-COM-002 BR-EVT-001 BR-EVT-003 BR-EVT-004 · Q19 Q43

### B05 Itinerary item

**Association entity · Internal** · One ordered stage of an event plan. Present the planned journey or programme.

- **Conceptual identifier** — Itinerary item reference
- **Required facts beyond identifier** · Position, Stage description
- **Optional or conditional facts** · Meeting place, Planned time
- **Derived** · —
- **History** — Retain original ordering for a superseded plan.
- **Trace** — FR-EVT-001 · BR-EVT-001 · Q43

### B06 Admission policy

**Business entity · Internal** · Effective terms controlling an event offer. Distinguish eligibility, price, capacity and options.

- **Conceptual identifier** — Admission policy reference
- **Required facts beyond identifier** · Effective from, Eligibility, Capacity mode, Waiting enabled, Price, Certificate enabled, Reentry permitted
- **Optional or conditional facts** · Seat limit, Cancellation terms
- **Derived** · Remaining seats
- **History** — Keep applicable editions. Changes cannot silently rewrite accepted quotes or remove occupied seats.
- **Trace** — FR-EVT-001 FR-EVT-003 FR-EVT-004 FR-EVT-005 FR-EVT-013 · BR-EVT-001 BR-EVT-002 BR-EVT-003 BR-EVT-006 · Q18 Q19 Q43

### B07 Event requirement

**Association entity · Internal** · An individual participation instruction or prerequisite. Describe additional published terms without inventing new eligibility classes.

- **Conceptual identifier** — Event requirement reference
- **Required facts beyond identifier** · Instruction, Requirement kind
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve the requirements presented with each offer.
- **Trace** — FR-EVT-001 · BR-EVT-001 · Q43

### B08 Registration

**Association entity · Personal** · An individual student’s attempt to secure one event place. Anchor eligibility, confirmation, cancellation and participation.

- **Conceptual identifier** — Registration reference
- **Required facts beyond identifier** · Requested at, Registration standing, Eligibility finding
- **Optional or conditional facts** · Confirmed at, Cancelled at, Cancellation basis
- **Derived** · —
- **History** — Preserve attempts and decisions. Never count queued, expired or cancelled attempts as active seats.
- **Trace** — FR-EVT-003 FR-EVT-004 FR-EVT-006 FR-EVT-007 FR-EVT-008 FR-EVT-009 FR-EVT-010 · BR-EVT-002 BR-EVT-003 BR-EVT-004 BR-EVT-005 · Q18 Q19 Q43

### B09 Seat reservation

**Association entity · Personal** · Capacity claimed for an admitted or temporarily held registration. Account once for a seat from offer through confirmation or release.

- **Conceptual identifier** — Seat reservation reference
- **Required facts beyond identifier** · Allocated at, Quoted amount
- **Optional or conditional facts** · Payment due, Released at, Release basis
- **Derived** · Consumes capacity
- **History** — Keep the quote, deadline and release basis. Completion at the deadline expires the claim. A promoted paid hold needs a positive capped interval.
- **Trace** — FR-EVT-004 FR-EVT-007 FR-EVT-008 · BR-EVT-002 BR-EVT-004 · Q19 Q43 Q52

### B10 Waiting entry

**Association entity · Personal** · A dated place in the event’s queue. Protect arrival order among currently eligible students.

- **Conceptual identifier** — Waiting entry reference
- **Required facts beyond identifier** · Joined at, Arrival order, Queue standing
- **Optional or conditional facts** · Last eligibility finding, Promoted at
- **Derived** · —
- **History** — Keep stable order across skips. Permitted reentry goes to the tail. Stop promotion on whole-event cancellation.
- **Trace** — FR-EVT-005 FR-EVT-008 · BR-EVT-003 BR-EVT-004 · Q19 Q43

### B11 Ticket

**Business entity · Restricted** · A unique event admission entitlement for a confirmation. Validate one QR or manual admission without exposing personal data.

- **Conceptual identifier** — Ticket reference
- **Required facts beyond identifier** · Issued at
- **Optional or conditional facts** · Invalidated at, Redeemed at
- **Derived** · Validity
- **History** — Keep issue and invalidation history. At most one valid ticket per registration and no reuse after admission.
- **Trace** — FR-EVT-010 FR-EVT-011 · BR-EVT-005 · Q20 Q21

### B12 Attendance record

**Association entity · Personal** · Original observation of attendance for a registration. Unify QR and manual check-in evidence.

- **Conceptual identifier** — Attendance record reference
- **Required facts beyond identifier** · Observed at, Method, Original finding
- **Optional or conditional facts** · Manual reason
- **Derived** · Current attendance
- **History** — Preserve original operator, time and method. Corrections never create another admission.
- **Trace** — FR-EVT-011 FR-EVT-012 FR-EVT-013 · BR-EVT-005 BR-EVT-006 · Q20 Q21

### B13 Attendance correction

**Business entity · Restricted** · A reasoned subsequent change to the attendance finding. Preserve accountability for disputed attendance.

- **Conceptual identifier** — Attendance correction reference
- **Required facts beyond identifier** · Recorded at, Revised finding, Reason
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain each authorized amendment and the unmodified original. Authority remains open.
- **Trace** — FR-EVT-011 · BR-EVT-005 · Q20 Q21

### B14 Event feedback

**Business entity · Personal** · Optional evaluation by a confirmed attendee. Retain a voluntary event evaluation separately from eligibility evidence.

- **Conceptual identifier** — Event feedback reference
- **Required facts beyond identifier** · —
- **Optional or conditional facts** · Submitted at, Rating, Recommendation, Comment
- **Derived** · —
- **History** — Prefer detached content without a persistent author link. Limit correlation via text and time. Editing and justified retention remain subject to Q21.
- **Trace** — FR-EVT-012 · BR-EVT-006 · Q21 Q31

### B15 Event certificate

**Business entity · Personal** · Issued evidence of attendance at a certificate-enabled event. Distinguish actual issue from mere eligibility.

- **Conceptual identifier** — Event certificate reference
- **Required facts beyond identifier** · Issued at, Issue standing, Issue basis
- **Optional or conditional facts** · Revoked at
- **Derived** · —
- **History** — Retain issue, suspension, revocation and replacement evidence. Permit only one effective proof per attendance.
- **Trace** — FR-EVT-013 · BR-EVT-006 · Q20 Q21 Q31

### B16 Feedback eligibility use

**Business entity · Restricted** · Consumption of the one feedback opportunity for an attendance. Prevent repeats without an author link to the response.

- **Conceptual identifier** — Feedback eligibility use reference
- **Required facts beyond identifier** · Eligibility finding
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve single use across retries and attendance corrections. Do not retain a response reference or shared correlation value.
- **Trace** — FR-EVT-012 · BR-EVT-006 · Q21 Q31 Q33

## C — Communication

### C01 Announcement

**Business entity · Internal** · A communication with its own editorial identity. Group editions and maintain independent copies.

- **Conceptual identifier** — Announcement reference
- **Required facts beyond identifier** · Created at, Editorial title
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Copies begin as drafts without carrying audience snapshots or read history.
- **Trace** — FR-COM-001 FR-COM-003 · BR-COM-001 · Q22 Q42

### C02 Announcement edition

**Business entity · Internal** · One version offered for immediate or scheduled publication. Bind released wording, target, attachments and timing.

- **Conceptual identifier** — Announcement edition reference
- **Required facts beyond identifier** · Release stage, Pinned
- **Optional or conditional facts** · Scheduled for, Published at, Archived at
- **Derived** · —
- **History** — Pin publication to a version. Keep archived and superseded editions distinct.
- **Trace** — FR-COM-001 FR-COM-002 FR-COM-003 · BR-COM-001 · Q22 Q42

### C03 Announcement translation

**Association entity · Internal** · Localized wording of an announcement edition. Keep a single release and audience across languages.

- **Conceptual identifier** — Announcement translation reference
- **Required facts beyond identifier** · Subject, Message
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve the published variant. Use authorized fallback only.
- **Trace** — FR-COM-001 FR-COM-003 FR-CMS-003 · BR-CMS-001 BR-COM-001 · Q42

### C04 Audience selection

**Association entity · Internal** · Target criterion for one edition. Distinguish public access from identified recipients.

- **Conceptual identifier** — Audience selection reference
- **Required facts beyond identifier** · Audience kind
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Combine valid criteria by union. Preserve all original matches for each identified recipient.
- **Trace** — FR-COM-002 · BR-COM-001 · Q22

### C05 Recipient snapshot

**Association entity · Personal** · One identified recipient selected for an edition at publication. Freeze intended individual delivery independently of later rights.

- **Conceptual identifier** — Recipient snapshot reference
- **Required facts beyond identifier** · Captured at, Selection basis
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Freeze at actual publication. Restricted access requires a current match to an original ground. Requalification is possible.
- **Trace** — FR-COM-002 FR-COM-003 · BR-COM-001 · Q22 Q31

### C06 Announcement reading

**Association entity · Personal** · Personal reading status for one accessible release. Support per-reader state without granting rights.

- **Conceptual identifier** — Announcement reading reference
- **Required facts beyond identifier** · Read, Changed at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Keep changes scoped to the reader and edition. Anonymous viewing requires no account.
- **Trace** — FR-COM-003 · BR-COM-001 · Q22 Q31

### C07 Notification

**Business entity · Personal** · An individual notice about a committed outcome. Track inbox history and current read status independently of the source.

- **Conceptual identifier** — Notification reference
- **Required facts beyond identifier** · Created at, Outcome description, Read
- **Optional or conditional facts** · Read changed at
- **Derived** · —
- **History** — Keep occurrence and presentation history. Never replay the source action through a notice.
- **Trace** — FR-COM-004 FR-COM-005 FR-COM-006 · BR-COM-002 · Q23 Q31 Q49

### C08 Notification preference

**Association entity · Personal** · A person’s channel choice for an optional notice class. Apply opt-outs without suppressing essential communications.

- **Conceptual identifier** — Notification preference reference
- **Required facts beyond identifier** · Channel, Optional delivery enabled, Changed at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Recheck at dispatch. A preference change cannot alter past delivery outcomes.
- **Trace** — FR-COM-004 FR-COM-006 · BR-COM-002 · Q23

### C09 Notification template

**Reference concept · Internal** · Versioned communication purpose and wording. Determine essential classification and permitted channel use.

- **Conceptual identifier** — Notification template reference
- **Required facts beyond identifier** · Purpose, Essential, Effective from, Wording guidance
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain the version used. Essential account and registration notices remain protected.
- **Trace** — FR-COM-004 FR-COM-006 · BR-COM-002 · Q23 Q24

### C10 Notification delivery

**Association entity · Personal** · Business outcome for one notice and channel. Distinguish intended communication from actual distribution.

- **Conceptual identifier** — Notification delivery reference
- **Required facts beyond identifier** · Channel, Delivery outcome
- **Optional or conditional facts** · Submitted at, Outcome time
- **Derived** · —
- **History** — Track the logical dispatch and uncertain or failed outcomes. Technical attempts are separate.
- **Trace** — FR-COM-005 FR-COM-006 · BR-COM-002 · Q23 Q24 Q47

### C11 Reminder rule

**Association entity · Internal** · An offset chosen for a scheduled event. Express configured timing independently of delivery infrastructure.

- **Conceptual identifier** — Reminder rule reference
- **Required facts beyond identifier** · Advance interval, Enabled
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Keep applicable rule when schedules change. Default offsets are 24 hours and 1 hour.
- **Trace** — FR-COM-007 · BR-COM-002 · Q19 Q23

### C12 Scheduled reminder

**Association entity · Personal** · One intended reminder for a participant under a rule. Identify reminders that become obsolete.

- **Conceptual identifier** — Scheduled reminder reference
- **Required facts beyond identifier** · Reminder standing
- **Optional or conditional facts** · —
- **Derived** · Due at
- **History** — Suppress or supersede on cancellation or rescheduling. Preserve issued results.
- **Trace** — FR-COM-007 FR-COM-006 · BR-COM-002 · Q19 Q23

### C13 Contact conversation

**Business entity · Restricted** · A public inquiry and its staff handling history. Group correspondence without requiring membership.

- **Conceptual identifier** — Contact conversation reference
- **Required facts beyond identifier** · Opened at, Subject, Contact name, Reply address, Handling stage
- **Optional or conditional facts** · Consent indication
- **Derived** · —
- **History** — Maintain shared handling independently of each staff reader’s progress. Require trusted references or authorized review.
- **Trace** — FR-COM-008 FR-COM-009 · BR-COM-003 · Q24 Q31 Q44

### C14 Correspondence item

**Association entity · Restricted** · One inbound, outbound or follow-up message. Reconstruct dialogue and delivery evidence.

- **Conceptual identifier** — Correspondence item reference
- **Required facts beyond identifier** · Direction, Message, Recorded at, Message order
- **Optional or conditional facts** · Delivery finding, External correspondent
- **Derived** · —
- **History** — Retain ordered original and replies with outcomes. First item is the public submission.
- **Trace** — FR-COM-008 FR-COM-009 · BR-COM-003 · Q24 Q31 Q44

### C15 Staff reading progress

**Association entity · Restricted** · One authorized reader’s position in one contact thread. Keep personal progress independent of shared handling.

- **Conceptual identifier** — Staff reading progress reference
- **Required facts beyond identifier** · Updated at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Absence means no recorded progress. Recheck staff rights for every access and keep the position in its own thread.
- **Trace** — FR-COM-009 · BR-COM-003 · Q31 Q33 Q44

### C16 Correspondence attempt

**Business entity · Restricted** · One outbound attempt or incoming matching assessment. Preserve uncertainty, failed attempts and subsequent outcomes.

- **Conceptual identifier** — Correspondence attempt reference
- **Required facts beyond identifier** · Attempt time, Direction, Outcome
- **Optional or conditional facts** · Correlation evidence
- **Derived** · —
- **History** — Keep each retry and decision. Unmatched inbound evidence remains restricted until an authorized match or disposition.
- **Trace** — FR-COM-009 · BR-COM-003 · Q24 Q31 Q44

## D — CMS and media

### D01 Content item

**Business entity · Internal** · Persistent identity of an article, fixed section, album or partner presentation. Unify localized editing while keeping kinds distinct.

- **Conceptual identifier** — Content item reference
- **Required facts beyond identifier** · Content kind, Created at
- **Optional or conditional facts** · Section purpose
- **Derived** · —
- **History** — One disjoint kind per item. Archive without losing published history. Leadership reads A instead of creating another office.
- **Trace** — FR-CMS-001 FR-CMS-002 FR-CMS-004 FR-CMS-005 FR-CMS-007 · BR-CMS-001 BR-CMS-002 BR-CMS-003 · Q42

### D02 Content translation

**Association entity · Internal** · One language track of an editorial item. Separate locale identity from changes in wording.

- **Conceptual identifier** — Content translation reference
- **Required facts beyond identifier** · First prepared at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Keep each locale through multiple edits. No requirement that all three exist.
- **Trace** — FR-CMS-001 FR-CMS-003 · BR-CMS-001 · Q42

### D03 Content revision

**Business entity · Internal** · Preserved editorial change affecting localized content. Retain authorship and support non-destructive restoration.

- **Conceptual identifier** — Content revision reference
- **Required facts beyond identifier** · Recorded at
- **Optional or conditional facts** · Change summary, Restoration note
- **Derived** · —
- **History** — One locale change per revision. Restoration creates a new revision with provenance.
- **Trace** — FR-CMS-002 FR-CMS-003 · BR-CMS-001 · Q42

### D04 Localized version

**Association entity · Internal** · Complete wording for one translation within a revision. Give a release unambiguous language-specific content.

- **Conceptual identifier** — Localized version reference
- **Required facts beyond identifier** · Title
- **Optional or conditional facts** · Body, Summary, Display caption
- **Derived** · —
- **History** — Retain title and body for comparison and restore. Must belong to the same item as the revision.
- **Trace** — FR-CMS-001 FR-CMS-002 FR-CMS-003 · BR-CMS-001 · Q42

### D05 Content release

**Business entity · Internal** · Publication choice of specific approved wording and presentation. Schedule, expose and withdraw a defined public or restricted edition.

- **Conceptual identifier** — Content release reference
- **Required facts beyond identifier** · Stage, Featured, Visibility
- **Optional or conditional facts** · Scheduled for, Published at, Archived at
- **Derived** · —
- **History** — Retain exact selected versions after replacement. Publishing one permitted language suffices.
- **Trace** — FR-CMS-001 FR-CMS-002 FR-CMS-003 FR-CMS-007 · BR-CMS-001 BR-CMS-003 · Q42

### D06 Album placement

**Association entity · Internal** · Use of a photo within a particular gallery edition. Preserve order, captions and cover separately from reusable bytes.

- **Conceptual identifier** — Album placement reference
- **Required facts beyond identifier** · Display order, Is cover
- **Optional or conditional facts** · Caption
- **Derived** · —
- **History** — Retire an affected placement without losing other lawful uses. A cover must belong to the release.
- **Trace** — FR-CMS-007 FR-CMS-008 · BR-CMS-003 · Q42 Q47

### D07 Media asset

**Business entity · Restricted** · One reusable, identifiable version of a media or document object. Centralize metadata, purpose, approval and controlled reuse.

- **Conceptual identifier** — Media asset reference
- **Required facts beyond identifier** · Purpose, Media kind, Measured size, Classification, Clearance, Approval standing, Submitted at
- **Optional or conditional facts** · Withdrawn at, Soft deleted at, Purged at
- **Derived** · —
- **History** — Quarantine before use. Retain lineage, soft deletion, holds and authorized cleanup evidence. Bytes are external.
- **Trace** — FR-CMS-006 FR-CMS-007 FR-CMS-009 FR-SHR-009 · BR-CMS-003 BR-SHR-004 · Q28 Q29 Q31 Q33

### D08 Media subject

**Business entity · Restricted** · An identifiable or appropriately represented person concerned by media. Associate evidence without requiring an LDC account.

- **Conceptual identifier** — Media subject reference
- **Required facts beyond identifier** · Protected designation
- **Optional or conditional facts** · Representation basis
- **Derived** · —
- **History** — Use the minimum protected designation. Restrict linkage and review when a person withdraws or leaves.
- **Trace** — FR-CMS-008 FR-ID-008 · BR-CMS-003 BR-ID-003 · Q31 Q33 Q47

### D09 Depiction

**Association entity · Restricted** · One subject’s appearance in one asset. Review a shared photo for each affected person.

- **Conceptual identifier** — Depiction reference
- **Required facts beyond identifier** · Identified at, Identification basis
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve necessary evidence through withdrawal. Never infer consent from album visibility.
- **Trace** — FR-CMS-008 · BR-CMS-003 · Q31 Q47

### D10 Consent grant

**Business entity · Restricted** · Individual evidence of permission for defined media uses. Document the precise scope and the subject or representation.

- **Conceptual identifier** — Consent grant reference
- **Required facts beyond identifier** · Granted at, Evidence description, Authorized purpose
- **Optional or conditional facts** · Publication scope, Valid until
- **Derived** · —
- **History** — Keep grant terms, supporting evidence and dated changes under justified retention. Scope can cover several assets or uses.
- **Trace** — FR-CMS-008 · BR-CMS-003 · Q31 Q47

### D11 Consent withdrawal

**Business entity · Restricted** · A dated withdrawal of some or all consented use. Initiate review against affected published material.

- **Conceptual identifier** — Consent withdrawal reference
- **Required facts beyond identifier** · Withdrawn at, Affected scope, Evidence description
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve original grant and affected scope. Other subjects’ records remain independent.
- **Trace** — FR-CMS-008 · BR-CMS-003 · Q31 Q47

### D12 Publication review

**Association entity · Restricted** · Assessment of a media use after withdrawal or a removal request. Record removal, restriction or authorized privacy treatment.

- **Conceptual identifier** — Publication review reference
- **Required facts beyond identifier** · Opened at, Affected use, Disposition
- **Optional or conditional facts** · Action time, Residual exposure
- **Derived** · —
- **History** — Retain reviewed references, authority and disposition, including derivative and cache exposure.
- **Trace** — FR-CMS-008 FR-CMS-009 · BR-CMS-003 · Q31 Q33 Q47

### D13 Partner

**Business entity · Internal** · Organization or individual acknowledged by the club. Distinguish the relationship from translated public presentation.

- **Conceptual identifier** — Partner reference
- **Required facts beyond identifier** · Recognized name, Partner standing
- **Optional or conditional facts** · Relationship description
- **Derived** · —
- **History** — Preserve authorized sponsorship history independently of publication.
- **Trace** — FR-CMS-005 · BR-CMS-002 · Q31 Q40

### D14 Sponsorship

**Association entity · Restricted** · A specific contribution arrangement with a partner. Allow optional association to recognized finance without duplicating income.

- **Conceptual identifier** — Sponsorship reference
- **Required facts beyond identifier** · Contribution description
- **Optional or conditional facts** · Starts on, Ends on
- **Derived** · —
- **History** — Keep terms through their effective period. Public presentation excludes private finance.
- **Trace** — FR-CMS-005 FR-FIN-008 · BR-CMS-002 BR-FIN-003 · Q40 Q41

## E — Finance and accounting

### E01 Financial obligation

**Business entity · Financial** · Amount assessed to one student for an annual term or paid registration. Unify both debt kinds with exactly one originating source.

- **Conceptual identifier** — Financial obligation reference
- **Required facts beyond identifier** · Assessed amount, Assessed at
- **Optional or conditional facts** · —
- **Derived** · Outstanding, Satisfied
- **History** — Keep original quote, effective coverage and decisions after release. Do not discard a balance on cancellation.
- **Trace** — FR-FIN-001 FR-FIN-002 FR-FIN-003 FR-EVT-007 · BR-EVT-004 BR-FIN-001 · Q19 Q41 Q50 Q52

### E02 Annual fee edition

**Association entity · Financial** · Authorized annual dues price effective for a year. Separate changing policy from past assessments.

- **Conceptual identifier** — Annual fee edition reference
- **Required facts beyond identifier** · Dues amount, Effective from
- **Optional or conditional facts** · Effective until
- **Derived** · —
- **History** — Keep prior effective rates and preserve terms already assessed.
- **Trace** — FR-FIN-001 FR-GOV-004 · BR-FIN-001 BR-GOV-002 · Q07 Q41 Q43

### E03 Payment receipt

**Business entity · Financial** · Actual money received from one student. Preserve the monetary event independently of allocations and posting.

- **Conceptual identifier** — Receipt identity
- **Required facts beyond identifier** · Received amount, Received at, Method, Receipt reference, Recording time
- **Optional or conditional facts** · —
- **Derived** · Unallocated amount, Available remainder, Reserved for review, Returned total
- **History** — Retain original funds and evidence. Reconcile available, reserved, allocated and returned portions without double counting.
- **Trace** — FR-FIN-004 FR-FIN-006 FR-FIN-017 · BR-FIN-002 BR-FIN-007 · Q41 Q50 Q52

### E04 Payment allocation

**Association entity · Financial** · One portion of a receipt applied to an obligation. Identify exact coverage and refundable provenance.

- **Conceptual identifier** — Payment allocation reference
- **Required facts beyond identifier** · Allocated amount, Assigned at, Allocation standing
- **Optional or conditional facts** · Correction reason
- **Derived** · —
- **History** — Preserve original amount, time and authorized changes. Several installments may serve one debt.
- **Trace** — FR-FIN-017 FR-FIN-006 FR-FIN-011 · BR-FIN-002 BR-FIN-004 BR-FIN-007 · Q41 Q50 Q52

### E05 Payment verification

**Business entity · Financial** · Treasurer’s finding on a receipt and its examined allocations. Separate checked operational funds from accounting recognition.

- **Conceptual identifier** — Payment verification reference
- **Required facts beyond identifier** · Checked at, Finding, Evidence assessment
- **Optional or conditional facts** · Discrepancy reason
- **Derived** · —
- **History** — Keep each check, evidence, actor and outcome. Repeated checks cannot multiply a portion.
- **Trace** — FR-FIN-006 FR-FIN-003 · BR-FIN-001 BR-FIN-002 · Q49 Q50 Q52

### E06 Waiver proposal

**Association entity · Financial** · Treasurer’s justified request for partial or full relief of one debt. Separate proposed relief from an effective decision.

- **Conceptual identifier** — Waiver proposal reference
- **Required facts beyond identifier** · Proposed relief, Justification, Proposed at
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain every proposal including rejected and pending requests.
- **Trace** — FR-FIN-010 · BR-FIN-004 · Q16 Q41

### E07 Waiver decision

**Business entity · Financial** · Independent presidential disposition of a specific proposal. Count only approved noncash relief.

- **Conceptual identifier** — Waiver decision reference
- **Required facts beyond identifier** · Decision, Decision time
- **Optional or conditional facts** · Reason
- **Derived** · —
- **History** — Retain decision actor, time and amount by immutable proposal. New terms require a new proposal.
- **Trace** — FR-FIN-010 FR-FIN-003 · BR-FIN-001 BR-FIN-004 · Q16

### E08 Refund review

**Business entity · Financial** · Case evaluating return of funds for a specified obligation. Distinguish required review from actual authority to pay.

- **Conceptual identifier** — Refund review reference
- **Required facts beyond identifier** · Opened at, Review basis, Review standing, Amount under review
- **Optional or conditional facts** · Review due, Decision due, Pause review date
- **Derived** · —
- **History** — At unsatisfied expiry with received funds open once against affected allocations. Keep all later outcomes.
- **Trace** — FR-FIN-018 FR-FIN-011 FR-EVT-008 · BR-EVT-004 BR-FIN-004 BR-FIN-008 · Q18 Q19 Q52

### E09 Reviewed portion

**Association entity · Financial** · Amount of one original allocation considered in a refund case. Protect dues and unrelated event portions on mixed receipts.

- **Conceptual identifier** — Reviewed portion reference
- **Required facts beyond identifier** · Reviewed amount
- **Optional or conditional facts** · Review finding
- **Derived** · —
- **History** — Preserve examined money and its original allocation even while verification is pending. Never refund relief.
- **Trace** — FR-FIN-018 FR-FIN-011 · BR-FIN-004 BR-FIN-008 · Q50 Q52

### E10 Refund decision

**Business entity · Financial** · Recorded authorization or refusal following a review. Bound the amount that can actually be returned.

- **Conceptual identifier** — Refund decision reference
- **Required facts beyond identifier** · Decided at, Decision, Reason
- **Optional or conditional facts** · Authorized amount, Payout due
- **Derived** · —
- **History** — Retain successive independent presidential decisions, exact amounts and traced authority. Preserve refusals.
- **Trace** — FR-FIN-011 · BR-FIN-004 · Q16 Q18 Q52

### E11 Refund execution

**Business entity · Financial** · Actual monetary return under authorization. Reconcile real payout with original allocations.

- **Conceptual identifier** — Refund execution reference
- **Required facts beyond identifier** · Returned amount, Returned at, Payout evidence, Return method
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Require a distinct authorized treasury executor, evidence and original shares for each partial or full payout.
- **Trace** — FR-FIN-011 · BR-FIN-004 · Q41 Q52

### E12 Financial transaction

**Business entity · Financial** · A submitted or draft monetary effect proposed for accounting. Unify income, expense, refund and compensating effects.

- **Conceptual identifier** — Financial transaction reference
- **Required facts beyond identifier** · Direction, Nature, Amount, Description, Effective date, Review standing
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve terms reviewed and original history. A validated effect cannot be overwritten or deleted.
- **Trace** — FR-FIN-005 FR-FIN-007 FR-FIN-008 FR-FIN-009 · BR-FIN-002 BR-FIN-003 · Q16 Q41 Q49

### E13 Financial category

**Reference concept · Financial** · Financial classification for plans and movements. Group budget uses independently of event discovery.

- **Conceptual identifier** — Financial category reference
- **Required facts beyond identifier** · Classification label, Income proof required
- **Optional or conditional facts** · Active from, Retired on
- **Derived** · —
- **History** — Retire without rewriting past classification. Keep applicable income proof requirements.
- **Trace** — FR-FIN-005 FR-FIN-012 · BR-FIN-002 BR-FIN-005 · Q41 Q51

### E14 Supporting document

**Association entity · Financial** · Authorized evidential use of an asset for a financial submission. Keep proof purpose and access separate from the common file.

- **Conceptual identifier** — Supporting document reference
- **Required facts beyond identifier** · Evidence purpose, Attached at, Evidence standing
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve reviewed proof versions and supersession history under justified controls.
- **Trace** — FR-FIN-005 FR-FIN-007 FR-SHR-009 · BR-FIN-002 BR-FIN-003 BR-SHR-004 · Q28 Q29 Q31

### E15 Posting decision

**Business entity · Financial** · Independent presidential decision on one financial submission. Authorize or reject ledger recognition.

- **Conceptual identifier** — Posting decision reference
- **Required facts beyond identifier** · Decision, Decided at, Basis
- **Optional or conditional facts** · Discrepancy disposition
- **Derived** · —
- **History** — Preserve every decision, its terms and actor. Rejection after verification requires discrepancy review.
- **Trace** — FR-FIN-007 FR-FIN-008 · BR-FIN-003 · Q16 Q49

### E16 Ledger posting

**Business entity · Financial** · Official recognition of a single approved effect. Provide a nonduplicated basis for official totals.

- **Conceptual identifier** — Ledger posting reference
- **Required facts beyond identifier** · Posted at, Accounting date
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Immutable history. Correct only through separately approved compensating effects.
- **Trace** — FR-FIN-008 FR-FIN-009 FR-FIN-014 · BR-FIN-003 BR-FIN-006 · Q41 Q49

### E17 Financial correction

**Association entity · Financial** · Justified case relating an original posting to reversal and replacement effects. Explain the complete correction chain.

- **Conceptual identifier** — Financial correction reference
- **Required facts beyond identifier** · Opened at, Reason, Correction stage
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Keep original and corrective authorizations. Pending corrections leave official totals unchanged.
- **Trace** — FR-FIN-009 · BR-FIN-003 · Q41 Q49

### E18 Annual budget

**Business entity · Financial** · The club’s overall plan for an approved reporting year. Set the outer limit independently of subdivisions.

- **Conceptual identifier** — Annual budget reference
- **Required facts beyond identifier** · Period designation, Period start, Period end, Plan standing
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Keep past plans and revisions separate from annual membership policy.
- **Trace** — FR-FIN-012 FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E19 Category allocation

**Association entity · Financial** · Portion of an annual plan assigned to a financial category. Define the parent for event limits.

- **Conceptual identifier** — Category allocation reference
- **Required facts beyond identifier** · Allocation purpose
- **Optional or conditional facts** · —
- **Derived** · Undistributed
- **History** — Retain allocations and revised limits without adding to the plan.
- **Trace** — FR-FIN-012 FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E20 Event allocation

**Association entity · Financial** · Portion of one category allocation reserved for an event. Explain a nested event limit without tying the event to a single category.

- **Conceptual identifier** — Event allocation reference
- **Required facts beyond identifier** · Purpose
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve one parent per allocation. The same event may draw concurrently from multiple categories.
- **Trace** — FR-FIN-012 FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E21 Budget revision

**Business entity · Financial** · Dated edition of the authorized limit at one budget level. Preserve an initial limit and subsequent changes for comparisons.

- **Conceptual identifier** — Budget revision reference
- **Required facts beyond identifier** · Allocated limit, Effective at, Reason
- **Optional or conditional facts** · —
- **Derived** · Committed, Posted spend, Available
- **History** — One applicable edition per scope at evaluation. Keep history of every previous amount.
- **Trace** — FR-FIN-012 FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E22 Financial commitment

**Association entity · Financial** · Amount of expenditure reserved against a plan. Protect available limits while expense approval or posting is outstanding.

- **Conceptual identifier** — Financial commitment reference
- **Required facts beyond identifier** · Committed amount, Reserved at, Disposition
- **Optional or conditional facts** · Released at
- **Derived** · —
- **History** — Reserve on qualifying cleared submission. Release on refusal or withdrawal, or convert once at posting.
- **Trace** — FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E23 Expense distribution

**Association entity · Financial** · Portion of an expense attributed to a category and potentially a nested event allocation. Reconcile cost across reporting levels.

- **Conceptual identifier** — Expense distribution reference
- **Required facts beyond identifier** · Applied amount, Attributed at, Distribution basis
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Allow multiple reconciled shares. Preserve each approved breakdown and applicable revisions and recheck material changes.
- **Trace** — FR-FIN-012 FR-FIN-013 · BR-FIN-005 · Q41 Q51

### E24 Overrun request

**Business entity · Financial** · Proposed exception to a particular effective limit for a defined expense. Isolate consent for excess spending from ordinary transaction approval.

- **Conceptual identifier** — Overrun request reference
- **Required facts beyond identifier** · Requested excess, Submitted at, Justification
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve exact basis and amount. Changed terms cannot reuse a decision.
- **Trace** — FR-FIN-013 · BR-FIN-005 · Q16 Q41 Q51

### E25 Overrun decision

**Business entity · Financial** · Independent presidential response to the excess request. Permit only a specifically covered overrun.

- **Conceptual identifier** — Overrun decision reference
- **Required facts beyond identifier** · Finding, Decided at, Decision basis
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Retain approval or refusal, reviewed limit and scope.
- **Trace** — FR-FIN-013 · BR-FIN-005 · Q16 Q41

### E26 Financial report

**Business entity · Financial** · Scoped monthly or annual statement as of an agreed instant. Reproduce totals and disclosure scope independently of subsequent adjustments.

- **Conceptual identifier** — Financial report reference
- **Required facts beyond identifier** · Period kind, From date, Through date, As of, Report scope
- **Optional or conditional facts** · —
- **Derived** · Official net
- **History** — Retain issued statement parameters and exact as-of basis where required. Live dashboards remain calculations.
- **Trace** — FR-FIN-014 FR-FIN-015 FR-FIN-016 · BR-FIN-006 · Q31 Q40 Q41

### E27 Report export

**Association entity · Financial** · A request and its resulting authorized financial rendition. Track generation and safe retrieval against an exact statement.

- **Conceptual identifier** — Report export reference
- **Required facts beyond identifier** · Requested at, Format, Outcome
- **Optional or conditional facts** · Produced at
- **Derived** · —
- **History** — Pending may have no output. Retain outcome and recheck download rights even after generation.
- **Trace** — FR-FIN-015 · BR-FIN-006 · Q31 Q41

### E28 Receipt reconciliation

**Association entity · Financial** · One documented review or redistribution of part of a receipt. Explain residual funds and successive authorized corrections without inventing a debt.

- **Conceptual identifier** — Receipt reconciliation reference
- **Required facts beyond identifier** · Reviewed amount, Fund status, Reviewed at
- **Optional or conditional facts** · Instructions, Authorization evidence
- **Derived** · —
- **History** — Retain instructions, classification and prior actions. Wholly unmatched money remains outside the payout path.
- **Trace** — FR-FIN-017 FR-FIN-004 · BR-FIN-007 BR-FIN-002 · Q41 Q50 Q52

## S — Shared concepts

### S01 Historical actor

**Business entity · Restricted** · Protected attribution of an authorized individual or system operation. Keep justified accountability after operational account access ends.

- **Conceptual identifier** — Historical actor reference
- **Required facts beyond identifier** · Actor kind, Authority description
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Use a stable minimal attribution. A service never satisfies a human approval. Unlink only under qualified disposition.
- **Trace** — FR-SHR-007 FR-GOV-007 FR-ID-008 · BR-GOV-003 BR-ID-003 BR-SHR-003 · Q31 Q33

### S02 Audit event

**Business entity · Restricted** · Time-specific evidence of an administrative, access or security outcome. Explain a sensitive action without storing secret material.

- **Conceptual identifier** — Audit event reference
- **Required facts beyond identifier** · Occurred at, Action, Result, Subject description
- **Optional or conditional facts** · Reason, Authority exercised
- **Derived** · —
- **History** — Preserve authorized and denied attempts with protected attribution, subject to justified retention.
- **Trace** — FR-SHR-007 FR-GOV-007 · BR-GOV-003 BR-SHR-003 · Q31 Q33

### S03 Privacy request

**Business entity · Restricted** · Controlled case for account deletion, media removal or other authorized rights handling. Establish verified scope and track a response apart from the account.

- **Conceptual identifier** — Privacy request reference
- **Required facts beyond identifier** · Request kind, Received at, Requested scope, Case standing
- **Optional or conditional facts** · Authority evidence, Closed at
- **Derived** · —
- **History** — Retain case evidence as justified. Media subjects may request removal without accounts.
- **Trace** — FR-ID-008 FR-CMS-008 · BR-CMS-003 BR-ID-003 · Q31 Q33 Q47

### S04 Privacy disposition

**Association entity · Restricted** · Decision and action for one information scope under an applicable retention rule. Preserve justified treatment of each scope and its copies.

- **Conceptual identifier** — Privacy disposition reference
- **Required facts beyond identifier** · Information class, Decision basis, Action, Decided at, Affected scope, Trigger time
- **Optional or conditional facts** · Applied at, Review due, Completion evidence
- **Derived** · —
- **History** — Apply the purpose-specific policy to a request scope or a scheduled disposition. Record holds, copies and evidence of completion.
- **Trace** — FR-ID-008 FR-CMS-009 FR-SHR-010 · BR-CMS-003 BR-ID-003 BR-SHR-004 · Q31 Q33 Q47

### S05 Language

**Reference concept · Internal** · Supported publication and display language. Use common locale meanings for content and communication.

- **Conceptual identifier** — Language designation
- **Required facts beyond identifier** · —
- **Optional or conditional facts** · —
- **Derived** · Direction
- **History** — Support English as default, French and Arabic. Availability depends on actual authorized wording.
- **Trace** — FR-CMS-003 FR-SHR-002 · BR-CMS-001 BR-SHR-001 · Q42

### S06 Retention policy edition

**Business entity · Restricted** · One version of a retention rule for a purpose and category. Separate the approved rule from its application to a record or copy.

- **Conceptual identifier** — Retention policy edition reference
- **Required facts beyond identifier** · Policy version, Purpose, Information class, Trigger, Duration or end condition, Authority evidence, Disposition rule
- **Optional or conditional facts** · —
- **Derived** · —
- **History** — Preserve the applicable edition and evidence of authority. No effective rule without qualified confirmation.
- **Trace** — FR-ID-008 FR-SHR-010 · BR-ID-003 BR-SHR-004 · Q31 Q33

### S07 Retention hold

**Association entity · Restricted** · One authorized exception delaying disposition within a defined scope. Allow multiple justified holds to end independently.

- **Conceptual identifier** — Retention hold reference
- **Required facts beyond identifier** · Grounds, Effective from, Review due
- **Optional or conditional facts** · Released at
- **Derived** · —
- **History** — Review each exception and preserve release evidence. A hold on one scope cannot revive access or extend other scopes.
- **Trace** — FR-ID-008 FR-SHR-010 · BR-ID-003 BR-SHR-004 · Q31 Q33
