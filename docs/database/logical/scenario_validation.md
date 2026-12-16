# Logical scenario walkthroughs

These are documentation-level walkthroughs of the [nine reconciled joint cases](../conceptual/scenario_validation.md) and the Task 004 boundary cases. No executable database claim follows. Assumptions about ESTIN data, example money, timing fixtures and scopes are illustrative. Pending branches are explicitly called out.

## Nine joint cases

| Case | Conceptual scope | Logical exercise | Expected result |
| --- | --- | --- | --- |
| SC-A | A02 A03 A05 A06 B08 | Confirm trusted mailbox and independent board finding. Book as verified student. A members-only offer sees no A12. | One eligible booking without membership or dues. Retain evidence and same subject. |
| SC-B | A12 B08 B09 E01 E03 E04 E05 E15 E16 RE12 | Record 3,000 DZD and allocate 1,000 dues and 2,000 event. Verify distinct portions. Confirm the timely held seat and approve the receipt for posting separately. | One receipt, summed credit 3,000 and recognized 3,000 only once after posting. |
| SC-C | E03 E04 E05 E06 E07 B09 | Verify 1,500 on a 2,000 obligation. Independent president approves 500 noncash relief before due time. | Operationally satisfied, cash remains 1,500. Pending relief or completion exactly at cutoff cannot confirm. |
| SC-D | B09 B10 E08 E09 E10 E11 RE25 RE69 | Expire 2,000 hold with 800 received. Preserve evidence and release once. Open one review. Independently authorize 600 and disburse 400 then 200 after reconciliation. | 800 reviewed at expiry, zero automatic payment. Later payouts exhaust 600. FIFO and unrelated dues stay intact. |
| SC-E | E05 E12 E15 B08 B12 | Verified operational coverage allowed attendance. President refuses the posting. Store refusal and discrepancy separately. | Zero posted income for the refused submission. Seat, attendance and verified evidence survive. |
| SC-F | E18 E19 E20 E21 E22 E23 E24 E25 RE68 | 500,000 annual, Events 250,000 with 80,000 Trip, 70,000 Sports. Add Equipment share on an authorized 12,000 expense, 9,000 Events plus 3,000 Equipment. | Events has 100,000 undistributed. One expense uses 12,000 annually. Check each budget revision and overrun independently. |
| SC-G | A01 A03 A04 A05 A22 A09 | Confirm an institutional comparison rule. End a prior assignment and subsequently reassign if verified and nonoverlapping. | Immutable original text and effective history. Same-time equivalent conflict denied. No transferred account or membership. |
| SC-H | D07 D09 D10 D11 D12 S04 | Withdraw one individual's grant on a shared asset. Locate release, placement and derivative uses and apply reviewed treatment. | Preserve other subjects and exact evidence. Restrict the affected uses, including previously linked references. |
| SC-I | A02 S01 S03 S04 S06 S07 E15 E16 | Verify deletion request, revoke access, classify retained evidence and link qualified holds. Preserve protected actor and required posting. Reapply authorized disposition on restore. | Necessary approval chain survives. No restored access. Exact surviving fields remain pending. |

## Eighteen requested boundary cases

| Scenario | Acceptance references | Expected behavior at the logical boundary |
| --- | --- | --- |
| Verified nonmember registration | SC-A · AT-ID-003 AT-EVT-003 | L-A05, L-A06 and L-B08. Mail verification alone fails. A valid board finding admits a verified-only student. |
| Renewal after a gap | AT-GOV-002 AT-GOV-003 | L-A10 and L-A12. Keep the same number and record no term in the missed year. Submit in configured late window and activate only at the confirmed date. |
| Historical identifier reassignment | SC-G · AT-ID-009 | L-A04 and L-A22. Compare equivalent multi-format values during overlap. Require evidence before legitimate reuse and preserve the earlier holder. |
| Failed presidential succession | AT-GOV-008 AT-GOV-009 | L-A17, L-A18 and L-A24. A declined or expired offer or failed MFA installs nobody. A vacancy blocks actions and requires confirmed recovery authority. |
| Concurrent final seat | AT-EVT-004 AT-EVT-005 | L-B08, L-B09, L-B10 and L-E01 serialize capacity and priority. The second contender gets no duplicate claim or charge. |
| Exactly at payment deadline | SC-C · AT-EVT-007 AT-EVT-008 | Compare full coverage evidence to L-B09 payment_due. Equality expires once. Preserve received money and release seat. |
| One receipt covering two obligations | SC-B · AT-FIN-004 AT-FIN-017 | L-E03 and L-E04 keep two same-person shares and one receipt. Replay adds no second posting. |
| Partial and waiver | SC-C · AT-FIN-010 | L-E05, L-E06, L-E07. Only actual verified funds and affirmative noncash approval can add to coverage. |
| Expired partially paid reservation | SC-D · AT-FIN-018 | L-B09 and L-E08 create one review for original affected portions. Late or unverified funds remain evidenced. |
| Unallocated receipt | AT-FIN-004 AT-FIN-017 | L-E03 and L-E28 preserve 100 DZD residual from 3,100 after 3,000 assigned. L-E29 can hold that amount. No obligation coverage or payout authority follows. |
| Partial refund executions | SC-D · AT-FIN-011 | L-E10, L-E11, L-RE69 and L-RE25 permit bounded 400 plus 200 on 600 authorized, then deny an excess and repeated recognition. |
| Shared expense | SC-F · AT-FIN-013 | L-E23, L-RE68 and L-E30 retain two authorized parts and verify each applicable scope. Annual consumption appears once. |
| Rounding difference | AT-FIN-013 AT-FIN-014 | Two half-even 0.005 shares yield zero before reconciliation on 0.01. The Q41 proposal allocates a cent to an eligible deterministic recipient only after approval. Settled assumption requires exact reconciliation. |
| Detached participation | AT-EVT-012 AT-EVT-013 | L-B16 consumes one qualifying attendance and L-B14 keeps only event content. Concurrent second submission denied. Certificate remains independent. |
| Scheduled multilingual replacement | AT-CMS-002 AT-CMS-003 | L-D03, L-D05, L-D16 and L-RD09 pin versions. Editing Arabic leaves English intact. Replacement requires new approval and obsoletes old work. |
| Access after membership loss | AT-COM-002 AT-COM-003 | L-C05 and L-RC11 retain original match. Lose all current original rights and deny read. Requalify under an original condition and permit access. |
| Individual photo withdrawal | SC-H · AT-CMS-008 | L-D11 and L-D12 locate each affected use. An album or event grant does not override consent withdrawal. Preserve proof and other grants. |
| Deletion with prior approval | SC-I · AT-ID-008 AT-SHR-010 | L-S01, L-S03, L-S04 and L-E15 preserve approved history while revoking live identity and applying qualified scoped dispositions. Restore cannot reopen access. |

All effects remain in the owning module. The [transaction contracts](transaction_boundaries.md) define the coordinated checks, including concurrent verification and expiry, gated policy branches and provider reconciliation.
