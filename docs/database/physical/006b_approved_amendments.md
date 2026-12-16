# Task 006B · Physical catalog amendment

This delta is canonical for the four newly approved tables and the E12 addition. Other selected catalog definitions remain unchanged. Apply after foundational domains and parent table keys exist. This migration set contains **151 tables, 930 columns and 300 foreign keys**. The 147-table count in Task 005 is its historical baseline. I07/I09 are excluded.

| Logical ID | Physical table | Column and type | Nullability | Default |
| --- | --- | --- | --- | --- |
| L-E32 | ldc_finance.receipt_only_return_review | return_review_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | payment_receipt_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | verification_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | reconciliation_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | refundable_hold_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | review_identity text | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | received_evidence text | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | return_grounds text | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | reviewed_amount ldc_shared.money_dzd | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | reviewed_at timestamptz | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | reviewer_actor_id uuid | NOT NULL | None |
| L-E32 | ldc_finance.receipt_only_return_review | status text | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | return_decision_id uuid | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | return_review_id uuid | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | decision_sequence bigint | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | outcome text | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | authorizer_actor_id uuid | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | decided_at timestamptz | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | decision_basis text | NOT NULL | None |
| L-E33 | ldc_finance.receipt_only_return_decision | approved_amount ldc_shared.money_dzd | Nullable | None |
| L-E34 | ldc_finance.receipt_only_return_execution | return_execution_id uuid | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | return_decision_id uuid | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | executor_actor_id uuid | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | amount ldc_shared.money_dzd | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | executed_at timestamptz | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | payout_evidence text | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | execution_key text | NOT NULL | None |
| L-E34 | ldc_finance.receipt_only_return_execution | verified_external_reference text | Nullable | None |
| L-D17 | ldc_content.profile_image_assignment | profile_image_assignment_id uuid | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | person_id uuid | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | media_asset_id uuid | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | uploader_actor_id uuid | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | purpose text | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | visibility text | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | effective_from timestamptz | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | authorized_at timestamptz | NOT NULL | None |
| L-D17 | ldc_content.profile_image_assignment | ended_at timestamptz | Nullable | None |
| L-D17 | ldc_content.profile_image_assignment | replacement_of_id uuid | Nullable | None |
| L-D17 | ldc_content.profile_image_assignment | change_reason text | Nullable | None |
| L-D17 | ldc_content.profile_image_assignment | privacy_disposition_id uuid | Nullable | None |
| L-E12 | ldc_finance.financial_movement | receipt_only_return_execution_source_id uuid | Nullable | None |

| Foreign key | Source and operand | Unique target | Action |
| --- | --- | --- | --- |
| FK-E32-1 | ldc_finance.receipt_only_return_review.payment_receipt_id | ldc_finance.payment_receipt.payment_receipt_id | NO ACTION on delete and update |
| FK-E32-2 | ldc_finance.receipt_only_return_review.verification_id | ldc_finance.payment_verification.payment_verification_id | NO ACTION on delete and update |
| FK-E32-3 | ldc_finance.receipt_only_return_review.reconciliation_id | ldc_finance.receipt_reconciliation.receipt_reconciliation_id | NO ACTION on delete and update |
| FK-E32-4 | ldc_finance.receipt_only_return_review.refundable_hold_id | ldc_finance.receipt_fund_hold.receipt_fund_hold_id | NO ACTION on delete and update |
| FK-E32-5 | ldc_finance.receipt_only_return_review.reviewer_actor_id | ldc_shared.historical_actor.historical_actor_id | NO ACTION on delete and update |
| FK-E33-1 | ldc_finance.receipt_only_return_decision.return_review_id | ldc_finance.receipt_only_return_review.return_review_id | NO ACTION on delete and update |
| FK-E33-2 | ldc_finance.receipt_only_return_decision.authorizer_actor_id | ldc_shared.historical_actor.historical_actor_id | NO ACTION on delete and update |
| FK-E34-1 | ldc_finance.receipt_only_return_execution.return_decision_id | ldc_finance.receipt_only_return_decision.return_decision_id | NO ACTION on delete and update |
| FK-E34-2 | ldc_finance.receipt_only_return_execution.executor_actor_id | ldc_shared.historical_actor.historical_actor_id | NO ACTION on delete and update |
| FK-D17-1 | ldc_content.profile_image_assignment.person_id | ldc_identity.person.person_id | NO ACTION on delete and update |
| FK-D17-2 | ldc_content.profile_image_assignment.media_asset_id | ldc_content.media_asset.media_asset_id | NO ACTION on delete and update |
| FK-D17-3 | ldc_content.profile_image_assignment.uploader_actor_id | ldc_shared.historical_actor.historical_actor_id | NO ACTION on delete and update |
| FK-D17-4 | ldc_content.profile_image_assignment.replacement_of_id | ldc_content.profile_image_assignment.profile_image_assignment_id | NO ACTION on delete and update |
| FK-D17-5 | ldc_content.profile_image_assignment.privacy_disposition_id | ldc_shared.privacy_disposition.privacy_disposition_id | NO ACTION on delete and update |
| FK-E12-5 | ldc_finance.financial_movement.receipt_only_return_execution_source_id | ldc_finance.receipt_only_return_execution.return_execution_id | NO ACTION on delete and update |

## Physical constraints

PKs use the original proposal IDs. L-E32 alternate uniqueness is receipt + review_identity, L-E33 is return_review_id + decision_sequence and L-E34 is return_decision_id + execution_key. Additional partial unique indexes are uk_e32_open_receipt (status open) and uk_d17_open_profile (ended_at is null). Local guards require exact positive amounts, decision outcome/approved amount consistency, a valid non-self replacement interval and E12 exclusive source.

A same-scope reference is distinct from a valid FK. Resolve same receipt, protected hold, original allocation absence and cumulative funds under TX-09/TX-10. Current profile rights, same-person predecessor, nonoverlap across closed histories, clearance and disposal are guarded profile operations building on TX-12/TX-13. No runtime roles, invoker views, payout or image delivery commands are installed. Narrowed table grants and policy review remain Task 007. [Migration handoff](../implementation/006b_migration_validation.md)
