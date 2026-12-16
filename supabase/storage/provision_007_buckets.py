"""Provision empty private LDC buckets on the owner-approved staging project."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
CONFIG = Path(__file__).with_name("007_private_buckets.json")
PROFILE_PROJECT = "ldc-project"
PROFILE_ORGANIZATION = "amine"
PROFILE_REGION = "eu-central-1"


def cli_json(executable, args):
    env = dict(os.environ, DO_NOT_TRACK="1", SUPABASE_TELEMETRY_DISABLED="1")
    env.pop("SUPABASE_YES", None)
    proc = subprocess.run(
        [str(executable), *args, "--output-format", "json"], cwd=ROOT, env=env,
        stdin=subprocess.DEVNULL, capture_output=True, encoding="utf-8",
        errors="replace", timeout=90,
    )
    if proc.returncode:
        message = (proc.stdout + proc.stderr).lower()
        markers = [label for label in (
            "permission denied", "forbidden", "unauthorized", "404", "already exists",
            "failed to fetch", "invalid", "public", "not found", "missing", "unsupported",
        ) if label in message]
        raise SystemExit(f"CLI {' '.join(args[:2])} failed ({proc.returncode}); diagnostics: {markers}")
    return json.loads(proc.stdout) if proc.stdout.strip() else None


def rows(value, key):
    if isinstance(value, list):
        return value
    return value[key]


def query(executable, ref, sql):
    return rows(cli_json(executable, ["db", "query", f"--remote={ref}", "--read-only", sql]), "rows")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", required=True, type=Path, help="Path to the pinned Supabase CLI executable")
    parser.add_argument("--apply", action="store_true", help="Create missing empty buckets after verification")
    cli = parser.parse_args()
    cli.cli = cli.cli.resolve()
    version = subprocess.check_output([str(cli.cli), "--version"], cwd=ROOT, encoding="utf-8").strip()
    if version != "3.6.0":
        raise SystemExit("Expected Supabase CLI 3.6.0")
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    buckets = config["storage"]["buckets"]
    if len(buckets) != 9 or any(
        not re.fullmatch(r"ldc-[a-z-]+", name) or options != {"public": False}
        for name, options in buckets.items()
    ):
        raise SystemExit("Expected nine private LDC buckets with no object or upload settings")
    ref = (ROOT / "supabase/.temp/project-ref").read_text(encoding="utf-8-sig").strip()
    if not re.fullmatch(r"[a-z]{20}", ref):
        raise SystemExit("A verified repository staging link is required")
    matches = [p for p in rows(cli_json(cli.cli, ["projects", "list"]), "projects")
               if p["name"] == PROFILE_PROJECT]
    if len(matches) != 1 or matches[0]["ref"] != ref or matches[0]["region"] != PROFILE_REGION \
            or matches[0]["status"] != "ACTIVE_HEALTHY":
        raise SystemExit("The link must match the authorized, healthy staging project")
    project = matches[0]
    organizations = rows(cli_json(cli.cli, ["orgs", "list"]), "organizations")
    if sum(o["id"] == project["organization_id"] and o["name"] == PROFILE_ORGANIZATION
           for o in organizations) != 1:
        raise SystemExit("The link does not identify the approved staging organization")
    values = ", ".join("'" + name + "'" for name in sorted(buckets))
    policy_check = query(cli.cli, ref, """
        SELECT tablename, permissive, cmd, qual, with_check FROM pg_catalog.pg_policies
          WHERE schemaname='storage' AND policyname='ldc_private_asset_access_gated'
            AND roles='{public}' ORDER BY tablename
    """)
    if [r["tablename"] for r in policy_check] != ["buckets", "objects"] or any(
        r["permissive"] != "RESTRICTIVE" or r["cmd"] != "ALL" or
        any(name not in r["qual"] or name not in r["with_check"] for name in buckets)
        for r in policy_check
    ):
        raise SystemExit("The two reviewed Storage policies must be installed before bucket provisioning")
    existing_sql = f"SELECT id, public FROM storage.buckets WHERE id IN ({values}) ORDER BY id"
    existing = query(cli.cli, ref, existing_sql)
    if any(bucket["public"] is not False for bucket in existing):
        raise SystemExit("An existing bucket violates the private-only requirement")
    missing = sorted(buckets.keys() - {r["id"] for r in existing})
    print(f"Verified {len(existing)} existing private buckets. Missing: {', '.join(missing) or 'none'}")
    if not cli.apply or not missing:
        return

    config["storage"]["buckets"] = {name: buckets[name] for name in missing}
    with tempfile.TemporaryDirectory(prefix="ldc-007-storage-") as folder:
        supabase = Path(folder, "supabase")
        supabase.mkdir()
        (supabase / "config.jsonc").write_text(json.dumps(config, indent=2), encoding="utf-8")
        cli_json(cli.cli, ["seed", "buckets", f"--remote={ref}", "--workdir", folder, "--yes"])

    saved = query(cli.cli, ref, existing_sql)
    if saved != [{"id": name, "public": False} for name in sorted(buckets)]:
        raise SystemExit("Hosted bucket metadata differs from the approved private inventory")
    print("Verified nine private bucket records through the read-only database catalog.")


if __name__ == "__main__":
    main()
