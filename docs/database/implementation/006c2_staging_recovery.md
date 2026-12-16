# Staging application recovery

The pre-deployment baseline for `ldc-project` in `amine` is an empty LDC application catalog. It has no LDC schemas or tables, no user relations in `public` and no CLI migration history. Supabase-managed objects are outside the application recovery baseline. Record the baseline through a read-only catalog query before any changes and retain its protected metadata and the nine original SHA-256 hashes. [Staging preflight](../../../reports/006C1_hosted_staging_preflight.md) · [Migration manifest](006b_migration_manifest.json)

No LDC application structures exist to export. Use the verified catalog with the already validated clean replay as the logical recovery baseline. This covers reproducibility of the application structure. A full provider backup and independent Storage object recovery are separate. The preflight found zero listed physical backups and PITR disabled. Record any backup capability verified in a later task before relying on it. [Clean replay evidence](../../../reports/006B_runtime_database_validation.md) · [Supabase backup coverage](https://supabase.com/docs/guides/platform/backups)

## Recovery procedure

- On a failed deployment, stop and capture the exact failing version, the recorded CLI versions and the live LDC object inventory. Keep all successful migrations and the original files.
- Use the canonical manifest and exact migration hashes to assess partial state. If the hosted state is equivalent to a completed prefix, continue only after reviewing the remaining migration and the diagnosed cause against that state. If material drift exists, prepare a reviewed forward correction and verify it in a fresh disposable environment before applying it. Escalate any case that requires changing a managed service or requires a restore.
- For clean reconstruction, replay reviewed SQL on a fresh authorized isolated database. Verify the seven schemas, 151 tables, types, keys, constraints, ownership, RLS and ACLs against the manifest and runtime evidence. Reconstruct approved synthetic fixtures independently. A separate approved staging destination is required for any hosted reconstruction that would replace database state.
- Keep runtime clients and workers unavailable while checking the reconstruction. Check Data API scope, Auth and revocation state and any separately recovered assets before restoring access. Restore or reset operations are outside this task's authorization.

[Existing recovery plan](backup_and_recovery_plan.md) · [Deferred invariants](006b_deferred_invariants.md)
