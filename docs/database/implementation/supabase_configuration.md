# Supabase configuration and staging handoff

The owner reports creating **ldc-staging** manually. Its project reference, PostgreSQL version, plan, region and credentials were not needed for the local checks. Hosted configuration, database and Storage have not been accessed during this task.

## Local CLI and service settings

Use Supabase CLI **3.6.0** from the repository root. The pinned npx invocation installs through npm in the ignored repository-local cache. This avoids a global npm installation or a dependency of any frontend project. The CLI generated supabase/config.jsonc. JSONC is the current init default for CLI 3.4.0 onward. No parallel config.toml was added. [Supabase configuration formats](https://supabase.com/docs/guides/local-development/cli/config-formats) · [Supported CLI setup](https://supabase.com/docs/guides/local-development/cli/getting-started)

| Configuration | Local preparation |
| --- | --- |
| Identity | Separate project ID ldc-local. Hosted ref intentionally absent. Legacy container-backed stack selected by the standard generated configuration. |
| Ports | API 54321, PostgreSQL 54322, reserved shadow 54320. Optional Studio, SMTP, Realtime, Analytics, Edge Runtime and pooler disabled for this minimal service run. |
| Data API | Only public is in the local exposed schema list. Auto-exposure of new public objects is disabled. Future private module and ops schemas are absent from the exposure list. |
| Auth and Storage | Both enabled. Signup and anonymous signup disabled. Empty additional redirect allowlist. No project buckets or external credentials configured. Storage size in generated config is a local CLI technical setting, not an approved business upload bound. |
| Migrations and seed | Both disabled. Seed paths empty. No business migration, seed SQL or empty placeholder migration file added. Managed Supabase service initialization remains part of bootstrapping the fresh local stack. |

## Server-side configuration template

| Name | Intended use |
| --- | --- |
| APP_ENV | Distinguish local, staging and future production in a server-side environment. |
| SUPABASE_URL | Environment-specific service endpoint. Select only the approved project. |
| SUPABASE_PUBLISHABLE_KEY | Optional low-privilege API client key. New hosted projects use publishable keys where available. The CLI may show local equivalents, and its output stays private. |
| SUPABASE_SECRET_KEY | Leave blank unless a separately approved server-only privileged operation needs it. If provided, treat as highly privileged. Do not use as an ordinary application identity. |
| DATABASE_URL | Future restricted FastAPI connection, approved after Q26. Secret due to embedded authentication. |
| DATABASE_DIRECT_URL | Future migration-only/operator connection. Do not include in runtime deployments. |
| APP_TIMEZONE | Africa/Algiers for business scheduling and reporting. Store instants in UTC. |

The repository’s .env.example contains only placeholders and non-secret defaults. Actual .env, .env.local, .env.staging and production configuration go in the matching ignored server location or approved secret manager. Worker and deployment credentials are purpose-scoped and provisioned later. [Supabase key types](https://supabase.com/docs/guides/getting-started/api-keys)

## Owner-only staging verification and future link

1. In your own Supabase Dashboard open the intended organization and **ldc-staging**. Verify its name and copy the project reference into your own terminal workflow only. Store the database password and any CLI authorization token in your approved password/secret manager. Do not send credentials, connection strings or CLI status output through chat or commit them.
2. In Dashboard settings and the Connect panel, record non-secret evidence for available connection modes, actual PostgreSQL engine, plan capabilities, region, Auth configuration, enabled/supported extensions, Data API exposed schemas and database backup availability. Independently check the Storage object backup plan. Share only non-secret confirmation and leave credentials in their protected location. No preliminary document claims a particular hosted version or backup guarantee.
3. **Only after separately approving authenticated linking**, run the following in your own interactive PowerShell terminal from the repository root. Complete CLI login through your browser/terminal and confirm the expected project before linking. The CLI link syntax was verified from 3.6.0 help. Do not include a password/token argument, CI confirmation switch or trace output. Linking is deferred in this task.

```powershell
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 login
$ldcStagingRef = Read-Host 'Enter the project ref verified in the ldc-staging Dashboard'
if ($ldcStagingRef -notmatch '^[a-z]{20}$') { throw 'Expected the confirmed 20-letter project ref' }
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 link --project-ref $ldcStagingRef
Remove-Variable ldcStagingRef
```

A local link records a target and does not authorize pushing migrations or changing hosted config. Explicitly approve any later read-only inspection separately. Keep supabase/.temp, local branches and credentials outside Git. Do not use hosted targets in ordinary local testing. Synthetic data only for staging. [Supabase local and hosted command targets](https://supabase.com/docs/guides/local-development/local-and-hosted-projects)
