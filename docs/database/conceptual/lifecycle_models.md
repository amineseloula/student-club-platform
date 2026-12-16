# Conceptual lifecycles

The sixteen views describe business outcomes. **All state labels and intermediate stages are proposed vocabulary.** Arrows mean permitted progress under the accompanying conditions. Branches illustrate distinct possible outcomes or parallel concerns and do not guarantee a transition. No arrow settles an [open question](logical_modeling_prerequisites.md). An actor, approval, observation or historical fact remains independently evidenced even where the diagram follows a single path.

Read with [conditional rules](conceptual_constraints.md), [cardinalities](association_catalog.md) and [joint cases](scenario_validation.md). In particular a notice, clock tick or accounting refusal is never an implicit business authorization.

## 1. Student identity verification

A03 A04 A05 A06 · RA05 RA06 RA09 · D011 D012

```mermaid
flowchart LR
    ConfirmedMailbox --> Requested --> BoardReview --> VerifiedStudent
    BoardReview --> Declined
    Requested --> Withdrawn
    Declined --> NewAttempt
    Withdrawn --> NewAttempt
```

A positive finding needs verified academic evidence. No club application or membership follows automatically. Keep prior claims after a verified change. D022–D024 preserve submitted text, comparison evidence, reviewed program and level and one pending request per person and purpose. Q08 governs conflicts.

## 2. Membership application

A10 A11 A12 · RA12 RA14 RA16 · D002 D003

```mermaid
flowchart LR
    VerifiedStudent --> Submitted --> BoardReview --> Approved --> TermCreated
    BoardReview --> Rejected
    Rejected --> NewAttempt
    Submitted --> Withdrawn --> NewAttempt
```

Each new attempt has its own identity. Rejection preserves login and verification. Keep one pending attempt per person, purpose and year. Preserve applicable accepted terms and policy on each corrected submission. Q08 governs conflicts.

## 3. Annual membership and renewal

A09 A10 A12 · RA17 RA18 RA19 · D003 D016

```mermaid
flowchart LR
    CurrentTerm --> RenewalRequested --> NewApproval --> NextTerm
    RenewalRequested --> RenewalDeclined
    CurrentTerm --> EndOfTerm
    EndOfTerm --> Gap --> RenewalRequested
```

Same permanent number. The current term follows its own dates even after refusal of renewal. No automatic rollover or lapse from arrears. D025 accepts regular or authorized late intake from opening up to but excluding close. A timely decision may follow close within the year. Start at the later of approval and year start. No pending rights.

## 4. Presidential succession

A15 A16 A17 A18 · RA26 RA27 RA29 RA31 · D003 D008

```mermaid
flowchart LR
    Proposed --> Accepted --> Revalidated --> Installed
    Proposed --> Refused
    Proposed --> Failed
    Accepted --> Blocked
    Proposed --> Expired
    Installed --> EligibilityLost --> OperationsSuspended
    TermEndedWithoutSuccessor --> Vacancy --> RecoveryReview
```

Bind the incumbent, eligible candidate, precise dates and MFA. Acceptance does not itself install a president. No overlapping mandate. D026 and D027 require verified active standing at nomination, acceptance and installation, with renewed assurance at installation. Close stale and failed offers. A failed offer leaves the original end unchanged. Block vacancy operations until authorized recovery. Interruption or account recovery cannot install a proxy. Q04, recovery authority and loss adjudication remain outstanding.

## 5. Event publication

B01 B04 B06 · RB04 RB06 RB09 · D004

```mermaid
flowchart LR
    Draft --> Ready --> Published --> Withdrawn
    Published --> Cancelled --> CancellationNotice
```

The authorized president or board publisher must validate the current terms. Cancellation closes booking independently of any visible notice. D028 limits whole-event cancellation to the president or explicitly authorized operator. Preserve actor, time, reason and terms. Stop new registrations, promotion and reminders, invalidate tickets and route the applicable cash for review.

## 6. Event registration and reservation

B08 B09 E01 · RB16 RE02 RE19 · D015 D017

```mermaid
flowchart TD
    Requested --> Eligible --> FreeConfirmed
    Eligible --> PaidHold --> FullCoverage --> Rechecked --> Confirmed
    PaidHold --> Expired --> Released
    Confirmed --> TimelyCancellation
    FreeConfirmed --> TimelyCancellation
    PaidHold --> TimelyCancellation
    TimelyCancellation --> Released
```

Only an eligible available place can be allocated. Full coverage is an E observation. B must still establish a live seat, capacity, eligibility and time. Coverage must be complete strictly before cutoff. Equality expires the hold. Failure of recheck grants nothing. Partial funds start review on expiry. Reconcile pending or late evidence without reviving the claim. Ordinary cancellation is denied at and after its own cutoff.

## 7. Waiting list entry

B08 B09 B10 · RB17 RB18 · D004 D017

```mermaid
flowchart LR
    FullAndEnabled --> Waiting --> EarliestEligible --> Promoted
    Waiting --> Withdrawn
    Waiting --> SkippedForThisPass --> Waiting
    Withdrawn --> PermittedTailReentry --> Waiting
```

Only an available seat permits promotion. Create a free confirmation or paid hold once, before serving later eligible arrivals. D029 preserves durable arrival order on temporary skips. Allow withdrawn or expired participants to rejoin at the tail only when open and permitted. Cap promoted holds at the final deadline and stop paid promotion if no time remains.

## 8. Payment verification

E03 E04 E05 · RE07 RE11 RE12 · D014 D019

