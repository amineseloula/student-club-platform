# LDC V1 scope and vocabulary

LDC serves one Leisure & Discovery Club at ESTIN across academic years and leadership mandates. The [decision register](../decisions/decision_register.md) defines the approved business baseline. This specification guides modeling and later delivery. No approval of an unresolved policy, code change or release follows from Task 002.

## Reading order

1. Use [Task 001](../../reports/001_frontend_audit_and_backend_requirements.md) for existing evidence. Three React clients demonstrate overlapping, sometimes incompatible workflows. Local state, static data and adapters do not establish a working business backend. The existing Express server remains in place.
2. Use the [functional catalogue](functional_requirements.md), [business rules](business_rules.md) and [quality requirements](non_functional_requirements.md) for target behavior. The [traceability matrix](traceability_matrix.md) connects these to evidence and tests.
3. Use the [architecture](../architecture/system_architecture.md), [module contracts](../architecture/module_boundaries.md), [security design](../architecture/security_architecture.md) and [stack](../architecture/technology_stack.md) for proposed implementation boundaries. Proposed examples and permission codes are reviewable.
4. Resolve [questions](../decisions/open_questions.md) at the appropriate [delivery gates](../architecture/development_roadmap.md). In particular, no mock value defines identifier syntax, approval timing, privacy obligations or service targets.

## Release boundary

| Area | V1 includes | Boundary |
|---|---|---|
| Client | Selective consolidation into `frontend/` with JS and TS, English default, French, Arabic RTL, responsive and accessible user flows | Preserve `ldc-app/` and `ldc-admin-dashboard/`. Review every difference. |
| A | ESTIN authentication, verification, profiles, applications, decisions, annual renewals, governance, dated grants, succession, club settings and audit access | Membership requires a board decision. Roles and payment do not replace it. |
| B | Configurable eligibility, individual free and paid bookings, finite and unlimited capacity, optional FIFO waiting list, cancellations and expiry, QR and manual attendance, optional feedback and certificates | E processes payments. A registration is distinct from attendance. |
| C | Announcements, audiences and attachments, in-app and email history, preferences, reminders and public-to-staff correspondence | Scheduled changes and deliveries are durable. Restricted access always needs current authorization. |
| D | Structured CMS, translations, revisions, releases, leadership, sponsors, galleries, consent, reusable authorized media and removal | Public visibility requires approved release. D cannot grant authority over financial records. |
| E | Exact DZD accounting, manual payments, obligations, approvals, budgets, corrections, refunds, waivers, staff dashboards and monthly and annual PDF/Excel reporting | Optional public summaries require explicit approval. Private financial details remain staff-only. |
| Shared | Common REST, secure access, validation, files, audit, jobs, recovery, isolation and tests | One modular application, one shared worker foundation and one coordinated schema history. |

### Explicit V1 exclusions

- Online payment gateway integration and team event registrations.
- Web push notifications, private member-to-member messaging and group chat.
- A full drag-and-drop website builder and multiple independent clubs.
- Microservices.

These are deferred without a commitment to build them. Per-event options and notification preferences are V1 capabilities. Public finance summaries are conditional and may remain disabled. Other prototype-only actions, including import, sharing and theme behavior, require a parity decision under Q48. Any expansion beyond the approved scope is a future recommendation pending review.

## People, authority and time

| Term | Meaning and boundary |
|---|---|
| Public visitor | May read approved public material, submit contact and start account flows. No enrollment or administrative authority by default. |
| Account holder | Has a provider identity and a separate club profile. Pending email verification, confirmed mailbox and access restriction are distinct facts. Rejection of an application alone never removes the account. |
| Verified ESTIN student | Confirmed `@estin.dz` mailbox and independently recorded board verification of student identity. A review may be requested without applying for membership. All-student events admit verified nonmembers subject to the other event conditions. |
| Academic identifier | A verified ESTIN number has an assignment period and evidence. Controlled changes and legitimate non-overlapping reuse preserve stable person, account, club number and annual history. D022 preserves original text and excludes equivalent overlaps. ESTIN supplies the comparison rules. |
| Applicant | Has a submitted application or renewal with its own reviewed outcome and retained history. Rejection allows a new attempt. A pending renewal does not itself create a new term. |
| Active member | Holds an approved effective annual membership. Use one permanent club number independent of institutional identifier and account login. Dues standing is separate. Verified payment allocations and approved waivers can satisfy the annual obligation without posting approval. Neither satisfaction nor identity verification creates membership. Board approval is required every year. |
| Role and permission | Roles group operations. Multiple dated assignments can coexist. A current permission must still pass resource scope, assurance, conflicts and relevant eligibility. Being a member alone grants no board authority. |
| Management | Authorized board members review identity and membership and may publish events. Treasurer operates finances. President oversees, validates, controls management roles and publishes. Designated communications staff and CMS editors publish in their respective areas. Other operators need explicit scope. |
| Mandate | Configurable period of leadership with history. The club has at most one active president. Acceptance, eligible successor, MFA and audit protect transitions. First provisioning remains open. |
| Time | Display and schedule in `Africa/Algiers`. Persist aware UTC instants. Preserve date-only academic and reporting concepts without shifting their calendar date. Mandate dates, annual terms and deadlines have separate meanings. |

