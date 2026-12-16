# D — CMS and media

D owns structured presentation and reusable media. Leadership comes from effective A facts. The club has one public organization, with English as default, French and right-to-left Arabic. A single authorized language may be released.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## D1 — Editorial identity and wording

Article or news, predefined section, gallery album and partner presentation are disjoint kinds of D01. They share locale tracks, revision history and publication mechanics. A localized version is the point where a language and a change meet. Restoring an earlier version creates a new revision. D032 fixes one localized version per revision. Pin the approved selection and reapprove replacements. Try requested, English, French and Arabic in order, skipping repeats and unavailable versions. Direction follows displayed text.

```mermaid
erDiagram
    D01_ContentItem ||..o{ D02_ContentTranslation : RD01_offers_locale
    D02_ContentTranslation }o..|| S05_Language : RD02_uses_language
    D01_ContentItem ||..o{ D03_ContentRevision : RD03_preserves_revision
    D03_ContentRevision ||..|| D04_LocalizedVersion : RD04_contains_wording
    D04_LocalizedVersion }o..|| D02_ContentTranslation : RD05_belongs_to_track
    D03_ContentRevision }o..o| D03_ContentRevision : RD06_restores_from
    D03_ContentRevision }o..|| S01_HistoricalActor : RD07_edited_by
    D01_ContentItem ||..o{ D05_ContentRelease : RD08_released_through
    D05_ContentRelease }o..o{ D04_LocalizedVersion : RD09_selects_wording
    D05_ContentRelease }o..o| S01_HistoricalActor : RD10_published_by
```

[Question references](../logical_modeling_prerequisites.md) · Q31 Q39 Q42

## D2 — Galleries and presentation

News and related articles use editorial links. The baseline gives no independently governed article taxonomy. D01 covers fixed sections including mission, objectives, FAQ and contact. Gallery placement and non-gallery embeds are distinct. Restricted albums require current explicit rights in addition to applicable photo consent. D13 is a partner independent of its profile. A sponsorship need not involve a financial movement.

```mermaid
erDiagram
    D05_ContentRelease }o..o{ D01_ContentItem : RD11_relates_article
    D01_ContentItem }o..o| B01_Event : RD12_illustrates_event
    D05_ContentRelease ||..o{ D06_AlbumPlacement : RD13_orders_photos
    D06_AlbumPlacement }o..|| D07_MediaAsset : RD14_uses_photo
    D05_ContentRelease }o..o{ D07_MediaAsset : RD15_embeds
    D07_MediaAsset }o..o| D07_MediaAsset : RD16_derived_from
    D01_ContentItem }o..o| D13_Partner : RD17_presents
    D13_Partner ||..o{ D14_Sponsorship : RD18_contributes_through
    D14_Sponsorship }o..o{ E12_FinancialTransaction : RD19_acknowledges_support
    D07_MediaAsset }o..o| S01_HistoricalActor : RD20_supplied_by
```

[Question references](../logical_modeling_prerequisites.md) · Q28 Q31 Q40 Q41 Q42 Q47

## D3 — Consent and withdrawal

Separate the person appearing in an image from the optional matching club identity. An individual grant defines its evidence and authorized purpose. Scope can cover named assets or defined uses. A proof document can itself be restricted media and need not be the depicted photo. No facial recognition or biometric identification is involved.

**Appearance and optional identity link**

```mermaid
erDiagram
    direction LR
    D08_MediaSubject |o..o| A01_Person : RD21_links_identity
    D09_Depiction }o..|| D08_MediaSubject : RD22_depicts
    D09_Depiction }o..|| D07_MediaAsset : RD23_appears_in
```

**Scope, protected evidence and withdrawal**

```mermaid
erDiagram
    direction LR
    D10_ConsentGrant }o..|| D08_MediaSubject : RD24_consented_for
    D10_ConsentGrant }o..o{ D07_MediaAsset : RD25_covers_asset
    D10_ConsentGrant }o..o{ D05_ContentRelease : RD26_covers_release
    D10_ConsentGrant ||..o{ D11_ConsentWithdrawal : RD27_withdrawn_through
    D10_ConsentGrant }o..o{ D07_MediaAsset : RD28_supported_by
```

[Question references](../logical_modeling_prerequisites.md) · Q28 Q31 Q33 Q47

## D4 — Removal and treatment

Review each affected use on withdrawal or removal. For non-CMS uses such as an event cover follow the owning source link as well. Record actual restricted delivery, removal or separately authorized treatment. Withdrawal never alters another subject’s evidence.

```mermaid
erDiagram
    direction LR
    D11_ConsentWithdrawal |o..o{ D12_PublicationReview : RD29_triggers_review
    D12_PublicationReview }o..|| D07_MediaAsset : RD30_reviews_asset
    D12_PublicationReview }o..o| D05_ContentRelease : RD31_examines_release
    D12_PublicationReview }o..o| D07_MediaAsset : RD32_permits_replacement
    D12_PublicationReview }o..o| S01_HistoricalActor : RD33_resolved_by
    D12_PublicationReview }o..o| S03_PrivacyRequest : RD34_handles_request
```

[Question references](../logical_modeling_prerequisites.md) · Q31 Q33 Q47
