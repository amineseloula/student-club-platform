# D · CMS and media

Each locale track belongs to one item. One immutable change contains one localized version while release selection may span multiple languages. Use the requested language, then English, French and Arabic, skipping repeated, unavailable or unauthorized variants. Asset metadata describes a useable version and lineage. Bytes stay in external storage. Album rights, current release clearance and individual consent are independently checked across all references including derivatives. Partner links consume only approved financial references.

These views show primary and foreign key attributes, including composite foreign keys under a single edge identifier. Required participation beyond row presence, such as the number of approved selections at release, belongs to the [integrity catalog](../integrity_constraints.md). See [transaction boundaries](../transaction_boundaries.md) and [protected access](../security_and_privacy_classification.md).

## Editorial identities and language selection

```mermaid
erDiagram
    direction LR
    content_item {
        Identifier content_item_id PK
        Identifier event_id FK
        Identifier partner_id FK
    }
    content_locale {
        Identifier content_locale_id PK
        Identifier content_item_id FK
    }
    content_revision {
        Identifier content_revision_id PK
        Identifier content_locale_id FK
        Identifier restored_from_revision_id FK
        Identifier editor_actor_id FK
    }
    content_release {
        Identifier content_release_id PK
        Identifier content_item_id FK
        Identifier publisher_actor_id FK
    }
    release_schedule_approval {
        Identifier release_schedule_approval_id PK
        Identifier content_release_id FK
        Identifier approver_actor_id FK
    }
    release_wording {
        Identifier content_release_id PK, FK
        Identifier content_revision_id PK, FK
    }
    release_related_article {
        Identifier content_release_id PK, FK
        Identifier content_item_id PK, FK
    }
    content_item ||..o{ content_locale : FK_D02_1
    content_revision ||..o{ content_revision : FK_D03_1
    content_revision |o..o{ content_revision : FK_D03_2
    content_item ||..o{ content_release : FK_D05_1
    content_release ||..o{ release_schedule_approval : FK_D16_1
    content_release ||..o{ release_wording : FK_RD09_1
    content_revision ||..o{ release_wording : FK_RD09_2
    content_release ||..o{ release_related_article : FK_RD11_1
    content_item ||..o{ release_related_article : FK_RD11_2
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    event {
        Identifier event_id PK
        Identifier event_category_id FK
        Identifier cover_asset_id FK
        Identifier publisher_actor_id FK
        Identifier cancellation_actor_id FK
    }
    content_item {
        Identifier content_item_id PK
        Identifier event_id FK
        Identifier partner_id FK
    }
    partner {
        Identifier partner_id PK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    content_revision {
        Identifier content_revision_id PK
        Identifier content_locale_id FK
        Identifier restored_from_revision_id FK
        Identifier editor_actor_id FK
    }
    content_release {
        Identifier content_release_id PK
        Identifier content_item_id FK
        Identifier publisher_actor_id FK
    }
    release_schedule_approval {
        Identifier release_schedule_approval_id PK
        Identifier content_release_id FK
        Identifier approver_actor_id FK
    }
    event |o..o{ content_item : FK_D01_1
    partner |o..o{ content_item : FK_D01_2
    historical_actor ||..o{ content_revision : FK_D03_3
    historical_actor |o..o{ content_release : FK_D05_2
    historical_actor ||..o{ release_schedule_approval : FK_D16_2
```

