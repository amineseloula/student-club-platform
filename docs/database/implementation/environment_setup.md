# Windows and staging environment evidence

Inventory verified from the repository workstation on 16 December 2026.

| Component | Actual result |
| --- | --- |
| Git | 2.51.0.windows.2 |
| Node.js | 24.9.0 |
| npm and npx | 11.6.0. Use npm.cmd and npx.cmd on PowerShell. |
| Supabase CLI | 3.6.0 through pinned npx with repository-local ignored cache. No global installation. |
| Docker | CLI and Linux engine 29.10.1. Engine was initially stopped; started the installed Docker Desktop. |
| WSL | 3.0.5.0, default v2 with Docker Desktop distribution. Initial sandbox access denial was resolved using the authorized outside-sandbox check. |
| PostgreSQL client tools | psql and pg_isready absent from host PATH. Used the bundled psql in the new local PostgreSQL container. |
| Python | 3.13.9 with pip 25.3 and working standard-library venv tooling. |
| Local PostgreSQL | Actual server 17.12, timezone UTC. Verified read-only connectivity, exact numeric fixture and UUID function. Zero planned LDC business/operations schemas found. |
| Local extension capability | btree_gist, pg_trgm and pgcrypto appear in the available-extensions inventory. Availability is distinct from installation or requirement. No extension was enabled in this task. |
| Local Auth and Storage | Auth and Storage container health checks passed. Database and gateway were healthy during the scoped test. |
| Hosted staging | Project name ldc-staging as confirmed by owner, no CLI link or remote access. Actual engine, project-specific extensions, plan, backup, Storage settings, Auth signing and schema exposure require Dashboard evidence. |
| Production | Future separate project with approved location, security and credentials. No real data in local/staging. |

## Local startup observations

Docker’s default network creation returned “all predefined address pools have been fully subnetted.” Existing Docker subnets and Windows routes were checked before using the explicit project-only bridge ldc-local-dev on 10.245.253.0/24. This workaround required no shared pool change. Confirm again on other workstations.

When started, CLI 3.6.0 published the database and API on all interfaces. Repeating the probe on the dedicated bridge with a loopback default still resulted in wildcard host bindings. The stack was therefore stopped after validation while preserving its volumes. Confirm workstation-only access before leaving the stack running on a shared network. No global Docker networking, firewall or WSL settings were changed. [Local start and verification](local_development.md) · [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)
