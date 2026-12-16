# Requirements traceability matrix

Read across from [validated source](../decisions/decision_register.md) to [functional behavior and acceptance](functional_requirements.md), [quality checks](non_functional_requirements.md), principal [business rule](business_rules.md), related [audit finding](../../reports/001_frontend_audit_and_backend_requirements.md) and proposed delivery. Each row has one lead. A through E are [business modules](../architecture/module_boundaries.md). Shared means the foundation team. Additional consumers and blocking questions appear in the rule register. D009 and D010 are indexes into the Task 002 instructions. D011–D021 record the owner’s Task 002B decisions. D022–D039 refine those families. The [question register](../decisions/open_questions.md) distinguishes remaining evidence from approved rules.

Task numbers follow the [roadmap](../architecture/development_roadmap.md). Business work starts in 013 or later after Tasks 003–012. Shared work has explicit foundation tasks, is tested in 011 and is adopted across modules from 013. Tests are planned. Every protected operation also inherits FR-SHR-003 through FR-SHR-009 where applicable and NFR-001, NFR-002, NFR-014 and NFR-019. A dash in the evidence column indicates no direct audit claim. The linked NFRs apply to each row's rule family.

## A — Identity

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D002 D008 D011 D012 D022 D023 D024 | [FR-ID-001](functional_requirements.md#fr-id-001-institutional-signup) Institutional signup | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | BR-ID-001 | REQ-004 REQ-006 | A | 013+ | AT-ID-001 |
| D002 D008 D011 D012 D022 D023 D024 | [FR-ID-002](functional_requirements.md#fr-id-002-verify-mailbox) Verify mailbox | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | BR-ID-001 | REQ-004 | A | 013+ | AT-ID-002 |
| D002 D008 D011 D012 D022 D023 D024 | [FR-ID-003](functional_requirements.md#fr-id-003-student-attestation) Student attestation | NFR-001 NFR-002 NFR-010 NFR-014 NFR-019 | BR-ID-001 | REQ-004 REQ-009 | A | 013+ | AT-ID-003 |
| D002 D008 D012 D027 | [FR-ID-004](functional_requirements.md#fr-id-004-session-lifecycle) Session lifecycle | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | BR-ID-002 | REQ-001 REQ-089 REQ-036 | A | 013+ | AT-ID-004 |
| D002 D008 D012 D027 | [FR-ID-005](functional_requirements.md#fr-id-005-recover-password) Recover password | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | BR-ID-002 | REQ-002 REQ-003 | A | 013+ | AT-ID-005 |
| D002 D008 D012 D027 | [FR-ID-006](functional_requirements.md#fr-id-006-assurance-and-step-up) Assurance and step-up | NFR-001 NFR-005 NFR-014 NFR-015 NFR-019 | BR-ID-002 | REQ-001 | A | 013+ | AT-ID-006 |
| D002 D008 D021 D034 D035 | [FR-ID-007](functional_requirements.md#fr-id-007-personal-profile) Personal profile | NFR-001 NFR-002 NFR-010 NFR-013 NFR-019 | BR-ID-003 | REQ-016 REQ-019 | A | 013+ | AT-ID-007 |
| D002 D008 D021 D034 D035 | [FR-ID-008](functional_requirements.md#fr-id-008-deletion-request) Deletion request | NFR-001 NFR-002 NFR-010 NFR-013 NFR-019 | BR-ID-003 | REQ-023 REQ-092 | A | 013+ | AT-ID-008 |
| D002 D003 D008 D011 D022 D024 D035 | [FR-ID-009](functional_requirements.md#fr-id-009-academic-identifier-changes) Academic identifier changes | NFR-001 NFR-002 NFR-010 NFR-011 NFR-019 | BR-ID-004 | — | A | 013+ | AT-ID-009 |

## A — Governance and annual membership

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D002 D003 D011 D012 D023 D024 D025 | [FR-GOV-001](functional_requirements.md#fr-gov-001-admission-and-reapplication) Admission and reapplication | NFR-001 NFR-010 NFR-011 NFR-019 | BR-GOV-001 | REQ-004 REQ-005 REQ-007 REQ-008 | A | 013+ | AT-GOV-001 |
| D002 D003 D011 D012 D023 D024 D025 | [FR-GOV-002](functional_requirements.md#fr-gov-002-review-requests) Review requests | NFR-001 NFR-010 NFR-011 NFR-019 | BR-GOV-001 | REQ-009 REQ-010 REQ-011 | A | 013+ | AT-GOV-002 |
| D002 D003 D011 D012 D023 D024 D025 | [FR-GOV-003](functional_requirements.md#fr-gov-003-renew-and-retain-number) Renew and retain number | NFR-001 NFR-010 NFR-011 NFR-019 | BR-GOV-001 | REQ-012 | A | 013+ | AT-GOV-003 |
| D003 D005 D013 D014 D016 D025 D026 D036 | [FR-GOV-004](functional_requirements.md#fr-gov-004-club-calendar-and-settings) Club calendar and settings | NFR-001 NFR-010 NFR-016 NFR-017 | BR-GOV-002 | REQ-066 REQ-067 REQ-088 | A | 013+ | AT-GOV-004 |
| D003 D005 D013 D014 D016 D025 D026 D036 | [FR-GOV-005](functional_requirements.md#fr-gov-005-membership-standing-and-directory) Membership standing and directory | NFR-001 NFR-010 NFR-016 NFR-017 | BR-GOV-002 | REQ-012 REQ-013 REQ-015 REQ-080 | A | 013+ | AT-GOV-005 |
| D002 D003 D008 | [FR-GOV-006](functional_requirements.md#fr-gov-006-manage-dated-grants) Manage dated grants | NFR-001 NFR-010 NFR-011 NFR-019 | BR-GOV-003 | REQ-014 REQ-015 | A | 013+ | AT-GOV-006 |
| D002 D003 D008 | [FR-GOV-007](functional_requirements.md#fr-gov-007-governance-history) Governance history | NFR-001 NFR-010 NFR-011 NFR-019 | BR-GOV-003 | REQ-084 REQ-085 | A | 013+ | AT-GOV-007 |
| D003 D008 D026 D027 | [FR-GOV-008](functional_requirements.md#fr-gov-008-mandate-administration) Mandate administration | NFR-001 NFR-010 NFR-011 NFR-017 NFR-019 | BR-GOV-004 | REQ-012 REQ-022 | A | 013+ | AT-GOV-008 |
| D003 D008 D026 D027 | [FR-GOV-009](functional_requirements.md#fr-gov-009-controlled-succession) Controlled succession | NFR-001 NFR-010 NFR-011 NFR-017 NFR-019 | BR-GOV-004 | — | A | 013+ | AT-GOV-009 |

## B — Events and reservations

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D004 D007 D029 | [FR-EVT-001](functional_requirements.md#fr-evt-001-event-authoring) Event authoring | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | BR-EVT-001 | REQ-030 REQ-031 REQ-032 REQ-033 REQ-068 | B | 013+ | AT-EVT-001 |
| D004 D007 D029 | [FR-EVT-002](functional_requirements.md#fr-evt-002-publish-and-discover) Publish and discover | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | BR-EVT-001 | REQ-028 REQ-029 REQ-031 | B | 013+ | AT-EVT-002 |
| D002 D003 D004 D005 D012 D016 D029 | [FR-EVT-003](functional_requirements.md#fr-evt-003-evaluate-eligibility) Evaluate eligibility | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 | BR-EVT-002 | REQ-035 REQ-036 REQ-080 | B | 013+ | AT-EVT-003 |
| D002 D003 D004 D005 D012 D016 D029 | [FR-EVT-004](functional_requirements.md#fr-evt-004-allocate-individual-seat) Allocate individual seat | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 | BR-EVT-002 | REQ-035 REQ-039 REQ-040 | B | 013+ | AT-EVT-004 |
| D004 D017 D028 D029 | [FR-EVT-005](functional_requirements.md#fr-evt-005-eligible-waiting-list) Eligible waiting list | NFR-004 NFR-007 NFR-011 NFR-017 | BR-EVT-003 | REQ-037 REQ-038 | B | 013+ | AT-EVT-005 |
| D004 D017 D028 D029 | [FR-EVT-006](functional_requirements.md#fr-evt-006-cancel-own-registration) Cancel own registration | NFR-004 NFR-007 NFR-011 NFR-017 | BR-EVT-003 | REQ-035 REQ-039 | B | 013+ | AT-EVT-006 |
| D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | [FR-EVT-007](functional_requirements.md#fr-evt-007-paid-hold-and-confirmation) Paid hold and confirmation | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | BR-EVT-004 | REQ-039 REQ-040 | B | 013+ | AT-EVT-007 |
| D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | [FR-EVT-008](functional_requirements.md#fr-evt-008-expire-unsatisfied-hold) Expire unsatisfied hold | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | BR-EVT-004 | — | B | 013+ | AT-EVT-008 |
| D004 D005 D013 D014 D015 D017 D019 D028 D029 D037 D039 | [FR-EVT-009](functional_requirements.md#fr-evt-009-event-cancellation-and-changes) Event cancellation and changes | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | BR-EVT-004 | REQ-034 | B | 013+ | AT-EVT-009 |
| D004 D008 D014 D015 D030 | [FR-EVT-010](functional_requirements.md#fr-evt-010-own-bookings-and-ticket) Own bookings and ticket | NFR-001 NFR-010 NFR-011 NFR-018 NFR-019 | BR-EVT-005 | REQ-039 REQ-040 REQ-041 | B | 013+ | AT-EVT-010 |
| D004 D008 D014 D015 D030 | [FR-EVT-011](functional_requirements.md#fr-evt-011-roster-and-attendance) Roster and attendance | NFR-001 NFR-010 NFR-011 NFR-018 NFR-019 | BR-EVT-005 | REQ-037 REQ-038 REQ-042 REQ-043 | B | 013+ | AT-EVT-011 |
| D004 D030 | [FR-EVT-012](functional_requirements.md#fr-evt-012-optional-feedback) Optional feedback | NFR-001 NFR-002 NFR-010 NFR-011 NFR-018 | BR-EVT-006 | REQ-044 | B | 013+ | AT-EVT-012 |
| D004 D030 | [FR-EVT-013](functional_requirements.md#fr-evt-013-certificate) Certificate | NFR-001 NFR-002 NFR-010 NFR-011 NFR-018 | BR-EVT-006 | REQ-045 | B | 013+ | AT-EVT-013 |

## C — Communication and notifications

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D006 D008 D031 D032 | [FR-COM-001](functional_requirements.md#fr-com-001-announcement-lifecycle) Announcement lifecycle | NFR-001 NFR-002 NFR-011 NFR-017 NFR-018 | BR-COM-001 | REQ-046 REQ-047 REQ-049 REQ-050 | C | 013+ | AT-COM-001 |
| D006 D008 D031 D032 | [FR-COM-002](functional_requirements.md#fr-com-002-audience-resolution) Audience resolution | NFR-001 NFR-002 NFR-010 NFR-011 NFR-017 NFR-018 | BR-COM-001 | REQ-048 REQ-051 | C | 013+ | AT-COM-002 |
| D006 D008 D031 D032 | [FR-COM-003](functional_requirements.md#fr-com-003-feed-and-attachments) Feed and attachments | NFR-001 NFR-002 NFR-011 NFR-017 NFR-018 | BR-COM-001 | REQ-049 REQ-051 REQ-052 | C | 013+ | AT-COM-003 |
| D006 D012 D013 D014 D015 D017 D028 D031 | [FR-COM-004](functional_requirements.md#fr-com-004-preferences) Preferences | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | BR-COM-002 | REQ-017 | C | 013+ | AT-COM-004 |
| D006 D012 D013 D014 D015 D017 D028 D031 | [FR-COM-005](functional_requirements.md#fr-com-005-notification-history) Notification history | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | BR-COM-002 | REQ-053 REQ-054 | C | 013+ | AT-COM-005 |
| D006 D012 D013 D014 D015 D017 D028 D031 | [FR-COM-006](functional_requirements.md#fr-com-006-deliver-messages) Deliver messages | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | BR-COM-002 | REQ-091 | C | 013+ | AT-COM-006 |
| D006 D012 D013 D014 D015 D017 D028 D031 | [FR-COM-007](functional_requirements.md#fr-com-007-event-reminders) Event reminders | NFR-001 NFR-002 NFR-004 NFR-010 NFR-017 | BR-COM-002 | REQ-091 | C | 013+ | AT-COM-007 |
| D006 D008 D033 D034 | [FR-COM-008](functional_requirements.md#fr-com-008-public-inquiry) Public inquiry | NFR-001 NFR-002 NFR-004 NFR-019 | BR-COM-003 | REQ-024 REQ-025 | C | 013+ | AT-COM-008 |
| D006 D008 D033 D034 | [FR-COM-009](functional_requirements.md#fr-com-009-inbox-and-correspondence) Inbox and correspondence | NFR-001 NFR-002 NFR-004 NFR-010 NFR-011 NFR-019 | BR-COM-003 | REQ-025 REQ-026 REQ-027 | C | 013+ | AT-COM-009 |

## D — CMS and media

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D007 D032 | [FR-CMS-001](functional_requirements.md#fr-cms-001-structured-editing) Structured editing | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | BR-CMS-001 | REQ-021 REQ-055 REQ-056 REQ-057 REQ-064 REQ-066 | D | 013+ | AT-CMS-001 |
| D007 D032 | [FR-CMS-002](functional_requirements.md#fr-cms-002-versioned-publishing) Versioned publishing | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | BR-CMS-001 | REQ-057 REQ-058 REQ-064 REQ-065 | D | 013+ | AT-CMS-002 |
| D007 D032 | [FR-CMS-003](functional_requirements.md#fr-cms-003-languages-and-fallback) Languages and fallback | NFR-001 NFR-009 NFR-010 NFR-017 NFR-018 | BR-CMS-001 | REQ-018 REQ-064 | D | 013+ | AT-CMS-003 |
| D003 D007 D021 D035 | [FR-CMS-004](functional_requirements.md#fr-cms-004-leadership-display) Leadership display | NFR-002 NFR-010 NFR-017 | BR-CMS-002 | REQ-022 REQ-064 | D | 013+ | AT-CMS-004 |
| D003 D007 D021 D035 | [FR-CMS-005](functional_requirements.md#fr-cms-005-partners-and-sponsors) Partners and sponsors | NFR-002 NFR-010 NFR-017 | BR-CMS-002 | REQ-057 REQ-073 | D | 013+ | AT-CMS-005 |
| D007 D008 D020 D021 D032 D034 D035 | [FR-CMS-006](functional_requirements.md#fr-cms-006-reusable-asset) Reusable asset | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | BR-CMS-003 | REQ-033 REQ-049 REQ-059 REQ-075 | D | 013+ | AT-CMS-006 |
| D007 D008 D020 D021 D032 D034 D035 | [FR-CMS-007](functional_requirements.md#fr-cms-007-albums-and-photographs) Albums and photographs | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | BR-CMS-003 | REQ-060 REQ-061 REQ-062 REQ-063 | D | 013+ | AT-CMS-007 |
| D007 D008 D020 D021 D032 D034 D035 | [FR-CMS-008](functional_requirements.md#fr-cms-008-consent-and-takedown) Consent and takedown | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | BR-CMS-003 | REQ-060 REQ-092 | D | 013+ | AT-CMS-008 |
| D007 D008 D020 D021 D032 D034 D035 | [FR-CMS-009](functional_requirements.md#fr-cms-009-asset-retirement) Asset retirement | NFR-001 NFR-002 NFR-010 NFR-013 NFR-018 NFR-019 | BR-CMS-003 | REQ-063 | D | 013+ | AT-CMS-009 |

## E — Finance and accounting

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | [FR-FIN-001](functional_requirements.md#fr-fin-001-annual-assessment) Annual assessment | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | BR-FIN-001 | REQ-067 REQ-080 REQ-081 | E | 013+ | AT-FIN-001 |
| D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | [FR-FIN-002](functional_requirements.md#fr-fin-002-event-obligation) Event obligation | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | BR-FIN-001 | REQ-039 REQ-077 | E | 013+ | AT-FIN-002 |
| D003 D004 D005 D013 D014 D015 D016 D017 D019 D029 D036 D037 D039 | [FR-FIN-003](functional_requirements.md#fr-fin-003-eligibility-and-receipt-status) Eligibility and receipt status | NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 | BR-FIN-001 | REQ-080 REQ-082 | E | 013+ | AT-FIN-003 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-004](functional_requirements.md#fr-fin-004-record-payments) Record payments | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | BR-FIN-002 | REQ-074 REQ-080 REQ-081 | E | 013+ | AT-FIN-004 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-005](functional_requirements.md#fr-fin-005-income-and-expense-submission) Income and expense submission | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | BR-FIN-002 | REQ-069 REQ-073 REQ-074 REQ-075 REQ-076 | E | 013+ | AT-FIN-005 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-006](functional_requirements.md#fr-fin-006-manual-verification) Manual verification | NFR-001 NFR-010 NFR-011 NFR-016 NFR-018 NFR-019 | BR-FIN-002 | REQ-081 | E | 013+ | AT-FIN-006 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-007](functional_requirements.md#fr-fin-007-review-and-approve) Review and approve | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-003 | REQ-073 REQ-079 | E | 013+ | AT-FIN-007 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-008](functional_requirements.md#fr-fin-008-post-once) Post once | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-003 | REQ-071 REQ-072 REQ-073 REQ-081 | E | 013+ | AT-FIN-008 |
| D005 D008 D014 D019 D036 D037 | [FR-FIN-009](functional_requirements.md#fr-fin-009-reverse-and-correct) Reverse and correct | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-003 | REQ-073 REQ-074 REQ-078 | E | 013+ | AT-FIN-009 |
| D003 D004 D005 D008 D013 D015 D016 D017 D019 D028 D037 D039 | [FR-FIN-010](functional_requirements.md#fr-fin-010-waive-obligation) Waive obligation | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-004 | REQ-080 | E | 013+ | AT-FIN-010 |
| D003 D004 D005 D008 D013 D015 D016 D017 D019 D028 D037 D039 | [FR-FIN-011](functional_requirements.md#fr-fin-011-review-and-refund) Review and refund | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-004 | — | E | 013+ | AT-FIN-011 |
| D005 D008 D018 D036 D038 | [FR-FIN-012](functional_requirements.md#fr-fin-012-allocate-and-revise) Allocate and revise | NFR-001 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-005 | REQ-069 REQ-070 REQ-077 REQ-078 REQ-079 | E | 013+ | AT-FIN-012 |
| D005 D008 D018 D036 D038 | [FR-FIN-013](functional_requirements.md#fr-fin-013-control-expenditure) Control expenditure | NFR-001 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-005 | REQ-071 REQ-077 REQ-078 REQ-079 | E | 013+ | AT-FIN-013 |
| D005 D007 D008 D013 D014 D018 D019 D036 D038 | [FR-FIN-014](functional_requirements.md#fr-fin-014-staff-dashboard-and-reports) Staff dashboard and reports | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | BR-FIN-006 | REQ-020 REQ-071 REQ-072 REQ-073 REQ-083 REQ-086 REQ-087 | E | 013+ | AT-FIN-014 |
| D005 D007 D008 D013 D014 D018 D019 D036 D038 | [FR-FIN-015](functional_requirements.md#fr-fin-015-pdf-and-excel) PDF and Excel | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | BR-FIN-006 | REQ-083 REQ-086 | E | 013+ | AT-FIN-015 |
| D005 D007 D008 D013 D014 D018 D019 D036 D038 | [FR-FIN-016](functional_requirements.md#fr-fin-016-public-finance-summary) Public finance summary | NFR-001 NFR-002 NFR-003 NFR-016 NFR-017 NFR-018 | BR-FIN-006 | — | E | 013+ if approved | AT-FIN-016 |
| D005 D008 D019 D036 D037 D039 | [FR-FIN-017](functional_requirements.md#fr-fin-017-payment-allocations) Payment allocations | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-019 | BR-FIN-007 | — | E | 013+ | AT-FIN-017 |
| D004 D005 D008 D017 D019 D028 D029 D037 D039 | [FR-FIN-018](functional_requirements.md#fr-fin-018-expiry-refund-review) Expiry refund review | NFR-001 NFR-004 NFR-010 NFR-011 NFR-016 NFR-017 NFR-019 | BR-FIN-008 | — | E | 013+ | AT-FIN-018 |

## Shared — Shared foundation and client integration

| Source | Functional requirement | Quality checks | Rule | Evidence | Lead | Task | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| D001 D007 D009 D010 | [FR-SHR-001](functional_requirements.md#fr-shr-001-preserve-and-compare) Preserve and compare | NFR-006 NFR-008 NFR-009 NFR-014 NFR-020 | BR-SHR-001 | REQ-001 REQ-018 REQ-021 REQ-054 REQ-088 | Shared | 012, 013+ | AT-SHR-001 |
| D001 D007 D009 D010 | [FR-SHR-002](functional_requirements.md#fr-shr-002-unified-client-behavior) Unified client behavior | NFR-006 NFR-008 NFR-009 NFR-014 NFR-020 | BR-SHR-001 | REQ-018 REQ-019 REQ-020 REQ-021 REQ-089 | Shared | 008, 012, 013+ | AT-SHR-002 |
| D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | [FR-SHR-003](functional_requirements.md#fr-shr-003-request-controls) Request controls | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | BR-SHR-002 | — | Shared | 009 | AT-SHR-003 |
| D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | [FR-SHR-004](functional_requirements.md#fr-shr-004-authorize-resource) Authorize resource | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | BR-SHR-002 | REQ-014 REQ-016 REQ-089 | Shared | 006–009 | AT-SHR-004 |
| D002 D008 D009 D011 D012 D016 D021 D022 D026 D035 | [FR-SHR-005](functional_requirements.md#fr-shr-005-common-api-contract) Common API contract | NFR-001 NFR-002 NFR-003 NFR-007 NFR-012 NFR-014 NFR-015 | BR-SHR-002 | REQ-013 REQ-073 REQ-090 | Shared | 008–010 | AT-SHR-005 |
| D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | [FR-SHR-006](functional_requirements.md#fr-shr-006-safe-commands-and-time) Safe commands and time | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | BR-SHR-003 | REQ-047 REQ-081 | Shared | 006, 010 | AT-SHR-006 |
| D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | [FR-SHR-007](functional_requirements.md#fr-shr-007-audit-service) Audit service | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | BR-SHR-003 | REQ-084 REQ-085 | Shared | 006–007, 010 | AT-SHR-007 |
| D003 D004 D005 D006 D007 D008 D009 D011 D013 D014 D015 D017 D019 D020 D021 D027 D034 D035 D036 | [FR-SHR-008](functional_requirements.md#fr-shr-008-dispatch-and-recover) Dispatch and recover | NFR-004 NFR-005 NFR-006 NFR-007 NFR-010 NFR-011 NFR-012 NFR-017 NFR-019 | BR-SHR-003 | REQ-047 REQ-091 | Shared | 006, 010 | AT-SHR-008 |
| D007 D008 D009 D010 D020 D021 D034 D035 | [FR-SHR-009](functional_requirements.md#fr-shr-009-upload-and-delivery) Upload and delivery | NFR-001 NFR-002 NFR-005 NFR-013 NFR-014 NFR-015 NFR-018 | BR-SHR-004 | REQ-033 REQ-049 REQ-059 REQ-075 REQ-076 | Shared | 007, 010 | AT-SHR-009 |
| D007 D008 D009 D010 D020 D021 D034 D035 | [FR-SHR-010](functional_requirements.md#fr-shr-010-operational-recovery) Operational recovery | NFR-001 NFR-002 NFR-005 NFR-013 NFR-014 NFR-015 NFR-018 | BR-SHR-004 | — | Shared | 006–011 | AT-SHR-010 |

## Conflicts requiring explicit review

These are examples of implementation gaps or contradictions. The validated target supersedes any demonstrator. Preserve the original clients while determining what to integrate.

| Repository evidence | Observed discrepancy | Target and response |
| --- | --- | --- |
| `frontend/src/App.jsx:188–222`, `frontend/src/admin/App.tsx:76–96` and `ldc-admin-dashboard/src/App.tsx:70–91` | Direct member/admin routes and switchable workspaces. Board checks trust local data. | D001 D008 · FR-SHR-001 FR-SHR-004 · Enforce current server grants, review every URL and alternate view. |
| `frontend/src/services/authService.js:36–67` vs REQ-004 and REQ-007 | Immediate local member versus pending account. Rejection and approval do not drive one identity. | D002 D003 · FR-ID-001 FR-GOV-002 · Separate identity, review, annual standing and enrollment. |
| REQ-004–006, `ldc-app/src/shared/config.js:23` and REQ-011 | Four digits then three in examples versus four then four in alternate signup, inconsistent academic lists. Terms dropped before submit. | D002 · FR-ID-003 FR-GOV-001 · Follow D011 and D012. Use D022–D024 and confirm vocabulary and evidence before configuring real intake. |
| REQ-014–015 and `ldc-app/src/features/dashboard/nav.js:6–22` | Local role toggles and single-role menus lack dated multi-role governance and treasurer parity. | D003 D008 · FR-GOV-006 FR-GOV-009 · Enforce scoped grants and explicit transfer. |
| REQ-029, REQ-034 and `frontend/src/mocks/publicData.js:230–297` | Draft can display as open. Cancelled overlay can collide with generated IDs. | D004 · FR-EVT-002 · Separate release and availability, use authoritative identifiers. |
| REQ-035–042 | Browser booking, immediate confirmation, example ticket and disconnected roster cannot arbitrate seats, deadlines or repeated admission. | D004 · FR-EVT-004 FR-EVT-008 FR-EVT-011 · Check eligibility and serialize capacity and redemption. |
| REQ-024–027 and `frontend/src/services/contactMessagesService.js:31–84` | Browser inbox and separate admin flow with simulated actions give no durable shared correspondence. | D006 · FR-COM-008 FR-COM-009 · Commit intake and record thread outcomes. |
| REQ-046–054 and REQ-091 | Local announcement dates, file names and read toggles lack durable recipient snapshots or delivery. | D006 · FR-COM-002 FR-COM-006 FR-SHR-008 · Resolve on release and reauthorize. |
| REQ-057–065, REQ-075–076 | Preview bytes, filenames and independently edited demo data do not establish public release, shared media or protected proofs. | D007 D008 · FR-CMS-002 FR-CMS-006 FR-SHR-009 · Quarantine, approval and scoped delivery. |
| REQ-073–074, REQ-080–081 and `frontend/src/admin/App.tsx:158–169` | Rounding, local edits and mark-paid shortcuts skip independent validation and immutable posting. | D005 · FR-FIN-004 FR-FIN-007 FR-FIN-009 · Exact amounts, explicit review and reconciliation. |
| REQ-071–072, REQ-083 and REQ-086 | Sample totals disagree. Text/HTML or CSV downloads and semester choices cannot certify monthly/annual PDF and Excel output. | D005 · FR-FIN-014 FR-FIN-015 · Reconcile each format with one posted snapshot. |

## Evidence index

REQ numbers preserve the 92 references in the Task 001 crosswalk. Paths below expand its F and L prefixes. Component or source file and line span locate the evidence at the audited baseline. A reference may be a related workflow, simulated state, inferred need or contradiction. For example, a client payment toggle demonstrates demand for a workflow without proving a ledger exists. The reverse links below show coverage, not implementation. Additional alternate-dashboard paths appear in the conflict review and Task 001 route inventory.

| Audit key | Workflow | Source component or file | Task 001 assessment | Target references |
| --- | --- | --- | --- | --- |
| REQ-001 | Login/session | `ldc-app/src/shared/api/auth.js:4–16` | Confirmed by source code | FR-ID-004 FR-ID-006 FR-SHR-001 |
| REQ-002 | Password recovery | `ldc-app/src/features/auth/pages/ForgotPassword.jsx:27–78` | Confirmed by source code | FR-ID-005 |
| REQ-003 | Password reset | `ldc-app/src/features/auth/pages/ResetPassword.jsx:12–50` | Confirmed by source code | FR-ID-005 |
| REQ-004 | Join club | `ldc-app/src/features/auth/pages/Signup.jsx:16–68` | Confirmed by source code | FR-ID-001 FR-ID-002 FR-ID-003 FR-GOV-001 |
| REQ-005 | Rules consent | `ldc-app/src/features/auth/pages/Signup.jsx:66–68` | Requires clarification | FR-GOV-001 |
| REQ-006 | Duplicate prevention | `ldc-app/src/shared/api/mock/auth.mock.js:47–70` | Confirmed by source code | FR-ID-001 |
| REQ-007 | Decision tracking | `ldc-app/src/features/status/pages/ApplicationPending.jsx:25–46` | Confirmed by source code | FR-GOV-001 |
| REQ-008 | Rejection | `ldc-app/src/features/status/pages/ApplicationRejected.jsx:12–47` | Confirmed by source code | FR-GOV-001 |
| REQ-009 | Decision queue | `frontend/src/pages/board/Applications/ApplicationsPage.jsx:48–102` | Confirmed by source code | FR-ID-003 FR-GOV-002 |
| REQ-010 | Alternate review | `frontend/src/admin/pages/bureau/BureauExtraPages.tsx:286–346` | Confirmed by source code | FR-GOV-002 |
| REQ-011 | Onboarding | `frontend/src/mocks/applications.js:1–16` | Inferred from source code | FR-GOV-002 |
| REQ-012 | Member season | `frontend/src/mocks/members.js:17–54` | Inferred from source code | FR-GOV-003 FR-GOV-005 FR-GOV-008 |
| REQ-013 | Directory | `frontend/src/pages/board/MembersList/MembersListPage.jsx:18–108` | Confirmed by source code | FR-GOV-005 FR-SHR-005 |
| REQ-014 | Manage privilege | `frontend/src/pages/board/MemberDetail/MemberDetailPage.jsx:53–63` | Confirmed by source code | FR-GOV-006 FR-SHR-004 |
| REQ-015 | Suspend/restore | `frontend/src/pages/board/MemberDetail/MemberDetailPage.jsx:59–76` | Confirmed by source code | FR-GOV-005 FR-GOV-006 |
| REQ-016 | Personal profile | `frontend/src/pages/member/Profile/ProfilePage.jsx:5–15` | Confirmed by source code | FR-ID-007 FR-SHR-004 |
| REQ-017 | Member settings | `frontend/src/pages/member/Settings/SettingsPage.jsx:5–13` | Confirmed by source code | FR-COM-004 |
| REQ-018 | Locale/theme | `frontend/src/pages/member/Settings/SettingsPage.jsx:13` | Requires clarification | FR-CMS-003 FR-SHR-001 FR-SHR-002 |
| REQ-019 | Member dashboard | `frontend/src/pages/member/Dashboard/MemberDashboard.jsx:17–178` | Confirmed by source code | FR-ID-007 FR-SHR-002 |
| REQ-020 | Board overview | `frontend/src/pages/board/Dashboard/dashboardData.js:4–33` | Confirmed by source code | FR-FIN-014 FR-SHR-002 |
| REQ-021 | Home | `frontend/src/pages/LandingPage/LandingPage.jsx:18–182` | Inferred from source code | FR-CMS-001 FR-SHR-001 FR-SHR-002 |
| REQ-022 | About/committee | `frontend/src/mocks/publicData.js:566–606` | Requires clarification | FR-GOV-008 FR-CMS-004 |
| REQ-023 | Privacy commitments | `frontend/src/mocks/publicData.js:608–667` | Requires clarification | FR-ID-008 |
| REQ-024 | Public contact | `frontend/src/pages/public/Contact/ContactPage.jsx:27–82` | Confirmed by source code | FR-COM-008 |
| REQ-025 | Inbox | `frontend/src/services/contactMessagesService.js:31–45` | Confirmed by source code | FR-COM-008 FR-COM-009 |
| REQ-026 | Read/unread | `frontend/src/services/contactMessagesService.js:84–110` | Confirmed by source code | FR-COM-009 |
| REQ-027 | Alternate inbox | `frontend/src/admin/pages/bureau/BureauExtraPages.tsx:383–419` | Inferred from source code | FR-COM-009 |
| REQ-028 | Public event catalog | `frontend/src/pages/public/Events/PublicEventsPage.jsx:21–64` | Confirmed by source code | FR-EVT-002 |
| REQ-029 | Public event detail | `frontend/src/mocks/publicData.js:230–302` | Confirmed by source code | FR-EVT-002 |
| REQ-030 | Event validation | `frontend/src/pages/board/EventForm/EventFormPage.jsx:42–63` | Confirmed by source code | FR-EVT-001 |
| REQ-031 | Event editor | `frontend/src/pages/board/EventForm/EventFormPage.jsx:113–144` | Confirmed by source code | FR-EVT-001 FR-EVT-002 |
| REQ-032 | Copy | `frontend/src/mocks/events.js:82–91` | Confirmed by source code | FR-EVT-001 |
| REQ-033 | Event cover | `frontend/src/pages/board/EventForm/EventFormPage.jsx:96–110` | Confirmed by source code | FR-EVT-001 FR-CMS-006 FR-SHR-009 |
| REQ-034 | Cancelled events | `frontend/src/mocks/publicData.js:268–297` | Requires clarification | FR-EVT-009 |
| REQ-035 | Booking | `frontend/src/pages/public/EventDetails/PublicEventDetailsPage.jsx:42–65` | Confirmed by source code | FR-EVT-003 FR-EVT-004 FR-EVT-006 |
| REQ-036 | Guest booking | `frontend/src/services/authService.js:57–67` | Requires clarification | FR-ID-004 FR-EVT-003 |
| REQ-037 | Queue | `frontend/src/pages/board/EventManage/EventManagePage.jsx:84–101` | Inferred from source code | FR-EVT-005 FR-EVT-011 |
| REQ-038 | Roster | `frontend/src/pages/board/EventManage/EventManagePage.jsx:100–165` | Confirmed by source code | FR-EVT-005 FR-EVT-011 |
| REQ-039 | My events | `frontend/src/pages/member/MyEvents/MyEventsPage.jsx:8–47` | Confirmed by source code | FR-EVT-004 FR-EVT-006 FR-EVT-007 FR-EVT-010 FR-FIN-002 |
| REQ-040 | Confirmation | `frontend/src/pages/member/RegistrationConfirmed/RegistrationConfirmedPage.jsx:5–12` | Confirmed by source code | FR-EVT-004 FR-EVT-007 FR-EVT-010 |
| REQ-041 | Ticket | `frontend/src/pages/member/MyQrCode/MyQrCodePage.jsx:36–106` | Inferred from source code | FR-EVT-010 |
| REQ-042 | Check-in | `frontend/src/pages/board/EventManage/EventManagePage.jsx:131–142` | Inferred from source code | FR-EVT-011 |
| REQ-043 | Member history | `frontend/src/mocks/members.js:23–26` | Confirmed by source code | FR-EVT-011 |
| REQ-044 | Review | `frontend/src/pages/member/EventFeedback/EventFeedbackPage.jsx:9–56` | Confirmed by source code | FR-EVT-012 |
| REQ-045 | Attendance proof | `frontend/src/pages/member/AttendanceCertificate/AttendanceCertificatePage.jsx:19–44` | Inferred from source code | FR-EVT-013 |
| REQ-046 | Post composer | `frontend/src/pages/board/AnnouncementForm/AnnouncementFormPage.jsx:37–66` | Confirmed by source code | FR-COM-001 |
| REQ-047 | Scheduled post | `frontend/src/pages/board/AnnouncementForm/AnnouncementFormPage.jsx:132–161` | Inferred from source code | FR-COM-001 FR-SHR-006 FR-SHR-008 |
| REQ-048 | Targeting | `frontend/src/mocks/announcements.js:3–8` | Requires clarification | FR-COM-002 |
| REQ-049 | Post files | `frontend/src/pages/board/AnnouncementForm/AnnouncementFormPage.jsx:114–129` | Confirmed by source code | FR-COM-001 FR-COM-003 FR-CMS-006 FR-SHR-009 |
| REQ-050 | Post copy | `frontend/src/mocks/announcements.js:51–62` | Confirmed by source code | FR-COM-001 |
| REQ-051 | Member posts | `frontend/src/pages/member/Announcements/AnnouncementsPage.jsx:7–21` | Confirmed by source code | FR-COM-002 FR-COM-003 |
| REQ-052 | Read acknowledgment | `frontend/src/pages/member/AnnouncementDetail/AnnouncementDetailPage.jsx:5–10` | Inferred from source code | FR-COM-003 |
| REQ-053 | Notification inbox | `frontend/src/pages/member/Notifications/NotificationsPage.jsx:5–23` | Confirmed by source code | FR-COM-005 |
| REQ-054 | Staff alerts | `frontend/src/admin/components/layout/Topbar.tsx:109–156` | Confirmed by source code | FR-COM-005 FR-SHR-001 |
| REQ-055 | Public news | `frontend/src/pages/public/NewsDetail/NewsDetailPage.jsx:5–28` | Confirmed by source code | FR-CMS-001 |
| REQ-056 | Featured story | `frontend/src/pages/public/News/NewsListPage.jsx:8–16` | Confirmed by source code | FR-CMS-001 |
| REQ-057 | News editor | `frontend/src/admin/pages/bureau/NewsManagementPage.tsx:74–93` | Confirmed by source code | FR-CMS-001 FR-CMS-002 FR-CMS-005 |
| REQ-058 | Remove news | `frontend/src/admin/pages/bureau/NewsManagementPage.tsx:153–165` | Confirmed by source code | FR-CMS-002 |
| REQ-059 | News cover | `frontend/src/admin/pages/bureau/NewsManagementPage.tsx:271–299` | Confirmed by source code | FR-CMS-006 FR-SHR-009 |
| REQ-060 | Public gallery | `frontend/src/pages/public/Gallery/GalleryPage.jsx:6–17` | Confirmed by source code | FR-CMS-007 FR-CMS-008 |
| REQ-061 | Create gallery | `frontend/src/admin/pages/bureau/GalleryManagementPage.tsx:83–113` | Confirmed by source code | FR-CMS-007 |
| REQ-062 | Curate gallery | `frontend/src/admin/pages/bureau/GalleryManagementPage.tsx:363–450` | Confirmed by source code | FR-CMS-007 |
| REQ-063 | Remove photo | `frontend/src/admin/App.tsx:222–238` | Confirmed by source code | FR-CMS-007 FR-CMS-009 |
| REQ-064 | Site content | `frontend/src/admin/pages/bureau/SiteContentEditorPage.tsx:32–51` | Confirmed by source code | FR-CMS-001 FR-CMS-002 FR-CMS-003 FR-CMS-004 |
| REQ-065 | Release pages | `frontend/src/admin/pages/bureau/SiteContentEditorPage.tsx:423–429` | Confirmed by source code | FR-CMS-002 |
| REQ-066 | Identity settings | `ldc-app/src/features/dashboard/pages/settings/InfoTab.jsx:11–53` | Confirmed by source code | FR-GOV-004 FR-CMS-001 |
| REQ-067 | Academic year | `ldc-app/src/features/dashboard/pages/settings/CalendarTab.jsx:14–39` | Confirmed by source code | FR-GOV-004 FR-FIN-001 |
| REQ-068 | Categories | `ldc-app/src/features/dashboard/pages/settings/CategoriesTab.jsx:29–74` | Confirmed by source code | FR-EVT-001 |
| REQ-069 | Budget classification | `ldc-app/src/features/dashboard/pages/settings/BudgetTab.jsx:39–79` | Confirmed by source code | FR-FIN-005 FR-FIN-012 |
| REQ-070 | Budget targets | `frontend/src/pages/admin/ClubSettingsPage.jsx:13–16` | Requires clarification | FR-FIN-012 |
| REQ-071 | Board finance | `frontend/src/pages/board/Budget/BudgetPage.jsx:58–108` | Confirmed by source code | FR-FIN-008 FR-FIN-013 FR-FIN-014 |
| REQ-072 | Finance dashboard | `frontend/src/admin/pages/treasurer/FinancialDashboardPage.tsx:40–81` | Confirmed by source code | FR-FIN-008 FR-FIN-014 |
| REQ-073 | Transactions | `frontend/src/admin/pages/treasurer/TransactionsPage.tsx:67–122` | Confirmed by source code | FR-CMS-005 FR-FIN-005 FR-FIN-007 FR-FIN-008 FR-FIN-009 FR-FIN-014 FR-SHR-005 |
| REQ-074 | Transaction editor | `frontend/src/admin/pages/treasurer/TransactionFormPage.tsx:41–106` | Confirmed by source code | FR-FIN-004 FR-FIN-005 FR-FIN-009 |
| REQ-075 | Proof upload | `frontend/src/admin/components/ui/FileUpload.tsx:34–65` | Confirmed by source code | FR-CMS-006 FR-FIN-005 FR-SHR-009 |
| REQ-076 | Proof retrieval | `frontend/src/admin/components/ui/ReceiptModal.tsx:30–44` | Inferred from source code | FR-FIN-005 FR-SHR-009 |
| REQ-077 | Event spend | `frontend/src/admin/pages/treasurer/EventBudgetsPage.tsx:20–58` | Confirmed by source code | FR-FIN-002 FR-FIN-012 FR-FIN-013 |
| REQ-078 | Revision history | `frontend/src/admin/pages/treasurer/BudgetHistoryPage.tsx:20–57` | Confirmed by source code | FR-FIN-009 FR-FIN-012 FR-FIN-013 |
| REQ-079 | Budget approval | `frontend/src/admin/types/ldc.ts:82–91` | Requires clarification | FR-FIN-007 FR-FIN-012 FR-FIN-013 |
| REQ-080 | Annual dues | `frontend/src/admin/pages/treasurer/MembershipFeesPage.tsx:39–77` | Confirmed by source code | FR-GOV-005 FR-EVT-003 FR-FIN-001 FR-FIN-003 FR-FIN-004 FR-FIN-010 |
| REQ-081 | Mark paid | `frontend/src/admin/App.tsx:158–169` | Confirmed by source code | FR-FIN-001 FR-FIN-004 FR-FIN-006 FR-FIN-008 FR-SHR-006 |
| REQ-082 | Dues receipt | `frontend/src/admin/pages/treasurer/MembershipFeesPage.tsx:127–145` | Confirmed by source code | FR-FIN-003 |
| REQ-083 | Finance report | `frontend/src/admin/pages/treasurer/ReportsPage.tsx:41–112` | Confirmed by source code | FR-FIN-014 FR-FIN-015 |
| REQ-084 | Activity log | `ldc-app/src/features/dashboard/pages/ActivityLog.jsx:26–59` | Confirmed by source code | FR-GOV-007 FR-SHR-007 |
| REQ-085 | Audit origin | `ldc-app/src/shared/api/mock/activity.mock.js:32–48` | Inferred from source code | FR-GOV-007 FR-SHR-007 |
| REQ-086 | Annual report | `ldc-app/src/features/dashboard/pages/AnnualReport.jsx:29–55` | Confirmed by source code | FR-FIN-014 FR-FIN-015 |
| REQ-087 | Highlights | `ldc-app/src/shared/api/mock/reports.mock.js:41–46` | Requires clarification | FR-FIN-014 |
| REQ-088 | Settings access | `ldc-app/src/shared/api/settings.js:4–14` | Confirmed by source code | FR-GOV-004 FR-SHR-001 |
| REQ-089 | Session persistence | `ldc-app/src/shared/api/session.js:3–42` | Confirmed by source code | FR-ID-004 FR-SHR-002 FR-SHR-004 |
| REQ-090 | Reference uniqueness | `ldc-app/src/shared/api/mock/settings.mock.js:49–87` | Confirmed by source code | FR-SHR-005 |
| REQ-091 | Automated alerts | `frontend/src/pages/member/Notifications/NotificationsPage.jsx:6–9` | Inferred from source code | FR-COM-006 FR-COM-007 FR-SHR-008 |
| REQ-092 | Rights and retention | `frontend/src/mocks/publicData.js:647–665` | Requires clarification | FR-ID-008 FR-CMS-008 |

## Task 002B scenarios A–I

The owner supplied these **planned documentation scenarios** in section 7 of the clarification brief. No application test was run. The first table gives the observable sequence. The second joins each scenario to the requirement rows above, including their evidence, principal rules, quality checks and implementation tasks. Each FR has the corresponding AT with the same suffix. Shared foundations are tested in Task 011, integration contracts agreed in 012 and full business scenarios planned from 013 onward.

| Scenario | Resolved questions and approvals | Participating owners | Given, action and expected outcome |
| --- | --- | --- | --- |
| SC-A · Verified nonmember | Q09 D012 · D022 D023 D024 | A B C | Create an ESTIN account, confirm email and obtain independent board identity verification. Skip membership application. For two otherwise available free events, accept registration at the all-student event and deny the members-only event. Keep the identity decision with no application or annual term. |
| SC-B · Combined payment | Q12 D014, Q13 D015, Q14 D016, Q45 D019 · D029 D036 D037 | E A B C | A member owes 1,000 DZD dues and 2,000 DZD on a live eligible event hold. Record one 3,000 DZD receipt with those two allocations. Treasurer verifies both and the receipt. Both obligations are satisfied and B confirms if all gates pass. Before posting, ledger income from it is zero. President approves posting and E records 3,000 once. Replay cannot produce 6,000 or a second ticket. |
| SC-C · Payment and waiver | Q11 D013, Q12 D014, Q13 D015 · D029 D036 | E B C | For a 2,000 DZD hold the treasurer verifies 1,500 received and proposes justified relief of 500. While pending the balance remains 500 and no confirmation occurs. Independent presidential waiver approval reduces the balance to zero. With eligibility, seat, validity and deadline intact B confirms. Cash remains 1,500 and the waiver creates no income. |
| SC-D · Partially paid expiry | Q15 D017, Q45 D019 · D028 D029 D037 D039 | B E C Shared | Receive and allocate 800 DZD before the deadline on a 2,000 DZD hold. On unsatisfied expiry release once, preserve the receipt, allocation and verification history, open one linked 800 DZD review and promote the next eligible FIFO waiter when applicable. Retry and check no duplicate review, promotion or automatic payout. Late recording cannot revive the hold. |
| SC-E · Rejected posting | Q12 D014, Q13 D015 · D036 D037 | E B C | A verified receipt already satisfied an event obligation. President rejects posting. Preserve operational and accounting decisions, evidence, confirmation and any attendance. Flag a discrepancy for controlled review under Q49. No posted income, automatic refund, cancellation or deletion follows. |
| SC-F · Nested budget | Q17 D018 · D036 D038 | E B | Allocate 500,000 DZD annually across Events 250,000, Equipment 150,000 and Communication 100,000. Within Events allocate Trip 80,000 and Sports competition 70,000. Events has 100,000 unallocated. Annual plan stays 500,000. A proposed Trip expense of 81,000 with no other Trip spend requires explicit independent presidential overrun approval even with annual headroom. |
| SC-G · Identifier change | Q03 D011 · D022 D024 D035 | A Shared | Verify and authorize a legitimate replacement number. Retain previous evidence and periods. Account, person, permanent club number and memberships stay unchanged. Reject an overlapping assignment to another person. A later verified non-overlapping reuse, if legitimate, cannot transfer historical associations. |
| SC-H · Consent withdrawal | Q30 D020 · D032 D034 D035 | D A Shared | A published photo concerns multiple students. Record one individual’s dated withdrawal, find all affected uses and derivatives and initiate review and removal or authorized privacy treatment. Preserve others’ evidence and deny unauthorized republication. Record residual exposure from caches and prior links. |
| SC-I · Deletion with retained history | Q32 D021 · D034 D035 | A D E Shared | Process a former treasurer’s verified deletion request. Revoke access, remove, anonymize or detach eligible profile and media information. Check necessary and legally justified financial, governance, mandate, approval and audit links remain consistent with minimal identifiers. Restoration must respect the disposition. No fixed retention period is presumed. |

| Scenario | Requirements and planned acceptance cases | Principal rules | Key quality checks |
| --- | --- | --- | --- |
| SC-A | FR-ID-001 → AT-ID-001<br>FR-ID-002 → AT-ID-002<br>FR-ID-003 → AT-ID-003<br>FR-GOV-001 → AT-GOV-001<br>FR-EVT-003 → AT-EVT-003<br>FR-COM-006 → AT-COM-006 | BR-ID-001 BR-GOV-001 BR-EVT-002 BR-COM-002 | NFR-001 NFR-010 NFR-019 |
| SC-B | FR-FIN-004 → AT-FIN-004<br>FR-FIN-017 → AT-FIN-017<br>FR-FIN-006 → AT-FIN-006<br>FR-FIN-003 → AT-FIN-003<br>FR-GOV-005 → AT-GOV-005<br>FR-EVT-007 → AT-EVT-007<br>FR-FIN-008 → AT-FIN-008<br>FR-COM-006 → AT-COM-006 | BR-FIN-002 BR-FIN-007 BR-FIN-001 BR-GOV-002 BR-EVT-004 BR-FIN-003 BR-COM-002 | NFR-004 NFR-011 NFR-016 |
| SC-C | FR-FIN-006 → AT-FIN-006<br>FR-FIN-010 → AT-FIN-010<br>FR-FIN-003 → AT-FIN-003<br>FR-EVT-007 → AT-EVT-007<br>FR-EVT-010 → AT-EVT-010<br>FR-COM-006 → AT-COM-006 | BR-FIN-002 BR-FIN-004 BR-FIN-001 BR-EVT-004 BR-EVT-005 BR-COM-002 | NFR-011 NFR-016 NFR-019 |
| SC-D | FR-EVT-008 → AT-EVT-008<br>FR-EVT-005 → AT-EVT-005<br>FR-FIN-018 → AT-FIN-018<br>FR-FIN-011 → AT-FIN-011<br>FR-COM-006 → AT-COM-006<br>FR-SHR-008 → AT-SHR-008 | BR-EVT-004 BR-EVT-003 BR-FIN-008 BR-FIN-004 BR-COM-002 BR-SHR-003 | NFR-004 NFR-011 NFR-017 |
| SC-E | FR-FIN-006 → AT-FIN-006<br>FR-FIN-007 → AT-FIN-007<br>FR-FIN-008 → AT-FIN-008<br>FR-EVT-007 → AT-EVT-007<br>FR-EVT-010 → AT-EVT-010<br>FR-COM-006 → AT-COM-006 | BR-FIN-002 BR-FIN-003 BR-EVT-004 BR-EVT-005 BR-COM-002 | NFR-010 NFR-016 NFR-019 |
| SC-F | FR-FIN-012 → AT-FIN-012<br>FR-FIN-013 → AT-FIN-013<br>FR-FIN-014 → AT-FIN-014 | BR-FIN-005 BR-FIN-006 | NFR-011 NFR-016 |
| SC-G | FR-ID-007 → AT-ID-007<br>FR-ID-009 → AT-ID-009<br>FR-GOV-003 → AT-GOV-003<br>FR-SHR-004 → AT-SHR-004<br>FR-SHR-007 → AT-SHR-007 | BR-ID-003 BR-ID-004 BR-GOV-001 BR-SHR-002 BR-SHR-003 | NFR-001 NFR-010 NFR-011 |
| SC-H | FR-CMS-006 → AT-CMS-006<br>FR-CMS-008 → AT-CMS-008<br>FR-CMS-009 → AT-CMS-009<br>FR-SHR-009 → AT-SHR-009 | BR-CMS-003 BR-SHR-004 | NFR-002 NFR-018 NFR-019 |
| SC-I | FR-ID-008 → AT-ID-008<br>FR-CMS-009 → AT-CMS-009<br>FR-SHR-004 → AT-SHR-004<br>FR-SHR-007 → AT-SHR-007<br>FR-SHR-010 → AT-SHR-010 | BR-ID-003 BR-CMS-003 BR-SHR-002 BR-SHR-003 BR-SHR-004 | NFR-002 NFR-013 NFR-019 |

For SC-A through SC-E verify that C derives applicable notices from committed owner events only. A notification does not settle debt, grant rights, promote a student or authorize a refund. For SC-D, race verification, waiver approval and expiry using D029, with expiry at equality. Preserve exactly one terminal outcome and all evidence.

## Joint acceptance runs

Use a controlled clock, synthetic accounts, scoped database identities and independent sessions. Include retries after a lost response. For each conflict record the final domain state, audit, work intents and disclosures.

| Cases | Joint assertion |
|---|---|
| AT-GOV-002, AT-GOV-003, AT-FIN-001, AT-EVT-003 | A repeat approval cannot multiply fees. Active unpaid status passes only qualifying activity gates. |
| AT-GOV-006, AT-GOV-009, AT-FIN-007, AT-SHR-004 | Transition leadership while an approval is in flight. A stale grant cannot approve after revocation, and the same person cannot change roles to approve their own submission. |
| AT-EVT-004, AT-EVT-005, AT-EVT-008, AT-FIN-006, AT-FIN-011 | Serialize last-seat, payment and expiry cases at the strict D029 boundary. Preserve partial funds and reconcile queue, ticket, money and decision history. |
| AT-COM-002, AT-COM-003, AT-CMS-008, AT-SHR-009 | Revoke a role or withdraw consent after publication. Preserve delivery evidence and deny subsequent restricted reads and derivative requests. |
| AT-COM-006, AT-COM-007, AT-SHR-008, AT-SHR-010 | Interrupt dispatch and restore into isolation. Reconcile obsolete, pending and uncertain sends before resumption. No duplicate in-app item. |
| AT-FIN-008, AT-FIN-009, AT-FIN-013, AT-FIN-015 | Reconcile concurrent budget commitments, corrections and exported totals to distinct ledger effects. |

## Task 003C acceptance coverage

The principal rule families above carry the new decision identifiers. These direct checks identify the acceptance paths for each decision. [Joint walkthroughs](../database/conceptual/scenario_validation.md) extend the original cases. Outstanding values and limits are in the [confirmation register](../decisions/outstanding_confirmations.md).

| Decision | Question | Affected requirements and checks | Controlling rules |
| --- | --- | --- | --- |
| D022 | Q01 | FR-ID-001 → AT-ID-001<br>FR-ID-003 → AT-ID-003<br>FR-ID-009 → AT-ID-009 | BR-ID-001 BR-ID-004 |
| D023 | Q02 | FR-ID-003 → AT-ID-003<br>FR-GOV-001 → AT-GOV-001<br>FR-GOV-002 → AT-GOV-002 | BR-GOV-001 BR-ID-001 |
| D024 | Q10 | FR-ID-003 → AT-ID-003<br>FR-ID-009 → AT-ID-009<br>FR-GOV-001 → AT-GOV-001<br>FR-GOV-002 → AT-GOV-002<br>FR-GOV-003 → AT-GOV-003 | BR-GOV-001 BR-ID-001 BR-ID-004 |
| D025 | Q07 | FR-GOV-001 → AT-GOV-001<br>FR-GOV-002 → AT-GOV-002<br>FR-GOV-003 → AT-GOV-003<br>FR-GOV-004 → AT-GOV-004<br>FR-GOV-005 → AT-GOV-005 | BR-GOV-001 BR-GOV-002 |
| D026 | Q46 | FR-GOV-005 → AT-GOV-005<br>FR-GOV-008 → AT-GOV-008<br>FR-GOV-009 → AT-GOV-009<br>FR-SHR-004 → AT-SHR-004 | BR-GOV-002 BR-GOV-004 BR-SHR-002 |
| D027 | Q05 | FR-GOV-008 → AT-GOV-008<br>FR-GOV-009 → AT-GOV-009<br>FR-ID-005 → AT-ID-005<br>FR-SHR-007 → AT-SHR-007 | BR-GOV-004 BR-ID-002 BR-SHR-003 |
| D028 | Q18 | FR-EVT-006 → AT-EVT-006<br>FR-EVT-009 → AT-EVT-009<br>FR-FIN-011 → AT-FIN-011<br>FR-COM-007 → AT-COM-007 | BR-COM-002 BR-EVT-003 BR-EVT-004 BR-FIN-004 |
| D029 | Q19 | FR-EVT-004 → AT-EVT-004<br>FR-EVT-005 → AT-EVT-005<br>FR-EVT-007 → AT-EVT-007<br>FR-EVT-008 → AT-EVT-008<br>FR-FIN-018 → AT-FIN-018 | BR-EVT-002 BR-EVT-003 BR-EVT-004 BR-FIN-008 |
| D030 | Q21 | FR-EVT-011 → AT-EVT-011<br>FR-EVT-012 → AT-EVT-012<br>FR-EVT-013 → AT-EVT-013 | BR-EVT-005 BR-EVT-006 |
| D031 | Q22 | FR-COM-001 → AT-COM-001<br>FR-COM-002 → AT-COM-002<br>FR-COM-003 → AT-COM-003<br>FR-COM-006 → AT-COM-006 | BR-COM-001 BR-COM-002 |
| D032 | Q42 | FR-CMS-001 → AT-CMS-001<br>FR-CMS-002 → AT-CMS-002<br>FR-CMS-003 → AT-CMS-003<br>FR-CMS-007 → AT-CMS-007<br>FR-COM-001 → AT-COM-001 | BR-CMS-001 BR-CMS-003 BR-COM-001 |
| D033 | Q44 | FR-COM-008 → AT-COM-008<br>FR-COM-009 → AT-COM-009 | BR-COM-003 |
| D034 | Q31 | FR-ID-008 → AT-ID-008<br>FR-CMS-008 → AT-CMS-008<br>FR-CMS-009 → AT-CMS-009<br>FR-SHR-007 → AT-SHR-007<br>FR-SHR-010 → AT-SHR-010 | BR-CMS-003 BR-ID-003 BR-SHR-003 BR-SHR-004 |
| D035 | Q33 | FR-ID-008 → AT-ID-008<br>FR-ID-009 → AT-ID-009<br>FR-CMS-008 → AT-CMS-008<br>FR-SHR-004 → AT-SHR-004<br>FR-SHR-007 → AT-SHR-007<br>FR-SHR-010 → AT-SHR-010 | BR-CMS-003 BR-ID-003 BR-ID-004 BR-SHR-002 BR-SHR-003 BR-SHR-004 |
| D036 | Q41 | FR-FIN-003 → AT-FIN-003<br>FR-FIN-004 → AT-FIN-004<br>FR-FIN-009 → AT-FIN-009<br>FR-FIN-012 → AT-FIN-012<br>FR-FIN-013 → AT-FIN-013<br>FR-FIN-014 → AT-FIN-014<br>FR-FIN-015 → AT-FIN-015<br>FR-FIN-017 → AT-FIN-017<br>FR-SHR-006 → AT-SHR-006 | BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-005 BR-FIN-006 BR-FIN-007 BR-SHR-003 |
| D037 | Q50 | FR-FIN-003 → AT-FIN-003<br>FR-FIN-004 → AT-FIN-004<br>FR-FIN-009 → AT-FIN-009<br>FR-FIN-017 → AT-FIN-017<br>FR-FIN-018 → AT-FIN-018 | BR-FIN-001 BR-FIN-002 BR-FIN-003 BR-FIN-007 BR-FIN-008 |
| D038 | Q51 | FR-FIN-012 → AT-FIN-012<br>FR-FIN-013 → AT-FIN-013<br>FR-FIN-014 → AT-FIN-014 | BR-FIN-005 BR-FIN-006 |
| D039 | Q52 | FR-FIN-011 → AT-FIN-011<br>FR-FIN-018 → AT-FIN-018<br>FR-EVT-008 → AT-EVT-008<br>FR-EVT-009 → AT-EVT-009 | BR-EVT-004 BR-FIN-004 BR-FIN-008 |
