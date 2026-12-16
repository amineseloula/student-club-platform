# Local development with Supabase CLI 3.6.0

Run from the repository root in PowerShell. Docker Desktop must be running in its local Linux context and the pinned CLI available. Locale for business schedules is Africa/Algiers, and application instants are stored in UTC. Treat the local stack as synthetic-data only.

```powershell
docker context show
docker info --format 'Server={{.ServerVersion}} OS={{.OSType}}'
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 --version
```

The repository already has the CLI-generated config.jsonc, so a fresh checkout does not need another init. Before startup confirm that you are in the intended checkout, the instance name ldc-local belongs to you, no other stack owns the configured ports, and the staged migration and seed flags are still disabled. Check for ignored project-link state or environment overrides. Use the local stack only in this workflow. Run the following command from your own local terminal. It may show development keys or URLs locally. Keep that output private.

```powershell
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 start --network-id ldc-local-dev
```

On this workstation the explicit project bridge ldc-local-dev avoids Docker's exhausted default address pools. Other workstations may use ordinary start if Docker can create a non-overlapping network. Use a dedicated bridge and review local routes before selecting a subnet if needed. Do not reuse a network from an unrelated project.

After starting, inspect port publication with the following safe summary. The CLI published wildcard host addresses even with a loopback default on the bridge, so 006A stopped the scoped stack after verification. Before sustained use, confirm isolation from other hosts using an approved host/network setup. Keep synthetic data only. To return the new instance to its stopped state, use the scoped stop command from this repository, with the local config and no remote link. Do not use reset or stop-all.

```powershell
docker ps --filter name=ldc-local --format '{{.Names}} {{.Status}} {{.Ports}}'
npx.cmd --yes --cache .cache/supabase-cli supabase@3.6.0 stop
```

Confirm container readiness using Docker’s name, image and health summaries only. Verify PostgreSQL connectivity using the new instance’s local container and a read-only version query, and Auth/Storage via local service health. Avoid copying full CLI status output into logs or chat. If startup fails, first check Docker Desktop/WSL readiness, free ports and image download access. Restart or stop only an instance you own, after checking which checkout and volumes it uses. Avoid resetting an existing database. See [environment inventory](environment_setup.md) and [Supabase local workflow](https://supabase.com/docs/guides/local-development/cli-workflows).
