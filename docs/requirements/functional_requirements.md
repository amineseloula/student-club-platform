# Functional requirements and acceptance cases

This catalogue defines target behavior for LDC. Use [scope](scope.md) for terms, [rules](business_rules.md) for enforcement, [quality requirements](non_functional_requirements.md) for cross-cutting tests and [traceability](traceability_matrix.md) for each audit path, source decision and delivery task. The [permission matrix](../architecture/security_architecture.md) is preliminary. Every protected action also requires the shared identity, authorization, privacy and audit controls. Read access includes search, export, counts and associated objects.

- **P0** protects integrity, security or foundational workflows. **P1** completes the V1 experience. Both belong to V1. **P2** is conditional. Priorities and test procedures are proposed for planning. See [exclusions](scope.md) for deferred work.
- **REQ** refers to related Task 001 evidence, including incomplete or contradictory behavior. A dash means no direct evidence claimed. **BR** identifies the principal rule. Additional rules apply whenever their predicates match.
- Each **AT** is a planned acceptance test, including the stated failure case. Apply the preconditions, run the action, inspect returned and durable state and repeat with the denied actor or invalid input. Check that no unauthorized effect occurs. Check the current status of [question references](../decisions/open_questions.md) referenced by the rule before asserting any policy-dependent outcome. No test in this catalogue has been executed as an application test.
- Supporting details from prototypes such as copy, pin, filtering, dashboard fields and status labels are proposed parity criteria. They remain subject to explicit review. Permission names describe capabilities and confer no grant.

## A — Identity

### FR-ID-001 Institutional signup

**V1 · P0** · BR-ID-001 · Evidence REQ-004 REQ-006

- **Actor and permission** — Student via public enrollment
- **Preconditions** — No linked identity
- **Required behavior** — Accept institutional email/password and a required ESTIN identifier through a guarded creation path. Bind the account to stable internal identity, verify the mailbox and reconcile incomplete provisioning. Keep the original text and leading zeros. Apply configured ESTIN rules across current and documented legacy formats. Refer ambiguity to authorized review.
- **Failure** — Reject off-domain, absent or simultaneously assigned identifiers. Enrollment cannot create a duplicate person through a historical number.
- **AT-ID-001** — Try off-domain, missing and conflicting values. Two concurrent claims cannot activate the same identifier for different people. The person remains identifiable without using that number as an account key. Compare equivalent fixture spellings across two rule editions. Reject conflicting periods, retain the submitted text and leave an ambiguous case for review.

### FR-ID-002 Verify mailbox

**V1 · P0** · BR-ID-001 · Evidence REQ-004

- **Actor and permission** — Account holder with provider challenge
- **Preconditions** — Pending institutional mailbox
- **Required behavior** — Confirm ownership via Auth and resolve the current verified address before issuing student access. Recheck any address change.
- **Failure** — Expired confirmation or unverified change keeps access closed.
- **AT-ID-002** — Repeat with confirmed and unconfirmed sessions. Only a current confirmed institutional address passes the email gate.

### FR-ID-003 Student attestation

**V1 · P0** · BR-ID-001 · Evidence REQ-004 REQ-009

- **Actor and permission** — Student requesting for self and authorized board identity verifier
- **Preconditions** — Confirmed institutional mailbox, submitted identifier and evidence. No club application required
- **Required behavior** — Accept independent requests. Record evidence, scope, reviewer, outcome and time in a student verification history separate from membership applications. Publish a decision event for C. Allow one pending request per person and purpose. Keep submitted evidence, dated program and study level examined, policy version, reviewer, reason, decision and times. Preserve withdrawals and eligible corrected attempts.
- **Failure** — Deny unauthorized review and approval without required evidence. Mailbox confirmation alone cannot confer verified-student or member rights.
- **AT-ID-003** — Verify a student with no application. The board decision and history exist, with no membership or dues created. A mailbox-only account fails the student event gate. Race two requests of one purpose. Accept one pending attempt. Withdraw and retry. Change or retire the program and confirm the old reviewed label and level survive.

### FR-ID-004 Session lifecycle

**V1 · P0** · BR-ID-002 · Evidence REQ-001 REQ-089 REQ-036

- **Actor and permission** — Student or staff, own Auth session
- **Preconditions** — Institutional account
- **Required behavior** — Authenticate by email/password, restore or refresh session, resolve current profile and permissions, clear local identity and account caches on sign-out.
- **Failure** — Bad credentials, expired session or failed refresh require authentication again.
- **AT-ID-004** — Switch users on one browser and reload. Previous bookings and credentials never appear for the second user.

### FR-ID-005 Recover password

**V1 · P0** · BR-ID-002 · Evidence REQ-002 REQ-003

- **Actor and permission** — Account owner, valid recovery proof
- **Preconditions** — Recovery requested
- **Required behavior** — Use Auth-managed mail, approved callback and password update. Return a neutral request response.
- **Failure** — Expired or used proof cannot change password. No recovery secrets returned in ordinary API responses.
- **AT-ID-005** — Known and unknown emails produce equivalent public acknowledgment. Used recovery proof cannot be reused.

### FR-ID-006 Assurance and step-up

**V1 · P0** · BR-ID-002 · Evidence REQ-001

- **Actor and permission** — User, protected account action
- **Preconditions** — Session exists or MFA enrollment is pending
- **Required behavior** — Offer ordinary users MFA. Require enrollment and appropriate assurance for privileged accounts. Gate critical operations on verified fresh proof.
- **Failure** — Missing, stale or insufficient proof blocks the action without removing ordinary MFA choice.
- **AT-ID-006** — Exercise ordinary access, privileged login without MFA and critical action after stale proof. Only appropriate assurance permits each.

### FR-ID-007 Personal profile

**V1 · P1** · BR-ID-003 · Evidence REQ-016 REQ-019

- **Actor and permission** — Verified account owner, profile.self
- **Preconditions** — Own record exists
- **Required behavior** — Allow personal fields only. Route mailbox changes through confirmation and academic identifier changes through FR-ID-009. Limit personal summaries to their owner.
- **Failure** — Reject edits to verified academic identity, grants, status or approval through profile payloads.
- **AT-ID-007** — An owner updates their biography but cannot rewrite their verified number. Another person can neither read nor change the profile.

### FR-ID-008 Deletion request

**V1 · P0** · BR-ID-003 · Evidence REQ-023 REQ-092

- **Actor and permission** — Account owner requesting, authorized privacy operator processing
- **Preconditions** — Verified deletion request, purpose and retention review
- **Required behavior** — Track the request and revoke authentication and application access. Coordinate profile and media removal, anonymization or detachment with D and shared privacy services. Preserve consistent, necessary and legally justified financial, mandate, approval and audit history with minimal identifying links. Classify by purpose, dependency and authorized schedule edition. Record trigger, end condition, justified holds with review dates and disposition evidence for each scope. Protect recoverable links and coordinate messages, derivatives, exports and restored copies.
- **Failure** — Block unauthorized processing and unjustified disclosure. An unresolved hold defers affected disposal only. No automatic indefinite retention.
- **AT-ID-008** — Process a former treasurer’s case. Existing sessions lose access. Unneeded identifiers disappear, authorized historical references reconcile and a restore cannot reinstate disposed access. Apply different confirmed fixture rules to two classes. A hold delays only one. Verify actor separation and evidence after authorized detachment, with no access restored.

### FR-ID-009 Academic identifier changes

**V1 · P0** · BR-ID-004 · Evidence —

