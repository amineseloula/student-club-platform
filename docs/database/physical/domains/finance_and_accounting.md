# Finance and accounting · PostgreSQL design

Exact two-place DZD. Verification and approved relief affect operational standing; posted recognition has independent authority. Protect each receipt, original allocation, refund authorization and execution. Preserve immutable transaction/version lineage and separate correction. Shared budgets reconcile at leaf and ancestor constraints without double counting. Q41 residual choice and Q50 unmatched returns remain provisional.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_finance__financial_obligation {
        uuid financial_obligation_id PK
        numeric assessed_amount
        uuid annual_membership_id FK
        uuid event_registration_id FK
        uuid annual_fee_edition_id FK
    }
    ldc_finance__payment_receipt {
        uuid payment_receipt_id PK
        numeric received_amount
        uuid payer_person_id FK
        uuid recorder_actor_id FK
    }
    ldc_finance__payment_allocation {
        uuid payment_allocation_id PK
        numeric allocated_amount
        uuid payment_receipt_id FK
        uuid obligation_id FK
        uuid adjusted_allocation_id FK
        uuid attributed_actor_id FK
    }
    ldc_finance__payment_verification {
        uuid payment_verification_id PK
        uuid payment_receipt_id FK
        uuid verifier_actor_id FK
    }
    ldc_finance__waiver_proposal {
        uuid waiver_proposal_id PK
        numeric proposed_relief
        uuid obligation_id FK
        uuid proposer_actor_id FK
    }
    ldc_finance__waiver_decision {
        uuid waiver_decision_id PK
        uuid waiver_proposal_id FK
        uuid decision_actor_id FK
    }
    ldc_finance__receipt_reconciliation {
        uuid receipt_reconciliation_id PK
        numeric reviewed_amount
        uuid payment_receipt_id FK
        uuid reconciler_actor_id FK
        uuid redistribution_authorizer_id FK
    }
    ldc_finance__receipt_fund_hold {
        uuid receipt_fund_hold_id PK
        uuid reconciliation_id FK
        uuid payment_allocation_id FK
        uuid refund_review_id FK
        numeric amount
    }
    ldc_finance__verification_allocation {
        uuid payment_verification_id PK, FK
        uuid payment_allocation_id PK, FK
    }
