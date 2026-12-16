# Identity and governance · PostgreSQL design

Protect provider-scoped bindings and stable local person IDs. Student numbers and original strings keep their assignment history. Competing assignments use a confirmed cross-edition equivalence guard. One pending attempt, approved term and effective presidency follow their distinct authority checks. Role/mandate history survives revocation. Q01, Q05, Q07, Q10 and Q46 inform the operational checks.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_identity__person {
        uuid person_id PK
    }
    ldc_identity__account_identity {
        uuid account_identity_id PK
        uuid person_id FK
    }
    ldc_identity__student_identity {
        uuid student_identity_id PK
        uuid declared_study_level_id FK
        uuid person_id FK
    }
    ldc_identity__academic_identifier_assignment {
        uuid academic_identifier_assignment_id PK
        uuid identifier_rule_edition_id FK
        uuid student_identity_id FK
        uuid authorized_actor_id FK
    }
    ldc_identity__verification_request {
        uuid verification_request_id PK
        uuid review_policy_edition_id FK
        uuid student_identity_id FK
        uuid program_edition_id FK
        uuid study_level_edition_id FK
    }
    ldc_identity__verification_decision {
        uuid verification_decision_id PK
        uuid verification_request_id FK
        uuid reviewer_actor_id FK
    }
    ldc_identity__identifier_rule_edition {
        uuid identifier_rule_edition_id PK
    }
ldc_identity__person |o..o{ ldc_identity__account_identity : fk_a02_1
ldc_identity__person ||..o| ldc_identity__student_identity : fk_a03_2
ldc_identity__identifier_rule_edition ||..o{ ldc_identity__academic_identifier_assignment : fk_a04_1
ldc_identity__student_identity ||..o{ ldc_identity__academic_identifier_assignment : fk_a04_2
ldc_identity__student_identity ||..o{ ldc_identity__verification_request : fk_a05_2
ldc_identity__verification_request ||..o| ldc_identity__verification_decision : fk_a06_1
```

## Physical view 2

```mermaid
erDiagram
    direction LR
    ldc_identity__academic_year {
        uuid academic_year_id PK
    }
    ldc_identity__membership_identity {
        uuid membership_identity_id PK
        uuid student_identity_id FK
    }
    ldc_identity__membership_request {
        uuid membership_request_id PK
        uuid review_policy_edition_id FK
        uuid student_identity_id FK
        uuid academic_year_id FK
        uuid renewing_membership_id FK
        uuid program_edition_id FK
        uuid study_level_edition_id FK
    }
    ldc_identity__membership_decision {
        uuid membership_decision_id PK
        uuid membership_request_id FK
        uuid reviewer_actor_id FK
    }
    ldc_identity__annual_membership {
        uuid annual_membership_id PK
        uuid membership_decision_id FK
        uuid membership_identity_id FK
    }
    ldc_identity__role_grant {
        uuid role_grant_id PK
        uuid person_id FK
        text role_id FK
        uuid grantor_actor_id FK
    }
    ldc_identity__presidential_mandate {
        uuid presidential_mandate_id PK
        uuid role_grant_id FK
        uuid installed_by_request_id FK
    }
    ldc_identity__succession_request {
        uuid succession_request_id PK
        uuid outgoing_mandate_id FK
        uuid nominee_membership_id FK
    }
    ldc_identity__succession_response {
        uuid succession_response_id PK
        uuid succession_request_id FK
        uuid responder_actor_id FK
    }
ldc_identity__academic_year ||..o{ ldc_identity__membership_request : fk_a10_3
ldc_identity__membership_identity |o..o{ ldc_identity__membership_request : fk_a10_4
ldc_identity__membership_request ||..o| ldc_identity__membership_decision : fk_a11_1
ldc_identity__membership_decision ||..o| ldc_identity__annual_membership : fk_a12_1
ldc_identity__membership_identity ||..o{ ldc_identity__annual_membership : fk_a12_2
ldc_identity__role_grant ||..o| ldc_identity__presidential_mandate : fk_a16_1
ldc_identity__succession_request |o..o| ldc_identity__presidential_mandate : fk_a16_2
ldc_identity__presidential_mandate ||..o{ ldc_identity__succession_request : fk_a17_1
ldc_identity__membership_identity ||..o{ ldc_identity__succession_request : fk_a17_2
ldc_identity__succession_request ||..o| ldc_identity__succession_response : fk_a18_1
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).