- **Actor and permission** — Authorized academic identity reviewer, verified change authority
- **Preconditions** — Identified person, documented evidence and applicable assignment periods
- **Required behavior** — Verify changes, close the prior assignment and preserve each identifier, validity period, evidence, actor and decision time. Keep the same internal identity, account, permanent LDC number and annual history. Permit verified historical reassignment if legitimate reuse occurs. Preserve original text, versioned comparison and approved equivalences across formats. Route uncertain matches for authorized review.
- **Failure** — Deny unverified changes and overlapping assignments of the same value to different people. Never infer identity from a past match.
- **AT-ID-009** — Change a number, inspect both periods and unchanged links, then race conflicting assignments. Reject overlap. A verified later non-overlapping reassignment cannot transfer past records. Try a zero-prefixed equivalent in a legacy format. Deny concurrent use, retain original spellings and verify no transfer of history.

## A — Governance and annual membership

### FR-GOV-001 Admission and reapplication

**V1 · P0** · BR-GOV-001 · Evidence REQ-004 REQ-005 REQ-007 REQ-008

- **Actor and permission** — Verified student, applications.self
- **Preconditions** — No conflicting open request under agreed policy
- **Required behavior** — Allow an optional, explicit membership request for a year after student verification. Keep identity review separate. Show own application status and allow a new attempt after rejection. Permit one pending attempt per person, purpose and target year. Preserve statement, program, level, policy, evidence and applicable terms acceptance. Allow correction after withdrawal or refusal within windows without a lifetime cap.
- **Failure** — Invalid or unauthorized requests create no annual term and cannot erase prior outcomes.
- **AT-GOV-001** — A verified nonmember can skip application. Reject a later attempt and reapply. Both attempts, account and independent verification survive. Race duplicate attempts. Withdraw, correct and resubmit with new terms. Inspect both versions and reject a duplicate approved term.

### FR-GOV-002 Review requests

**V1 · P0** · BR-GOV-001 · Evidence REQ-009 REQ-010 REQ-011

- **Actor and permission** — Authorized board reviewer, membership.review
- **Preconditions** — Pending application or renewal
- **Required behavior** — Check independent identity verification, record board decision, establish the approved annual term and create its E assessment once. Publish the outcome to C. Rejection preserves account and identity history. Keep reviewer, reason and times. Allow a timely pending application to be decided after intake closes within its target year. The term takes effect at the later of approval and year start.
- **Failure** — Neither identity verification nor dues satisfaction replaces approval. Nonpending or competing decisions cannot create another term.
- **AT-GOV-002** — Race approval and rejection. Exactly one decision wins. Only approval creates a term and assessment. Replaying the decision cannot duplicate the notice intent. Try a post-close decision for an on-time applicant in the same year. Verify pending rights are absent and no rights predate approval or year start.

### FR-GOV-003 Renew and retain number

**V1 · P0** · BR-GOV-001 · Evidence REQ-012

- **Actor and permission** — Existing student, renew.self then board review
- **Preconditions** — Prior membership, target academic year
- **Required behavior** — Require an explicit request and fresh approval every year. Reuse permanent number and preserve prior membership and decisions. Admit former members after a gap through the configured windows, using the permanent number. A pending renewal never extends the prior term.
- **Failure** — No automatic renewal. Duplicate approval cannot create a second number or term.
- **AT-GOV-003** — Approve two successive years and repeat the second command. One number, two historical terms and one current term result. Skip a year and approve late in the following year. Verify no gap privileges and activation from approval.

### FR-GOV-004 Club calendar and settings

**V1 · P1** · BR-GOV-002 · Evidence REQ-066 REQ-067 REQ-088

- **Actor and permission** — Authorized configuration staff, configuration.manage
- **Preconditions** — One club, validated period policy
- **Required behavior** — Maintain identity, year, terms and closures with reviewed boundaries. Supply effective year to B and E and approved public fields to D. Configure regular and late intake windows with reviewed late criteria and dates for each academic year.
- **Failure** — Reject reversed periods, stale revisions and invalid ranges.
- **AT-GOV-004** — Edit a term and verify consumers see the same year. Rejected dates leave all prior periods intact. For each window accept the exact opening, reject at its closing under that window and check late criteria separately.

### FR-GOV-005 Membership standing and directory

**V1 · P0** · BR-GOV-002 · Evidence REQ-012 REQ-013 REQ-015 REQ-080

- **Actor and permission** — Authorized board directory reader or owner of own status
- **Preconditions** — Student and term history exist
- **Required behavior** — Resolve active standing by approved term and year. Read E’s separate annual satisfaction result based on verified allocations and approved waivers. Limit directory and history to authorized fields.
- **Failure** — Deny out-of-scope directory and export access. Unpaid dues alone cannot suspend membership. An event balance cannot settle dues.
- **AT-GOV-005** — An unpaid active member passes a member-only gate. Verified partial dues plus approved relief can satisfy the correct year before posting. Paying alone never grants membership.

### FR-GOV-006 Manage dated grants

**V1 · P0** · BR-GOV-003 · Evidence REQ-014 REQ-015

- **Actor and permission** — Current president, roles.manage with step-up
- **Preconditions** — Eligible target, role within authority
- **Required behavior** — Add or end a management grant without replacing other roles. Record interval, issuer and change history. Require privileged MFA.
- **Failure** — Role selector alone grants nothing. Reject unpermitted changes or stale authority.
- **AT-GOV-006** — Give one member two roles, end one and reuse an older session. Only the remaining valid permissions work.

### FR-GOV-007 Governance history

**V1 · P0** · BR-GOV-003 · Evidence REQ-084 REQ-085

- **Actor and permission** — Authorized auditor, audit.read
- **Preconditions** — Scoped audit access
- **Required behavior** — Read filtered, paginated role, review, mandate and security history with times, actor, reason where applicable and permitted export.
- **Failure** — Unauthorized fields or scopes never appear, including in counts or exports.
- **AT-GOV-007** — Trace one revoked grant through actor and period filters. A member cannot retrieve this audit.

### FR-GOV-008 Mandate administration

**V1 · P0** · BR-GOV-004 · Evidence REQ-012 REQ-022

- **Actor and permission** — Authorized incumbent or separately approved bootstrap authority
- **Preconditions** — Configured start and end, no conflicting interval
- **Required behavior** — Maintain mandate dates and preserve previous holders and assignments. Gate the first mandate behind Q04. Keep the incumbent until the configured end unless formally terminated. Suspend presidential actions on eligibility loss pending authorized adjudication. Block vacancy actions until controlled recovery under confirmed authority.
- **Failure** — Reject invalid or conflicting periods and unapproved bootstrap.
- **AT-GOV-008** — Attempt overlapping intervals and unprivileged first assignment. Both are denied. Prior terms remain readable. Lose eligibility mid-term and deny a privileged action. Let a term end without an installed successor. No auto-extension, board promotion or vacancy action is permitted.

### FR-GOV-009 Controlled succession

**V1 · P0** · BR-GOV-004 · Evidence —

- **Actor and permission** — Incumbent proposes, named eligible successor accepts, both MFA
- **Preconditions** — Current mandate and specific transfer proposal
- **Required behavior** — Bind explicit acceptance to candidate and dates. Recheck eligibility and proof, end old authority and activate new authority at agreed boundary, audit both. Check verified identity and active membership at nomination, acceptance and installation. Record check evidence and revalidate MFA. Close stale, declined, expired or failed offers. Audit controlled account recovery separately.
- **Failure** — Decline, changed candidate, stale consent, competing transfer or failed MFA must not activate a successor.
- **AT-GOV-009** — Race two accepted proposals. At most one transition commits, no overlapping president and previous assignments remain historically intact. Test lapse at each checkpoint, changed dates, expired offer, failed MFA and lost account access. None creates a substitute or a fabricated response. Unpaid dues alone leave standing intact.

## B — Events and reservations

