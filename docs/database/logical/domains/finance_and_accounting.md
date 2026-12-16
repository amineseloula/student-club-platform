# E · Finance and accounting

E alone controls obligations, retained allocations, operational verification, relief, return decisions and official recognition. Original receipt money and independent approvals survive corrections. Two-place exact DZD and half-even calculation apply. Each effect counts once. Nested budget allocations and authorized splits reconcile without adding child limits to parent totals. Applicable evidence includes execution shares, authorization shares, commitment changes and the frozen official statement selection.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Obligations, collection and operational checks

```mermaid
erDiagram
    direction LR
    financial_obligation {
        Identifier financial_obligation_id PK
        Identifier annual_membership_id FK
        Identifier event_registration_id FK
        Identifier annual_fee_edition_id FK
    }
    annual_fee_edition {
        Identifier annual_fee_edition_id PK
        Identifier academic_year_id FK
    }
    payment_receipt {
        Identifier payment_receipt_id PK
        Identifier payer_person_id FK
        Identifier recorder_actor_id FK
    }
    payment_allocation {
        Identifier payment_allocation_id PK
        Identifier payment_receipt_id FK
        Identifier obligation_id FK
        Identifier adjusted_allocation_id FK
        Identifier attributed_actor_id FK
    }
    payment_verification {
        Identifier payment_verification_id PK
        Identifier payment_receipt_id FK
        Identifier verifier_actor_id FK
    }
    waiver_proposal {
        Identifier waiver_proposal_id PK
        Identifier obligation_id FK
        Identifier proposer_actor_id FK
    }
    waiver_decision {
        Identifier waiver_decision_id PK
        Identifier waiver_proposal_id FK
        Identifier decision_actor_id FK
    }
    receipt_reconciliation {
        Identifier receipt_reconciliation_id PK
        Identifier payment_receipt_id FK
        Identifier reconciler_actor_id FK
        Identifier redistribution_authorizer_id FK
    }
    receipt_fund_hold {
        Identifier receipt_fund_hold_id PK
        Identifier reconciliation_id FK
        Identifier payment_allocation_id FK
        Identifier refund_review_id FK
    }
    verification_allocation {
        Identifier payment_verification_id PK, FK
        Identifier payment_allocation_id PK, FK
    }
    reconciliation_allocation {
        Identifier receipt_reconciliation_id PK, FK
        Identifier payment_allocation_id PK, FK
    }
    annual_fee_edition |o..o{ financial_obligation : FK_E01_3
    payment_receipt ||..o{ payment_allocation : FK_E04_1
    financial_obligation ||..o{ payment_allocation : FK_E04_2
    payment_allocation |o..o{ payment_allocation : FK_E04_3
    payment_receipt ||..o{ payment_verification : FK_E05_1
    financial_obligation ||..o{ waiver_proposal : FK_E06_1
    waiver_proposal ||..o| waiver_decision : FK_E07_1
    payment_receipt ||..o{ receipt_reconciliation : FK_E28_1
    receipt_reconciliation ||..o{ receipt_fund_hold : FK_E29_1
    payment_allocation |o..o{ receipt_fund_hold : FK_E29_2
    payment_verification ||..o{ verification_allocation : FK_RE12_1
    payment_allocation ||..o{ verification_allocation : FK_RE12_2
```

### Additional internal relationships

