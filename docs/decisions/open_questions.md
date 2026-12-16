# Questions and decision gates

Use alongside the [decision register](decision_register.md), [rules](../requirements/business_rules.md) and [roadmap](../architecture/development_roadmap.md). The first table preserves Task 002B history. The Task 003C disposition table governs the original 18 logical questions. Historical alternatives do not grant authority. The three later groups retain their existing gates. The stage heading gives the earliest gate affected, scoped to the subject of the question. Unaffected preparation can continue. Audit shorthand F denotes `frontend/src/`, L denotes `ldc-app/src/` and T denotes the embedded `frontend/src/admin/` client. A–E in the Area column identify business modules.

The club decides business and access policy. The technical lead brings evidence on operational options. ESTIN and appropriate advisers must confirm retention obligations. Record authority, outcome, date, rationale, tests and affected IDs before closing an item.

## Resolved conceptual questions — Task 002B

**No conceptual blockers remain.** The owner approved the eleven resolutions in clarification round “Decision 009”. The [decision register](decision_register.md) records the operative policy. Each row retains the Task 002 question, original recommendation, alternative and rationale for historical comparison only. Rejected alternatives and former recommendations have no current authority.

| Question | Area | Original question | Former proposal | Former alternative | Original reason and impact | Status and resolution |
| --- | --- | --- | --- | --- | --- | --- |
| Q03 | A | Student number changes or reuse? | Reserve each unique identifier to a permanent person pending registrar confirmation. | Dated reassignment after review of uniqueness, never concurrent duplicates. | Uniqueness is required but reuse is unspecified. Reassignment changes person history. | Resolved · approved D011 |
| Q09 | A B | What qualifies a verified student before membership? | Require confirmed mailbox, unique identifier and board attestation, allow independent nonmember verification. | Complete attestation during review with an explicit nonmember path. | Timing, evidence and validity of board verification are unspecified. All-student events must accommodate nonmembers. | Resolved · approved D012 |
| Q11 | A E | Who approves waivers and what can they satisfy? | Audited noncash relief against a specific obligation with independent presidential approval proposed. | Scoped committee approval and separate relief types. | Authority and partial relief rules change approval links. | Resolved · approved D013 |
| Q12 | B E | Are manual verification and presidential validation separate operations? | Separate evidence verification from presidential authorization, retain both outcomes. | One presidential step recording both with mandatory maker separation. | Actors, timing and rejection paths affect the approval model. | Resolved · approved D014 |
| Q13 | B E | When is a paid seat confirmed? | Consider verified full coverage with an explicit dispute path, posting still requires financial approval. | Wait for validated funds and define pending-approval deadlines. | No chosen milestone for seats, expiry, ticket issuance or notices. | Resolved · approved D015 |
| Q14 | A B E | When are dues satisfied? | Prefer validated coverage and authorized relief with a clear pending state. | Use verified receipts earlier with dispute handling. | Membership remains active if unpaid. Eligibility and reversal timing differ. | Resolved · approved D016 |
| Q15 | B E | Expiry after partial payment? | Propose releasing after agreed cutoff and opening refund review while preserving received funds. | Authorized extension or credit by policy. | D004 settles unpaid expiry only. Partial coverage changes entitlement and refund obligations. | Resolved · approved D017 |
| Q17 | E B | Budget hierarchy and double counting? | Use one annual envelope with category subdivisions and event tags or nested allocations, count each expense once. | Parallel limits reconciled against one underlying annual spend. | Hierarchy and splits are unspecified. Adding both views risks double consumption. | Resolved · approved D018 |
| Q30 | D A | Photo consent evidence and withdrawal scope? | Link affected subjects or requests to assets with purpose, evidence and withdrawal history. | Event-level consent with per-image exceptions if approved. | Evidence scope and identification rules change consent relationships. | Resolved · approved D020 |
| Q32 | Shared A D E | Which privacy, governance and financial obligations apply? | Ask ESTIN and qualified advisers to identify mandatory records, identity links, holds and locations. | Use synthetic cases only and defer affected relationships until written guidance. | Legal basis and retained attribution are unknown. Determine what may be detached. | Resolved · approved D021 |
| Q45 | A B E | May receipts settle several obligations or debtors? | Prefer one debtor and one obligation per receipt, multiple installments and referenced refunds. | Split receipts with unique allocations and conserved totals. | Partial payment is required, split receipt cardinality is open. | Resolved · approved D019 |