### FR-EVT-001 Event authoring

**V1 · P1** · BR-EVT-001 · Evidence REQ-030 REQ-031 REQ-032 REQ-033 REQ-068

- **Actor and permission** — Authorized event staff, events.edit
- **Preconditions** — Valid category and permitted cover
- **Required behavior** — Maintain title, category, itinerary, location, schedule, requirements, capacity mode, price mode, eligibility, waiting list, deadlines and certificate option. Copy into a new draft with no registrations.
- **Failure** — Invalid capacity, negative amount or unsafe cover cannot reach publication.
- **AT-EVT-001** — Copy an event, edit its itinerary and switch finite/unlimited modes. Source and registrations remain unchanged.

### FR-EVT-002 Publish and discover

**V1 · P0** · BR-EVT-001 · Evidence REQ-028 REQ-029 REQ-031

- **Actor and permission** — President or authorized board, events.publish. Visitor reads
- **Preconditions** — Publishable event and actor authority
- **Required behavior** — Release valid version and expose searchable public cards, calendar and detail by stable identifier. Show registration availability separately.
- **Failure** — Reject missing required terms and deny direct draft lookup even when its ID is known.
- **AT-EVT-002** — Verify a draft is absent from search, detail and home. A published full event remains visible with correct availability.

### FR-EVT-003 Evaluate eligibility

**V1 · P0** · BR-EVT-002 · Evidence REQ-035 REQ-036 REQ-080

- **Actor and permission** — Verified student acting for self
- **Preconditions** — Published event accepting requests
- **Required behavior** — Use current A verification without requiring a membership application for the all-student gate. Require active annual standing for member events and additionally E’s relevant annual satisfaction for dues-gated events.
- **Failure** — Deny absent required facts. A verified nonmember cannot enter member-only events. Never use an unrelated year or a posting flag as dues status.
- **AT-EVT-003** — Compare a verified nonmember, an active unpaid member and an active member covered by verified allocations and approved relief. Only the last passes all three gates, even with posting pending.

### FR-EVT-004 Allocate individual seat

**V1 · P0** · BR-EVT-002 · Evidence REQ-035 REQ-039 REQ-040

- **Actor and permission** — Eligible student, own registration
- **Preconditions** — Valid availability and unique request
- **Required behavior** — Atomically allocate one free confirmation or paid hold under configured capacity. Unlimited mode has no artificial numeric ceiling. Return own state and stable reference.
- **Failure** — A full event without queue rejects. Repeated requests cannot consume another seat or create team entries.
- **AT-EVT-004** — Race two students for one remaining place, then replay winner. One live seat results. Repeat in unlimited mode and both qualify.

### FR-EVT-005 Eligible waiting list

**V1 · P0** · BR-EVT-003 · Evidence REQ-037 REQ-038

- **Actor and permission** — Student joining, B worker promoting
- **Preconditions** — Finite full event with waiting enabled
- **Required behavior** — Assign durable arrival order without consuming a seat. On release promote the earliest currently eligible student exactly once into a hold or confirmation and tell C. Break arrival ties by durable order. A temporary skip retains rank while queued. Permitted reentry after withdrawal or expiry joins the tail while open. Cap each promoted payment window at the final admissible time.
- **Failure** — No duplicate promotion, queue bypass or premature notification. Stop promotion for a cancelled event.
- **AT-EVT-005** — Expire a partial hold while a newcomer arrives. With the first waiter ineligible, the second receives the released seat once. One promotion intent survives retries. Tie arrivals, skip and requalify the first, then compare withdrawal and reentry. Check a capped interval and deny paid promotion at zero remaining time.

### FR-EVT-006 Cancel own registration

**V1 · P0** · BR-EVT-003 · Evidence REQ-035 REQ-039

- **Actor and permission** — Reservation owner, cancellation.self
- **Preconditions** — Live registration before cancellation cutoff
- **Required behavior** — Cancel once, invalidate its ticket, release seat, reconcile any obligation with E, coordinate eligible promotion where still permitted and suppress obsolete reminders. Preserve actor, time, reason and terms. Review actual payment under the published withdrawal terms. Deduct only documented approved amounts and protect unrelated portions.
- **Failure** — At or after cutoff or for another owner deny. No automatic financial deletion.
- **AT-EVT-006** — Cancel twice just before cutoff and repeat at cutoff using another fixture. One release and promotion, late request denied. Withdraw before cutoff on a mixed receipt. Exclude dues and waived amounts from the refund basis. Deny at equality.

### FR-EVT-007 Paid hold and confirmation

**V1 · P0** · BR-EVT-004 · Evidence REQ-039 REQ-040

- **Actor and permission** — Eligible student and B consuming E’s satisfaction decision
- **Preconditions** — Valid paid hold, event quote, deadline and current eligibility
- **Required behavior** — Request one E obligation. Confirm once only if verified allocations plus approved waivers fully satisfy it, eligibility and capacity still hold, and the reservation remains valid and timely. Notify C and enable one ticket under event rules without waiting for financial posting. Require full verified allocations plus approved relief strictly before the due instant, with a final eligibility check.
- **Failure** — Partial coverage, pending relief and unverified amounts cannot complete the obligation. Late funds cannot revive an expired or cancelled hold. A failed assessment cannot leave an unmanaged seat.
- **AT-EVT-007** — Cover 2,000 DZD with 1,500 verified and 500 approved relief. Pending waiver blocks confirmation. Approval enables one timely confirmation and ticket despite posting pending. Replay and repeat on cancelled or expired holds with no new confirmation. Compare coverage one instant before, at and after the deadline. Only the first can confirm. A tie expires once, preserving received funds.

### FR-EVT-008 Expire unsatisfied hold

**V1 · P0** · BR-EVT-004 · Evidence —

- **Actor and permission** — B expiry worker invoking E with restricted authority
- **Preconditions** — Paid hold due under its configured deadline
- **Required behavior** — Atomically recheck reservation and E allocations, verification and waivers. If still short, expire once, release capacity, invalidate obsolete work and open one E review for money received against this reservation. Preserve payments. Promote eligible FIFO or commit protected promotion work. Notify C. Include late and unverified evidence in reconciliation without reviving a seat. Recheck promotion eligibility and stop paid promotion if no positive interval remains.
- **Failure** — No automatic refund or duplicate release. Skip confirmed or cancelled holds. Serialize concurrent coverage changes. Late money alone cannot restore a seat.
- **AT-EVT-008** — Race two expiry attempts against 800 DZD received on a 2,000 DZD hold. Expect one release, one linked review for 800, preserved payment, eligible promotion and no payout. Zero receipts produce no paid amount to review. Race full satisfaction and prohibit conflicting outcomes. Race late verification with expiry. A replay adds no second review and an unverified receipt remains evidenced.

### FR-EVT-009 Event cancellation and changes

**V1 · P1** · BR-EVT-004 · Evidence REQ-034

- **Actor and permission** — President or explicitly authorized event operator
- **Preconditions** — Existing event with dependent reservations
- **Required behavior** — Apply approved cancellation terms, stop new bookings and reminders, invalidate affected tickets, route refund cases to E and notices to C. Record cancellation actor, grounds, time and terms. Stop registrations and promotion. Review full remaining event cash by default on club cancellation. Deductions require approved documented terms.
- **Failure** — Reject unauthorized or inconsistent reductions. Do not drop payment history.
- **AT-EVT-009** — Cancel a populated event twice. No new booking, duplicate refund request or stale reminder survives reconciliation. Compare an authorized operator with an unauthorized publisher. No promotion occurs on closure. An unrelated receipt portion and noncash waiver stay outside the review.

### FR-EVT-010 Own bookings and ticket

