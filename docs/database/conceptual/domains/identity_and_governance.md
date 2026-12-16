# A — Identity and governance

A owns stable identities, reviewed academic facts, admission, dated authority and the single club’s configuration. Authentication stays external. A consumes E’s annual result only for gates that require it.

Use the [entity definitions](../entity_catalog.md), [two-way cardinalities](../association_catalog.md), [conditions](../conceptual_constraints.md) and [cross-domain paths](../cross_module_relationships.md). Repeated identifiers are the same occurrences across views. Each edge label starts with its catalog reference. References below each view include approved policy and outstanding confirmations.

## A1 — Enrollment and verification

Before admission, institutional mailbox confirmation is an account fact. A student may independently request a board finding. An academic number is evidence for a period. It never becomes the person’s permanent identity. RA09 allows a review to establish or revisit an assignment without requiring a verified number before review. D022–D024 preserve the original number and rule edition, academic program and level, and one pending attempt per purpose. RA35 carries the translated program label.

```mermaid
erDiagram
    A01_Person |o..o{ A02_AccountIdentity : RA01_holds
    A01_Person ||..o| A03_StudentIdentity : RA02_presents
    A03_StudentIdentity ||..o{ A04_AcademicIdentifierAssignment : RA03_uses
    A04_AcademicIdentifierAssignment }o..|| S01_HistoricalActor : RA04_authorized_by
    A03_StudentIdentity ||..o{ A05_VerificationRequest : RA05_requests
    A05_VerificationRequest ||..o| A06_VerificationDecision : RA06_concludes_with
    A06_VerificationDecision }o..|| S01_HistoricalActor : RA07_decided_by
    A05_VerificationRequest }o..o| A07_AcademicProgram : RA08_declares
    A05_VerificationRequest }o..o{ A04_AcademicIdentifierAssignment : RA09_substantiates
    A01_Person }o..o| S05_Language : RA10_prefers
    A05_VerificationRequest }o..o| A21_StudyLevel : RA32_declares_level
    A07_AcademicProgram }o..|{ S05_Language : RA35_names_program_in
```

[Question references](../logical_modeling_prerequisites.md) · Q01 Q02 Q08 Q10 Q33 Q42

## A2 — Admission and renewal

Initial applications and renewal requests share the same attempt and decision structure. Only renewals refer back through RA19. Approval gives the annual term its year and club identity. Unpaid dues never erase it. Configuration editions and intervals describe the one club without adding a multi-club owner. Keep regular and late windows and renewal history through gaps. A timely decision may follow the window within the target year.

```mermaid
erDiagram
    A03_StudentIdentity ||..o| A09_ClubMembershipIdentity : RA11_obtains
    A03_StudentIdentity ||..o{ A10_MembershipRequest : RA12_submits
    A10_MembershipRequest }o..|| A08_AcademicYear : RA13_targets
    A10_MembershipRequest ||..o| A11_MembershipDecision : RA14_receives
    A11_MembershipDecision }o..|| S01_HistoricalActor : RA15_reviewed_by
    A11_MembershipDecision ||..o| A12_AnnualMembership : RA16_establishes
    A09_ClubMembershipIdentity ||..|{ A12_AnnualMembership : RA17_continues_through
    A12_AnnualMembership }o..|| A08_AcademicYear : RA18_falls_in
    A10_MembershipRequest }o..o| A09_ClubMembershipIdentity : RA19_renews
    A08_AcademicYear ||..o{ A20_CalendarInterval : RA20_contains
    A19_ClubConfigurationEdition }o..|| S01_HistoricalActor : RA21_issued_by
    A10_MembershipRequest }o..|| A07_AcademicProgram : RA33_submits_program
    A10_MembershipRequest }o..|| A21_StudyLevel : RA34_submits_level
```

[Question references](../logical_modeling_prerequisites.md) · Q02 Q07 Q08 Q10 Q33 Q39 Q43

## A3 — Roles and mandates

Role definitions describe authority, while effective assignments establish who can act. The outgoing and incoming roles of a mandate in RA27 and RA31 are different. Derive the holder from the presidential grant. Leadership presentation is a permitted reading of this history. D026 and D027 require evidence of current standing at nomination, acceptance and installation. Failed offers close, loss suspends operations and a vacancy cannot extend the old mandate.

```mermaid
erDiagram
    A01_Person ||..o{ A15_RoleAssignment : RA22_receives_grant
    A15_RoleAssignment }o..|| A13_Role : RA23_confers
    A13_Role }o..o{ A14_Permission : RA24_authorizes
    A15_RoleAssignment }o..|| S01_HistoricalActor : RA25_issued_by
    A15_RoleAssignment ||..o| A16_LeadershipMandate : RA26_embodies
    A16_LeadershipMandate ||..o{ A17_SuccessionRequest : RA27_initiates
    A17_SuccessionRequest }o..|| A09_ClubMembershipIdentity : RA28_nominates
    A17_SuccessionRequest ||..o| A18_SuccessionResponse : RA29_answered_by
    A18_SuccessionResponse }o..|| S01_HistoricalActor : RA30_given_by
    A17_SuccessionRequest |o..o| A16_LeadershipMandate : RA31_installs
    A17_SuccessionRequest |o..o{ S02_AuditEvent : RA36_records_eligibility
```

[Question references](../logical_modeling_prerequisites.md) · Q04 Q05 Q06 Q27 Q39 Q46
