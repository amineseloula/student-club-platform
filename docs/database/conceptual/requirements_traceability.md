# Requirements traceability and individual checks

The [approved crosswalk](../../requirements/traceability_matrix.md) supplies principal source keys, quality families, owners and explicit joint participation. The [functional catalogue](../../requirements/functional_requirements.md) defines the complete individual tests. The last column checks the business facts that support each case or identifies the responsible external, technical or process boundary. These are design checks only. No application test was executed.

| Class | Primary coverage |
| --- | --- |
| D | Direct entity coverage |
| A | Association coverage |
| V | Derived information coverage |
| L | Lifecycle coverage |
| B | Business rule coverage |
| X | External service responsibility |
| T | Technical implementation responsibility |
| N | No persistence required |

Each heading identifies the requirement owner. A link to another module consumes the published concept. Entity and association paths give the principal evidence, with [additional conditions](conceptual_constraints.md) and [dependency impacts](logical_modeling_prerequisites.md). A dash means no direct persistent concept or no explicit joint case in the approved matrix. Open includes remaining external, parameter and later dependencies of the governing rule family. See [joint walkthroughs](scenario_validation.md) for interactions beyond direct AT participation.

## A — Identity and governance

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-ID-001<br>AT-ID-001 | D | BR-ID-001<br>D002 D008 D011 D012 D022 D023 D024 | A01 A02 A03 A04 | RA01 RA02 RA03 | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | SC-A | Q01 Q02 Q08 Q10 | Compare equivalent fixture spellings across two rule editions. Reject conflicting periods, retain the submitted text and leave an ambiguous case for review. |
| FR-ID-002<br>AT-ID-002 | X | BR-ID-001<br>D002 D008 D011 D012 D022 D023 D024 | A01 A02 | RA01 | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | SC-A | Q01 Q02 Q08 Q10 | Provider verifies mailbox ownership. A02 reflects confirmed current status. Expired confirmation cannot confer access. |
| FR-ID-003<br>AT-ID-003 | L | BR-ID-001<br>D002 D008 D011 D012 D022 D023 D024 | A03 A04 A05 A06 A07 A21 S01 S05 | RA05 RA06 RA07 RA08 RA09 RA32 RA35 | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | SC-A | Q01 Q02 Q08 Q10 | Race two requests of one purpose. Accept one pending attempt. Withdraw and retry. Change or retire the program and confirm the old reviewed label and level survive. |
| FR-ID-004<br>AT-ID-004 | X | BR-ID-002<br>D002 D008 D012 D027 | A01 A02 S01 | RA01 RS01 | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | — | Q05 Q27 Q37 | Provider session and client cache isolation are external controls. Re-resolve current person. A change of user carries no prior rights or bookings. |
| FR-ID-005<br>AT-ID-005 | X | BR-ID-002<br>D002 D008 D012 D027 | A01 A02 | RA01 | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | — | Q05 Q27 Q37 | Neutral recovery and one-use challenges belong to Auth. A02 identifies the affected account. No recovery secret has a business occurrence. |
| FR-ID-006<br>AT-ID-006 | X | BR-ID-002<br>D002 D008 D012 D027 | A01 A13 A14 A15 | RA22 RA23 RA24 | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | — | Q05 Q27 Q37 | Effective grants determine mandatory assurance. Reject insufficient proof or stale challenges externally. Retain only the protected action outcome. |
| FR-ID-007<br>AT-ID-007 | D | BR-ID-003<br>D002 D008 D021 D034 D035 | A01 A02 A03 A04 S05 | RA01 RA02 RA03 RA10 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-019 | SC-G | Q31 Q33 Q47 | Owner may change authorized display fields on A01. Changing a number requires independent RA04 authorization and cannot follow from profile access. |
| FR-ID-008<br>AT-ID-008 | L | BR-ID-003<br>D002 D008 D021 D034 D035 | A01 A02 A16 E16 S01 S02 S03 S04 S06 S07 | RS01 RS03 RS06 RS07 RS08 RS09 RS10 RS11 RS12 RS13 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-019 | SC-I | Q31 Q33 Q47 | Apply different confirmed fixture rules to two classes. A hold delays only one. Verify actor separation and evidence after authorized detachment, with no access restored. |
| FR-ID-009<br>AT-ID-009 | A | BR-ID-004<br>D002 D003 D008 D011 D022 D024 D035 | A01 A03 A04 A05 S01 | RA02 RA03 RA04 RA09 | NFR-001 NFR-002 NFR-010 NFR-011 NFR-019 | SC-G | Q01 Q08 Q10 Q33 | Try a zero-prefixed equivalent in a legacy format. Deny concurrent use, retain original spellings and verify no transfer of history. |
| FR-GOV-001<br>AT-GOV-001 | L | BR-GOV-001<br>D002 D003 D011 D012 D023 D024 D025 | A03 A07 A08 A09 A10 A11 A21 | RA11 RA12 RA13 RA14 RA33 RA34 | NFR-001 NFR-010 NFR-011 NFR-019 | SC-A | Q02 Q07 Q08 Q10 | Race duplicate attempts. Withdraw, correct and resubmit with new terms. Inspect both versions and reject a duplicate approved term. |
| FR-GOV-002<br>AT-GOV-002 | A | BR-GOV-001<br>D002 D003 D011 D012 D023 D024 D025 | A05 A06 A07 A10 A11 A12 A21 E01 S01 | RA06 RA14 RA15 RA16 RA33 RA34 RE01 | NFR-001 NFR-010 NFR-011 NFR-019 | — | Q02 Q07 Q08 Q10 | Try a post-close decision for an on-time applicant in the same year. Verify pending rights are absent and no rights predate approval or year start. |
| FR-GOV-003<br>AT-GOV-003 | A | BR-GOV-001<br>D002 D003 D011 D012 D023 D024 D025 | A03 A08 A09 A10 A12 | RA11 RA17 RA18 RA19 | NFR-001 NFR-010 NFR-011 NFR-019 | SC-G | Q02 Q07 Q08 Q10 | Skip a year and approve late in the following year. Verify no gap privileges and activation from approval. |
| FR-GOV-004<br>AT-GOV-004 | D | BR-GOV-002<br>D003 D005 D013 D014 D016 D025 D026 D036 | A08 A19 A20 E02 S01 | RA20 RA21 RE03 | NFR-001 NFR-010 NFR-016 NFR-017 | — | Q07 Q41 Q43 Q46 | For each window accept the exact opening, reject at its closing under that window and check late criteria separately. |
| FR-GOV-005<br>AT-GOV-005 | V | BR-GOV-002<br>D003 D005 D013 D014 D016 D025 D026 D036 | A08 A09 A12 E01 E04 E06 E07 | RA17 RA18 RE01 RE08 RE16 | NFR-001 NFR-010 NFR-016 NFR-017 | SC-B | Q07 Q41 Q43 Q46 | Evaluate term and coverage independently. Directory projections require current authorization. Wrong year or event portions cannot settle annual dues. |
| FR-GOV-006<br>AT-GOV-006 | A | BR-GOV-003<br>D002 D003 D008 | A01 A13 A14 A15 S01 | RA22 RA23 RA24 RA25 | NFR-001 NFR-010 NFR-011 NFR-019 | — | Q06 Q27 | Two simultaneous roles can end separately. An expired or revoked grant gives no current authority even in an older session. |
| FR-GOV-007<br>AT-GOV-007 | D | BR-GOV-003<br>D002 D003 D008 | A01 A15 S01 S02 | RS01 RS02 RA25 | NFR-001 NFR-010 NFR-011 NFR-019 | — | Q06 Q27 | Historical actor and grant evidence support scoped filtering. Rejected audit access reveals no detail or counts. |
| FR-GOV-008<br>AT-GOV-008 | B | BR-GOV-004<br>D003 D008 D026 D027 | A01 A15 A16 A17 | RA22 RA26 RA31 | NFR-001 NFR-010 NFR-011 NFR-017 NFR-019 | — | Q04 Q05 Q27 Q46 | Lose eligibility mid-term and deny a privileged action. Let a term end without an installed successor. No auto-extension, board promotion or vacancy action is permitted. |
| FR-GOV-009<br>AT-GOV-009 | L | BR-GOV-004<br>D003 D008 D026 D027 | A09 A15 A16 A17 A18 S01 S02 | RA26 RA27 RA28 RA29 RA30 RA31 RA36 | NFR-001 NFR-010 NFR-011 NFR-017 NFR-019 | — | Q04 Q05 Q27 Q46 | Test lapse at each checkpoint, changed dates, expired offer, failed MFA and lost account access. None creates a substitute or a fabricated response. Unpaid dues alone leave standing intact. |

