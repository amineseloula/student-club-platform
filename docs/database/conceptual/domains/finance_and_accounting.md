# E — Finance and accounting

E owns debt, money, decisions, budgets and official recognition. Follow a receipt through E1, E2 and E4–E5 for recognition, or through E3 for refund review. Coverage, available amounts and statement totals are calculated facts.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## E1 — Charge sources and collections

Annual and event obligations specialize a common charge by mutually exclusive source. Derive the debtor from the approved term or registration. The receipt independently identifies the paying student. Many portions connect money to debt. A receipt may initially have no assigned portion. E28 documents residuals and redistribution, including independent authority for material changes. Do not construct refunds for unmatched money.

```mermaid
erDiagram
    E01_FinancialObligation ||..o| A12_AnnualMembership : RE01_assesses_dues
    E01_FinancialObligation |o..o| B08_Registration : RE02_charges_booking
    E02_AnnualFeeEdition }o..|| A08_AcademicYear : RE03_prices_year
    E01_FinancialObligation }o..o| E02_AnnualFeeEdition : RE04_applies_fee
    E03_PaymentReceipt }o..|| A01_Person : RE05_received_from
    E03_PaymentReceipt }o..|| S01_HistoricalActor : RE06_recorded_by
    E03_PaymentReceipt ||..o{ E04_PaymentAllocation : RE07_distributed_as
    E04_PaymentAllocation }o..|| E01_FinancialObligation : RE08_applied_to
    E04_PaymentAllocation }o..o| E04_PaymentAllocation : RE09_adjusts_portion
    E04_PaymentAllocation }o..|| S01_HistoricalActor : RE10_attributed_by
    E28_ReceiptReconciliation }o..|| E03_PaymentReceipt : RE64_reconciles_receipt
    E28_ReceiptReconciliation }o..o{ E04_PaymentAllocation : RE65_reconciles_portions
    E28_ReceiptReconciliation }o..|| S01_HistoricalActor : RE66_reconciled_by
    E28_ReceiptReconciliation }o..o| S01_HistoricalActor : RE67_redistribution_authorized_by
```

[Question references](../logical_modeling_prerequisites.md) · Q07 Q16 Q19 Q31 Q33 Q41 Q43 Q50

## E2 — Verification and relief

Check the receipt and each qualifying portion under treasury authority. Multiple observations are history, never extra money. A waiver proposal has an amount and justification. A separate independent decision makes it effective. Treat approved relief as noncash.

```mermaid
erDiagram
    E05_PaymentVerification }o..|| E03_PaymentReceipt : RE11_checks_receipt
    E05_PaymentVerification }o..o{ E04_PaymentAllocation : RE12_checks_allocation
    E05_PaymentVerification }o..|| S01_HistoricalActor : RE13_checked_by
    E06_WaiverProposal }o..|| E01_FinancialObligation : RE14_seeks_relief
    E06_WaiverProposal }o..|| S01_HistoricalActor : RE15_proposed_by
    E06_WaiverProposal ||..o| E07_WaiverDecision : RE16_decided_through
    E07_WaiverDecision }o..|| S01_HistoricalActor : RE17_decided_by
```

[Question references](../logical_modeling_prerequisites.md) · Q16 Q41 Q49 Q50

## E3 — Refund provenance

The review follows the reservation to its charge and only the relevant portions. Each presidential decision assigns authority through RE69. An authorized treasury executor distinct from the authorizer can make partial payments. Independent presidential posting approval remains separate. RE25 records how much actually went back against each reviewed portion. No decision can distribute more than its authority or the remaining eligible funds.

```mermaid
erDiagram
    E08_RefundReview }o..|| E01_FinancialObligation : RE18_reviews_debt
    E08_RefundReview |o..o| B09_SeatReservation : RE19_reviews_expiry
    E08_RefundReview ||..|{ E09_ReviewedPortion : RE20_examines_portions
    E09_ReviewedPortion }o..|| E04_PaymentAllocation : RE21_traces_allocation
    E08_RefundReview ||..o{ E10_RefundDecision : RE22_receives_decision
    E10_RefundDecision }o..|| S01_HistoricalActor : RE23_authorized_actor
    E10_RefundDecision ||..o{ E11_RefundExecution : RE24_permits_payout
    E11_RefundExecution }o..|{ E09_ReviewedPortion : RE25_returns_portion
    E11_RefundExecution }o..|| S01_HistoricalActor : RE26_executed_by
    E10_RefundDecision }o..o{ E09_ReviewedPortion : RE69_authorizes_portions
    E08_RefundReview |o..o{ S02_AuditEvent : RE70_records_case_action
```

[Question references](../logical_modeling_prerequisites.md) · Q16 Q18 Q19 Q50 Q52

## E4 — Financial effects and evidence

Income, expense and adjustment proposals share a reviewable financial effect. Supporting document denotes the protected use of a cleared asset. Evidence for expenses is mandatory and income follows applicable settings. A proposal for a receipt is distinct from operational allocation.

