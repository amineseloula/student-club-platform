# Outstanding external confirmations

## Current evidence gates after Task 006B

The [decision register](decision_register.md) records the approved D040–D046 design. The evidence below remains outstanding. All other entries in the Task 003C record continue to apply.

| Question | Evidence still needed |
| --- | --- |
| Q21 | Qualified feedback privacy review, including disposition and the conditions for any permitted linkage. V1 ordinary editing is closed. |
| Q31 | Applicable purpose and basis, category, trigger, duration or end condition, holds, consent, disposition and restore treatment. |
| Q33 | Field-level survival and link matrix, qualified detachment or anonymization method, residual reidentification assessment and restore verification. |
| Q41 | Reporting calendar, authorized financial parameters and accounting requirements. D043 fixes the residual ordering and tie rule. |
| Q50 | Written authority, evidence and controls for actual receipt-only payouts and material redistributions. D044 authorizes the receipt-only data structures. |
| Profile image | Approved purpose and access practice, upload settings, derivative handling and Storage delivery and disposition evidence. |
| Local and hosted environment | Proof of workstation-only local access before execution. Hosted staging configuration and deployment remain separately gated. |

## Task 003C decision and evidence record

All entries below await evidence. Approval of the [design directions](decision_register.md) supplies no external confirmation. The [question register](open_questions.md) records status and original rationale. The [logical prerequisites](../database/conceptual/logical_modeling_prerequisites.md) isolate the constraints that must stay provisional.

| Status after owner approval | Count | Questions | Meaning |
| --- | --- | --- | --- |
| Fully resolved | 4 | Q19 Q22 Q42 Q51 | The logical rule is fixed. Ordinary event settings or separate cross-cutting dependencies do not reopen it. |
| Parameter pending | 3 | Q07 Q18 Q52 | Design direction approved. Values, exceptional terms or named operators require confirmation before use. The approved shape accommodates them. |
| External confirmation required | 5 | Q01 Q02 Q10 Q46 Q05 | The logical rule accepts a configurable vocabulary, evidence or authority. Obtain institutional confirmation before enabling the affected operation. |
| Logical constraint blocked | 5 | Q21 Q31 Q33 Q41 Q50 | Design direction approved. A specific constraint must remain provisional in Task 004 pending a substantive decision or qualified evidence. |
| Deferred to Q24 | 1 | Q44 | The provider capability check belongs to the existing implementation question. The logical correspondence rules are fixed. |

## Evidence and responsibility

A configurable representation can proceed in each case within the limits below. The deadline is a delivery gate, independent of any business deadline. Where more than one type of evidence is needed, the earliest affected constraint is called out. The five blocked rows require explicit resolution before the corresponding logical rules can be finalized.

### Q01 · D022 — Student identifier format and normalization

- **Responsible** — ESTIN registrar.
- **Evidence outstanding** — Signed grammar, leading-zero examples, equivalence pairs and legacy crosswalk.
- **Affected scope** — FR-ID-001 FR-ID-003 FR-ID-009 · A03 A04 A05 RA03 RA09.
- **Can proceed** — Store original text and a versioned comparison result. Enforce exclusion of overlapping equivalent claims across formats. Ambiguity requires review.
- **Specific logical block** — None beyond the fixed boundaries. Before configuring signup, import or reassignment. The exclusion rule is fixed and its comparator awaits evidence.

### Q02 · D023 — Academic programs and study years

- **Responsible** — ESTIN academic administration.
- **Evidence outstanding** — Approved codes, levels, translations, effective dates and retirement mappings.
- **Affected scope** — FR-ID-003 FR-GOV-001 FR-GOV-002 · A03 A05 A07 A10 A21 RA08 RA32 RA33 RA34.
- **Can proceed** — Use dated program and level vocabularies and freeze reviewed values. Retire codes without rewriting old submissions.
- **Specific logical block** — None beyond the fixed boundaries. Before loading real academic values or validating a submission. Catalog shape is fixed.

### Q10 · D024 — Verification, terms and repeat attempts

- **Responsible** — ESTIN verification office and board.
- **Evidence outstanding** — Accepted proof by purpose, policy text, acceptance version and review obligations.
- **Affected scope** — FR-ID-003 FR-ID-009 FR-GOV-001 FR-GOV-002 FR-GOV-003 · A04 A05 A06 A10 A11 RA06 RA09 RA12 RA14.
- **Can proceed** — Enforce pending scopes, capture evidence and terms versions per attempt, and retain closed attempts independently.
- **Specific logical block** — None beyond the fixed boundaries. Before accepting evidence or terms. Required proof content remains configurable. Q08 still governs reviewer conflicts.