## B — Events and reservations

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-EVT-001<br>AT-EVT-001 | D | BR-EVT-001<br>D004 D007 D029 | B01 B02 B03 B04 B05 B06 B07 D07 | RB01 RB02 RB04 RB05 RB06 RB07 RB08 | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | — | Q43 | Copy offer descriptions and plans into a distinct draft. Carry no registration or attendance history. Validate mode, terms and cover. |
| FR-EVT-002<br>AT-EVT-002 | L | BR-EVT-001<br>D004 D007 D029 | B01 B03 B04 B06 S01 | RB02 RB04 RB06 RB09 | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | — | Q43 | Only an authorized release appears. A full event can remain public while unavailable. |
| FR-EVT-003<br>AT-EVT-003 | V | BR-EVT-002<br>D002 D003 D004 D005 D012 D016 D029 | A01 A03 A12 B08 E01 | RB10 RB14 RB15 RE01 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 | SC-A | Q43 | Evaluate the three modes with current A evidence and the relevant E result. A verified nonmember needs no annual term in the open mode. |
| FR-EVT-004<br>AT-EVT-004 | A | BR-EVT-002<br>D002 D003 D004 D005 D012 D016 D029 | A01 B01 B06 B08 B09 | RB10 RB11 RB12 RB16 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 | — | Q43 | One live seat per person and event. Last-place competition admits one. Unlimited omits the ceiling only. |
| FR-EVT-005<br>AT-EVT-005 | L | BR-EVT-003<br>D004 D017 D028 D029 | B08 B09 B10 | RB16 RB17 RB18 | NFR-004 NFR-007 NFR-011 NFR-017 | SC-D | Q18 Q43 | Tie arrivals, skip and requalify the first, then compare withdrawal and reentry. Check a capped interval and deny paid promotion at zero remaining time. |
| FR-EVT-006<br>AT-EVT-006 | L | BR-EVT-003<br>D004 D017 D028 D029 | B04 B08 B09 B11 E01 S01 | RB13 RB16 RB19 RB30 RE02 | NFR-004 NFR-007 NFR-011 NFR-017 | — | Q18 Q43 | Withdraw before cutoff on a mixed receipt. Exclude dues and waived amounts from the refund basis. Deny at equality. |
| FR-EVT-007<br>AT-EVT-007 | L | BR-EVT-004<br>D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | B06 B08 B09 E01 E04 E05 E06 E07 | RB12 RB16 RE02 RE08 RE12 RE16 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | SC-B SC-C SC-E | Q18 Q43 Q49 Q50 Q52 | Compare coverage one instant before, at and after the deadline. Only the first can confirm. A tie expires once, preserving received funds. |
| FR-EVT-008<br>AT-EVT-008 | L | BR-EVT-004<br>D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | B08 B09 B10 E01 E08 E09 | RB16 RB18 RE02 RE19 RE20 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | SC-D | Q18 Q43 Q49 Q50 Q52 | Race late verification with expiry. A replay adds no second review and an unverified receipt remains evidenced. |
| FR-EVT-009<br>AT-EVT-009 | L | BR-EVT-004<br>D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | B01 B04 B08 B09 C12 E01 E08 S01 | RB11 RB13 RB16 RB29 RB30 RC24 RE18 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | — | Q18 Q43 Q49 Q50 Q52 | Compare an authorized operator with an unauthorized publisher. No promotion occurs on closure. An unrelated receipt portion and noncash waiver stay outside the review. |
| FR-EVT-010<br>AT-EVT-010 | D | BR-EVT-005<br>D004 D008 D014 D015 D030 | A01 B08 B11 B12 | RB10 RB19 RB21 | NFR-001 NFR-010 NFR-011 NFR-018 NFR-019 | SC-C SC-E | Q20 Q21 Q49 | Only an entitled owner sees the one current credential. Distinct confirmations have distinct tickets. Cancellation withdraws validity. |
| FR-EVT-011<br>AT-EVT-011 | A | BR-EVT-005<br>D004 D008 D014 D015 D030 | B08 B11 B12 B13 S01 | RB20 RB21 RB22 RB23 | NFR-001 NFR-010 NFR-011 NFR-018 NFR-019 | — | Q20 Q21 Q49 | One original observation despite simultaneous scan and fallback. Restrict roster by event and authority. |
| FR-EVT-012<br>AT-EVT-012 | A | BR-EVT-006<br>D004 D030 | B01 B08 B12 B14 B16 | RB20 RB25 RB28 | NFR-001 NFR-002 NFR-010 NFR-011 NFR-018 | — | Q20 Q21 | Race two responses and accept one. Ordinary staff receive no author identity or link to an eligibility record. Check correlation risks including timestamps. Keep edits gated pending Q21. |
| FR-EVT-013<br>AT-EVT-013 | L | BR-EVT-006<br>D004 D030 | B06 B08 B12 B15 D07 | RB12 RB20 RB26 RB27 RB31 | NFR-001 NFR-002 NFR-010 NFR-011 NFR-018 | — | Q20 Q21 | Dispute attendance and block access. Confirm loss and revoke. After authorized revalidation issue a replacement and keep the prior history. No response is required. |