### Historical count immediately after Task 002B

Task 002 had 48 open questions. Eleven conceptual decisions closed, leaving 37 original questions. Four follow-ups bring the total to **41 open**. Q49 covers the operational handling of a posting discrepancy. Q50–Q52 address residual funds and reversals, multi-category spending and expiry-related refunds. They refine later workflow and validation rules without changing the approved concepts. No original open question moved to another stage. The remaining groups contain 18 logical, 6 physical, 15 implementation and 2 deferrable items.

## Task 003C — Current logical decision status

**Task 006B update.** The rows below retain the Task 003C history. D040–D046 are the current approvals. Q21 ordinary editing and single-use rules are settled, while qualified evidence and disposition remain open. Q31 and Q33 structures are approved with external confirmation required. Q41 residual determination is approved with operating parameters still open. Q50 schema is approved and payout remains gated. [Decision register](decision_register.md)

The owner accepted all 18 directions in [D022–D039](decision_register.md). The [evidence register](outstanding_confirmations.md) and [logical prerequisites](../database/conceptual/logical_modeling_prerequisites.md) specify what each unresolved remainder prevents. Status is exclusive for counting. A blocked item may also require external confirmation. No later-stage item was silently closed.

| Status after owner approval | Count | Questions | Meaning |
| --- | --- | --- | --- |
| Fully resolved | 4 | Q19 Q22 Q42 Q51 | The logical rule is fixed. Ordinary event settings or separate cross-cutting dependencies do not reopen it. |
| Parameter pending | 3 | Q07 Q18 Q52 | Design direction approved. Values, exceptional terms or named operators require confirmation before use. The approved shape accommodates them. |
| External confirmation required | 5 | Q01 Q02 Q10 Q46 Q05 | The logical rule accepts a configurable vocabulary, evidence or authority. Obtain institutional confirmation before enabling the affected operation. |
| Logical constraint blocked | 5 | Q21 Q31 Q33 Q41 Q50 | Design direction approved. A specific constraint must remain provisional in Task 004 pending a substantive decision or qualified evidence. |
| Deferred to Q24 | 1 | Q44 | The provider capability check belongs to the existing implementation question. The logical correspondence rules are fixed. |

Of 52 original IDs, 11 conceptual and four logical questions are fully resolved. **37 IDs retain follow-up** — 14 from this review and the other 23 (six physical, 15 implementation and two deferrable). Q44 tracks provider confirmation under Q24 without creating an additional implementation task. Only the five explicitly identified constraints still block final logical decisions.

| Question | Decision | Current status | Approved direction and remaining boundary |
| --- | --- | --- | --- |
| Q01 | D022 | External confirmation required | Store original text and a versioned comparison result. Enforce exclusion of overlapping equivalent claims across formats. Ambiguity requires review. |
| Q02 | D023 | External confirmation required | Use dated program and level vocabularies and freeze reviewed values. Retire codes without rewriting old submissions. |
| Q10 | D024 | External confirmation required | Enforce pending scopes, capture evidence and terms versions per attempt, and retain closed attempts independently. |
| Q07 | D025 | Parameter pending | Use regular and late windows, fixed start and end semantics and one approved term per identity and year. |
| Q46 | D026 | External confirmation required | Require standing at three checkpoints and suspend presidential operations on loss pending authorized adjudication. |
| Q05 | D027 | External confirmation required | Close failed proposals, preserve the mandate boundary and block exercise of vacant authority. Record recovery evidence. |
| Q18 | D028 | Parameter pending | Apply terms by cause, stop event operations, and keep each cancellation and subsequent review distinct. |
| Q19 | D029 | Fully resolved | Strict completion cutoff, stable eligible FIFO, capped promotions, retained rank on skip and tail reentry are fixed. Configure intervals per offer. |
| Q21 | D030 | Logical constraint blocked | Freeze single-use eligibility and certificate history. Leave the feedback amendment and retained-link constraint provisional. |
| Q22 | D031 | Fully resolved | Use a union at publication with all matching grounds, public access separately, and original inclusion plus current requalification for restricted reads. |
| Q42 | D032 | Fully resolved | Fix one locale per revision, pin selections, invalidate replaced work, recheck publication and restrict albums independently of consent. |
| Q44 | D033 | Deferred to Q24 | Maintain personal progress, trusted thread matching and ordered attempts. Q24 must verify provider evidence. Uncertain matches remain restricted. |
| Q31 | D034 | Logical constraint blocked | Represent configurable schedules, holds and actions. Required evidence links, exceptional survival and permitted disposal remain provisional. |
| Q33 | D035 | Logical constraint blocked | Keep actors distinct from access. Identity link optionality, retained fields and safe transformation remain provisional by purpose. |
| Q41 | D036 | Logical constraint blocked | Two-place exact DZD, half-even shares, deterministic reconciliation, posting periods and qualifying commitments are fixed. The precise residual recipient and tie order are unspecified. |
| Q50 | D037 | Logical constraint blocked | Permit empty distribution and conserved residual states, attributable corrections and fresh verification. No approved return route exists for wholly unmatched funds. |
| Q51 | D038 | Fully resolved | Allow many categories per event and reconciled shares per expense. Check every applicable revision and independent excess decision. Q41 controls the arithmetic. |
| Q52 | D039 | Parameter pending | Support multiple documented decisions, partial payouts, evidenced pauses and distinct independent approvals. Cap each return by original funds and remaining authority. |