**V1 · P0** · BR-EVT-005 · Evidence REQ-039 REQ-040 REQ-041

- **Actor and permission** — Owner, booking.self
- **Preconditions** — Own history or live confirmation
- **Required behavior** — Show own booking status and one valid unique QR credential per entitled confirmation. Recheck before issuance and retrieval. Reuse the same valid ticket on retry.
- **Failure** — Deny cross-owner access, duplicate live issuance or ticket creation from satisfaction alone. Rejected financial posting alone cannot silently cancel a confirmed booking.
- **AT-EVT-010** — Race two requests for one confirmed registration. Return one valid ticket identity. Distinct bookings have distinct tickets, unauthorized access fails and cancellation invalidates admission.

### FR-EVT-011 Roster and attendance

**V1 · P0** · BR-EVT-005 · Evidence REQ-037 REQ-038 REQ-042 REQ-043

- **Actor and permission** — Authorized check-in staff, attendance.record
- **Preconditions** — Event-specific roster grant and valid confirmed booking
- **Required behavior** — Show scoped roster and queue. Redeem QR or identify person manually with reason and same eligibility, record time, method and operator. Restrict exports separately.
- **Failure** — Deny mismatched bookings, missing authority and repeat admissions. Preserve original record.
- **AT-EVT-011** — Race scan and manual submission. One present result, one repeat outcome. Another event roster contains none of these entries.

### FR-EVT-012 Optional feedback

**V1 · P1** · BR-EVT-006 · Evidence REQ-044

- **Actor and permission** — Attending student, own eligibility
- **Preconditions** — Confirmed participation and present attendance
- **Required behavior** — Accept optional review, validate rating, recommendation and comment when supplied. Prefer anonymous feedback. Check and consume eligibility exactly once per qualifying attendance, separately from event-scoped content. Hide identity from ordinary staff and assess text, timing, identifiers and correlation risks before claiming anonymity.
- **Failure** — Reject out-of-range score and ineligible participant. Reject repeat use of the same attendance.
- **AT-EVT-012** — A present participant can submit or abstain. A merely registered student is denied, and abstention never blocks a certificate. Race two responses and accept one. Ordinary staff receive no author identity or link to an eligibility record. Check correlation risks including timestamps. Keep edits gated pending Q21.

### FR-EVT-013 Certificate

**V1 · P1** · BR-EVT-006 · Evidence REQ-045

- **Actor and permission** — Attending student, own certificate
- **Preconditions** — Event enabled certificates and attendance verified
- **Required behavior** — Generate or retrieve authorized proof from current participation and approved event data. Allow at most one effective proof per qualifying attendance. Preserve issue, suspension on dispute, revocation on confirmed loss and replacement after authorized revalidation. Generate a PDF on demand where retention and reproducibility permit.
- **Failure** — Deny disabled or absent participant, recheck suspended or revoked eligibility under D030.
- **AT-EVT-013** — Compare enabled, disabled, absent and wrong-owner requests. Only eligible own proof is delivered. Dispute attendance and block access. Confirm loss and revoke. After authorized revalidation issue a replacement and keep the prior history. No response is required.

## C — Communication and notifications

### FR-COM-001 Announcement lifecycle

**V1 · P0** · BR-COM-001 · Evidence REQ-046 REQ-047 REQ-049 REQ-050

- **Actor and permission** — Authorized author, communications.edit and publisher with communications.publish
- **Preconditions** — Target and valid content ready for release
- **Required behavior** — Create or revise draft, schedule, publish or archive. Support pinning and copying as fresh draft. Validate image/PDF references through D. Pin the exact approved edition, keep edits separate, require fresh scheduling approval on replacement and invalidate obsolete work.
- **Failure** — Deny early publication, invalid time, invalid attachment or unauthorized publisher.
- **AT-COM-001** — Schedule a draft, change it, retry old job and publish the approved revision. No premature release and exactly one active publication. Replace a scheduled edition and run obsolete work. It cannot release either draft or replacement. Recheck publisher and assets at the authorized release.

### FR-COM-002 Audience resolution

**V1 · P0** · BR-COM-001 · Evidence REQ-048 REQ-051

- **Actor and permission** — Authorized publisher or C scheduler
- **Preconditions** — Frozen release version with public, verified, active, selected-role or event-participant target
- **Required behavior** — Resolve current targets through A/B, create immutable release snapshot and one delivery intent per applicable recipient/channel. Handle anonymous public visibility separately. Union all criteria and retain all matches per person. Participant selection includes only confirmed registrations. Separate public visibility from targeted notices and require public clearance for all public wording and assets.
- **Failure** — Invalid role or missing event fails release. Never enumerate anonymous visitors as accounts.
- **AT-COM-002** — Change membership before and after release. Snapshot reflects release time. A person matching two selected roles appears once. Match one student by two roles and a confirmed event. Keep three grounds and one recipient. Exclude waiting, temporary and cancelled registrations. Reject a mixed public release with a restricted file.

### FR-COM-003 Feed and attachments

**V1 · P0** · BR-COM-001 · Evidence REQ-049 REQ-051 REQ-052

- **Actor and permission** — Public visitor or currently entitled restricted reader
- **Preconditions** — Published and visible version
- **Required behavior** — Serve authorized posts and attachments after fresh checks. Persist individual read state and derive permitted counts. For restricted reads require original inclusion and current qualification for at least one original ground. Permit requalification. Use a new edition to target new recipients.
- **Failure** — Revoked entitlement denies later detail and attachment access despite snapshot. No draft or archived leak.
- **AT-COM-003** — Remove a recipient's grant. Snapshot remains, a fresh restricted file request fails and another authorized reader remains unaffected. Lose all grounds, regain one and read again. A later joiner with no original match remains denied. Check attachments and personal state.

### FR-COM-004 Preferences

**V1 · P0** · BR-COM-002 · Evidence REQ-017

- **Actor and permission** — Account holder, own preferences
- **Preconditions** — Signed-in owner and classified template
- **Required behavior** — Persist optional choices by category/channel. Explain fixed essential messages, enforce at dispatch.
- **Failure** — Reject attempts to disable essentials or change another person's settings.
- **AT-COM-004** — Opt out of optional announcements. No matching optional send is made, essential registration notice is still eligible.

### FR-COM-005 Notification history

**V1 · P1** · BR-COM-002 · Evidence REQ-053 REQ-054

- **Actor and permission** — Recipient, notifications.self
- **Preconditions** — Personal notification exists
- **Required behavior** — List history, filter unread, mark one or all read or unread within owner scope, authorize linked destination separately.
- **Failure** — Reject other recipients' IDs. Repeated updates cannot inflate counts.
- **AT-COM-005** — Mark a message read and reload, reverse it, then use read-all. Only that user's history and count change.

### FR-COM-006 Deliver messages

**V1 · P0** · BR-COM-002 · Evidence REQ-091

- **Actor and permission** — C dispatcher and scoped worker
- **Preconditions** — Committed A, B or E event and applicable delivery policy
- **Required behavior** — Consume student verification and membership decisions, payment verification, waiver decisions, registration confirmation, expiry, promotion and refund review updates. Deliver applicable in-app and email messages with minimal references, preserving attempt history. Resolve current state with the owning module.
- **Failure** — No message may authorize, post, confirm or refund. Retry safely, surface uncertain delivery and restrict permanent failures. Email can repeat.
- **AT-COM-006** — Replay each event. Expect one logical item per intended recipient and channel, tracked attempts and unchanged source state. A refund review notice cannot claim repayment.

### FR-COM-007 Event reminders

**V1 · P1** · BR-COM-002 · Evidence REQ-091