## C — Communication

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-COM-001<br>AT-COM-001 | L | BR-COM-001<br>D006 D008 D031 D032 | C01 C02 C03 C04 D07 S01 | RC01 RC02 RC04 RC07 RC08 | NFR-001 NFR-002 NFR-011 NFR-017 NFR-018 | — | — | Replace a scheduled edition and run obsolete work. It cannot release either draft or replacement. Recheck publisher and assets at the authorized release. |
| FR-COM-002<br>AT-COM-002 | A | BR-COM-001<br>D006 D008 D031 D032 | A01 A13 A15 B01 B08 C02 C04 C05 | RC05 RC06 RC09 RC10 RC11 RC12 RC13 | NFR-001 NFR-002 NFR-010 NFR-011 NFR-017 NFR-018 | — | — | Match one student by two roles and a confirmed event. Keep three grounds and one recipient. Exclude waiting, temporary and cancelled registrations. Reject a mixed public release with a restricted file. |
| FR-COM-003<br>AT-COM-003 | A | BR-COM-001<br>D006 D008 D031 D032 | A01 C02 C05 C06 D07 | RC07 RC09 RC10 RC14 RC15 | NFR-001 NFR-002 NFR-011 NFR-017 NFR-018 | — | — | Lose all grounds, regain one and read again. A later joiner with no original match remains denied. Check attachments and personal state. |
| FR-COM-004<br>AT-COM-004 | D | BR-COM-002<br>D006 D012 D013 D014 D015 D017 D028 D031 | A01 C07 C08 C09 | RC18 RC19 RC20 | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | — | Q18 Q23 Q24 Q47 Q49 | Only optional routes can be disabled. Essential account and registration communications remain eligible. |
| FR-COM-005<br>AT-COM-005 | D | BR-COM-002<br>D006 D012 D013 D014 D015 D017 D028 D031 | A01 C07 C10 | RC17 RC21 | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | — | Q18 Q23 Q24 Q47 Q49 | Reading and unread counts belong to the recipient. Delivery success does not imply reading. Repetition cannot increase counts. |
| FR-COM-006<br>AT-COM-006 | L | BR-COM-002<br>D006 D012 D013 D014 D015 D017 D028 D031 | A06 A11 B08 B09 B10 C07 C10 E05 E07 E08 | RC21 RC27 RC28 RC29 RC30 RC31 RC32 RC33 RC34 | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | SC-A SC-B SC-C SC-D SC-E | Q18 Q23 Q24 Q47 Q49 | Committed events yield individual notices with logical channels. Preserve uncertainty without duplicating authority or in-app items. External email may repeat. |
| FR-COM-007<br>AT-COM-007 | V | BR-COM-002<br>D006 D012 D013 D014 D015 D017 D028 D031 | B04 B08 C07 C11 C12 | RC22 RC23 RC24 RC25 | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | — | Q18 Q23 Q24 Q47 Q49 | Compute the two default offsets, replace obsolete times on schedule change and suppress cancelled or ineligible sends. |
| FR-COM-008<br>AT-COM-008 | D | BR-COM-003<br>D006 D008 D033 D034 | C13 C14 S01 | RC35 RC36 | NFR-001 NFR-002 NFR-004 NFR-019 | — | Q24 Q31 Q44 | Public opening item creates a single conversation, anonymous intake grants no listing rights. Failed intake cannot imply success. |
| FR-COM-009<br>AT-COM-009 | L | BR-COM-003<br>D006 D008 D033 D034 | A01 C13 C14 C15 C16 S01 | RC35 RC36 RC37 RC38 RC39 RC40 RC41 | NFR-001 NFR-002 NFR-004 NFR-010 NFR-011 NFR-019 | — | Q24 Q31 Q44 | Two staff members see independent progress. Reject a pointer into another thread. Keep two same-subject visitors separate, retain failures and send conflicting references to review. |