### Q07 · D025 — Membership renewal and gaps

- **Responsible** — Club board and ESTIN calendar owner.
- **Evidence outstanding** — Academic boundaries, regular and late windows, late criteria and dated approval.
- **Affected scope** — FR-GOV-001 FR-GOV-002 FR-GOV-003 FR-GOV-004 FR-GOV-005 · A08 A09 A10 A12 RA13 RA18 RA19.
- **Can proceed** — Use regular and late windows, fixed start and end semantics and one approved term per identity and year.
- **Specific logical block** — None beyond the fixed boundaries. Before opening each intake. Values can vary without changing the start or uniqueness rules.

### Q46 · D026 — Presidential eligibility and mandate boundaries

- **Responsible** — Club governing body and ESTIN administration.
- **Evidence outstanding** — Charter qualifications and named authority for deciding restoration or early termination.
- **Affected scope** — FR-GOV-005 FR-GOV-008 FR-GOV-009 FR-SHR-004 · A12 A15 A16 A17 A18 S02 RA26 RA28 RA31.
- **Can proceed** — Require standing at three checkpoints and suspend presidential operations on loss pending authorized adjudication.
- **Specific logical block** — None beyond the fixed boundaries. Before enabling elections or mid-term adjudication. Record checks generically and deny action without authority.

### Q05 · D027 — Failed succession and vacancy

- **Responsible** — Club governing body and ESTIN administration.
- **Evidence outstanding** — Written emergency authority, supervised recovery sequence and evidence requirements.
- **Affected scope** — FR-GOV-008 FR-GOV-009 FR-ID-005 FR-SHR-007 · A02 A15 A16 A17 A18 S02 RA29 RA31.
- **Can proceed** — Close failed proposals, preserve the mandate boundary and block exercise of vacant authority. Record recovery evidence.
- **Specific logical block** — None beyond the fixed boundaries. Before enabling recovery after vacancy. Q04 and Q27 remain separate. No interim power is inferred.

### Q18 · D028 — Cancellation and refunds

- **Responsible** — Club board, treasury and terms adviser.
- **Evidence outstanding** — Published deductions and authorized exceptional grounds, amounts and evidence.
- **Affected scope** — FR-EVT-006 FR-EVT-009 FR-FIN-011 FR-COM-007 · B01 B06 B08 B09 B11 C12 E08 E09 RB29 RB30 RE18.
- **Can proceed** — Apply terms by cause, stop event operations, and keep each cancellation and subsequent review distinct.
- **Specific logical block** — None beyond the fixed boundaries. Before publishing affected offers. Deny unsupported deductions and exceptions. The default club review is fixed.

### Q21 · D030 — Certificates and feedback

- **Responsible** — Club owner and qualified privacy reviewer.
- **Evidence outstanding** — Editing decision, evidence of correlation assessment including timing and free text, justified retention and any protected linkage.
- **Affected scope** — FR-EVT-011 FR-EVT-012 FR-EVT-013 · B12 B13 B14 B15 B16 RB25 RB26 RB27 RB28.
- **Can proceed** — Freeze single-use eligibility and certificate history. Leave the feedback amendment and retained-link constraint provisional.
- **Specific logical block** — Yes. Before finalizing any editable feedback ownership, version or correlation rule in Task 004. Model detached responses now. No ordinary staff attribution.

### Q44 · D033 — Staff inbox and correspondence

- **Responsible** — Communication lead and provider owner.
- **Evidence outstanding** — Inbound reference samples, callback guarantees, deduplication and failed retry evidence.
- **Affected scope** — FR-COM-008 FR-COM-009 · C13 C14 C15 C16 RC35 RC37 RC38 RC39 RC40 RC41.
- **Can proceed** — Maintain personal progress, trusted thread matching and ordered attempts. Q24 must verify provider evidence. Uncertain matches remain restricted.
- **Specific logical block** — None beyond the fixed boundaries. Existing implementation gate Q24 before enabling inbound matching. Provider choice affects evidence capture only.

### Q31 · D034 — Data retention

- **Responsible** — ESTIN records authority and qualified legal advisers.
- **Evidence outstanding** — Written purpose and basis by category, trigger, duration or end condition, holds, consent, disposition and restore treatment.
- **Affected scope** — FR-ID-008 FR-CMS-008 FR-CMS-009 FR-SHR-007 FR-SHR-010 · S03 S04 S06 D07 D10 D11 E16 RS08 RS10 RS11 RS12 RS13.
- **Can proceed** — Represent configurable schedules, holds and actions. Required evidence links, exceptional survival and permitted disposal remain provisional.
- **Specific logical block** — Yes. Before fixing mandatory survival and erasure constraints in Task 004. Periods themselves are configurable. Obtain approval before real processing.