## Event state dimensions

The following labels illustrate distinct concepts. Task 003 and later modeling must settle exact state sets and transitions after the referenced questions. A full event can be visible. An unpaid member can attend a free member event if otherwise eligible.

| Dimension | Example values or facts | Consequence |
|---|---|---|
| Publication | Draft, published, withdrawn. Event cancellation is an operational outcome. | Only authorized release enters public views. A cancellation notice can survive closed booking. |
| Registration availability | Not open, accepting, full with or without queue, closed, cancelled | Derived from publication, schedule, capacity and policy. Availability is separate from an individual's eligibility. |
| Registration | No reservation, payment hold, confirmed, cancelled, expired | A live hold or confirmation consumes one finite seat. Cancellation before cutoff or qualifying expiration releases it once. |
| Waiting list | Queued, promoted, withdrawn or ineligible for this pass | Ordered separately. Queued students consume no seats. No newer request can displace an earlier eligible student. |
| Payment | Amount owed, receipts and allocations, verification, approved relief, operational satisfaction, posting, refund review and execution | E reports satisfaction separately from the ledger. B also checks eligibility, validity, capacity and deadline. On unsatisfied expiry release the seat and open a review for any amount received against it. |
| Ticket validity | Unissued, valid, redeemed, invalidated | A unique credential cannot be reused. Manual check-in uses the same attendance control. |
| Attendance | Not recorded, present, reviewed correction | A reservation alone is insufficient. Handling of corrections is open under Q20. |
| Certificate | Disabled, eligible, issued, suspended, revoked or replaced under D030 | Require confirmed participation and actual attendance. Track one feedback eligibility use separately from response content and retain certificate history. Feedback is never required to get proof. |

## Task 002B clarifications

- One student’s receipt may cover several obligations. Only distinct verified allocations and approved relief count toward each. The treasurer verifies payments and proposes justified waivers. The independent president decides waiver requests and separately approves financial posting. Waivers create no income. Rejected posting triggers review without an automatic reversal of the booking or attendance.
- Annual plans contain category allocations. Each event allocation divides its category’s funds. Count expenses once, preserve revisions and require explicit presidential overrun approval. D038 permits simultaneous event funding from multiple categories and reconciled shares across one expense.
- Individual consent evidence can cover several assets and one image can concern several people. On withdrawal review affected releases and remove or apply authorized privacy treatment. Account deletion revokes access and removes, anonymizes or detaches unnecessary personal information while maintaining only necessary and legally justified historical links.
- The [scenario crosswalk](traceability_matrix.md) applies D011–D021. No additional V1 feature area or technical implementation is introduced.

## Task 003C policy boundaries

The [approved logical directions](../decisions/decision_register.md) D022–D039 refine these terms. [Remaining confirmations](../decisions/outstanding_confirmations.md) distinguish external values from the [five blocked constraints](../database/conceptual/logical_modeling_prerequisites.md). The owner has approved the directions only within those limits.

- Retain academic evidence per attempt. Apply explicit regular and late renewal windows. Recheck successor standing and suspend presidential operations on loss or vacancy.
- Stop promotion on event cancellation. An exact payment deadline tie expires a hold. Feedback eligibility is single-use and separate from content. Preserve certificate history independently.
- Freeze the union of recipients and require a current original match on restricted reads. Version one locale per CMS change. Distinguish personal staff progress from shared conversation handling.
- Preserve only justified historical attribution under versioned purpose schedules. Authorization never follows from an old link.
- Use two-place exact DZD, distinct posted effects and reconciled receipt and expense shares. Unmatched money has no authorized return path. A refund decision, execution and posting remain separate.

## Consolidation and parity plan

1. Before consolidation, inventory the exact reviewed commit and working-tree differences. Recommend an annotated Git backup tag on the reviewed pre-consolidation commit, for example `ldc-pre-consolidation-YYYYMMDD`. Preserve uncommitted and untracked material separately with authorization. A tag covers committed content only. No tag was created.
2. Start from the audit's route, form, file and action inventories. Record client, path or internal page ID, actor, status, fields, validation, entry/deep link, responsive design, screenshot reference where available, source commit and intended owner. Keep the two alternate clients intact.
3. Map hash routes, browser history, admin page IDs, Auth callbacks and redirects to proposed official destinations. Compare each interaction and visual variant, including duplicate designs, mobile and desktop, keyboard, RTL, fallback locale, loading, empty, failure and denied states.
4. Record keep, adapt, merge or proposed retirement with rationale, approved delta, owner and reviewer. Preserve valuable visual and workflow details. Unsafe mock authorization must be replaced by the approved controls. Explicitly review every omitted behavior or design.
5. For each future slice, compare equivalent fixtures across source and target, exercise role/ownership and integration cases, record differences and regression results and retain a rollback reference. Block migration of the slice on any unreviewed loss. Q38, Q39 and Q48 cover unsettled route and acceptance details. No consolidation is performed here.
