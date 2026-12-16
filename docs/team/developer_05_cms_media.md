# Developer 05 · CMS and media

Own editorial content, localized publication and private media metadata, consent and withdrawal. Support institutional content and purpose-limited use by other modules. Use the synthetic file adapter until actual upload, scan and delivery prerequisites are settled.

## Functional requirements and approved rules

- Implement FR-CMS-001–009 and BR-CMS-001–003. Support approved structured content, site sections, gallery, partner and sponsor presentation through revisions and releases. D032 requires one locale per revision, pinned approved localized variants per release, independently approved scheduled execution and replacement invalidation. Return actual fragment language and Arabic RTL. Use requested language, then English, French and Arabic without duplicates among authorized published variants.
- Use A's approved current leadership projection. Render approved public fields only. The CMS has no authority over mandates. Supply sponsor presentation and use E's approved link only when authorized. Editing a partner does not create or change a financial posting.
- D020/D032 distinguish asset clearance, parent visibility, original depiction consent and current album permission. Protect evidence per subject and scope. Withdrawal triggers review of affected releases, references and derivatives, with authorized removal or replacement and recorded residual exposure. Keep rights checks effective on every delivery.
- Apply D041/D042 authorized configurable retention, protected historical links and revocation. D045 requires one current profile image assignment with replacement history and cleared, authorized asset. A checks parent ownership. Keep original evidence and prohibit media deletion while referenced or held.

## Database ownership and guarded operations

Own `ldc_content`. D01–D05 give item, locale, revision and release; D06/D15 album placement and restricted grants; D07–D12 asset, subject, depiction, grant, withdrawal and publication review; D13–D14 partner/sponsor; D16 scheduled approval and D17 profile assignment. Use the catalog for variant and association tables. Coordinate S03–S07 privacy; upstream A/B/C/E retains parent permissions and links under its own scope. The deployed model excludes optional I07 and I09.

Implement authored revisions and guarded scheduling/publishing; approved public/read projections; purpose-scoped attachment and reference checks; consent and takedown; profile replacement in one transaction; private album grants, quarantine metadata and controlled retirement. Recheck linked objects and authority at execution and redemption. Preserve revisions and evidence with S01/S02. Run cleanup through accountable disposal and reference checks under the authorized policy.

## Proposed API and authorization contract

| Proposed v1 route | Request and response | Authority |
| --- | --- | --- |
| `GET /api/v1/content/{slug}` and `GET /api/v1/partners` | Locale and optional window → safe published fragments with actual locale/direction | Public-safe projections only |
| `POST /api/v1/content/{id}/revisions` and `POST /api/v1/content/{id}/releases` | One locale and versioned edits, or pinned revisions/assets and schedule → scoped revision/release refs | Authorized editor and separately current scoped publisher |
| `GET /api/v1/albums/{id}` | Locale and window → authorized item references only | Current album permission for restricted releases plus clearance and consent |
| `POST /api/v1/media-assets` and `POST /api/v1/media-assets/{id}/access-requests` | Approved purpose/parent metadata, or current referenced use → quarantine reference or bounded authorized handle | Parent authority and D media gate. Production upload/handle issuance stays gated. |
| `POST /api/v1/media-consents/{id}/withdrawals` | Scope and verified authority evidence → review reference and safe outcome | Subject or verified representative or specifically approved handler |
| `PUT /api/v1/me/profile-image` | Cleared asset and expected assignment version → effective association ref | A validates self-ownership. D validates purpose, access and history. |

Routes are proposals. Return opaque authorized references. Keep scanner internals, object paths and consent details out of read projections.

## Interfaces, milestones and acceptance

Consume A leadership and parent scope, B event content references and approved E sponsor references. Supply A/B/C/E with a current authorized asset reference or denial. Parent module and D independently check authorization. Reuse shared localized values, transaction/actor dependencies, audit, outbox, job fences and synthetic file adapter.

1. Deliver draft, locale/revision and safe release projections. Verify fallback, stale/missing approval, no draft access, scheduled replacement and leadership projection.
2. Deliver subject consent/withdrawal, album rights and purpose-scoped file reference guards. Verify multiple subjects, live withdrawal, cached handle redemption denial, private album denial and guarded cleanup.
3. Pair with A on D17 profile replacement and C/E/B on attachments/evidence. Verify concurrent replacement, invalid/purged asset, denied cross-owner access, isolated synthetic quarantine and no real uploads.

Acceptance requires AT-CMS traceability, versioned released translations, auditable withdrawal and consumer reference tests under the approved Q42 rules. Keep Q28/Q29 upload and scan, Q31/Q33/Q47 qualified retention and escalation, and optional Q40 public finance scope gated. Consult the [requirements](../requirements/functional_requirements.md), [approved decisions](../decisions/decision_register.md), [physical catalog](../database/physical/table_catalog.md) and [006B amendments](../database/physical/006b_approved_amendments.md).

## Files and delivery

Own proposed `backend/app/modules/content/` and `backend/tests/modules/content/`. Coordinate Storage policy, shared files, SQL versions, A profile and public projection, event and communications attachments and finance evidence. Use `feature/ldc-content-media`. Deliver `reports/013_cms_media.md` with release, consent, synthetic storage and cross-module test evidence and explicit gates. Follow the [team plan](integration_plan.md) and [conventions](backend_conventions.md).