## D — CMS and media

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-CMS-001<br>AT-CMS-001 | D | BR-CMS-001<br>D007 D032 | D01 D02 D03 D04 D05 | RD01 RD03 RD04 RD11 | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | — | — | Structured sections and featured articles can vary by language. Suppress a related draft, reject unsafe wording. |
| FR-CMS-002<br>AT-CMS-002 | L | BR-CMS-001<br>D007 D032 | D01 D02 D03 D04 D05 S01 | RD03 RD04 RD05 RD06 RD08 RD09 RD10 | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | — | — | Change one language without disturbing the others. Retry superseded work, reject stale approval and restore a prior wording with fresh provenance. |
| FR-CMS-003<br>AT-CMS-003 | V | BR-CMS-001<br>D007 D032 | D01 D02 D04 D05 S05 | RD01 RD02 RD05 RD09 | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | — | — | Request missing English with French and Arabic released. French wins. Remove French and check Arabic RTL. No draft appears. |
| FR-CMS-004<br>AT-CMS-004 | V | BR-CMS-002<br>D003 D007 D021 D035 | A01 A13 A15 A16 | RA22 RA23 RA26 | NFR-002 NFR-010 NFR-017 | — | Q33 Q40 | At the effective boundary derive the current holder only from approved grant and mandate history and authorized public fields. |
| FR-CMS-005<br>AT-CMS-005 | A | BR-CMS-002<br>D003 D007 D021 D035 | D01 D13 D14 E12 | RD17 RD18 RD19 | NFR-002 NFR-010 NFR-017 | — | Q33 Q40 | A sponsor link may be absent. Acknowledgment of existing finance creates no movement and discloses no private terms. |
| FR-CMS-006<br>AT-CMS-006 | A | BR-CMS-003<br>D007 D008 D020 D021 D032 D034 D035 | D05 D06 D07 E14 | RD14 RD15 RD16 RE33 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | SC-H | Q28 Q29 Q31 Q33 Q47 | Clear an asset version once and authorize each distinct use. Retiring one reference need not break others. A proof cannot become public through reuse. |
| FR-CMS-007<br>AT-CMS-007 | A | BR-CMS-003<br>D007 D008 D020 D021 D032 D034 D035 | B01 D01 D05 D06 D07 | RD08 RD12 RD13 RD14 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | — | Q28 Q29 Q31 Q33 Q47 | A confirmed participant without album rights is denied. Grant rights and withdraw one depicted subject’s consent. The affected use is restricted. |
| FR-CMS-008<br>AT-CMS-008 | L | BR-CMS-003<br>D007 D008 D020 D021 D032 D034 D035 | D05 D07 D08 D09 D10 D11 D12 | RD22 RD23 RD24 RD25 RD26 RD27 RD29 RD30 RD31 RD32 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | SC-H | Q28 Q29 Q31 Q33 Q47 | Review every affected use after individual withdrawal. Other grants survive. Prior caches are residual exposure. |
| FR-CMS-009<br>AT-CMS-009 | L | BR-CMS-003<br>D007 D008 D020 D021 D032 D034 D035 | D05 D06 D07 D12 S03 S04 | RD14 RD15 RD16 RD30 RD34 RS05 RS06 | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | SC-H SC-I | Q28 Q29 Q31 Q33 Q47 | Preserve held or referenced evidence. Repeating cleanup cannot purge the same version twice. Deny newly withdrawn access. |

