# Backup and recovery preparation

Q34 and Q35 remain open. The user reports creation of the hosted staging project. Plan, backup coverage, exact available points and actual recovery performance are unverified. Do not assume plan retention or recovery guarantees.

| Layer | Evidence to capture before relying on it |
| --- | --- |
| PostgreSQL | Actual staging plan, snapshot schedule, PITR if enabled, supported recovery destination and available timestamps. Supabase database backup does not independently restore Storage object bytes. |
| Storage bytes | Independently authorized/versioned object copy and manifest by environment, with access scope, verified object checksums/version identifiers and restore compatibility. |
| Migration history | One reviewed Git history, original version identifiers and tested clean replay. |
| Approved reference data | Versioned authorizations and separate repeatable load definitions. No recovery guesses for retention or institutional rules. |
| Development fixtures | Synthetic, repeatable and isolated. Excluded from hosted real data until explicitly approved. |

[Supabase backup documentation](https://supabase.com/docs/guides/platform/backups)

Rehearse isolated restore to an approved disposable target, with database access and external effects initially disabled. Restore schema and recorded version, reconcile typed keys, financially conserved scopes, statements and actual file versions against the matching manifest. Reapply revoked authentication, ownership changes, consent withdrawal and authorized privacy dispositions before any serving. Cleanly deny obsolete sessions, restored revoked files, stale worker intents and uncertain duplicate payouts. Measure recoverable timestamp and time to validated access and present them for approved RPO/RTO decisions. Record which steps were local, provider-based or dependent on separate authorized copies. No recovery exercise was run against hosted staging during 006A.