```mermaid
erDiagram
    direction LR
    E12_FinancialTransaction }o..o| E03_PaymentReceipt : RE27_recognizes_receipt
    E12_FinancialTransaction }o..o| E11_RefundExecution : RE28_recognizes_return
    E12_FinancialTransaction }o..|| S01_HistoricalActor : RE29_originated_by
    E12_FinancialTransaction }o..o| E13_FinancialCategory : RE30_categorized_as
    E12_FinancialTransaction |o..o{ E14_SupportingDocument : RE31_documents_submission
    E03_PaymentReceipt |o..o{ E14_SupportingDocument : RE32_documents_receipt
    E14_SupportingDocument }o..|| D07_MediaAsset : RE33_uses_evidence
    E05_PaymentVerification }o..o{ E14_SupportingDocument : RE34_examines_evidence
```

[Question references](../logical_modeling_prerequisites.md) · Q16 Q28 Q29 Q31 Q41 Q49 Q50 Q51 Q52

## E5 — Recognition and correction

Only a presidential approval can support official posting. A refusal retains all verification and booking evidence for controlled review. A correction references an original and uses separately reviewed reversal and replacement effects. Neither review nor reversal implies return of cash.

```mermaid
erDiagram
    E12_FinancialTransaction ||..o{ E15_PostingDecision : RE35_receives_ruling
    E15_PostingDecision }o..|| S01_HistoricalActor : RE36_ruled_by
    E15_PostingDecision ||..o| E16_LedgerPosting : RE37_authorizes_posting
    E16_LedgerPosting ||..o{ E17_FinancialCorrection : RE38_corrected_through
    E17_FinancialCorrection |o..o| E12_FinancialTransaction : RE39_requests_reversal
    E17_FinancialCorrection |o..o| E12_FinancialTransaction : RE40_requests_replacement
    E17_FinancialCorrection }o..|| S01_HistoricalActor : RE41_opened_by
```

[Question references](../logical_modeling_prerequisites.md) · Q16 Q41 Q49

## E6 — Nested budget and commitments

The parent of an event allocation is one category allocation. The event itself can be referenced by several allocations over time. Use expense shares for category attribution and optional event attribution. D038 permits concurrent funding across categories and exact shares across allocations. Reconcile each expense once and preserve applicable revisions. A commitment reserves a share without recognizing spend. Reserve on cleared qualifying submission. Release on withdrawal or rejection and convert once on posting.

```mermaid
erDiagram
    E18_AnnualBudget ||..o{ E19_CategoryAllocation : RE42_allocates_category
    E19_CategoryAllocation }o..|| E13_FinancialCategory : RE43_names_category
    E19_CategoryAllocation ||..o{ E20_EventAllocation : RE44_subdivides
    E20_EventAllocation }o..|| B01_Event : RE45_funds_event
    E23_ExpenseDistribution }o..|| E12_FinancialTransaction : RE46_distributes_expense
    E23_ExpenseDistribution }o..|| E19_CategoryAllocation : RE47_draws_on_category
    E23_ExpenseDistribution }o..o| E20_EventAllocation : RE48_draws_on_event
    E22_FinancialCommitment }o..|| E23_ExpenseDistribution : RE49_reserves_share
    E23_ExpenseDistribution }o..|{ E21_BudgetRevision : RE68_checked_against
```

[Question references](../logical_modeling_prerequisites.md) · Q41 Q51

## E7 — Limits and exceptions

Every revision concerns exactly one of the three levels. The first defines its initial amount. A proposed excess must be tied to an actual effective limit and expenditure. Independent exception authority is additional to ordinary financial approval.

```mermaid
erDiagram
    direction LR
    E21_BudgetRevision }|..o| E18_AnnualBudget : RE50_revises_plan
    E21_BudgetRevision }|..o| E19_CategoryAllocation : RE51_revises_category
    E21_BudgetRevision }|..o| E20_EventAllocation : RE52_revises_event
    E21_BudgetRevision }o..|| S01_HistoricalActor : RE53_recorded_by
    E24_OverrunRequest }o..|| E21_BudgetRevision : RE54_exceeds_limit
    E24_OverrunRequest }o..|| E12_FinancialTransaction : RE55_covers_expenditure
    E24_OverrunRequest }o..|| S01_HistoricalActor : RE56_requested_by
    E24_OverrunRequest ||..o| E25_OverrunDecision : RE57_receives_exception
    E25_OverrunDecision }o..|| S01_HistoricalActor : RE58_approved_actor
```

[Question references](../logical_modeling_prerequisites.md) · Q16 Q41 Q51

## E8 — Reproducible reporting

A live dashboard is derived. D036 uses exact two-place DZD and local posting periods. Corrections appear in their own periods. A report preserves an as-of statement for reproducibility. Exports document generation and authorized delivery. Only reviewed aggregates may cross to an optional public summary. Underlying private details remain with E.

```mermaid
erDiagram
    E26_FinancialReport }o..o{ E16_LedgerPosting : RE59_includes_posting
    E26_FinancialReport ||..o{ E27_ReportExport : RE60_rendered_as
    E27_ReportExport }o..|| S01_HistoricalActor : RE61_requested_by
    E27_ReportExport }o..o| D07_MediaAsset : RE62_delivers_artifact
    E26_FinancialReport }o..o{ D05_ContentRelease : RE63_summarized_in
```

[Question references](../logical_modeling_prerequisites.md) · Q31 Q40 Q41