```mermaid
flowchart LR
    Recorded --> UnderReview --> Verified
    UnderReview --> Discrepancy
    Verified --> EligiblePortions
    Recorded --> Unallocated --> Reconciliation
    Reconciliation --> AuthorizedRedistribution --> UnderReview
```

Treasurer checks actual amount, method, evidence and portions for the same student. Only verified assigned portions contribute. A receipt may await allocation. No posting decision occurs here. D037 preserves instructions, original allocations and compensating changes. Require independent authority for material changes and reverify replacements. Flag affected rights for review. No wholly unmatched payout.

## 9. Financial posting approval

E12 E15 E16 E17 · RE35 RE37 RE38 · D005 D014

```mermaid
flowchart LR
    Draft --> Submitted --> Approved --> Posted
    Submitted --> Rejected --> DiscrepancyReview
    Posted --> CorrectionCase
    ClearedExpenseSubmission --> Committed --> ConvertedOnPosting
    Committed --> ReleasedOnRejectionOrWithdrawal
```

Independent president decides on exact terms. Rejection after verification preserves evidence, seats and attendance. Q49 governs review. Corrections use new reversal and replacement effects without rewriting the posted original. D036 and D038 recognize each effect in its own posting period and reconcile all applicable shares and limits.

## 10. Fee waiver

E06 E07 · RE14 RE16 RE17 · D013

```mermaid
flowchart LR
    Proposed --> Pending --> Approved --> ReliefApplied
    Pending --> Rejected
```

Treasurer provides justification. Independent president decides. Partial or full relief counts once without any cash receipt. Missing independent authority leaves a pending case under Q16.

## 11. Refund review and execution

E08 E09 E10 E11 · RE19 RE20 RE22 RE24 RE25 · D017 D019

```mermaid
flowchart TD
    ReceivedPortions --> ReviewOpen --> TreasuryReconciled
    TreasuryReconciled --> Authorized --> PartialExecution --> RemainingAuthority
    RemainingAuthority --> PartialExecution
    RemainingAuthority --> Completed
    Authorized --> Completed
    TreasuryReconciled --> Refused
    ReviewOpen --> AwaitingEvidence --> ReviewOpen
    ReviewOpen --> Overdue --> Escalation
```

Review is mandatory at unsatisfied expiry with received portions. Authorization and payout require separate evidence. No automatic payment, even on authorization. D028 and D039 include applicable cancellation and late-money reviews. Reconcile new evidence within the existing case. Only independent presidential decisions authorize traced portions. A distinct authorized treasury executor may pay in parts. Each execution needs separate independent posting approval for recognition. Track pauses and review dates. Escalation never forfeits funds.

## 12. Ticket validity and attendance

B11 B12 B13 · RB19 RB20 RB21 RB23 · D004 D015

```mermaid
flowchart LR
    Confirmed --> ValidTicket --> Redeemed --> Present
    ValidTicket --> Invalidated
    Confirmed --> ManualCheck --> Present
    Present --> ReviewedCorrection
    Present --> OptionalFeedbackUse
    Present --> EligibleProof --> Issued --> Suspended
    Suspended --> ConfirmedLoss --> Revoked
    Revoked --> Revalidated --> Replacement
```

The QR path consumes one valid credential. Manual fallback requires an authorized operator, verified participant and reason, exhausting the same right. Presence is an observation. Q20 governs correction authority. D030 separates single-use eligibility from response content. Proof is independent. Suspend disputed access, revoke confirmed losses, revalidate replacements and permit one effective proof only.

## 13. Announcement publication

C02 C04 C05 · RC04 RC08 RC09 · D006

```mermaid
flowchart LR
    Draft --> Scheduled --> Published --> Archived
    Draft --> Published
    Scheduled --> Superseded
```

Validate publisher and current version, resolve the actual release population once. No anonymous recipient inventory. Recheck restricted reads. D031 takes the union with all grounds, including only confirmed event participants. For restricted reads require original inclusion and a currently valid original criterion, including requalification. New targets require a new edition.

## 14. CMS content publication

D03 D04 D05 · RD06 RD08 RD09 · D007

```mermaid
flowchart LR
    Draft --> Scheduled --> Published --> Archived
    Draft --> Published
    Scheduled --> Superseded --> NewApproval --> Scheduled
    EarlierRevision --> RestoredDraft
    RestoredDraft --> Scheduled
```

An authorized release needs at least one approved language. Restore as a new draft with provenance. No automatic republishing. D032 binds each change to one locale. Keep drafts separate, reapprove replacement selections, invalidate obsolete work and recheck authority and assets. Try requested, English, French and Arabic released variants without repetition.

## 15. Media consent withdrawal

D08 D10 D11 D12 · RD24 RD27 RD29 RD30 · D020

```mermaid
flowchart TD
    Granted --> Withdrawn --> UsesIdentified --> Review
    Review --> Removed
    Review --> AuthorizedTreatment
```

Apply the review to each affected use. Stop disallowed exposure, preserve other individuals’ evidence and recognize cache limitations. Q31 and Q47 require qualified review.

## 16. Account deletion

A02 S03 S04 S01 · RS01 RS03 RS06 RS08 RS09 · D021

```mermaid
flowchart TD
    Requested --> Verified --> AccessRevoked --> ScopeReview --> Disposed
    ScopeReview --> JustifiedRetention
    ScopeReview --> HoldReview --> Reassessment
    Reassessment --> ScopeReview
```

Disposition can differ by information class. Deny unjustified access, remove or anonymize eligible data and preserve consistent justified history. A hold on one class does not restore login. Use versioned purpose-specific schedules and authorized, reviewed holds. Prevent restored account access and reapply approved actions across copies. Q31 and Q33 require qualified confirmation.