- **Actor and permission** — Authorized event operator configuring, C scheduling
- **Preconditions** — Eligible reservation and upcoming activity
- **Required behavior** — Schedule configurable offsets defaulting to 24 hours and 1 hour before local start, update or cancel on event or booking changes.
- **Failure** — Stale version, cancelled reservation or disabled optional channel suppresses pending work.
- **AT-COM-007** — With a controlled clock verify both default due times, then move the event and cancel. Old jobs send nothing.

### FR-COM-008 Public inquiry

**V1 · P1** · BR-COM-003 · Evidence REQ-024 REQ-025

- **Actor and permission** — Visitor, public submit only
- **Preconditions** — Name, reply address, subject, message and applicable consent
- **Required behavior** — Validate, rate-limit, persist inquiry and acknowledgment. Expose no inbox content to sender.
- **Failure** — Invalid input or failed persistence returns genuine error, never fallback success.
- **AT-COM-008** — Submit once, retry with same request key and query as staff. One record exists and anonymous listing fails.

### FR-COM-009 Inbox and correspondence

**V1 · P1** · BR-COM-003 · Evidence REQ-025 REQ-026 REQ-027

- **Actor and permission** — Authorized staff, inbox.read and inbox.reply
- **Preconditions** — Thread within authorized scope
- **Required behavior** — Filter, inspect, mark status and send a tracked reply. Associate replies, follow-ups, sender, time, direction and outcome with the same conversation. Keep shared handling distinct from authorized staff progress in one stable thread. Preserve ordered items and attempts. Match replies using trusted references and provider evidence. Send uncertain matches to authorized manual review.
- **Failure** — No mailto-only success. Preserve failed attempts and deny unrelated reads.
- **AT-COM-009** — Send reply, simulate delivery failure then retry and record an inbound follow-up. Authorized history shows the ordered exchange and status. Two staff members see independent progress. Reject a pointer into another thread. Keep two same-subject visitors separate, retain failures and send conflicting references to review.

## D — CMS and media

### FR-CMS-001 Structured editing

**V1 · P1** · BR-CMS-001 · Evidence REQ-021 REQ-055 REQ-056 REQ-057 REQ-064 REQ-066

- **Actor and permission** — Authorized CMS editor, content.edit
- **Preconditions** — Predefined content type and locale
- **Required behavior** — Manage home, mission, objectives, contact information, FAQs, articles and news. Support featured and related items with visible links only.
- **Failure** — Unknown section or unsafe rich text fails validation.
- **AT-CMS-001** — Save a FAQ, mission and featured article. Link to a draft and verify no public draft link appears.

### FR-CMS-002 Versioned publishing

**V1 · P0** · BR-CMS-001 · Evidence REQ-057 REQ-058 REQ-064 REQ-065

- **Actor and permission** — President or authorized CMS editor, content.publish
- **Preconditions** — Valid reviewed version and release time
- **Required behavior** — Save draft, schedule, publish and archive approved versions. Restore by creating a new revision with provenance, subject to publication checks. Each revision changes one locale. Pin exact released versions, isolate unpublished edits, reapprove scheduled replacements and invalidate obsolete work. Recheck current publishing authority and asset clearance.
- **Failure** — Reject competing version or unauthorized change. Obsolete publication jobs cannot release a replaced version.
- **AT-CMS-002** — Publish twice, restore the first version as a third revision and archive. All history remains and public visibility follows release state. Change one language without disturbing the others. Retry superseded work, reject stale approval and restore a prior wording with fresh provenance.

### FR-CMS-003 Languages and fallback

**V1 · P1** · BR-CMS-001 · Evidence REQ-018 REQ-064

- **Actor and permission** — Editor writing translations, visitor choosing locale
- **Preconditions** — At least one releasable translation
- **Required behavior** — Permit single-language release. Default English, support French and Arabic RTL, resolve only published authorized variants with English preferred fallback. Try requested, English, French and Arabic in that order. Skip repeats, unavailable and unauthorized variants. Apply direction to the displayed language.
- **Failure** — Missing translation never exposes a draft or bypasses media checks.
- **AT-CMS-003** — Request missing French with English published, then test Arabic-only content with an English draft. Return English then Arabic with correct direction. Request missing English with French and Arabic released. French wins. Remove French and check Arabic RTL. No draft appears.

### FR-CMS-004 Leadership display

**V1 · P1** · BR-CMS-002 · Evidence REQ-022 REQ-064

- **Actor and permission** — Public reader, D consuming approved fields from A
- **Preconditions** — Effective dated assignment and explicit permission to expose fields
- **Required behavior** — Generate committee presentation from current mandates and grants without editing governance through CMS.
- **Failure** — No private data or expired office presented as current.
- **AT-CMS-004** — Advance clock through succession. Public holder changes once, no student identifier or private contact exposed.

### FR-CMS-005 Partners and sponsors

**V1 · P1** · BR-CMS-002 · Evidence REQ-057 REQ-073

- **Actor and permission** — Authorized editor with finance-link grant when needed
- **Preconditions** — Approved public details and optional E reference
- **Required behavior** — Manage localized profiles and approved logos. Link financial sponsorship optionally through E without generating a second movement.
- **Failure** — Reject unauthorized reference. Financial details remain restricted.
- **AT-CMS-005** — Publish partner without money and sponsor with existing reference. E ledger count stays unchanged and public response omits private terms.

### FR-CMS-006 Reusable asset

**V1 · P0** · BR-CMS-003 · Evidence REQ-033 REQ-049 REQ-059 REQ-075

- **Actor and permission** — Authorized uploader, permission on parent resource
- **Preconditions** — Approved purpose and upload intent
- **Required behavior** — Register metadata in PostgreSQL and private quarantined bytes in Storage. Link approved versions by reference to authorized records with explicit classification.
- **Failure** — No unsafe file, orphan reference or accidental visibility widening.
- **AT-CMS-006** — Reuse a safe image twice, remove one link and keep the other. A private financial document cannot become public via CMS.

### FR-CMS-007 Albums and photographs

**V1 · P1** · BR-CMS-003 · Evidence REQ-060 REQ-061 REQ-062 REQ-063

- **Actor and permission** — Gallery editor and authorized reader
- **Preconditions** — Album policy and approved assets
- **Required behavior** — Create public or restricted album, optionally associate event, order photos, edit captions and select a contained cover. Respect access on derivatives. Require explicit current authorization for restricted albums and independent individual photograph consent where applicable.
- **Failure** — Reject wrong-album cover or unauthorized viewing. Repair empty cover on removal.
- **AT-CMS-007** — Open public and restricted albums as a visitor and permitted reader. Remove last photo and verify cover disappears. A confirmed participant without album rights is denied. Grant rights and withdraw one depicted subject’s consent. The affected use is restricted.

### FR-CMS-008 Consent and takedown

**V1 · P0** · BR-CMS-003 · Evidence REQ-060 REQ-092

- **Actor and permission** — Identified or appropriately represented subject and authorized consent reviewer
- **Preconditions** — Scoped evidence or withdrawal concerning an existing subject and publication
- **Required behavior** — Preserve individual evidence, scope, grant and withdrawal dates. Relate multiple subjects to a photo and one consent to several assets or a defined scope. On withdrawal review all affected releases, references and derivatives. Remove or apply authorized privacy-preserving treatment and record disposition.
- **Failure** — Album permission alone cannot establish individual consent. Deny unauthorized release or treatment. Preserve other subjects’ history. Account for caches and prior links.
- **AT-CMS-008** — Withdraw one person’s consent on a shared photo used twice. Verify both uses enter review and are removed or appropriately treated, original exposure is restricted and the other person’s evidence survives.

### FR-CMS-009 Asset retirement

**V1 · P0** · BR-CMS-003 · Evidence REQ-063