## E — Finance and accounting

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-FIN-001<br>AT-FIN-001 | D | BR-FIN-001<br>D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | A08 A12 E01 E02 | RE01 RE03 RE04 RA18 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | — | Q41 Q49 Q50 Q52 | Each approved year preserves its own original assessment and rate. A later fee does not change earlier dues. |
| FR-FIN-002<br>AT-FIN-002 | A | BR-FIN-001<br>D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | B08 B09 E01 E04 | RE02 RB16 RE08 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | — | Q41 Q49 Q50 Q52 | One quoted debt per payable registration survives installment and confirmation retries. No second debt from confirmation. |
| FR-FIN-003<br>AT-FIN-003 | V | BR-FIN-001<br>D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | A12 B08 E01 E04 E05 E06 E07 | RE01 RE02 RE08 RE12 RE16 | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | SC-B SC-C | Q41 Q49 Q50 Q52 | Only effective verified portions and independently approved relief count. Keep operational criteria separate from staff-only payment evidence. |
| FR-FIN-004<br>AT-FIN-004 | D | BR-FIN-002<br>D005 D008 D014 D019 D036 D037 | A01 E03 E04 E28 S01 | RE05 RE06 RE07 RE64 | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | SC-B | Q41 Q49 Q50 | Retain an unsolicited 100 DZD with zero allocations. It produces no coverage or refund authorization. Reject 1.001 DZD input. |
| FR-FIN-005<br>AT-FIN-005 | A | BR-FIN-002<br>D005 D008 D014 D019 D036 D037 | D07 E03 E12 E13 E14 S01 | RE29 RE30 RE31 RE32 RE33 | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | — | Q41 Q49 Q50 | Require cleared supporting evidence for expenses and configured income. File and submission rights are independently necessary. |
| FR-FIN-006<br>AT-FIN-006 | L | BR-FIN-002<br>D005 D008 D014 D019 D036 D037 | E03 E04 E05 S01 | RE11 RE12 RE13 | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | SC-B SC-C SC-E | Q41 Q49 Q50 | Verify applicable portions with the receipt once for coverage. Preserve a failed review. No resulting posted movement without separate approval. |
| FR-FIN-007<br>AT-FIN-007 | L | BR-FIN-003<br>D005 D008 D014 D019 D036 D037 | E12 E15 E16 S01 | RE29 RE35 RE36 RE37 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | SC-E | Q16 Q41 Q49 Q50 | Reject self-approval despite multiple grants. Refusal after verification raises a discrepancy and preserves attendance, confirmation and evidence. |
| FR-FIN-008<br>AT-FIN-008 | D | BR-FIN-003<br>D005 D008 D014 D019 D036 D037 | E03 E12 E15 E16 | RE27 RE35 RE37 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | SC-B SC-E | Q16 Q41 Q49 Q50 | One approved income effect at most for each receipt. Count the posted amount once regardless of allocation count. |
| FR-FIN-009<br>AT-FIN-009 | L | BR-FIN-003<br>D005 D008 D014 D019 D036 D037 | E12 E16 E17 S01 | RE38 RE39 RE40 RE41 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | — | Q16 Q41 Q49 Q50 | Correct a prior month in the next one. The old statement is unchanged and only the new period includes the correction. |
| FR-FIN-010<br>AT-FIN-010 | L | BR-FIN-004<br>D003 D004 D005 D008 D013 D015 D016 D017 D019 D028 D037 D039 | E01 E06 E07 S01 | RE14 RE15 RE16 RE17 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | SC-C | Q16 Q18 Q50 Q52 | Only independent approval changes coverage. Partial or full relief creates no receipt or income. Retain all prior refusals. |
| FR-FIN-011<br>AT-FIN-011 | L | BR-FIN-004<br>D003 D004 D005 D008 D013 D015 D016 D017 D019 D028 D037 D039 | E04 E08 E09 E10 E11 E12 S01 S02 | RE20 RE21 RE22 RE23 RE24 RE25 RE26 RE28 RE69 RE70 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | SC-D | Q16 Q18 Q50 Q52 | Approve 600 of 800, execute 400 then 200 and reject an additional 1. Permit a later decision only within remaining funds. Deny self-approval, use of another review’s shares, repeat posting and execution by the authorizer. |
| FR-FIN-012<br>AT-FIN-012 | A | BR-FIN-005<br>D005 D008 D018 D036 D038 | B01 E13 E18 E19 E20 E21 | RE42 RE43 RE44 RE45 RE50 RE51 RE52 | NFR-001 NFR-010 NFR-011 NFR-016 NFR-019 | SC-F | Q16 Q41 | Give Trip an additional Equipment allocation and preserve both parents independently through a revision. |
| FR-FIN-013<br>AT-FIN-013 | B | BR-FIN-005<br>D005 D008 D018 D036 D038 | E12 E19 E20 E21 E22 E23 E24 E25 S01 | RE46 RE47 RE48 RE49 RE54 RE55 RE56 RE57 RE58 RE68 | NFR-001 NFR-010 NFR-011 NFR-016 NFR-019 | SC-F | Q16 Q41 | Split 12,000 into 9,000 and 3,000 under two valid parents. Consume 12,000 annually once. Reject wrong parent or unbalanced shares. Require authority for each breach and invalidate stale exceptions after changes. |
| FR-FIN-014<br>AT-FIN-014 | V | BR-FIN-006<br>D005 D007 D008 D013 D014 D018 D019 D036 D038 | E12 E15 E16 E23 E26 | RE35 RE37 RE46 RE59 | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | SC-F | Q40 Q41 Q49 | A posting exactly at the next local month start belongs only to the new month, even with a prior economic date. |
| FR-FIN-015<br>AT-FIN-015 | D | BR-FIN-006<br>D005 D007 D008 D013 D014 D018 D019 D036 D038 | D07 E16 E26 E27 S01 | RE59 RE60 RE61 RE62 | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | — | Q40 Q41 Q49 | PDF and Excel of the same statement have the same financial scope. Protect output, neutralize active text and recheck authority. |
| FR-FIN-016<br>AT-FIN-016 | V | BR-FIN-006<br>D005 D007 D008 D013 D014 D018 D019 D036 D038 | D05 E16 E26 | RE59 RE63 | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | — | Q40 Q41 Q49 | Conditional only. No public statement until approved. Authorized aggregates have no private drilldown. |
| FR-FIN-017<br>AT-FIN-017 | A | BR-FIN-007<br>D005 D008 D019 D036 D037 D039 | A01 E01 E03 E04 E28 S01 | RE05 RE07 RE08 RE09 RE10 RE64 RE65 RE66 RE67 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | SC-B | Q41 Q50 Q52 | Leave 100 residual from 3,100 allocated 1,000 and 2,000. Reject excess credit, cycles and reuse of returned funds. Replace a portion only with evidence. An allocation dispute alone cannot erase attendance or cancel confirmation. |
| FR-FIN-018<br>AT-FIN-018 | L | BR-FIN-008<br>D004 D005 D008 D017 D019 D028 D029 D037 D039 | B09 E01 E04 E08 E09 E10 S02 | RE18 RE19 RE20 RE21 RE69 RE70 | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | SC-D | Q18 Q50 Q52 | Reconcile an unverified portion, repeat its evidence and check a single case. Pause with a review date, then escalate an overdue step. Neither payout, forfeiture nor revival occurs automatically. |