```mermaid
erDiagram
    direction LR
    receipt_reconciliation {
        Identifier receipt_reconciliation_id PK
        Identifier payment_receipt_id FK
        Identifier reconciler_actor_id FK
        Identifier redistribution_authorizer_id FK
    }
    reconciliation_allocation {
        Identifier receipt_reconciliation_id PK, FK
        Identifier payment_allocation_id PK, FK
    }
    payment_allocation {
        Identifier payment_allocation_id PK
        Identifier payment_receipt_id FK
        Identifier obligation_id FK
        Identifier adjusted_allocation_id FK
        Identifier attributed_actor_id FK
    }
    receipt_reconciliation ||..o{ reconciliation_allocation : FK_RE65_1
    payment_allocation ||..o{ reconciliation_allocation : FK_RE65_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    annual_membership {
        Identifier annual_membership_id PK
        Identifier membership_decision_id FK
        Identifier membership_identity_id FK
    }
    financial_obligation {
        Identifier financial_obligation_id PK
        Identifier annual_membership_id FK
        Identifier event_registration_id FK
        Identifier annual_fee_edition_id FK
    }
    event_registration {
        Identifier event_registration_id PK
        Identifier event_id FK
        Identifier admission_policy_id FK
        Identifier event_schedule_id FK
        Identifier student_identity_id FK
        Identifier annual_membership_id FK
        Identifier cancellation_actor_id FK
    }
    academic_year {
        Identifier academic_year_id PK
    }
    annual_fee_edition {
        Identifier annual_fee_edition_id PK
        Identifier academic_year_id FK
    }
    person {
        Identifier person_id PK
    }
    payment_receipt {
        Identifier payment_receipt_id PK
        Identifier payer_person_id FK
        Identifier recorder_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    payment_allocation {
        Identifier payment_allocation_id PK
        Identifier payment_receipt_id FK
        Identifier obligation_id FK
        Identifier adjusted_allocation_id FK
        Identifier attributed_actor_id FK
    }
    payment_verification {
        Identifier payment_verification_id PK
        Identifier payment_receipt_id FK
        Identifier verifier_actor_id FK
    }
    waiver_proposal {
        Identifier waiver_proposal_id PK
        Identifier obligation_id FK
        Identifier proposer_actor_id FK
    }
    waiver_decision {
        Identifier waiver_decision_id PK
        Identifier waiver_proposal_id FK
        Identifier decision_actor_id FK
    }
    annual_membership |o..o| financial_obligation : FK_E01_1
    event_registration |o..o| financial_obligation : FK_E01_2
    academic_year ||..o{ annual_fee_edition : FK_E02_1
    person ||..o{ payment_receipt : FK_E03_1
    historical_actor ||..o{ payment_receipt : FK_E03_2
    historical_actor ||..o{ payment_allocation : FK_E04_4
    historical_actor ||..o{ payment_verification : FK_E05_2
    historical_actor ||..o{ waiver_proposal : FK_E06_2
    historical_actor ||..o{ waiver_decision : FK_E07_2
```

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    receipt_reconciliation {
        Identifier receipt_reconciliation_id PK
        Identifier payment_receipt_id FK
        Identifier reconciler_actor_id FK
        Identifier redistribution_authorizer_id FK
    }
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    receipt_fund_hold {
        Identifier receipt_fund_hold_id PK
        Identifier reconciliation_id FK
        Identifier payment_allocation_id FK
        Identifier refund_review_id FK
    }
    historical_actor ||..o{ receipt_reconciliation : FK_E28_2
    historical_actor |o..o{ receipt_reconciliation : FK_E28_3
    refund_review |o..o{ receipt_fund_hold : FK_E29_3
```

| Relation | Purpose |
| --- | --- |
| [financial_obligation](../relation_catalog.md#l-e01) | Amount assessed to one student for an annual term or paid registration |
| [annual_fee_edition](../relation_catalog.md#l-e02) | Authorized annual dues price effective for a year |
| [payment_receipt](../relation_catalog.md#l-e03) | Actual money received from one student |
| [payment_allocation](../relation_catalog.md#l-e04) | One portion of a receipt applied to an obligation |
| [payment_verification](../relation_catalog.md#l-e05) | Treasurer’s finding on a receipt and its examined allocations |
| [waiver_proposal](../relation_catalog.md#l-e06) | Treasurer’s justified request for partial or full relief of one debt |
| [waiver_decision](../relation_catalog.md#l-e07) | Independent presidential disposition of a specific proposal |
| [receipt_reconciliation](../relation_catalog.md#l-e28) | One documented review or redistribution of part of a receipt |
| [receipt_fund_hold](../relation_catalog.md#l-e29) | Isolate a reserved amount of a receipt from ordinary availability without double counting |
| [verification_allocation](../relation_catalog.md#l-re12) | Preserve payment verification checks allocation payment allocation. |
| [reconciliation_allocation](../relation_catalog.md#l-re65) | Preserve receipt reconciliation reconciles portions payment allocation. |

## Refunds and original money

```mermaid
erDiagram
    direction LR
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    refund_reviewed_portion {
        Identifier refund_reviewed_portion_id PK
        Identifier refund_review_id FK
        Identifier original_allocation_id FK
    }
    refund_decision {
        Identifier refund_decision_id PK
        Identifier refund_review_id FK
        Identifier authorizer_actor_id FK
    }
    refund_execution {
        Identifier refund_execution_id PK
        Identifier refund_decision_id FK
        Identifier executor_actor_id FK
    }
    refund_review_origin {
        Identifier refund_review_origin_id PK
        Identifier refund_review_id FK
        Identifier cancelled_event_id FK
        Identifier cancelled_registration_id FK
        Identifier late_receipt_id FK
    }
    refund_execution_share {
        Identifier refund_execution_id PK, FK
        Identifier reviewed_portion_id PK, FK
    }
    refund_authorized_share {
        Identifier refund_decision_id PK, FK
        Identifier reviewed_portion_id PK, FK
    }
    refund_review ||..o{ refund_reviewed_portion : FK_E09_1
    refund_review ||..o{ refund_decision : FK_E10_1
    refund_decision ||..o{ refund_execution : FK_E11_1
    refund_review ||..o| refund_review_origin : FK_E31_1
    refund_execution ||..o{ refund_execution_share : FK_RE25_1
    refund_reviewed_portion ||..o{ refund_execution_share : FK_RE25_2
    refund_decision ||..o{ refund_authorized_share : FK_RE69_1
    refund_reviewed_portion ||..o{ refund_authorized_share : FK_RE69_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    financial_obligation {
        Identifier financial_obligation_id PK
        Identifier annual_membership_id FK
        Identifier event_registration_id FK
        Identifier annual_fee_edition_id FK
    }
    refund_review {
        Identifier refund_review_id PK
        Identifier obligation_id FK
        Identifier expired_reservation_id FK
    }
    seat_reservation {
        Identifier seat_reservation_id PK
        Identifier event_registration_id FK
        Identifier promoted_waitlist_entry_id FK
    }
    payment_allocation {
        Identifier payment_allocation_id PK
        Identifier payment_receipt_id FK
        Identifier obligation_id FK
        Identifier adjusted_allocation_id FK
        Identifier attributed_actor_id FK
    }
    refund_reviewed_portion {
        Identifier refund_reviewed_portion_id PK
        Identifier refund_review_id FK
        Identifier original_allocation_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    refund_decision {
        Identifier refund_decision_id PK
        Identifier refund_review_id FK
        Identifier authorizer_actor_id FK
    }
    refund_execution {
        Identifier refund_execution_id PK
        Identifier refund_decision_id FK
        Identifier executor_actor_id FK
    }
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    refund_review_origin {
        Identifier refund_review_origin_id PK
        Identifier refund_review_id FK
        Identifier cancelled_event_id FK
        Identifier cancelled_registration_id FK
        Identifier late_receipt_id FK
    }
    event_registration {
        Identifier event_registration_id PK
        Identifier event_id FK
        Identifier admission_policy_id FK
        Identifier event_schedule_id FK
        Identifier student_identity_id FK
        Identifier annual_membership_id FK
        Identifier cancellation_actor_id FK
    }
    payment_receipt {
        Identifier payment_receipt_id PK
        Identifier payer_person_id FK
        Identifier recorder_actor_id FK
    }
    financial_obligation ||..o{ refund_review : FK_E08_1
    seat_reservation |o..o| refund_review : FK_E08_2
    payment_allocation ||..o{ refund_reviewed_portion : FK_E09_2
    historical_actor ||..o{ refund_decision : FK_E10_2
    historical_actor ||..o{ refund_execution : FK_E11_2
    event |o..o{ refund_review_origin : FK_E31_2
    event_registration |o..o{ refund_review_origin : FK_E31_3
    payment_receipt |o..o{ refund_review_origin : FK_E31_4
```

| Relation | Purpose |
| --- | --- |
| [refund_review](../relation_catalog.md#l-e08) | Case evaluating return of funds for a specified obligation |
| [refund_reviewed_portion](../relation_catalog.md#l-e09) | Amount of one original allocation considered in a refund case |
| [refund_decision](../relation_catalog.md#l-e10) | Recorded authorization or refusal following a review |
| [refund_execution](../relation_catalog.md#l-e11) | Actual monetary return under authorization |
| [refund_review_origin](../relation_catalog.md#l-e31) | Keep cause-specific evidence and deduplicate cancellation and late-money reviews |
| [refund_execution_share](../relation_catalog.md#l-re25) | Preserve refund execution returns portion reviewed portion. |
| [refund_authorized_share](../relation_catalog.md#l-re69) | Preserve refund decision authorizes portions reviewed portion. |

## Accounts and recognition

```mermaid
erDiagram
    direction LR
    financial_movement {
        Identifier financial_movement_id PK
        Identifier receipt_source_id FK
        Identifier refund_execution_source_id FK
        Identifier originator_actor_id FK
        Identifier financial_category_id FK
    }
    financial_category {
        Identifier financial_category_id PK
    }
    supporting_document {
        Identifier supporting_document_id PK
        Identifier financial_movement_id FK
        Identifier payment_receipt_id FK
        Identifier media_asset_id FK
    }
    posting_decision {
        Identifier posting_decision_id PK
        Identifier financial_movement_id FK
        Identifier approver_actor_id FK
    }
    ledger_posting {
        Identifier ledger_posting_id PK
        Identifier posting_decision_id FK
    }
    financial_correction {
        Identifier financial_correction_id PK
        Identifier original_posting_id FK
        Identifier reversal_movement_id FK
        Identifier replacement_movement_id FK
        Identifier opened_by_actor_id FK
    }
    verification_document {
        Identifier payment_verification_id PK, FK
        Identifier supporting_document_id PK, FK
    }
    financial_category |o..o{ financial_movement : FK_E12_4
    financial_movement |o..o{ supporting_document : FK_E14_1
    financial_movement ||..o{ posting_decision : FK_E15_1
    posting_decision ||..o| ledger_posting : FK_E16_1
    ledger_posting ||..o{ financial_correction : FK_E17_1
    financial_movement |o..o| financial_correction : FK_E17_2
    financial_movement |o..o| financial_correction : FK_E17_3
    supporting_document ||..o{ verification_document : FK_RE34_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    payment_receipt {
        Identifier payment_receipt_id PK
        Identifier payer_person_id FK
        Identifier recorder_actor_id FK
    }
    financial_movement {
        Identifier financial_movement_id PK
        Identifier receipt_source_id FK
        Identifier refund_execution_source_id FK
        Identifier originator_actor_id FK
        Identifier financial_category_id FK
    }
    refund_execution {
        Identifier refund_execution_id PK
        Identifier refund_decision_id FK
        Identifier executor_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    supporting_document {
        Identifier supporting_document_id PK
        Identifier financial_movement_id FK
        Identifier payment_receipt_id FK
        Identifier media_asset_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    posting_decision {
        Identifier posting_decision_id PK
        Identifier financial_movement_id FK
        Identifier approver_actor_id FK
    }
    financial_correction {
        Identifier financial_correction_id PK
        Identifier original_posting_id FK
        Identifier reversal_movement_id FK
        Identifier replacement_movement_id FK
        Identifier opened_by_actor_id FK
    }
    payment_verification {
        Identifier payment_verification_id PK
        Identifier payment_receipt_id FK
        Identifier verifier_actor_id FK
    }
    verification_document {
        Identifier payment_verification_id PK, FK
        Identifier supporting_document_id PK, FK
    }
    payment_receipt |o..o{ financial_movement : FK_E12_1
    refund_execution |o..o{ financial_movement : FK_E12_2
    historical_actor ||..o{ financial_movement : FK_E12_3
    payment_receipt |o..o{ supporting_document : FK_E14_2
    media_asset ||..o{ supporting_document : FK_E14_3
    historical_actor ||..o{ posting_decision : FK_E15_2
    historical_actor ||..o{ financial_correction : FK_E17_4
    payment_verification ||..o{ verification_document : FK_RE34_1
```

| Relation | Purpose |
| --- | --- |
| [financial_movement](../relation_catalog.md#l-e12) | A submitted or draft monetary effect proposed for accounting |
| [financial_category](../relation_catalog.md#l-e13) | Financial classification for plans and movements |
| [supporting_document](../relation_catalog.md#l-e14) | Authorized evidential use of an asset for a financial submission |
| [posting_decision](../relation_catalog.md#l-e15) | Independent presidential decision on one financial submission |
| [ledger_posting](../relation_catalog.md#l-e16) | Official recognition of a single approved effect |
| [financial_correction](../relation_catalog.md#l-e17) | Justified case relating an original posting to reversal and replacement effects |
| [verification_document](../relation_catalog.md#l-re34) | Preserve payment verification examines evidence supporting document. |

## Nested budgets and exception approval

```mermaid
erDiagram
    direction LR
    annual_budget {
        Identifier annual_budget_id PK
    }
    category_allocation {
        Identifier category_allocation_id PK
        Identifier annual_budget_id FK
        Identifier financial_category_id FK
    }
    event_allocation {
        Identifier event_allocation_id PK
        Identifier category_allocation_id FK
        Identifier event_id FK
    }
    budget_revision {
        Identifier budget_revision_id PK
        Identifier annual_budget_id FK
        Identifier category_allocation_id FK
        Identifier event_allocation_id FK
        Identifier recorder_actor_id FK
    }
    financial_commitment {
        Identifier financial_commitment_id PK
        Identifier expense_distribution_id FK
    }
    expense_distribution {
        Identifier expense_distribution_id PK
        Identifier movement_id FK
        Identifier category_allocation_id FK
        Identifier event_allocation_id FK
    }
    overrun_request {
        Identifier overrun_request_id PK
        Identifier budget_revision_id FK
        Identifier financial_movement_id FK
        Identifier requester_actor_id FK
    }
    overrun_decision {
        Identifier overrun_decision_id PK
        Identifier overrun_request_id FK
        Identifier approver_actor_id FK
    }
    posting_budget_use {
        Identifier ledger_posting_id PK, FK
        Identifier expense_distribution_id PK, FK
    }
    distribution_budget_revision {
        Identifier expense_distribution_id PK, FK
        Identifier budget_revision_id PK, FK
    }
    annual_budget ||..o{ category_allocation : FK_E19_1
    category_allocation ||..o{ event_allocation : FK_E20_1
    annual_budget |o..o{ budget_revision : FK_E21_1
    category_allocation |o..o{ budget_revision : FK_E21_2
    event_allocation |o..o{ budget_revision : FK_E21_3
    expense_distribution ||..o{ financial_commitment : FK_E22_1
    category_allocation ||..o{ expense_distribution : FK_E23_2
    event_allocation |o..o{ expense_distribution : FK_E23_3
    budget_revision ||..o{ overrun_request : FK_E24_1
    overrun_request ||..o| overrun_decision : FK_E25_1
    expense_distribution ||..o{ posting_budget_use : FK_E30_2
    expense_distribution ||..o{ distribution_budget_revision : FK_RE68_1
    budget_revision ||..o{ distribution_budget_revision : FK_RE68_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    financial_category {
        Identifier financial_category_id PK
    }
    category_allocation {
        Identifier category_allocation_id PK
        Identifier annual_budget_id FK
        Identifier financial_category_id FK
    }
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    event_allocation {
        Identifier event_allocation_id PK
        Identifier category_allocation_id FK
        Identifier event_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    budget_revision {
        Identifier budget_revision_id PK
        Identifier annual_budget_id FK
        Identifier category_allocation_id FK
        Identifier event_allocation_id FK
        Identifier recorder_actor_id FK
    }
    financial_movement {
        Identifier financial_movement_id PK
        Identifier receipt_source_id FK
        Identifier refund_execution_source_id FK
        Identifier originator_actor_id FK
        Identifier financial_category_id FK
    }
    expense_distribution {
        Identifier expense_distribution_id PK
        Identifier movement_id FK
        Identifier category_allocation_id FK
        Identifier event_allocation_id FK
    }
    overrun_request {
        Identifier overrun_request_id PK
        Identifier budget_revision_id FK
        Identifier financial_movement_id FK
        Identifier requester_actor_id FK
    }
    overrun_decision {
        Identifier overrun_decision_id PK
        Identifier overrun_request_id FK
        Identifier approver_actor_id FK
    }
    ledger_posting {
        Identifier ledger_posting_id PK
        Identifier posting_decision_id FK
    }
    posting_budget_use {
        Identifier ledger_posting_id PK, FK
        Identifier expense_distribution_id PK, FK
    }
    financial_category ||..o{ category_allocation : FK_E19_2
    event ||..o{ event_allocation : FK_E20_2
    historical_actor ||..o{ budget_revision : FK_E21_4
    financial_movement ||..o{ expense_distribution : FK_E23_1
    financial_movement ||..o{ overrun_request : FK_E24_2
    historical_actor ||..o{ overrun_request : FK_E24_3
    historical_actor ||..o{ overrun_decision : FK_E25_2
    ledger_posting ||..o{ posting_budget_use : FK_E30_1
```

| Relation | Purpose |
| --- | --- |
| [annual_budget](../relation_catalog.md#l-e18) | The club’s overall plan for an approved reporting year |
| [category_allocation](../relation_catalog.md#l-e19) | Portion of an annual plan assigned to a financial category |
| [event_allocation](../relation_catalog.md#l-e20) | Portion of one category allocation reserved for an event |
| [budget_revision](../relation_catalog.md#l-e21) | Dated edition of the authorized limit at one budget level |
| [financial_commitment](../relation_catalog.md#l-e22) | Amount of expenditure reserved against a plan |
| [expense_distribution](../relation_catalog.md#l-e23) | Portion of an expense attributed to a category and potentially a nested event allocation |
| [overrun_request](../relation_catalog.md#l-e24) | Proposed exception to a particular effective limit for a defined expense |
| [overrun_decision](../relation_catalog.md#l-e25) | Independent presidential response to the excess request |
| [posting_budget_use](../relation_catalog.md#l-e30) | Preserve exact official budget attribution and compensating effects |
| [distribution_budget_revision](../relation_catalog.md#l-re68) | Preserve expense distribution checked against budget revision. |

## Issued statements and exports

```mermaid
erDiagram
    direction LR
    financial_statement {
        Identifier financial_statement_id PK
    }
    report_export {
        Identifier report_export_id PK
        Identifier financial_statement_id FK
        Identifier requester_actor_id FK
        Identifier artifact_asset_id FK
    }
    statement_posting {
        Identifier financial_statement_id PK, FK
        Identifier ledger_posting_id PK, FK
    }
    statement_public_summary {
        Identifier financial_statement_id PK, FK
        Identifier content_release_id PK, FK
    }
    financial_statement ||..o{ report_export : FK_E27_1
    financial_statement ||..o{ statement_posting : FK_RE59_1
    financial_statement ||..o{ statement_public_summary : FK_RE63_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    report_export {
        Identifier report_export_id PK
        Identifier financial_statement_id FK
        Identifier requester_actor_id FK
        Identifier artifact_asset_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    ledger_posting {
        Identifier ledger_posting_id PK
        Identifier posting_decision_id FK
    }
    statement_posting {
        Identifier financial_statement_id PK, FK
        Identifier ledger_posting_id PK, FK
    }
    content_release {
        Identifier content_release_id PK
        Identifier content_item_id FK
        Identifier publisher_actor_id FK
    }
    statement_public_summary {
        Identifier financial_statement_id PK, FK
        Identifier content_release_id PK, FK
    }
    historical_actor ||..o{ report_export : FK_E27_2
    media_asset |o..o{ report_export : FK_E27_3
    ledger_posting ||..o{ statement_posting : FK_RE59_2
    content_release ||..o{ statement_public_summary : FK_RE63_2
```

| Relation | Purpose |
| --- | --- |
| [financial_statement](../relation_catalog.md#l-e26) | Scoped monthly or annual statement as of an agreed instant |
| [report_export](../relation_catalog.md#l-e27) | A request and its resulting authorized financial rendition |
| [statement_posting](../relation_catalog.md#l-re59) | Preserve financial report includes posting ledger posting. |
| [statement_public_summary](../relation_catalog.md#l-re63) | Preserve financial report summarized in content release. |
