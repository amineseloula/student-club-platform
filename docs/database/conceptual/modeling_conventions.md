# How to read the MCD

The [approved register](../../decisions/decision_register.md) governs meaning. D011–D039 supersede open language in the original decision rows. The [audit](../../../reports/001_frontend_audit_and_backend_requirements.md) explains user interactions, including demonstrations that conflict with the target. The [question history](../../decisions/open_questions.md) preserves unresolved policy. Catalogs describe a proposed conceptual decomposition of those requirements. Neither entity boundaries nor illustrative status words constitute new owner decisions.

## MERISE conventions

- One occurrence is one distinguishable business fact, individual, reference choice or episode. Its conceptual identifier answers “which one?” across time. When the club has no approved natural designation, the catalog uses a stable business reference with no prescribed syntax. A new occurrence receives a different reference. External account names, academic identifiers, current roles and file locations are unsuitable substitutes.
- Prefix A, B, C, D, E or S identifies the owning domain. RA through RS identify associations and their stewardship. Digits are documentation anchors, never values assigned to students or transactions. An entity shown in several views has one canonical definition.
- A **business entity** has independent meaning. An **association entity** gives identity to a participation or relationship whose amount, order, interval, decision, repeated occurrence or history matters. A **reference concept** supplies reusable approved vocabulary. Status, channel, document purpose and payment method remain value domains unless the business gives them their own lifecycle.
- A binary association names a fact between roles. Per-pair properties belong to the association when they need no separate identity. RE25 is an example. Repeated distinct dealings use named occurrences such as E04. Every retained many-to-many pairing is intentional. Examples include reusable attachments, audience evidence, consent scope and report inclusion. Joining two paths does not create more money, attendance, people or entitlement.
- Generalizations are described by conditions. A10 covers first application and renewal. E01 is either annual or event debt. D01 covers the four editorial kinds. E12 covers monetary effects with direction and adjustment purpose. No subtype occurrence is a second person, charge, asset or transaction. Every kind-specific participation is conditional on the parent kind.
- “Required” means necessary for a valid occurrence. “Optional” also covers facts awaiting a later action, such as a decision time on a pending case, or eligible for lawful detachment. An entity reference expresses identity. Other recorded facts describe evidence. A derived attribute is evaluated for the relevant instant or reporting cutoff. Reproducibility requires preserving its inputs and the applicable terms.

## Participation and time

| MERISE at the participant | Meaning per participant | Mermaid marker at the partner end |
|---|---|---|
| (0,1) | May have no partner or one | `o\|` on the right |
| (1,1) | Requires exactly one | `\|\|` |
| (0,N) | May have no partners or many | `o{` on the right |
| (1,N) | Requires at least one, possibly many | `\|{` on the right |

Read markers in reverse orientation on the left. Dashed lines show a named conceptual relationship without making a physical identification choice. Each [catalog entry](association_catalog.md) spells out the two directions. The first name in a recursive association describes the new occurrence. The parent is earlier. Loops in provenance are forbidden.

Count all valid retained occurrences, including historical repetitions. Count simultaneous grants, occupancy, authority, language variants and effective decisions separately. Minima allow creation in draft or pending state. A stronger transition guard takes precedence, for example publication requires authorized content. Where two mandatory facts arise together, read them as one business outcome, such as the first approved term and permanent club identity. A legitimate anonymized historical anchor is distinct from a continuing operational account.

**Provisional bounds** allow the broadest relevant participation pending the identified policy. They do not authorize every combination. Where a direct assignment denotes only the current choice, historical changes remain visible through the effective edition or audit record. Interpret a multi-step path one edge at a time, never by multiplying independent counts. [Later decisions](logical_modeling_prerequisites.md) state where narrower rules, alternate interpretations or removal of a retained link remain possible.

## Domains and handling

All amounts are exact DZD. The civil calendar and local scheduling context is `Africa/Algiers`. An instant identifies one moment independently of presentation. Keep calendar-only boundaries meaningful. The approved reporting period need not be the academic year. D036 requires two decimal places, half-even calculated shares, deterministic reconciliation and inclusive local period starts with exclusive next starts. Preserve UTC instants. The residual assignment rule, official identifier formats, academic vocabulary and reporting calendar await confirmation. Question codes in catalogs and views are historical and current references. Check [current status](../../decisions/open_questions.md) before inferring an open issue.

| Classification | Default handling |
|---|---|
| Internal | Club-managed information. Only explicitly authorized, published fields may become public. |
| Personal | Subject or expressly scoped access only. Minimize and restrict historical use. |
| Restricted | Identity evidence, raw content, correspondence, approvals, privacy and security evidence require purpose-specific rights. |
| Financial | Controlled finance access. Expose only the minimum authorized operational conclusion to other modules. |

An association inherits the stricter applicable restrictions of its endpoints and purpose. Individual message contents, receipts, consent proof and protected audit information never inherit permissive public settings. Public projections remain subject to release, consent, parent rights and current withdrawal checks. Technical and external responsibilities are [listed separately](technical_persistence_inventory.md).