## S — Shared concepts

| FR and AT | Class | Rule and decisions | Entity path | Association path | NFR | Joint | Open | Conceptual acceptance check |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FR-SHR-001<br>AT-SHR-001 | N | BR-SHR-001<br>D001 D007 D009 D010 | — | — | NFR-006 NFR-008 NFR-009 NFR-014 NFR-020 | — | Q38 Q39 Q48 | Compare preserved client routes and designs through reviewed parity artifacts. No club record is needed to prove this project gate. |
| FR-SHR-002<br>AT-SHR-002 | T | BR-SHR-001<br>D001 D007 D009 D010 | A01 D02 S05 | RA10 RD02 | NFR-006 NFR-008 NFR-009 NFR-014 NFR-020 | — | Q38 Q39 Q48 | Client navigation, direction, deep links and cache clearing are client responsibilities. Use the permitted language choice without conferring protected access. |
| FR-SHR-003<br>AT-SHR-003 | T | BR-SHR-002<br>D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | — | — | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | — | Q01 Q26 Q27 Q33 Q36 Q37 Q39 Q46 | Bound requests and correlate failures without embedding transport counters or headers as club facts. |
| FR-SHR-004<br>AT-SHR-004 | B | BR-SHR-002<br>D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | A01 A02 A03 A04 A13 A14 A15 S01 | RA01 RA03 RA22 RA24 RS01 | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | SC-G SC-I | Q01 Q26 Q27 Q33 Q36 Q37 Q39 Q46 | Evaluate the current subject, authority, ownership and assurance. Reassignment or pooled context cannot inherit another identity’s access. |
| FR-SHR-005<br>AT-SHR-005 | T | BR-SHR-002<br>D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | — | — | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | — | Q01 Q26 Q27 Q33 Q36 Q37 Q39 Q46 | Typed errors, filtering, order, cursor behavior and validation apply across owners. Fixed data yields repeatable scoped pages without a pagination entity. |
| FR-SHR-006<br>AT-SHR-006 | T | BR-SHR-003<br>D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | E03 E04 E15 E16 | RE07 RE37 | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | — | Q05 Q23 Q24 Q25 Q31 Q33 Q41 Q47 Q49 | Repeated intent cannot repeat effects. Reject changed input, invalid money and ambiguous time. Technical replay and conversion controls remain outside the business model. |
| FR-SHR-007<br>AT-SHR-007 | D | BR-SHR-003<br>D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | A01 A16 E16 S01 S02 S04 | RS01 RS02 RS08 RS09 RS10 | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | SC-G SC-I | Q05 Q23 Q24 Q25 Q31 Q33 Q41 Q47 Q49 | Preserve justified actor and outcome evidence. Required attribution cannot be missing after success. Denials remain reviewable without changing business state. |
| FR-SHR-008<br>AT-SHR-008 | T | BR-SHR-003<br>D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | B09 C07 C10 C12 E08 | RC21 RC25 RE19 | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | SC-D | Q05 Q23 Q24 Q25 Q31 Q33 Q41 Q47 Q49 | Recovery after interruption must preserve one effect, a visible uncertain external outcome and no obsolete dispatch. Leases belong to infrastructure. |
| FR-SHR-009<br>AT-SHR-009 | T | BR-SHR-004<br>D007 D008 D009 D010 D020 D021 D034 D035 | D07 D12 E14 S01 | RD16 RD20 RD30 RE33 | NFR-001 NFR-002 NFR-005 NFR-013 NFR-014 NFR-015 NFR-018 | SC-H | Q28 Q29 Q31 Q33 Q34 Q35 Q36 Q37 Q47 | Only permitted cleared assets may be served. Unsafe, mismatched, oversized and uncertain inputs remain inaccessible. |
| FR-SHR-010<br>AT-SHR-010 | T | BR-SHR-004<br>D007 D008 D009 D010 D020 D021 D034 D035 | A16 E16 S01 S02 S03 S04 S06 S07 | RS06 RS08 RS09 RS10 RS11 RS12 RS13 | NFR-001 NFR-002 NFR-005 NFR-013 NFR-014 NFR-015 NFR-018 | SC-I | Q28 Q29 Q31 Q33 Q34 Q35 Q36 Q37 Q47 | Restore a backup predating a deletion and withdrawal. No revoked login, withdrawn derivative or disposed message becomes accessible. |

