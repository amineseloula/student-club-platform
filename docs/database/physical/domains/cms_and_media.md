# CMS and media · PostgreSQL design

One version per locale change, immutable released pins and separate multilingual selection. Version-specific asset roots and subject-scoped consent govern every use and derivative. Disputes over publication or withdrawal are rechecked at release and delivery. Quarantine remains private.

## Physical view 1

```mermaid
erDiagram
    direction LR
    ldc_content__content_item {
        uuid content_item_id PK
        uuid event_id FK
        uuid partner_id FK
    }
    ldc_content__content_locale {
        uuid content_locale_id PK
        uuid content_item_id FK
    }
    ldc_content__content_revision {
        uuid content_revision_id PK
        uuid content_locale_id FK
        uuid restored_from_revision_id FK
        uuid editor_actor_id FK
    }
    ldc_content__content_release {
        uuid content_release_id PK
        timestamptz published_at
        uuid content_item_id FK
        uuid publisher_actor_id FK
    }
    ldc_content__release_wording {
        uuid content_release_id PK, FK
        uuid content_revision_id PK, FK
    }
    ldc_content__release_schedule_approval {
        uuid release_schedule_approval_id PK
        uuid content_release_id FK
        uuid approver_actor_id FK
    }
ldc_content__content_item ||..o{ ldc_content__content_locale : fk_d02_1
ldc_content__content_revision ||..o{ ldc_content__content_revision : fk_d03_1
ldc_content__content_revision |o..o{ ldc_content__content_revision : fk_d03_2
ldc_content__content_item ||..o{ ldc_content__content_release : fk_d05_1
ldc_content__content_release ||..o{ ldc_content__release_schedule_approval : fk_d16_1
ldc_content__content_release ||..o{ ldc_content__release_wording : fk_rd09_1
ldc_content__content_revision ||..o{ ldc_content__release_wording : fk_rd09_2
```

## Physical view 2

```mermaid
erDiagram
    direction LR
    ldc_content__content_release {
        uuid content_release_id PK
        timestamptz published_at
        uuid content_item_id FK
        uuid publisher_actor_id FK
    }
    ldc_content__album_placement {
        uuid album_placement_id PK
        uuid content_release_id FK
        uuid media_asset_id FK
    }
    ldc_content__media_asset {
        uuid media_asset_id PK
        uuid source_asset_id FK
        uuid supplier_actor_id FK
    }
    ldc_content__depiction {
        uuid depiction_id PK
        uuid media_subject_id FK
        uuid media_asset_id FK
    }
    ldc_content__consent_grant {
        uuid consent_grant_id PK
        uuid media_subject_id FK
    }
    ldc_content__consent_withdrawal {
        uuid consent_withdrawal_id PK
        uuid consent_grant_id FK
    }
    ldc_content__publication_review {
        uuid publication_review_id PK
        uuid consent_withdrawal_id FK
        uuid reviewed_asset_id FK
        uuid content_release_id FK
        uuid replacement_asset_id FK
        uuid reviewer_actor_id FK
        uuid privacy_request_id FK
    }
    ldc_content__album_access_grant {
        uuid album_access_grant_id PK
        uuid content_release_id FK
        uuid person_id FK
        uuid issuer_actor_id FK
    }
ldc_content__content_release ||..o{ ldc_content__album_placement : fk_d06_1
ldc_content__media_asset ||..o{ ldc_content__album_placement : fk_d06_2
ldc_content__media_asset |o..o{ ldc_content__media_asset : fk_d07_1
ldc_content__media_asset ||..o{ ldc_content__depiction : fk_d09_2
ldc_content__consent_grant ||..o{ ldc_content__consent_withdrawal : fk_d11_1
ldc_content__consent_withdrawal |o..o{ ldc_content__publication_review : fk_d12_1
ldc_content__media_asset ||..o{ ldc_content__publication_review : fk_d12_2
ldc_content__content_release |o..o{ ldc_content__publication_review : fk_d12_3
ldc_content__media_asset |o..o{ ldc_content__publication_review : fk_d12_4
ldc_content__content_release ||..o{ ldc_content__album_access_grant : fk_d15_1
```

The [table catalog](../table_catalog.md) contains every relation and type. A double underscore denotes the qualified schema. Blank relationships outside these views remain part of the catalog. Review [key and guard details](../constraint_catalog.md) and [per-table authorization](../rls_preparation.md).
