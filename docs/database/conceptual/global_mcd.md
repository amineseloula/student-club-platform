# Global conceptual model

This is one LDC model. The diagram selects major paths. No edge is a shortcut across an intermediate fact. Each label begins with the same association identifier used in the [catalog](association_catalog.md). Read the symbol at the **opposite end** to count partners. For example, RB10 permits many registrations per person and requires one person per registration.

```mermaid
erDiagram
    A01_Person ||..o| A03_StudentIdentity : RA02_presents
    A03_StudentIdentity ||..o| A09_ClubMembershipIdentity : RA11_obtains
    A09_ClubMembershipIdentity ||..|{ A12_AnnualMembership : RA17_continues_through
    A01_Person ||..o{ B08_Registration : RB10_registers
    B08_Registration }o..|| B01_Event : RB11_requests_place
    E01_FinancialObligation ||..o| A12_AnnualMembership : RE01_assesses_dues
    E01_FinancialObligation |o..o| B08_Registration : RE02_charges_booking
    E03_PaymentReceipt }o..|| A01_Person : RE05_received_from
    E03_PaymentReceipt ||..o{ E04_PaymentAllocation : RE07_distributed_as
    E04_PaymentAllocation }o..|| E01_FinancialObligation : RE08_applied_to
    C07_Notification }o..|| A01_Person : RC17_addresses
    D01_ContentItem }o..o| B01_Event : RD12_illustrates_event
    D05_ContentRelease ||..o{ D06_AlbumPlacement : RD13_orders_photos
    D06_AlbumPlacement }o..|| D07_MediaAsset : RD14_uses_photo
    D01_ContentItem ||..o{ D05_ContentRelease : RD08_released_through
    S01_HistoricalActor |o..o| A01_Person : RS01_attributes_person
    S02_AuditEvent }o..o| S01_HistoricalActor : RS02_records_actor
```

## Reading the boundaries

| Domain | Decisions it owns | Evidence it consumes |
|---|---|---|
| [A · Identity and governance](domains/identity_and_governance.md) | Stable identities, student findings, annual terms, grants and mandates | Auth confirmation and assurance, E’s separate annual coverage |
| [B · Events and reservations](domains/events_and_reservations.md) | Eligibility, seats, FIFO, confirmation, tickets and attendance | A’s student and annual evidence, E’s operational coverage |
| [C · Communication](domains/communication.md) | Released audiences, inbox state, notices and correspondence | Committed outcomes from owners and current read rights |
| [D · CMS and media](domains/cms_and_media.md) | Editorial versions, asset use, individual consent, release and withdrawal | A’s approved public leadership projection and authorized finance associations |
| [E · Finance and accounting](domains/finance_and_accounting.md) | Obligations, receipts, allocations, decisions, posted effects and spending limits | A’s approved annual terms, B’s quotes and reservation decisions, D’s restricted evidence |
| [Shared accountability](domains/shared_concepts.md) | Historical attribution, audit and privacy case progress | Identified owner decisions and protected evidence |

The global view omits most review and lifecycle detail. For instance, the link from an annual membership or registration to an obligation is exclusive by source. A receipt distributed across those obligations remains one receipt. RD13 shows placement on a release only when the parent is an album. See [constraints](conceptual_constraints.md), [end-to-end scenarios](scenario_validation.md) and the [cross-module register](cross_module_relationships.md) for conditions and omitted paths.