## Quality responsibility

| Quality | Area | Lead | Source | Conceptual relevance or external boundary |
| --- | --- | --- | --- | --- |
| NFR-001 | Security | A Shared | D002 D008 D011 D012 D021 D026 D027 D031 D033 D035 | Policy · A02 A15 A16 S01 and current resource authority |
| NFR-002 | Privacy | All | D008 D020 D021 D030 D031 D033 D034 D035 | Policy · B14 B16 C15 D08 D10 S03 S04 S06 S07 and authorized projections |
| NFR-003 | Performance | Shared B C E | D009 | Technical · measured load and bounded queries |
| NFR-004 | Reliability | Shared B C E | D004 D005 D006 D014 D015 D017 D019 | Hybrid · one occurrence per effect plus retry safety |
| NFR-005 | Availability | Shared | D006 D008 | Technical · service availability and failure isolation |
| NFR-006 | Maintainability | All | D009 D010 | Process · one owner per definition and reviewed change |
| NFR-007 | Scalability | Shared | D004 D006 D009 | Technical · concurrency and service scale |
| NFR-008 | Accessibility | All | D001 D007 | Client · accessible interactions and presentation |
| NFR-009 | Internationalization | D Shared | D007 D009 D032 | Hybrid · S05 and localized versions with correct direction |
| NFR-010 | Integrity | A B C D E | D003 D004 D007 D011 D012 D014 D017 D019 D021 D022 D023 D024 D025 D026 D030 D032 D033 D037 D038 D039 | Domain · assignment history, terms and source exclusivity |
| NFR-011 | Concurrency | A B C D E | D003 D004 D005 D006 D011 D013 D014 D015 D017 D018 D019 D024 D026 D029 D030 D031 D037 D038 D039 | Domain and technical · seats, coverage, reviews and grants must agree |
| NFR-012 | Observability | Shared | D006 D008 | Hybrid · S02 for business evidence, monitoring elsewhere |
| NFR-013 | Backup and recovery | Shared D E | D008 D034 D035 | Technical · restoration reconciles S04, D07 and E16 |
| NFR-014 | Testability | All | D008 D010 | Process · deterministic policy and integration fixtures |
| NFR-015 | Deployment isolation | Shared | D008 | Technical · isolated trust and data boundaries |
| NFR-016 | Money | E | D005 D013 D014 D016 D017 D018 D019 D028 D036 D037 D038 D039 | Domain · exact amounts across E01 through E27 |
| NFR-017 | Time | Shared | D009 D025 D028 D029 D036 | Hybrid · schedule instants, civil periods and effective time |
| NFR-018 | Private files | D Shared | D007 D008 D020 D021 D030 D031 D032 D034 | Hybrid · D07 and authorized classified delivery |
| NFR-019 | Audit durability | A E Shared | D003 D005 D008 D011 D013 D014 D017 D019 D020 D021 D024 D026 D027 D033 D034 D035 D037 D039 | Domain · S01 S02 and attributable history |
| NFR-020 | Parity | All | D001 D010 | Process · parity inventory and reviewed deltas |

## Decision and rule completeness

