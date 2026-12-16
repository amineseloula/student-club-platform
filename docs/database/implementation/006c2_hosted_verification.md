# Hosted migration execution and verification

For the staging project `ldc-project` in `amine`, region `eu-central-1`, confirm with the pinned CLI that the existing project link still resolves uniquely to the authorized target. Reconcile the current hosted versions against the exact reviewed batch and verify migration checksums before previewing or applying. Use the staged recovery procedure whenever the starting state differs. [Recovery baseline](006c2_staging_recovery.md)

```powershell
$ldcStagingRef = (Get-Content -LiteralPath 'supabase/.temp/project-ref' -Raw).Trim()
if ($ldcStagingRef -notmatch '^[a-z]{20}$') { throw 'Missing verified staging reference' }
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 db push "--remote=$ldcStagingRef" --dry-run --skip-vault
```

CLI 3.6.0 returned no migrations while `db.migrations.enabled` was false. For the authorized runs, temporarily set only that flag to true and verify the exact preview. Keep `db.seed.enabled` false and preserve the original local startup setting after the operation. Use the hosted confirmation for the verified batch with `db push "--remote=$ldcStagingRef" --skip-vault`. Use the CLI's `--yes` only when authority for that exact batch is explicit. The CLI passwordless path may provision a provider-managed temporary login with authority to assume `postgres`. [CLI command targets and confirmation](https://supabase.com/docs/guides/local-development/local-and-hosted-projects)

After deployment, query `supabase_migrations.schema_migrations` and the live catalog through the verified CLI `db query --read-only` path. For the 006B catalog SQL, omit its initial standalone `SET search_path` line when sending the SELECT via the read-only CLI. Pass the JSON response to the hosted comparator. Supply an independently generated canonical PostgreSQL snapshot to compare exact CHECK expressions and index definitions along with the manifest. The synthetic disposable-only 006B fixture must stay on its intended local target. [Hosted comparator](../../../supabase/tests/verify_006c2_hosted_catalog.py) · [Catalog query](../../../supabase/tests/006b_runtime_catalog.sql)

Then run the 007 read-only catalog query and verify 151 RLS flags, zero direct access for the three managed roles and both runtime groups, zero application policies, the two restrictive Storage policies, nine private buckets and the planned Data API exclusions. Use the staging Storage provisioner only after verifying the security versions and policies. The disposable fixture exercises transaction rollback and current denial controls without using hosted row writes. [Hosted security query](../../../supabase/tests/007_hosted_security_catalog.sql) · [Local fixture](../../../supabase/tests/007_disposable_security_checks.sql) · [Storage provisioning](../../../supabase/storage/provision_007_buckets.py)
