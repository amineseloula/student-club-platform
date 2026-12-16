# Provisional constraints and separate MLD proposals

The Task 004 proposals were evaluated against the current [logical constraints](../logical/provisional_constraints.md) and documented authority. None of the recommendations below is entered as an approved business decision. The [gate register](open_decisions.md) lists the six additional physical questions and evidence owners.

## Q21 · Optional, detached and one-time feedback

Recommend no ordinary self-service edit after acceptance for V1. The settled relation pair already permits one optional response: B16 uniquely consumes qualifying attendance, and B14 stores event-scoped content without an author FK. An authorized disposition case may independently restrict or remove identified content under Q31/Q33. It may not become an author-search feature or an edit entitlement. Certificate eligibility follows qualifying attendance independently. A confirmed removal is not permission for a second response. No logical amendment is needed for ordinary non-editable V1 if approved.

Test correlations in low-attendance events, exact timestamps and ordering, small groups, free-text disclosures, request and job IDs, IP/log metadata, error context and audit details. Separate eligibility and response identifiers and suppress convenient correlation in staff reports and telemetry. Retain only the evidence justified by policy. Assess the remaining linkage risks before making any anonymity claim. Editing or a durable reidentification link would require separate approval and a new MLD review.

## Q31 · Retention by purpose and category

S06 holds confirmed version, purpose, trigger and duration or end condition. S04 records evidence and approved disposition. S07 captures the hold, justification and review. Use required keys and optional dates as specified in the MLD. Confirmation matters at transition time: an unconfirmed edition or missing authority blocks irreversible deletion and requires review, including the copies and recovery paths. Do not invent default durations or legal bases. A blocked disposition is a review obligation, not indefinite retention authority. No structural change to the MLD is proposed.

## Q33 · Revocation, protected attribution and restore

Use A02 to revoke access, A01 for stable identity and S01 for historical attribution with only a justified optional person link. Preserve typed approvals, original receipts, financial makers and governance history. Deny current reads after revocation regardless of remaining references. A restore stays isolated until applicable revocations, dispositions, object restrictions and holds are reapplied. Exact surviving columns and field-level unlinking or irreversible anonymization remain pending approved matrices. All FK deletion actions remain restrictive. No general cascade or fresh privilege follows from historical evidence.

## Q41 · Deterministic residual reconciliation proposal

1. Use exact unrounded quotas or approved rational amounts. Reject nonfinite, negative or out-of-range inputs and cases where exact quotas do not sum to the stated total.
2. Round each share to two places, half-even. Calculate the signed cent difference between the original total and those rounded amounts.
3. For a positive difference, give one cent to the eligible share with the largest positive rounding error, computed as exact quota less allocated value. For a negative difference, subtract a cent from the eligible share with the greatest over-rounding error, computed as allocated value less exact quota.
4. Recompute priorities after each step. Use an immutable explicit share order, then a stable identifier only if the approved ordering scheme requires a final tie breaker. Require the ordering context to be present and deterministic. Never assign outside an approved allocation bound or below zero. Exclude shares exhausted at their relevant bound. Reject infeasible results rather than quietly overrun a limit. Confirm whether a first rounded line outside its own bounds is rejected or adjusted by an approved exceptional rule. The examples below assume originally rounded lines are within their bounds.
5. Preserve exact original quotas or enough original inputs to reproduce them, policy edition, ordering, adjustments and actual shares with the approved breakdown. Final sums must reconcile. Verify locks and independent excess approval across all affected accounts and categories.

The selected exposure in Task 005 is documentation and tested fixtures. The chosen residual recipient algorithm is still awaiting owner approval. Explicit authorized reconciled final shares remain usable. Add a separate typed calculation-evidence relation to the MLD only if the owner requires independently querying the unrounded quotas and step history, beyond the existing E23 distribution evidence and immutable outcome. For RE25 and RE69 review the required stable ordering source before extending this procedure to return/authority shares.

| Fixture in DZD | Half-even first pass | Proposed reconciliation |
| --- | --- | --- |
| Equal quotas 0.005, 0.005 on 0.01 | 0.00, 0.00 | Add 0.01 to the earlier stable eligible share. |
| 1.004, 2.003, 3.003 across three categories on 6.01 | 1.00, 2.00, 3.00 | Add 0.01 to the greatest under-rounding, first share. |
| Equal quotas 0.015, 0.015 on 0.03 | 0.02, 0.02 | Subtract 0.01 from the earlier stable eligible share. |
| All-zero shares on 0.00 | 0.00, 0.00 | No redistribution. Reject a non-zero total against all-zero inputs. |
| Two 0.005 shares with both caps at zero | 0.00, 0.00 | Reject: no eligible share can absorb the cent. |
| Repeat an identical input and immutable order | Same quantities, bounds and policy | Same final vector and residual record on every retry. |

## Q50 · Proposed receipt-only return branch requiring an MLD amendment

The active E08–E11 and RE25/RE69 path remains tied to original allocations. Never invent a charge or allocation. E03 and E28 can record actual wholly unmatched funds under authorized treasury review and E29 preserves reserved money. Until approval, keep payout disabled on a receipt with no matched allocation.

### Separate proposal for review

- A new receipt-return review would require an FK to the original E03 receipt, uniquely scoped review trigger, receipt and verification evidence, reconciler, reviewed epoch, documented grounds and calculated refundable residual before authorizing any held amount. At the review and again at execution, confirm original cash, same student and no use of the same residual by any allocation, hold or prior execution. Treat evidence uncertainty as pending.
- Add independent president authorization records referencing that exact reviewed receipt/residual and amount. Preserve maker, scope, independent ruling and remaining authority. A distinct treasury executor may record full or partial payouts with an immutable execution ID, provider/evidence reference, amount, time and source authorization. Enforce deduplication and positivity.
- Bind a separate immutable accounting proposal and independently approved posting to each actual execution. The MLD would need either an explicitly exclusive new refund source in E12, or an approved shared subtype preserving existing RE25/RE69 constraints. Reuse E15/E16 approval and posting trace. Do not point an unmatched execution through E11 as though it used an original allocated portion.
- Serialize changes against the receipt and affected allocations before checking conservation and availability. The original receipt equals disjoint available, reserved, allocated outside holds and actually returned amounts. Convert the authorized hold into actual return exactly once. A paid return can neither count as allocation nor be paid again. Reconcile uncertain external payouts before retrying.
- Record the receipt, original confirmation evidence, affected sums, reason, treasury reconciliation, distinct authorization, executor and posting independently. Preserve the allocation-based refund mechanism unchanged. This branch requires explicit owner and authority confirmation followed by a reviewed MLD amendment. No table, relationship or executable payout for the proposal belongs to the 147-table plan.

## Other conditional mapping · Profile images

The full brief asks for Profile image Storage boundaries. The current A01 and D07 catalogs carry no explicit stable profile image use relation. A purpose-scoped profile asset association would need an owner-reviewed MLD amendment, subject or uploader evidence, version, public field scope and authorized cleanup. The proposed Storage class can be reviewed now. Keep serving profile image links unavailable until the necessary association and authority are approved. No addition was made to the logical model.