| Decision | Traced rule families | Principal interpretation |
| --- | --- | --- |
| D001 | BR-SHR-001 | Consolidation |
| D002 | BR-ID-001 BR-ID-002 BR-ID-003 BR-ID-004 BR-GOV-001 BR-GOV-003 BR-EVT-002 BR-SHR-002 | Student and permissions |
| D003 | BR-ID-004 BR-GOV-001 BR-GOV-002 BR-GOV-003 BR-GOV-004 BR-EVT-002 BR-CMS-002 BR-FIN-001 BR-FIN-004 BR-SHR-003 | Annual governance |
| D004 | BR-EVT-001 BR-EVT-002 BR-EVT-003 BR-EVT-004 BR-EVT-005 BR-EVT-006 BR-FIN-001 BR-FIN-004 BR-FIN-008 BR-SHR-003 | Events |
| D005 | BR-GOV-002 BR-EVT-002 BR-EVT-004 BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-004 BR-FIN-005 BR-FIN-006 BR-FIN-007 BR-FIN-008 BR-SHR-003 | Finance |
| D006 | BR-COM-001 BR-COM-002 BR-COM-003 BR-SHR-003 | Communications |
| D007 | BR-EVT-001 BR-CMS-001 BR-CMS-002 BR-CMS-003 BR-FIN-006 BR-SHR-001 BR-SHR-003 BR-SHR-004 | CMS and media |
| D008 | BR-ID-001 BR-ID-002 BR-ID-003 BR-ID-004 BR-GOV-003 BR-GOV-004 BR-EVT-005 BR-COM-001 BR-COM-003 BR-CMS-003 BR-FIN-002 BR-FIN-003 BR-FIN-004 BR-FIN-005 BR-FIN-006 BR-FIN-007 BR-FIN-008 BR-SHR-002 BR-SHR-003 BR-SHR-004 | Security and privacy |
| D009 | BR-SHR-001 BR-SHR-002 BR-SHR-003 BR-SHR-004 | Shared constraints |
| D010 | BR-SHR-001 BR-SHR-004 | Delivery and exclusions |
| D011 | BR-ID-001 BR-ID-004 BR-GOV-001 BR-SHR-002 BR-SHR-003 | Academic identifier history |
| D012 | BR-ID-001 BR-ID-002 BR-GOV-001 BR-EVT-002 BR-COM-002 BR-SHR-002 | Independent student verification |
| D013 | BR-GOV-002 BR-EVT-004 BR-COM-002 BR-FIN-001 BR-FIN-004 BR-FIN-006 BR-SHR-003 | Fee waivers |
| D014 | BR-GOV-002 BR-EVT-004 BR-EVT-005 BR-COM-002 BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-006 BR-SHR-003 | Verification and financial posting |
| D015 | BR-EVT-004 BR-EVT-005 BR-COM-002 BR-FIN-001 BR-FIN-004 BR-SHR-003 | Paid event confirmation |
| D016 | BR-GOV-002 BR-EVT-002 BR-FIN-001 BR-FIN-004 BR-SHR-002 | Annual dues |
| D017 | BR-EVT-003 BR-EVT-004 BR-COM-002 BR-FIN-001 BR-FIN-004 BR-FIN-008 BR-SHR-003 | Expiry and refund review |
| D018 | BR-FIN-005 BR-FIN-006 | Nested budgets |
| D019 | BR-EVT-004 BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-004 BR-FIN-006 BR-FIN-007 BR-FIN-008 BR-SHR-003 | Same-student allocations |
| D020 | BR-CMS-003 BR-SHR-003 BR-SHR-004 | Individual photo consent |
| D021 | BR-ID-003 BR-CMS-002 BR-CMS-003 BR-SHR-002 BR-SHR-003 BR-SHR-004 | Account deletion and continuity |
| D022 | BR-ID-001 BR-ID-004 BR-SHR-002 | Student identifier format and normalization |
| D023 | BR-ID-001 BR-GOV-001 | Academic programs and study years |
| D024 | BR-ID-001 BR-ID-004 BR-GOV-001 | Verification, terms and repeat attempts |
| D025 | BR-GOV-001 BR-GOV-002 | Membership renewal and gaps |
| D026 | BR-GOV-002 BR-GOV-004 BR-SHR-002 | Presidential eligibility and mandate boundaries |
| D027 | BR-ID-002 BR-GOV-004 BR-SHR-003 | Failed succession and vacancy |
| D028 | BR-EVT-003 BR-EVT-004 BR-COM-002 BR-FIN-004 BR-FIN-008 | Cancellation and refunds |
| D029 | BR-EVT-001 BR-EVT-002 BR-EVT-003 BR-EVT-004 BR-FIN-001 BR-FIN-008 | Waiting-list order and payment deadlines |
| D030 | BR-EVT-005 BR-EVT-006 | Certificates and feedback |
| D031 | BR-COM-001 BR-COM-002 | Announcement audiences |
| D032 | BR-COM-001 BR-CMS-001 BR-CMS-003 | Translations, revisions and album access |
| D033 | BR-COM-003 | Staff inbox and correspondence |
| D034 | BR-ID-003 BR-COM-003 BR-CMS-003 BR-SHR-003 BR-SHR-004 | Data retention |
| D035 | BR-ID-003 BR-ID-004 BR-CMS-002 BR-CMS-003 BR-SHR-002 BR-SHR-003 BR-SHR-004 | Account deletion and historical attribution |
| D036 | BR-GOV-002 BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-005 BR-FIN-006 BR-FIN-007 BR-SHR-003 | Monetary precision, reporting and commitments |
| D037 | BR-EVT-004 BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-004 BR-FIN-007 BR-FIN-008 | Unallocated funds, overpayments and corrections |
| D038 | BR-FIN-005 BR-FIN-006 | Budget categories and expense distribution |
| D039 | BR-EVT-004 BR-FIN-001 BR-FIN-004 BR-FIN-007 BR-FIN-008 | Refund review, authorization and execution |

The original D005 sequencing note is historical. D014–D016 control the operational and accounting milestones. D001, D009 and D010 also constrain delivery and administration without requiring club records for software tasks.