### Original Task 003B inputs retained for history

The former recommendation, alternative and rationale below are preserved verbatim. Consult the current dispositions above for controlling policy.

| ID | Area | Original question | Recommendation for review | Alternative | Why open and what changes |
| --- | --- | --- | --- | --- | --- |
| Q01 | A | Exact student identifier format and normalization for matching, verification and reassignment? | Confirm registrar grammar, preserve leading zeros in text. | Version legacy formats explicitly. | F examples have three digits after the slash, L requires four. Affects validation and imports. |
| Q02 | A | Academic programs and study years? | Use institution-approved effective-dated codes and translated labels. | Validated snapshots of registry values. | F and L lists conflict. Academic history and reviews depend on them. |
| Q05 | A | What if a transfer expires, fails MFA, is declined or the outgoing account is lost? | Keep the existing mandate to its configured end, invalidate failed offers and require audited recovery after a vacancy. | Formal interim mandate via approved emergency process. | No gap or recovery authority specified. Never extend or overlap silently. |
| Q07 | A | Renewal windows, late applications and lapse? | Set per-year request dates with a reviewed late-decision policy. | Single window and recorded exceptions. | Timing and annual boundary rules determine active eligibility. |
| Q10 | A | Which identity and identifier-change verification procedures, evidence, terms and reapplication limits apply? | Retain reviewer, outcome, policy version and time. One pending request per person/year/scope. | Version concurrent requests with one decision. | F discards reviews and L drops terms. Rejection reasons and academic snapshots need a policy. |
| Q18 | B E | Event cancellation authority and refund rules? | Agree cause/cutoff schedule and authorized cancellation with separate refund review. | Logged case-by-case adjudication. | Amounts and partial refunds after organizer or participant cancellation remain open. |
| Q19 | B E | Deadline races, promotion windows and queue reentry? | Store UTC cutoffs, durable arrival order and explicit promoted hold window. Recheck at allocation. | Event-wide cutoff with reviewed exceptions. | D015 and D017 exclude unverified funds and require expiry when insufficient. Exact cutoff ordering, queue ties and temporary ineligibility still need rules. |
| Q21 | B | Certificate revocation, reissue and feedback privacy? | Version proofs, suspend disputed access and link eligibility while restricting feedback content. | Generate proofs on demand, anonymous feedback with single-use eligibility. | Revocation, anonymity and repeat feedback rules affect identifiers and history. |
| Q22 | A B C | Public, mixed and changing snapshot audiences? | Freeze deduplicated targets at release. For public use a public marker plus actual delivery targets. Require current rights on restricted reads. | Versioned snapshot rules with explicit late-reader exceptions. | Anonymous visitors cannot be enumerated. Late joiners, removals, reentry and participant states need semantics. |
| Q31 | Shared A D E | Which retention schedules, legal bases, exceptions, consent requirements and triggers apply by category? | Approve category schedules with holds and disposition, including backups and derivatives. | Time-bound restricted retention with periodic review. | F policy mentions an academic year and 24 months for archives. These are mock claims. Qualified review must establish justified retention, consent scope and exceptions under D020 and D021. |
| Q33 | A Shared | Which deletion procedure and anonymization or detachment methods protect retained links? | Verify request, classify holds, minimize links and coordinate Auth, copies and restoration suppression. | Schedule later anonymization for protected records. | Permanent numbers, historical attribution and deletion need an approved procedure. |
| Q41 | E | DZD scale, rounding, period cutoffs and commitments? | Define exact decimal scale, outstanding reservations of funds and effective reporting dates. | Use exact integer minor units at boundaries with decimal arithmetic. | Current rounding and totals conflict. Corrections, commitments and refunds alter totals. |
| Q42 | C D | Fallback after English, album rights and scheduled edits? | Propose requested language, then English, French, Arabic, skipping repeats and unavailable variants. Pin release versions and specify album grants. | Per-item editorial fallback and restricted group rules. | D007 leaves ties, editing and restricted audiences open. |
| Q44 | C | Inbox read scope and reply threading? | Separate shared handling from personal reads and keep ordered provider references per thread. | Shared inbox flag with individual notification reads. | F and T differ and mailto creates no history. Thread matching is unspecified. |
| Q46 | A | Successor eligibility, term boundaries and lost eligibility? | Require current eligible membership, term-bound acceptance and revalidation at transfer. | Additional election or tenure criteria with recorded evidence. | Precise qualification and boundaries beyond D003 need approval. |
| Q50 | E A B | How should unallocated funds, overpayment and allocation reversals be handled? | Review residuals and require attributable compensating changes with fresh checks. | Require exact allocation on intake and a separately reviewed correction process. | D019 permits same-student splits. Residual states, reversal sequencing and subsequent entitlement effects need rules. |
| Q51 | E B | Can an event draw on several categories and how are shared expenses divided? | Preserve the parent category of each event allocation and reconcile any approved split to one expense. | Restrict expense distribution to one authorized allocation per expense pending further review. | D018 fixes nesting. Permitted distributions, revision and rounding rules affect allocation checks. No single-category rule for an event is assumed. |
| Q52 | E B | What are the late-payment, refund deadline, exception and authorization procedures? | Review against the original allocations, require evidence and document authority at each step. | A defined exception window with independent decisions and escalation. | D017 mandates review on partially paid expiry. Handling late or unverified funds, mixed receipts, execution authority and time limits remains open. Presidential posting approval and separation still apply. |

