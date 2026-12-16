"""Compare read-only hosted catalog JSON to the approved Task 006B manifest."""
from collections import Counter
import json
from pathlib import Path
import sys

from verify_006b_runtime import compare_manifest

ROOT = Path(__file__).resolve().parents[2]


def compare_definitions(hosted, reference):
    fields = ("schemas", "schema_owners", "relations", "columns", "constraints", "domains", "indexes")
    return [f"Canonical PostgreSQL definitions differ in {name}" for name in fields
            if hosted[name] != reference[name]]


def main():
    catalog = Path(sys.argv[1])
    expected_snapshot = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    rows = json.loads(catalog.read_text(encoding="utf-8"))
    if isinstance(rows, dict) and "rows" in rows:
        rows = rows["rows"]
    (row,) = rows
    (actual,) = row.values()
    manifest = json.loads((ROOT / "docs/database/implementation/006b_migration_manifest.json").read_text(encoding="utf-8"))
    errors = compare_manifest(manifest, actual, disposable=False)
    if expected_snapshot is not None:
        errors += compare_definitions(actual, json.loads(expected_snapshot.read_text(encoding="utf-8")))
    global_grants = [entry for entry in actual["default_acls"]
                     if entry["schema"] == "<global>" and entry["grantee"] != entry["owner"]
                     and entry["kind"] in ("r", "S", "n", "T")]
    if global_grants:
        errors.append("The migration owner has global default grants to nonowners")
    if errors:
        raise SystemExit("\n".join(errors))
    print("Actual tables per schema:", dict(sorted(Counter(
        item["name"].partition(".")[0] for item in actual["relations"]).items())))
    print("Constraint counts:", dict(Counter(item["kind"] for item in actual["constraints"])))
    print("Columns:", len(actual["columns"]), "domain checks:", len(actual["domains"]),
          "explicit indexes:", sum(not i["by_key"] for i in actual["indexes"]),
          "RLS tables:", sum(t["rls"] for t in actual["relations"]))
    print("Checked ownership, schema/table/column/domain grants, sequences, default ACLs and effective managed-role access.")
    if expected_snapshot is not None:
        print("Canonical definitions match independently replayed PostgreSQL definitions.")


if __name__ == "__main__":
    main()