### Q33 · D035 — Account deletion and historical attribution

- **Responsible** — ESTIN privacy authority, qualified counsel and security lead.
- **Evidence outstanding** — Field-level survival and link matrix, qualified anonymization and detachment method, residual reidentification analysis and restore verification.
- **Affected scope** — FR-ID-008 FR-ID-009 FR-CMS-008 FR-SHR-004 FR-SHR-007 FR-SHR-010 · A01 A02 A04 S01 S03 S04 RA01 RS01 RS03 RS06.
- **Can proceed** — Keep actors distinct from access. Identity link optionality, retained fields and safe transformation remain provisional by purpose.
- **Specific logical block** — Yes. Before finalizing surviving identity constraints and irreversible disposition rules in Task 004. Revoke access as required and protect any recoverable link.

### Q41 · D036 — Monetary precision, reporting and commitments

- **Responsible** — Owner, treasurer and qualified accounting adviser.
- **Evidence outstanding** — Approved residual distribution order including ties and negative differences, reporting-year calendar and accounting requirements.
- **Affected scope** — FR-FIN-003 FR-FIN-004 FR-FIN-009 FR-FIN-012 FR-FIN-013 FR-FIN-014 FR-FIN-015 FR-FIN-017 FR-SHR-006 · E01 E12 E16 E21 E22 E23 E26 RE25 RE49 RE59.
- **Can proceed** — Two-place exact DZD, half-even shares, deterministic reconciliation, posting periods and qualifying commitments are fixed. The precise residual recipient and tie order are unspecified.
- **Specific logical block** — Yes. Before fixing the exact rounding remainder constraint in Task 004. Configure year boundaries before first reporting. Confirm accounting obligations before financial use.

### Q50 · D037 — Unallocated funds, overpayments and corrections

- **Responsible** — Owner, treasury, independent president and qualified adviser.
- **Evidence outstanding** — Written authority and evidence route for wholly unmatched money, instructions and controls for material redistribution.
- **Affected scope** — FR-FIN-003 FR-FIN-004 FR-FIN-009 FR-FIN-017 FR-FIN-018 · E03 E04 E05 E08 E09 E28 RE07 RE09 RE12 RE21 RE64.
- **Can proceed** — Permit empty distribution and conserved residual states, attributable corrections and fresh verification. No approved return route exists for wholly unmatched funds.
- **Specific logical block** — Yes. Before finalizing any return without an original portion in Task 004. Preserve unmatched money under review. Do not weaken RE21 or RE25.

### Q52 · D039 — Refund review, authorization and execution

- **Responsible** — Owner, treasurer, president and terms adviser.
- **Evidence outstanding** — Review, decision and payout intervals, pause evidence, named escalation authority and exceptional procedure.
- **Affected scope** — FR-FIN-011 FR-FIN-018 FR-EVT-008 FR-EVT-009 · E08 E09 E10 E11 E15 E16 RE19 RE20 RE22 RE24 RE25 RE28 RE69 RE70.
- **Can proceed** — Support multiple documented decisions, partial payouts, evidenced pauses and distinct independent approvals. Cap each return by original funds and remaining authority.
- **Specific logical block** — None beyond the fixed boundaries. Before activating any affected refund workflow. Keep clocks configurable, escalate overdue cases, block unauthorized exceptions and preserve funds.

## Qualified review and configuration limits

Q31 requires an explicit purpose and category schedule for identity evidence, membership and mandate records, financial evidence, audit, correspondence, media and derivatives, exports and backups. For each, document the authority and basis, affected copies, trigger, duration or end condition, review, holds and release, disposition evidence and recovery treatment. Q33 needs both a field-by-field decision on justified attribution and a qualified assessment of the actual anonymization or detachment method. Do not infer a lawful basis, a period, anonymity or compliance from prototype material or a configurable rule.

Q41 leaves the reporting year configurable. D043 supplies the deterministic ordering and tie rule for half-even residual reconciliation. Q50 leaves unmatched funds attributable and unavailable for an unsupported payout. A later choice requiring a new economic path must return to specification review.

Record the authority, evidence reference, effective date, scope and acceptance cases before changing an outstanding item. Existing later questions, including Q08, Q16, Q24, Q27, Q34, Q35, Q47 and Q49, retain their own gates.