ldc_finance__payment_receipt ||..o{ ldc_finance__payment_allocation : fk_e04_1
ldc_finance__financial_obligation ||..o{ ldc_finance__payment_allocation : fk_e04_2
ldc_finance__payment_allocation |o..o{ ldc_finance__payment_allocation : fk_e04_3
ldc_finance__payment_receipt ||..o{ ldc_finance__payment_verification : fk_e05_1
ldc_finance__financial_obligation ||..o{ ldc_finance__waiver_proposal : fk_e06_1
ldc_finance__waiver_proposal ||..o| ldc_finance__waiver_decision : fk_e07_1
ldc_finance__payment_receipt ||..o{ ldc_finance__receipt_reconciliation : fk_e28_1
ldc_finance__receipt_reconciliation ||..o{ ldc_finance__receipt_fund_hold : fk_e29_1
ldc_finance__payment_allocation |o..o{ ldc_finance__receipt_fund_hold : fk_e29_2
ldc_finance__payment_verification ||..o{ ldc_finance__verification_allocation : fk_re12_1
ldc_finance__payment_allocation ||..o{ ldc_finance__verification_allocation : fk_re12_2
```

## Physical view 2

```mermaid
erDiagram
    direction LR
    ldc_finance__refund_review {
        uuid refund_review_id PK
        numeric amount_under_review
        timestamptz review_due
        timestamptz decision_due
        uuid obligation_id FK
        uuid expired_reservation_id FK
    }
    ldc_finance__refund_reviewed_portion {
        uuid refund_reviewed_portion_id PK
        numeric reviewed_amount
        uuid refund_review_id FK
        uuid original_allocation_id FK
    }
    ldc_finance__refund_decision {
        uuid refund_decision_id PK
        numeric authorized_amount
        timestamptz payout_due
        uuid refund_review_id FK
        uuid authorizer_actor_id FK
    }
    ldc_finance__refund_execution {
        uuid refund_execution_id PK
        numeric returned_amount
        uuid refund_decision_id FK
        uuid executor_actor_id FK
    }
    ldc_finance__refund_execution_share {
        uuid refund_execution_id PK, FK
        uuid reviewed_portion_id PK, FK
        numeric returned_share
    }
    ldc_finance__refund_authorized_share {
        uuid refund_decision_id PK, FK
        uuid reviewed_portion_id PK, FK
        numeric authorized_share
    }
    ldc_finance__financial_movement {
        uuid financial_movement_id PK
        numeric amount
        uuid receipt_source_id FK
        uuid refund_execution_source_id FK
        uuid originator_actor_id FK
        uuid financial_category_id FK
    }
    ldc_finance__posting_decision {
        uuid posting_decision_id PK
        uuid financial_movement_id FK
        uuid approver_actor_id FK
    }
    ldc_finance__ledger_posting {
        uuid ledger_posting_id PK
        timestamptz posted_at
        uuid posting_decision_id FK
    }
    ldc_finance__financial_correction {
        uuid financial_correction_id PK
        uuid original_posting_id FK
        uuid reversal_movement_id FK
        uuid replacement_movement_id FK
        uuid opened_by_actor_id FK
    }
ldc_finance__refund_review ||..o{ ldc_finance__refund_reviewed_portion : fk_e09_1
ldc_finance__refund_review ||..o{ ldc_finance__refund_decision : fk_e10_1
ldc_finance__refund_decision ||..o{ ldc_finance__refund_execution : fk_e11_1
ldc_finance__refund_execution |o..o{ ldc_finance__financial_movement : fk_e12_2
ldc_finance__financial_movement ||..o{ ldc_finance__posting_decision : fk_e15_1
ldc_finance__posting_decision ||..o| ldc_finance__ledger_posting : fk_e16_1
ldc_finance__ledger_posting ||..o{ ldc_finance__financial_correction : fk_e17_1
ldc_finance__financial_movement |o..o| ldc_finance__financial_correction : fk_e17_2
ldc_finance__financial_movement |o..o| ldc_finance__financial_correction : fk_e17_3
ldc_finance__refund_execution ||..o{ ldc_finance__refund_execution_share : fk_re25_1
ldc_finance__refund_reviewed_portion ||..o{ ldc_finance__refund_execution_share : fk_re25_2
ldc_finance__refund_decision ||..o{ ldc_finance__refund_authorized_share : fk_re69_1
ldc_finance__refund_reviewed_portion ||..o{ ldc_finance__refund_authorized_share : fk_re69_2
```

## Physical view 3

```mermaid
erDiagram
    direction LR
    ldc_finance__annual_budget {
        uuid annual_budget_id PK
    }
    ldc_finance__category_allocation {
        uuid category_allocation_id PK
        uuid annual_budget_id FK
        uuid financial_category_id FK
    }
    ldc_finance__event_allocation {
        uuid event_allocation_id PK
        uuid category_allocation_id FK
        uuid event_id FK
    }
    ldc_finance__budget_revision {
        uuid budget_revision_id PK
        numeric allocated_limit
        timestamptz effective_at
        uuid annual_budget_id FK
        uuid category_allocation_id FK
        uuid event_allocation_id FK
        uuid recorder_actor_id FK
    }
    ldc_finance__financial_commitment {
        uuid financial_commitment_id PK
        numeric committed_amount
        uuid expense_distribution_id FK
    }
    ldc_finance__expense_distribution {
        uuid expense_distribution_id PK
        numeric applied_amount
        uuid movement_id FK
        uuid category_allocation_id FK
        uuid event_allocation_id FK
    }
    ldc_finance__financial_statement {
        uuid financial_statement_id PK
    }
    ldc_finance__posting_budget_use {
        uuid ledger_posting_id PK, FK
        uuid expense_distribution_id PK, FK
    }
    ldc_finance__statement_posting {
        uuid financial_statement_id PK, FK
        uuid ledger_posting_id PK, FK
    }
    ldc_finance__distribution_budget_revision {
        uuid expense_distribution_id PK, FK
        uuid budget_revision_id PK, FK
    }
ldc_finance__annual_budget ||..o{ ldc_finance__category_allocation : fk_e19_1
ldc_finance__category_allocation ||..o{ ldc_finance__event_allocation : fk_e20_1
ldc_finance__annual_budget |o..o{ ldc_finance__budget_revision : fk_e21_1
ldc_finance__category_allocation |o..o{ ldc_finance__budget_revision : fk_e21_2
ldc_finance__event_allocation |o..o{ ldc_finance__budget_revision : fk_e21_3
ldc_finance__expense_distribution ||..o{ ldc_finance__financial_commitment : fk_e22_1
ldc_finance__category_allocation ||..o{ ldc_finance__expense_distribution : fk_e23_2
ldc_finance__event_allocation |o..o{ ldc_finance__expense_distribution : fk_e23_3
ldc_finance__expense_distribution ||..o{ ldc_finance__posting_budget_use : fk_e30_2
ldc_finance__financial_statement ||..o{ ldc_finance__statement_posting : fk_re59_1
ldc_finance__expense_distribution ||..o{ ldc_finance__distribution_budget_revision : fk_re68_1
ldc_finance__budget_revision ||..o{ ldc_finance__distribution_budget_revision : fk_re68_2
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).

## Financial enforcement sequence

| Slice | Proposed physical checks and retained evidence |
| --- | --- |
| Charges and pricing | E01 branches to one annual membership or paid event hold. Same debtor through verified origin. Bind approved applicable E02 fee only on annual source. Positive assessed debt under the approved scope. |
| Collection and historic adjustment | E03 actual receipt, E04 positive portions, E05/RE12 verified scope. Lock original receipt and affected matching obligations. Retain independent verification and every compensating effect under the original. False verification cannot establish standing. |
| Waivers and residuals | Separate E06 proposal and independent E07 decision. Operational coverage adds approved noncash relief once. E28 and E29 support controlled funds segregation. Cumulative holds and allocations plus actual returns never exceed the original. |
| Refunds | E08 review, E09 original portions and E10 authorizations. Preserve separate RE69 authorized amounts, E11 actual payout and RE25 returned amounts. Check maker/approver/executor independence, partial ceilings and deduplication through the guarded receipt route. Reconcile late evidence without restoring a seat. |
| Posting and corrections | E12 original source, E15 independent approval, E16 one recognized effect and E17 correction linkage. Preserve all original effects and separate authorized reversals and replacement. Verify exact immutable version and reject duplicate original recognition. |
| Budgets | E18–E21 root and exactly scoped revision. E23 shares bind an expense to applicable budgets. E22 reserve to release or convert once under approved state. RE68 and E30 reconstruct revisions and posted share effects. E24–E25 separately approve limits breached. |
| Reporting | E26 and RE59 freeze selected approved effects using actual posting instant, exclusive next start and accounting scope. Economic dates remain distinct. E27 and file permissions are separate. |
