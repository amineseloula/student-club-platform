# LDC Supabase

The nine baseline migrations and two Task 007 security migrations are recorded on the verified staging project, `ldc-project`. Follow the [hosted verification procedure](../docs/database/implementation/006c2_hosted_verification.md) for target, recovery and migration checks. The [security architecture](../docs/security/007_database_access_and_storage.md) describes the closed runtime roles, private buckets and authorization gates.

The CLI-generated `config.jsonc` defines the local project `ldc-local`. Use the pinned Supabase CLI version **3.6.0** from the repository root.

```powershell
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 --version
```

Follow the [local start procedure](../docs/database/implementation/local_development.md) for the isolated network and readiness checks. Application migration execution and seeding are disabled in this preparation configuration.

Use the [local migration validation procedure](../docs/database/implementation/006b_migration_validation.md) for workstation isolation and safe volume handling. Keep control-plane credentials, project-link metadata and connection strings out of tracked files. The [readiness gates](../docs/database/implementation/implementation_readiness.md) govern future migrations and real data use.
