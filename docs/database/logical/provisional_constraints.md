# Provisional constraints and candidate resolutions

**Task 006B update.** See D040–D046 and the [approved logical amendment](006b_approved_amendments.md) for settled directions. External confirmation and payout gates remain. Earlier proposals below are historical.

All five are within the design boundary established in [Task 003C](../../../reports/003C_logical_decision_resolution.md). The approved portions operate independently of any unresolved branch. The [external evidence register](../../decisions/outstanding_confirmations.md) owns stakeholder, evidence and safe resolution dates.

| Open question | Exact scope | Settled representation | Provisional behavior |
| --- | --- | --- | --- |
| Q21 | B14 event_feedback, B16 feedback_eligibility_use, B19 certificate_status_event · LC-B08 | Consume once against attendance, write detached response atomically and keep ordinary staff output identity-free. | Feedback ownership for edits, edit history or authorized long-term linkage awaits confirmation. Avoid correlating response ID with eligibility in logs, timestamps, audit, request records and exports. Review rare events and free text. Keep feedback editing unavailable. |
| Q31 | S04 privacy_disposition, S06 retention_policy_edition, S07 retention_hold and disposition links · LC-S04 | Preserve purpose, category, applicable version, trigger, review, hold, completion evidence and scope across sources and copies. | Which evidence is required or prohibited, its lawful basis, durations, hold and disposal authority and final erase/survival rules await qualified confirmation. |
| Q33 | A01 person, A02 account_identity, A04 academic_identifier_assignment, S01 historical_actor, S03 privacy_request and S04 privacy_disposition · LC-S05 | Disable current access, preserve evidence of action and separate stable attribution from an optionally retained protected person link. | Exact surviving identity and financial actor links, field-level minimization, detachment and irreversible anonymization method await qualified confirmation. Unlinking alone cannot demonstrate anonymity. Reapply approved disposition before restored access. |
| Q41 | E23 expense_distribution, E30 posting_budget_use, RE25 and RE69 money shares · LC-E10 | Apply exact DZD, half-even first rounding and fixed reconciliation. Preserve explicitly approved final share amounts and original calculation evidence. | Residual allocation order including equal-error ties remains provisional. See the candidate calculation below. Reporting year and ranges remain separate questions. |
| Q50 | E03 payment_receipt, E04 payment_allocation, E28 receipt_reconciliation, E29 receipt_fund_hold and E08–E11 return path · LC-E11 | Conserve available, held, allocated and returned amounts. Reconcile unallocated and partially allocated receipts. Posted and operational facts remain separate. | Authorization and scope for returning wholly unmatched funds still pending. No settled return exists without original allocation evidence. See the proposed receipt-linked route below. |

## Q41 · Candidate deterministic reconciliation

This is a proposal for review. The relation retains the exact input amounts or ratios, the immutable approved share order, applicable version, reviewer, calculation and final shares. The proposed tie order has no operative authority.

1. Work with exact decimal or rational arithmetic of sufficient precision. Use minor units for reconciliation arithmetic and the original exact unrounded quota for ranking. A quoted or entered DZD amount exceeding two decimals is rejected.
2. Round each calculated quota half-even to two places. Subtract the sum of rounded shares from the target total in exact minor units. Define each current error as exact quota minus current share.
3. For a positive remainder, add one minor unit at a time to the eligible share with the greatest current error. Recompute its error after the adjustment. Exclude shares at a confirmed per-share upper bound and respect scoped remaining control limits.
4. For a negative remainder, subtract one minor unit at a time from the eligible share with the smallest current error. Exclude shares already at zero or an approved lower bound. Recompute after each step.
5. For equal residual claims, prefer the earlier immutable, explicitly recorded share order accepted with the split. Require unique order within the calculation. Reject missing order, infeasible bounds, or any result that cannot reconcile. If funds were already reserved, recheck consequences and independent approval against every affected limit.
6. Preserve the original unrounded ratios, approved order, policy edition, adjustments and exact results for replay after a budget or statement revision. Until the owner approves a residual policy, use authorized, explicitly reconciled final shares with preserved evidence. Keep computed disputed distributions gated.

For 0.01 DZD divided equally, both 0.005 quotas round to zero. Adding 0.01 to the earlier eligible share yields the target. For 0.02 DZD divided across four 0.005 quotas this is repeated twice with ranking recalculated. For 0.03 DZD divided into two 0.015 quotas, each first rounds to 0.02. Subtract 0.01 from the earlier eligible share to reach 0.03. A bounded share already at its lower or upper limit is skipped. Exact replay uses the same inputs and order, rather than database retrieval order.

## Q50 · Candidate independently authorized receipt return

The proposal below remains outside the relation and integrity counts. Seek explicit authority under Q50 and compatibility review with D039. No authorization exists from creating a receipt or reconciliation.

- Record a receipt-linked proposal against justified, unallocated and unreturned available money, identifying the actual payer, purpose, reviewed evidence and amount. Preserve treasury reconciliation and a separate exclusive fund hold with its own outcome. Recheck that neither an allocation nor a conflicting reviewed return already claims the same money.
- Record an independent presidential authorization or refusal with exact original receipt, protected authority, amount and timestamp, after the authorized receipt reconciliation. Allow execution only by a distinct authorized treasury executor within remaining approval and hold. Trace each actual execution to the original receipt and proposed decision. Preserve real payout evidence, partial-execution conservation, corrections and one separately independently approved accounting effect per execution.
- Coordinate reservation of funds and payout across any competing allocation or traced return. Do not overlap an allocation-linked payout and a receipt-level payout against the same money. Never fabricate a charge or allocation. Until adopted, retain wholly unmatched money under controlled review and deny a payout with no original allocation.

## Other confirmations and gates

| Classification | Follow-up and gate |
| --- | --- |
| Configurable values | Q07 renewal dates/criteria and Q52 deadlines, pauses and escalation settings before the applicable operational workflow. Q18 approved deductions and exceptional terms before affected offers. Q41 reporting calendar before first applicable reporting. |
| Institutional evidence | Q01 formats and equivalences, Q02 codes and levels, Q10 evidence and terms. Verify before real intake, verification or reassignment. |
| Operational authority | Q05 emergency recovery, Q46 charter and eligibility adjudication, Q18 exceptional cancellation terms, Q50 unmatched return authority and Q52 escalation procedures. Block unsupported actions. |
| Legal and accounting evidence | Q21 feedback review, Q31 lawful retention rules, Q33 exact surviving fields and qualified detachment methods, Q41 accounting and financial reporting requirements. Adopt no invented standard or duration. |
| Physical design | Q26, Q28, Q34–Q37 retain their original gates. See [Task 005 prerequisites](physical_modeling_prerequisites.md). |
| Implementation | Q24 provider reply matching evidence for Q44 and later issues, including Q08, Q16, Q20, Q27, Q43, Q47 and Q49, retain their existing gates. Conditional Q40 and Q48 remain deferred. |

See the [question register](../../decisions/open_questions.md) for the complete status and authority history.