## Blocking physical modeling

Resolve before committing to physical design and resources in Task 005.

| ID | Area | Open question | Recommendation for review | Alternative | Why open and what changes |
| --- | --- | --- | --- | --- | --- |
| Q26 | Shared A | Database connection and RLS identity? | Test a restricted non-owner role using verified transaction-local context and pool reset. | User JWT-scoped data API for suitable paths and narrow transaction functions. | Transport determines policy identity. No automatic RLS context assumed. |
| Q28 | D E | Upload type, bytes, pixels, pages, batch and quotas? | Set per-purpose bounds on server and Storage from approved samples. | Further restrict formats and derivatives. | UI limits differ. Processing and storage capacity depend on limits. |
| Q34 | Shared | Backup frequency, retention and object copies? | Set automated database cadence and independent encrypted object backups from loss tolerance. | Provider snapshots plus controlled versioned copies. | Provider plan and restore coverage remain unknown. |
| Q35 | Shared | Recovery point, recovery time and drill cadence? | Agree tolerances after timed joint recovery and loss assessment. | One target driven by the critical flow. | No approved RPO, RTO or availability budget. |
| Q36 | Shared | Hosting providers, regions and networking? | Select separate environments after data-location, connectivity and cost review. | Institutional hosting with equivalent isolation. | Location and deployment limits are unknown. |
| Q37 | Shared A | Supabase configuration? | Record project plan, signing mode, confirmation, domain gate, redirect allowlist, pooling and exposed schemas by environment. Prefer asymmetric signing. | Another supported signing strategy with equivalent verification. | Specific project capabilities and settings unverified. Affects Auth and recovery. |

## Blocking implementation

Resolve by the first affected implementation task, including foundation work.