- **Actor and permission** — Authorized owner and restricted cleanup worker
- **Preconditions** — Reviewed removal, retention and link state
- **Required behavior** — On withdrawal, removal or A’s account-deletion request, identify affected uses, restrict disallowed publication and soft-delete or anonymize eligible material. Check dependencies, lawful holds and retention before permanent cleanup. Preserve necessary consent history.
- **Failure** — Block destruction of protected evidence and unintended disclosure. No promise of recall for prior downloads.
- **AT-CMS-009** — Repeat cleanup for held, referenced and eligible assets. Purge only eligible material once, retain necessary history and prevent new unauthorized access.

## E — Finance and accounting

### FR-FIN-001 Annual assessment

**V1 · P0** · BR-FIN-001 · Evidence REQ-067 REQ-080 REQ-081

- **Actor and permission** — Authorized configuration staff and E via approved A term
- **Preconditions** — Academic year with configured exact DZD fee
- **Required behavior** — Configure exact annual DZD fees with history. Assess one charge per approved term. Show received, verified and allocated amounts, approved relief and outstanding dues separately to authorized staff.
- **Failure** — Reject stale or duplicate charges. Never treat waived value as cash or an unpaid balance as automatic loss of membership.
- **AT-FIN-001** — Replay approvals across two years. Each term keeps its quote, receipts and relief. A later identifier change or new fee cannot move the earlier balance.

### FR-FIN-002 Event obligation

**V1 · P0** · BR-FIN-001 · Evidence REQ-039 REQ-077

- **Actor and permission** — B reservation service invoking E for that owner
- **Preconditions** — Valid paid hold, quote, cutoff and source key
- **Required behavior** — Record the quoted amount and source once. Return versioned satisfaction to B. Preserve original receipts, verification, allocations and relief after expiry or cancellation.
- **Failure** — Reject replay with conflicting quote. No extra debt from confirmation or automatic cancellation from an accounting discrepancy.
- **AT-FIN-002** — Use two installments and replay the confirmation. Only one obligation exists. Later expiry processing cannot release a confirmed seat.

### FR-FIN-003 Eligibility and receipt status

**V1 · P0** · BR-FIN-001 · Evidence REQ-080 REQ-082

- **Actor and permission** — E responding to authorized A and B eligibility queries or staff receipt lookup
- **Preconditions** — Specific student, obligation, source and evaluation time
- **Required behavior** — Per obligation sum distinct effective allocations of treasurer-verified payments and approved waiver amounts. Full coverage satisfies it, partial coverage reduces outstanding. Return scoped result and version without waiting for presidential posting. Separate yearly dues and event results.
- **Failure** — Exclude unverified funds and pending or rejected relief. No debt result can approve membership or alone confirm a seat. Restrict receipt detail to authorized staff.
- **AT-FIN-003** — Check partial, unverified, mixed and full relief cases. A and B receive the correct independent result while posting is pending. Waived value is absent from cash totals.

### FR-FIN-004 Record payments

**V1 · P0** · BR-FIN-002 · Evidence REQ-074 REQ-080 REQ-081

- **Actor and permission** — Treasurer, finance.record
- **Preconditions** — Identifiable student, manual method and payment evidence as required
- **Required behavior** — Record one actual DZD receipt with amount, time, payer, reference and method (cash, bank transfer or another manual method). Apply FR-FIN-017 for distribution. Maintain distinct recording, verification and posting history. Record even a wholly unallocated receipt. Track available, reserved for review, allocated and returned amounts without overlap. Withhold unmatched payout pending authority.
- **Failure** — Reject invalid precision, nonpositive amounts, duplicated receipt or foreign currency. D037 limits credit to the remaining debt. Do not infer coverage from unallocated funds.
- **AT-FIN-004** — Record 3,000 DZD once and retry. Two allocations do not multiply the receipt. Without verification neither obligation obtains coverage from it. Retain an unsolicited 100 DZD with zero allocations. It produces no coverage or refund authorization. Reject 1.001 DZD input.

### FR-FIN-005 Income and expense submission

**V1 · P0** · BR-FIN-002 · Evidence REQ-069 REQ-073 REQ-074 REQ-075 REQ-076

- **Actor and permission** — Treasurer, finance.record and proof.attach
- **Preconditions** — Valid period, category and amount
- **Required behavior** — Draft and submit movements, link any event, source payment and required private supporting documents via D. Preserve evidence revisions.
- **Failure** — Missing mandatory, quarantined or inaccessible evidence blocks submission for validation.
- **AT-FIN-005** — Try expense with no proof and with approved proof, then toggle income requirement. Only compliant submissions pass and proof download requires its own grant.

### FR-FIN-006 Manual verification

**V1 · P0** · BR-FIN-002 · Evidence REQ-081

- **Actor and permission** — Treasurer, payment verification authority
- **Preconditions** — Recorded receipt, allocations and relevant evidence
- **Required behavior** — Check amount, method, ownership, evidence and distribution. Record actor, time, result and reason independently of presidential posting. Recompute each affected obligation once and notify A, B and C as applicable.
- **Failure** — Mismatch or insufficient evidence cannot qualify. No duplicated coverage or implied posting approval.
- **AT-FIN-006** — Verify a 3,000 DZD receipt split 1,000 and 2,000. Both exact obligations become satisfied, but the official ledger has no new income yet. Replay produces no new effect.

### FR-FIN-007 Review and approve

**V1 · P0** · BR-FIN-003 · Evidence REQ-073 REQ-079

- **Actor and permission** — Current independent president, finance.validate with step-up
- **Preconditions** — Submitted current version with proof, conflict and applicable budget checks
- **Required behavior** — Approve or reject the proposed financial posting separately from verification. Preserve reviewed terms, actor, outcome, time and reason. On post-verification rejection retain evidence, flag discrepancy for controlled review and preserve operational history.
- **Failure** — Reject self-approval across roles, stale versions and unapproved posting. Never silently revoke confirmation, change attendance, erase verification or trigger automatic repayment.
- **AT-FIN-007** — Reject posting for an already satisfied booking. Verify discrepancy and both histories, no ledger credit, no automatic cancellation, attendance change or refund. Same-person approval fails.

### FR-FIN-008 Post once

**V1 · P0** · BR-FIN-003 · Evidence REQ-071 REQ-072 REQ-073 REQ-081

- **Actor and permission** — Restricted E posting operation
- **Preconditions** — Current financial effect independently approved for posting by the president
- **Required behavior** — Post each approved economic effect once and link receipt, allocations, proof and approval. Derive official totals from posted facts. Allocations classify the receipt. They create no additional income.
- **Failure** — Reject pending, rejected, duplicate or inconsistent posting. Waivers and refund reviews create no cash movement.
- **AT-FIN-008** — After presidential approval replay one 3,000 DZD receipt with 1,000 and 2,000 allocations. Official income increases by exactly 3,000 DZD, never 6,000.

### FR-FIN-009 Reverse and correct

**V1 · P0** · BR-FIN-003 · Evidence REQ-073 REQ-074 REQ-078

- **Actor and permission** — Treasurer initiates and independent president approves
- **Preconditions** — Original validated entry and correction justification
- **Required behavior** — Prevent direct edits and deletions. Link compensating reversal and replacement correction through the same controls, retaining original approvals. Recognize each approved correction in its own posting period while preserving economic dates and issued reports.
- **Failure** — Reject unlinked or duplicate reversal and unauthorized correction. Incomplete review cannot silently change totals.
- **AT-FIN-009** — Attempt edit and delete, then approve reversal and corrected amount. Original survives, chain is traversable and net equals corrected amount. Correct a prior month in the next one. The old statement is unchanged and only the new period includes the correction.

