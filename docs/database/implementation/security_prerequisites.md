# Security prerequisites

| Gate | Requirement |
| --- | --- |
| Environment selection | Use explicit local, staging and future production identifiers, separate credentials, separate provider projects and controlled endpoint allowlists. Only synthetic data in local and staging. |
| Auth and database | Review account revocation, confirmation settings and JWT signer. Dedicated non-owner app and worker accounts. Restricted migration credential in approved server/tooling context. Missing identity context denies. |
| API exposure | Keep private business and operations schemas out of the Data API. Review both exposed schema settings and actual privileges. Do not rely on a name for security. |
| Secrets | Template placeholders only. Separate local files and secret manager values by environment. Privileged API keys, database URLs, credentials and CLI account tokens stay outside browser bundles, chat, reports, history and tracked files. |
| Q28 Storage | Draft purpose configuration for max object bytes, allowed MIME and decoded type, dimensions/page and batch limits, approved scanner, quarantine, delivery/URL expiry, opaque environment/asset/version paths, cleanup authorizer and retention policy. No numeric or vendor scanning assumptions. Use private by default. |
| Policy and evidence | Attachments and derivatives have their own current authorization, boundary checks and withdrawal. Scope an approved disposition to original object, relevant copies and retained audit evidence. Resolve Q21/Q31/Q33 and object authority before irreversible actions. |
| Cross-user denial | Test ordinary authenticated user VS another, staff and worker scopes, reused pool connection, failed or revoked context, parent relationship and affected Storage derivatives. Task 007 implements RLS and Storage controls. |

Hosted staging configuration and scanner capabilities require confirmation. Use the [database access recommendation](database_access_strategy.md), [current object design](../physical/storage_design.md) and [table policy inventory](../physical/rls_preparation.md) as the review basis.