| Relation | Purpose |
| --- | --- |
| [content_item](../relation_catalog.md#l-d01) | Persistent identity of an article, fixed section, album or partner presentation |
| [content_locale](../relation_catalog.md#l-d02) | One language track of an editorial item |
| [content_revision](../relation_catalog.md#l-d03) | Preserved editorial change affecting localized content |
| [content_release](../relation_catalog.md#l-d05) | Publication choice of specific approved wording and presentation |
| [release_schedule_approval](../relation_catalog.md#l-d16) | Bind approval and execution to an immutable release selection |
| [release_wording](../relation_catalog.md#l-rd09) | Preserve content release selects wording localized version. |
| [release_related_article](../relation_catalog.md#l-rd11) | Preserve content release relates article content item. |

## Galleries, media and partners

```mermaid
erDiagram
    direction LR
    album_placement {
        Identifier album_placement_id PK
        Identifier content_release_id FK
        Identifier media_asset_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    partner {
        Identifier partner_id PK
    }
    sponsorship {
        Identifier sponsorship_id PK
        Identifier partner_id FK
    }
    album_access_grant {
        Identifier album_access_grant_id PK
        Identifier content_release_id FK
        Identifier person_id FK
        Identifier issuer_actor_id FK
    }
    release_embed {
        Identifier content_release_id PK, FK
        Identifier media_asset_id PK, FK
    }
    sponsorship_movement {
        Identifier sponsorship_id PK, FK
        Identifier financial_movement_id PK, FK
    }
    media_asset ||..o{ album_placement : FK_D06_2
    media_asset |o..o{ media_asset : FK_D07_1
    partner ||..o{ sponsorship : FK_D14_1
    media_asset ||..o{ release_embed : FK_RD15_2
    sponsorship ||..o{ sponsorship_movement : FK_RD19_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    content_release {
        Identifier content_release_id PK
        Identifier content_item_id FK
        Identifier publisher_actor_id FK
    }
    album_placement {
        Identifier album_placement_id PK
        Identifier content_release_id FK
        Identifier media_asset_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    album_access_grant {
        Identifier album_access_grant_id PK
        Identifier content_release_id FK
        Identifier person_id FK
        Identifier issuer_actor_id FK
    }
    person {
        Identifier person_id PK
    }
    release_embed {
        Identifier content_release_id PK, FK
        Identifier media_asset_id PK, FK
    }
    financial_movement {
        Identifier financial_movement_id PK
        Identifier receipt_source_id FK
        Identifier refund_execution_source_id FK
        Identifier originator_actor_id FK
        Identifier financial_category_id FK
    }
    sponsorship_movement {
        Identifier sponsorship_id PK, FK
        Identifier financial_movement_id PK, FK
    }
    content_release ||..o{ album_placement : FK_D06_1
    historical_actor |o..o{ media_asset : FK_D07_2
    content_release ||..o{ album_access_grant : FK_D15_1
    person ||..o{ album_access_grant : FK_D15_2
    historical_actor ||..o{ album_access_grant : FK_D15_3
    content_release ||..o{ release_embed : FK_RD15_1
    financial_movement ||..o{ sponsorship_movement : FK_RD19_2
```

| Relation | Purpose |
| --- | --- |
| [album_placement](../relation_catalog.md#l-d06) | Use of a photo within a particular gallery edition |
| [media_asset](../relation_catalog.md#l-d07) | One reusable, identifiable version of a media or document object |
| [partner](../relation_catalog.md#l-d13) | Organization or individual acknowledged by the club |
| [sponsorship](../relation_catalog.md#l-d14) | A specific contribution arrangement with a partner |
| [album_access_grant](../relation_catalog.md#l-d15) | Evidence of explicit, current permission to a restricted album release |
| [release_embed](../relation_catalog.md#l-rd15) | Preserve content release embeds media asset. |
| [sponsorship_movement](../relation_catalog.md#l-rd19) | Preserve sponsorship acknowledges support financial transaction. |

## Individual consent and affected use

```mermaid
erDiagram
    direction LR
    media_subject {
        Identifier media_subject_id PK
        Identifier person_id FK
    }
    depiction {
        Identifier depiction_id PK
        Identifier media_subject_id FK
        Identifier media_asset_id FK
    }
    consent_grant {
        Identifier consent_grant_id PK
        Identifier media_subject_id FK
    }
    consent_withdrawal {
        Identifier consent_withdrawal_id PK
        Identifier consent_grant_id FK
    }
    publication_review {
        Identifier publication_review_id PK
        Identifier consent_withdrawal_id FK
        Identifier reviewed_asset_id FK
        Identifier content_release_id FK
        Identifier replacement_asset_id FK
        Identifier reviewer_actor_id FK
        Identifier privacy_request_id FK
    }
    consent_asset_scope {
        Identifier consent_grant_id PK, FK
        Identifier media_asset_id PK, FK
    }
    consent_release_scope {
        Identifier consent_grant_id PK, FK
        Identifier content_release_id PK, FK
    }
    consent_evidence {
        Identifier consent_grant_id PK, FK
        Identifier media_asset_id PK, FK
    }
    media_subject ||..o{ depiction : FK_D09_1
    media_subject ||..o{ consent_grant : FK_D10_1
    consent_grant ||..o{ consent_withdrawal : FK_D11_1
    consent_withdrawal |o..o{ publication_review : FK_D12_1
    consent_grant ||..o{ consent_asset_scope : FK_RD25_1
    consent_grant ||..o{ consent_release_scope : FK_RD26_1
    consent_grant ||..o{ consent_evidence : FK_RD28_1
```

### References to other relation groups

```mermaid
erDiagram
    direction LR
    person {
        Identifier person_id PK
    }
    media_subject {
        Identifier media_subject_id PK
        Identifier person_id FK
    }
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    depiction {
        Identifier depiction_id PK
        Identifier media_subject_id FK
        Identifier media_asset_id FK
    }
    publication_review {
        Identifier publication_review_id PK
        Identifier consent_withdrawal_id FK
        Identifier reviewed_asset_id FK
        Identifier content_release_id FK
        Identifier replacement_asset_id FK
        Identifier reviewer_actor_id FK
        Identifier privacy_request_id FK
    }
    content_release {
        Identifier content_release_id PK
        Identifier content_item_id FK
        Identifier publisher_actor_id FK
    }
    historical_actor {
        Identifier historical_actor_id PK
        Identifier person_id FK
    }
    privacy_request {
        Identifier privacy_request_id PK
        Identifier account_identity_id FK
        Identifier media_subject_id FK
    }
    consent_asset_scope {
        Identifier consent_grant_id PK, FK
        Identifier media_asset_id PK, FK
    }
    consent_release_scope {
        Identifier consent_grant_id PK, FK
        Identifier content_release_id PK, FK
    }
    person |o..o| media_subject : FK_D08_1
    media_asset ||..o{ depiction : FK_D09_2
    media_asset ||..o{ publication_review : FK_D12_2
    content_release |o..o{ publication_review : FK_D12_3
    media_asset |o..o{ publication_review : FK_D12_4
    historical_actor |o..o{ publication_review : FK_D12_5
    privacy_request |o..o{ publication_review : FK_D12_6
    media_asset ||..o{ consent_asset_scope : FK_RD25_2
    content_release ||..o{ consent_release_scope : FK_RD26_2
```

```mermaid
erDiagram
    direction LR
    media_asset {
        Identifier media_asset_id PK
        Identifier source_asset_id FK
        Identifier supplier_actor_id FK
    }
    consent_evidence {
        Identifier consent_grant_id PK, FK
        Identifier media_asset_id PK, FK
    }
    media_asset ||..o{ consent_evidence : FK_RD28_2
```

| Relation | Purpose |
| --- | --- |
| [media_subject](../relation_catalog.md#l-d08) | An identifiable or appropriately represented person concerned by media |
| [depiction](../relation_catalog.md#l-d09) | One subject’s appearance in one asset |
| [consent_grant](../relation_catalog.md#l-d10) | Individual evidence of permission for defined media uses |
| [consent_withdrawal](../relation_catalog.md#l-d11) | A dated withdrawal of some or all consented use |
| [publication_review](../relation_catalog.md#l-d12) | Assessment of a media use after withdrawal or a removal request |
| [consent_asset_scope](../relation_catalog.md#l-rd25) | Preserve consent grant covers asset media asset. |
| [consent_release_scope](../relation_catalog.md#l-rd26) | Preserve consent grant covers release content release. |
| [consent_evidence](../relation_catalog.md#l-rd28) | Preserve consent grant supported by media asset. |