### FR-FIN-010 Waive obligation

**V1 · P0** · BR-FIN-004 · Evidence REQ-080

- **Actor and permission** — Treasurer proposes and independent president approves or rejects
- **Preconditions** — Annual or event obligation with outstanding amount and justification
- **Required behavior** — Record partial or full proposed amount, reason, proposer, decision maker, both timestamps and history. Apply only approved relief once and publish decision to C. Reassess coverage for A or B.
- **Failure** — Deny unauthorized or self-approved waivers across roles, missing justification, duplicates and excessive relief. Pending or rejected amounts have no effect.
- **AT-FIN-010** — Verify 1,500 DZD on a 2,000 event obligation. A pending or rejected 500 waiver leaves 500 due. Approval covers the shortfall without increasing receipts. A full approved dues waiver requires no cash.

### FR-FIN-011 Review and refund

**V1 · P0** · BR-FIN-004 · Evidence —

- **Actor and permission** — Treasury reviewer, independent presidential refund authorizer, distinct authorized treasury executor and independent president validating posting
- **Preconditions** — Traceable payment allocations and reviewed basis for return
- **Required behavior** — Distinguish review, refund authorization, actual execution and linked financial posting. Retain each outcome, responsible actor, time and original allocations. Propagate updates through C and affected owners. Treasury reconciles original portions. An independent president decides refunds. A distinct authorized treasury executor may pay in parts. Require separate independent presidential accounting approval and enforce maker exclusions. Block when no eligible approver exists.
- **Failure** — No payout from review alone. Deny duplicate, unauthorized or excess cumulative returns. Never refund the unrelated portion of a split payment.
- **AT-FIN-011** — Race two returns for one approved allocation. At most the authorized amount is executed and posted once. Evidence survives and another allocation on the receipt stays intact. Approve 600 of 800, execute 400 then 200 and reject an additional 1. Permit a later decision only within remaining funds. Deny self-approval, use of another review’s shares, repeat posting and execution by the authorizer.

### FR-FIN-012 Allocate and revise

**V1 · P1** · BR-FIN-005 · Evidence REQ-069 REQ-070 REQ-077 REQ-078 REQ-079

- **Actor and permission** — Treasurer manages, president oversees
- **Preconditions** — Academic or reporting period under approved financial calendar
- **Required behavior** — Maintain an approved annual plan, categories within it and event allocations within their respective categories. Preserve effective revisions and expense references. Track amounts not yet distributed separately from spend availability. Allow concurrent event funding from several categories with one category parent per allocation.
- **Failure** — Reject duplicate or inconsistent assignments. No child limit adds to the plan. D038 permits splits that reconcile exactly.
- **AT-FIN-012** — Divide 500,000 DZD into 250,000, 150,000 and 100,000. Allocate 80,000 and 70,000 within the first category. Its undistributed amount is 100,000. The plan stays 500,000. Give Trip an additional Equipment allocation and preserve both parents independently through a revision.

### FR-FIN-013 Control expenditure

**V1 · P0** · BR-FIN-005 · Evidence REQ-071 REQ-077 REQ-078 REQ-079

- **Actor and permission** — Treasurer submits, independent president authorizes overrun with MFA
- **Preconditions** — Applicable budget and pending or validated charge
- **Required behavior** — Check applicable nested limits atomically. Distinguish allocated, committed, posted and available amounts. Convert qualifying commitments to spend once, release rejected reservations of funds and bind any overrun to explicit independent presidential approval. Reconcile all authorized shares of one expense exactly. Preserve the approved breakdown and applicable revisions. Check every applicable limit and require separate overrun authority at each excess. Reserve after clearance at qualifying submission, release on rejection or withdrawal and recheck material changes.
- **Failure** — Block uncovered excess at any relevant level even with annual headroom. Ordinary transaction approval cannot substitute.
- **AT-FIN-013** — Race two charges that together exceed the event allocation. Require explicit overrun approval, then reconcile category and annual spend to distinct effects with no duplicate commitment. Split 12,000 into 9,000 and 3,000 under two valid parents. Consume 12,000 annually once. Reject wrong parent or unbalanced shares. Require authority for each breach and invalidate stale exceptions after changes.

### FR-FIN-014 Staff dashboard and reports

**V1 · P1** · BR-FIN-006 · Evidence REQ-020 REQ-071 REQ-072 REQ-073 REQ-083 REQ-086 REQ-087

- **Actor and permission** — Authorized staff, finance.read with scoped reporting
- **Preconditions** — Selected authorized period and filters
- **Required behavior** — Report posted income, expenses, net and nested budget consumption for monthly and annual periods. Distinguish pending or rejected postings, verified collections, unpaid balances and noncash relief. Use exact two-place DZD, UTC instants and inclusive local starts up to exclusive next starts in Africa/Algiers. Recognize effects by posting period, preserving economic dates separately.
- **Failure** — Deny unauthorized detail. Exclude pending postings, waivers and duplicate allocation totals from official cash income.
- **AT-FIN-014** — Reconcile a month and containing year with a split receipt, waiver, pending posting and correction. Each approved posted effect appears once. A posting exactly at the next local month start belongs only to the new month, even with a prior economic date.

### FR-FIN-015 PDF and Excel

**V1 · P1** · BR-FIN-006 · Evidence REQ-083 REQ-086

- **Actor and permission** — Authorized financial reporter, finance.export
- **Preconditions** — Scoped reproducible report snapshot
- **Required behavior** — Generate PDF and Excel with DZD totals, period, filters and version. Recheck access for private download and neutralize active spreadsheet content.
- **Failure** — On failure retain status without publishing partial file. Revoke new downloads when access ends.
- **AT-FIN-015** — Compare both formats with the same report and test untrusted cell text. Totals match, no active formula from input and a revoked user cannot download.

### FR-FIN-016 Public finance summary

**Optional V1 · P2** · BR-FIN-006 · Evidence —

- **Actor and permission** — Authorized approver under Q40, public reader
- **Preconditions** — Optional feature explicitly enabled and summary reviewed
- **Required behavior** — Expose only approved aggregate snapshot through D without drilldown.
- **Failure** — Disabled, stale approval or unsafe grouping yields no public summary.
- **AT-FIN-016** — With option off no data is returned. With approval only agreed totals appear and no private identifiers or proof links are reachable.

### FR-FIN-017 Payment allocations

**V1 · P0** · BR-FIN-007 · Evidence —

- **Actor and permission** — Treasurer with payment allocation and authorized correction scope
- **Preconditions** — Recorded payment and identified obligations for the same student
- **Required behavior** — Assign specific DZD portions to one or more obligations. Permit multiple payments per obligation. Keep original allocation, authorized correction, actor, time and amount history. Link refund activity to its original portions. Cap routine credit at remaining debt. Require treasury reconciliation, instructions and independent authorization for material redistribution. Preserve originals, use attributable compensating changes, reverify replacements, recalculate coverage and review affected rights.
- **Failure** — Reject cross-student, duplicate or concurrent excess allocations. Sum of effective allocations cannot exceed the receipt. Never post allocations as extra revenue. D037 governs residuals and corrections. Q50 still blocks unmatched returns.
- **AT-FIN-017** — Allocate 1,000 to dues and 2,000 to an event out of 3,000. Reject another 1 DZD or another student. Apply another receipt to a partially covered obligation and check attributable correction history. Leave 100 residual from 3,100 allocated 1,000 and 2,000. Reject excess credit, cycles and reuse of returned funds. Replace a portion only with evidence. An allocation dispute alone cannot erase attendance or cancel confirmation.

### FR-FIN-018 Expiry refund review

**V1 · P0** · BR-FIN-008 · Evidence —