| ID | Area | Open question | Recommendation for review | Alternative | Why open and what changes |
| --- | --- | --- | --- | --- | --- |
| Q04 | A | Initial president provisioning? | Supervised one-time activation after eligibility checks, independent witnesses, MFA and audit. | Supervised election import with recorded authority. | No approved first grantor. Ordinary role assignment cannot create a president. |
| Q06 | A | Management role delegation? | Keep presidential grant and revocation exclusive, staff may prepare proposals. | Later explicitly approved delegation with scope and expiry. | No approved alternate grantor. Affects privilege policy. |
| Q08 | A | Board self-review? | Require an independent reviewer for own identity, admission and renewal. | Review by an independent panel. | Independent verification under D012 also needs a conflict rule for a reviewer’s own identity or application. |
| Q16 | A E | Financial delegation during absence or conflict? | Hold approval for an eligible non-originating president pending explicit authority. | Formally authorized temporary substitute with the same controls under a new decision. | No substitute mandate exists. A treasurer-president cannot approve their own waiver or posting. No authority for a substitute has been granted. |
| Q20 | B | Manual check-in and attendance correction authority? | Separate board permissions, identity verification, reason and change history. | Restrict corrections to presidential review. | Fallback required, correction authority unknown. Attendance controls downstream access. |
| Q23 | C | Which notifications and channels are essential? | Approve a per-template catalogue protecting essential account and registration routes. | Classify per channel with a mandatory route. | Reminder classification and optional delivery channels are unclear. |
| Q24 | C | Email provider, sender domain and inbound replies? | Verify a controlled domain and select a provider with callbacks, correlation and deduplication. | Institutional relay and staff-recorded external replies. | Domain ownership, budget and bounce/reply tracking are unknown. |
| Q25 | Shared C | Worker hosting? | Supervised separate process, same release with isolated worker identity. | Scheduled runner with persistent leases and proven cadence. | Host, lifecycle and process concurrency are undecided. |
| Q27 | Shared A | MFA factors, step-up and freshness? | Use supported factors, action/session binding and evidence of a recent challenge with controlled recovery. | Challenge every critical action. | Assurance alone does not prove recency. Window and recovery rules are open. |
| Q29 | Shared D | Malware scanner and failure behavior? | Isolated scanner in approved location, retain uncertainty in quarantine. | Approved managed scan service with privacy safeguards. | Provider, cost and turnaround open. Never release unscanned files. |
| Q38 | Shared A | Frontend route consolidation? | Review F hashes, L browser paths, callbacks and admin PageIds. Establish one route owner and aliases. | Staged compatibility adapter during cutover. | Only the official folder is fixed. Link and component migration needs design review. |
| Q39 | All | Which exact V1 scenarios, permission grants and service targets must pass? | Review examples, denials and measured performance and availability objectives with the club. | Explicitly provisional pilot targets pending sign-off. | No final per-action matrix, load profile or SLA. Keep unresolved behaviors gated. |
| Q43 | A B | Calendar closures, repricing, rebooking and capacity reductions? | Check approved term rules, preserve quotes, reject invalid reductions and allow only explicitly permitted rebooking. | Reviewed exceptions with participant notice. | L calendar hints conflict with F editing. No approved exception policy. |
| Q47 | Shared C D | Who handles exhausted deliveries, disputes, subject representation, withdrawal review and authorized media treatment or removal? | Restricted operator review with controlled redelivery and takedown escalation. | Manual case review with approved windows. | Escalation owners and response thresholds are unknown. |
| Q49 | E B A | After posting rejection, who investigates and how is the discrepancy resolved? | Use restricted review, preserve evidence and require separately authorized corrective action. | Independent escalation and documented re-submission after review. | D014 fixes separation and protection of history. Review routing, resolution, notifications and closure are undecided. |

## Non-blocking or deferrable

Keep a reviewed scope disposition. These decisions need not delay the approved core.

| ID | Area | Open question | Recommendation for review | Alternative | Why open and what changes |
| --- | --- | --- | --- | --- | --- |
| Q40 | D E | Public finance summaries? | Keep off until aggregates pass privacy review. | Publish a reviewed aggregate in V1 or defer. | Optional in D005, no approved public dataset. |
| Q48 | All | Optional prototype import, sharing and theme actions? | Retain on the parity checklist and review before deletion or expansion. | Approve selected enhancements in later scope. | UI presence alone does not establish a V1 mandate. |

## Recommended decision order

Obtain qualified purpose and link guidance for Q31 and Q33 alongside the Q21 feedback review. Gather the Q41 reporting and accounting parameters and written Q50 operating authority. Gather institutional and operational parameters in parallel. Preserve Q16 and Q49 for independent authority and discrepancy handling. Follow the [evidence register](outstanding_confirmations.md) before enabling externally dependent behavior.