- **Actor and permission** — E via authorized B expiry operation and scoped financial reviewer
- **Preconditions** — Expired, unsatisfied reservation with money received against its obligation
- **Required behavior** — Create one review for the amount received on the affected allocations. Link the reservation and receipts, retain verification evidence, status, timestamps and decisions, send review updates to C. Distinguish unverified amounts pending reconciliation. Reconcile later evidence into the applicable case. Open reviews for applicable cancellation and late money. Track configurable review, decision and payout deadlines, documented pauses for missing evidence with review dates and escalation without automatic forfeiture.
- **Failure** — A replay cannot duplicate the review or return funds. No review alone approves or executes repayment. Preserve other obligations’ portions.
- **AT-FIN-018** — Expire a 2,000 DZD hold with 800 received. Repeated expiry yields one 800 DZD review, no automatic refund and no lost payment. Check a mixed receipt excludes unrelated dues. Reconcile an unverified portion, repeat its evidence and check a single case. Pause with a review date, then escalate an overdue step. Neither payout, forfeiture nor revival occurs automatically.

## Shared — Shared foundation and client integration

### FR-SHR-001 Preserve and compare

**V1 · P0** · BR-SHR-001 · Evidence REQ-001 REQ-018 REQ-021 REQ-054 REQ-088

- **Actor and permission** — Technical lead and each workflow owner
- **Preconditions** — Reviewed baseline and inventory
- **Required behavior** — Compare routes, states, visuals, responsive behavior, accessibility, conflicts and integrations. Require sign-off on replacements or losses.
- **Failure** — Missing evidence, broken deep link or unresolved loss blocks that migration.
- **AT-SHR-001** — Account for every audit row and route variant including admin and alternate navigation, with source, target and named review role.

### FR-SHR-002 Unified client behavior

**V1 · P1** · BR-SHR-001 · Evidence REQ-018 REQ-019 REQ-020 REQ-021 REQ-089

- **Actor and permission** — Visitor or authenticated user with current view rights
- **Preconditions** — Official client connected to Auth and versioned API
- **Required behavior** — Provide responsive EN/FR/AR navigation, keyboard and RTL, shared error/loading/empty/denial states, correct callbacks and session-aware dashboards.
- **Failure** — Expired identity or denied grant must not fall back to local demo data or another user's cache.
- **AT-SHR-002** — Test deep link, refresh, sign-out and language change on mobile and desktop. Protected views remain denied without valid session.

### FR-SHR-003 Request controls

**V1 · P0** · BR-SHR-002 · Evidence —

- **Actor and permission** — All callers through shared middleware
- **Preconditions** — Any API request
- **Required behavior** — Apply allowed origins, request correlation, structured redacted logs, rate and size limits and security headers including error paths.
- **Failure** — Return controlled size and throttle errors. Disallowed origins receive no cross-origin grant.
- **AT-SHR-003** — Test preflight, excessive body, repeated attempts and exception. Correlate redacted failures and verify limits across intended instance count.

### FR-SHR-004 Authorize resource

**V1 · P0** · BR-SHR-002 · Evidence REQ-014 REQ-016 REQ-089

- **Actor and permission** — API or worker with declared scope
- **Preconditions** — Known operation, principal and target
- **Required behavior** — Resolve verified subject and resource authority using stable person identity, current account access, applicable student verification, membership, E satisfaction and assurance. Limit database access to that scope.
- **Failure** — Missing context, revoked account, reused student number, stale grant or wrong owner cannot confer access.
- **AT-SHR-004** — Change and later reassign an identifier, revoke the first account and reuse a pooled connection. No second user or old session can read the former owner’s records.

### FR-SHR-005 Common API contract

**V1 · P0** · BR-SHR-002 · Evidence REQ-013 REQ-073 REQ-090

- **Actor and permission** — Authorized client in relevant scope
- **Preconditions** — Supported operation with validated request
- **Required behavior** — Use typed requests, standard errors, allowlisted filters, stable ordering, bounded pagination and validated date and monetary inputs.
- **Failure** — Reject malformed, unsupported or privilege-bearing fields. Omit sensitive details.
- **AT-SHR-005** — Page through tied timestamps twice on fixed data. IDs remain in stable order with no duplication. Bad filters yield consistent field errors and trace ID.

### FR-SHR-006 Safe commands and time

**V1 · P0** · BR-SHR-003 · Evidence REQ-047 REQ-081

- **Actor and permission** — Any authorized producer
- **Preconditions** — Repeatable operation and validated input
- **Required behavior** — Bind key to caller, operation and payload. Recheck current access on replay. Convert Africa/Algiers schedules to aware UTC instants.
- **Failure** — Reject changed payload for existing key, ambiguous times and invalid amounts.
- **AT-SHR-006** — Retry after lost response, then change body. One effect and a conflict result. Local midnight round-trips across UTC date boundary.

### FR-SHR-007 Audit service

**V1 · P0** · BR-SHR-003 · Evidence REQ-084 REQ-085

- **Actor and permission** — Domain services and authorized auditors
- **Preconditions** — Sensitive action attempted
- **Required behavior** — Protect accepted operations and denied security events with minimal actor, time, outcome and correlation. Preserve justified attribution for identifier, verification, consent, waiver, allocation, posting, review and deletion history through authorized detachment.
- **Failure** — Required audit failure blocks the sensitive change. Redact evidence and unjustified identifiers. Preserve denial visibility.
- **AT-SHR-007** — Fail audit persistence during an identity change. No new grant or assignment survives. After authorized deletion, retained review history remains consistent without unnecessary personal data.

### FR-SHR-008 Dispatch and recover

**V1 · P0** · BR-SHR-003 · Evidence REQ-047 REQ-091

- **Actor and permission** — Domain producer and restricted worker
- **Preconditions** — Committed work due for processing
- **Required behavior** — Persist source changes and work atomically. Dispatch versioned notices through C and coordinated expiry and promotion through B/E. Claim with leases, recheck relevance, back off and escalate exhausted attempts.
- **Failure** — Never run uncommitted or obsolete work or duplicate a business effect. Delivery outcomes cannot change eligibility or financial facts.
- **AT-SHR-008** — Interrupt before commit, after claim and after sending. No phantom or duplicate release, refund review, ticket or in-app item. Surface unknown email outcomes.

### FR-SHR-009 Upload and delivery

**V1 · P0** · BR-SHR-004 · Evidence REQ-033 REQ-049 REQ-059 REQ-075 REQ-076

- **Actor and permission** — Authorized user and isolated scanner
- **Preconditions** — Scoped upload authorization or read request
- **Required behavior** — Enforce purpose, size, type, decoded content, scan and publication policy on originals and derived files. Issue scoped delivery only after current authorization.
- **Failure** — Wrong owner, scanner failure, missing reference or withdrawn publication blocks new access.
- **AT-SHR-009** — Submit oversized, mismatched, unsafe and clean fixtures. Only cleared, approved and appropriately authorized content is delivered.

### FR-SHR-010 Operational recovery

**V1 · P0** · BR-SHR-004 · Evidence —

- **Actor and permission** — Restricted environment operator
- **Preconditions** — Approved backup plan and isolated restore destination
- **Required behavior** — Automate database backups, maintain separate protected object backups and manifests, rehearse recovery before enabling jobs or access. Reapply authorized dispositions by purpose across authentication, data, storage, published derivatives, communication and export copies before access resumes.
- **Failure** — Missing evidence, disposed-data exposure or environment mix blocks release.
- **AT-SHR-010** — Restore a fixture with a private receipt and pending job, verify integrity and denial across environments and record recovery point and elapsed time. Restore a backup predating a deletion and withdrawal. No revoked login, withdrawn derivative or disposed message becomes accessible.
