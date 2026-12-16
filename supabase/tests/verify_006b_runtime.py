"""Compare a disposable, socket-only 006B PostgreSQL cluster with the manifest."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import subprocess

TESTS = Path(__file__).resolve().parent
ROOT = TESTS.parents[1]
CONTEXT = "desktop-linux"
DATABASE = "ldc_006b_validation"
TEST_ROLES = ["anon", "authenticated", "service_role"]
DOMAIN_SPECS = {
    "language_code": ("text", "VALUE IN ('en', 'fr', 'ar')"),
    "signed_money_dzd": ("numeric", "VALUE > '-Infinity'::numeric AND VALUE < 'Infinity'::numeric AND pg_catalog.scale(VALUE) <= 2"),
    "money_dzd": ("numeric", "VALUE >= 0 AND VALUE < 'Infinity'::numeric AND pg_catalog.scale(VALUE) <= 2"),
}


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def docker(*args, payload=None):
    command = ["docker", "--context", CONTEXT, *args]
    return subprocess.check_output(command, input=payload).decode("utf-8").strip()


def verify_isolation(container):
    endpoint = docker("context", "inspect", CONTEXT, "--format", "{{.Endpoints.docker.Host}}")
    require(endpoint == "npipe:////./pipe/dockerDesktopLinuxEngine", "Docker Desktop Linux endpoint required")
    info = docker("info", "--format", "{{.Name}} {{.OSType}}")
    require(info == "docker-desktop linux", "Unexpected Docker daemon")
    instance, = json.loads(docker("inspect", container))
    host, network = instance["HostConfig"], instance["NetworkSettings"]
    require(instance["Config"]["Labels"].get("ldc.validation.task") == "006b-runtime", "Wrong container label")
    require(host["NetworkMode"] == "none" and not host["Privileged"] and not host["PublishAllPorts"]
            and not host["PortBindings"] and not network["Ports"] and set(network["Networks"]) == {"none"}
            and not instance["Mounts"] and set(host["Tmpfs"] or {}) == {"/ldc-validation"},
            "Container isolation requirements failed")
    require(docker("exec", container, "ls", "/sys/class/net") == "lo", "External interface found")


def psql(container, sql):
    payload = sql if isinstance(sql, bytes) else sql.encode("utf-8")
    return docker("exec", "-i", "-u", "postgres", container, "psql", "-XqwAt",
                  "-h", "/ldc-validation/socket", "-d", DATABASE, "-v", "ON_ERROR_STOP=1",
                  "-f", "-", payload=payload)


def guard(container):
    return f"""
DO $private_target$
BEGIN
    IF pg_catalog.current_setting('cluster_name') <> '{container}'
       OR current_database() <> '{DATABASE}' OR inet_server_addr() IS NOT NULL
       OR pg_catalog.current_setting('listen_addresses') <> ''
       OR pg_catalog.current_setting('data_directory') <> '/ldc-validation/pg'
       OR pg_catalog.current_setting('server_version_num')::integer / 10000 <> 17
       OR current_user <> 'postgres' THEN
        RAISE EXCEPTION 'Expected the verified disposable PostgreSQL validation target';
    END IF;
END;
$private_target$;
"""


def keyed(rows, *fields):
    return {tuple(row[field] for field in fields): row for row in rows}


def compare_manifest(manifest, actual, *, disposable=True):
    errors = []

    def equal(label, got, expected):
        if got != expected:
            errors.append(f"{label}: expected {expected!r}, got {got!r}")

    names = {table["table"] for table in manifest["tables"]}
    schema_names = sorted(manifest["schemas"])
    equal("schemas", actual["schemas"], schema_names)
    equal("schema owners", actual["schema_owners"], ["postgres"] * len(schema_names))
    relations = keyed(actual["relations"], "name")
    columns = keyed(actual["columns"], "relation", "name")
    constraints = keyed(actual["constraints"], "relation", "name")
    indexes = keyed(actual["indexes"], "relation", "name")
    expected_columns, expected_constraints, expected_indexes = set(), set(), set()
    equal("scoped relations", set(relations), {(name,) for name in names})
    for table in manifest["tables"]:
        name = table["table"]
        equal(name, relations.get((name,)), {
            "name": name, "kind": "r", "owner": "postgres", "rls": table["rls"],
            "force_rls": False, "persistence": "p",
        })
        for position, (column, typ, required) in enumerate(table["columns"], 1):
            if typ == "timestamptz":
                typ = "timestamp with time zone"
            expected_columns.add((name, column))
            equal(f"{name}.{column}", columns.get((name, column)), {
                "relation": name, "position": position, "name": column, "type": typ,
                "required": required, "identity": "", "generated": "", "default_value": None,
            })
        tag = table["id"][2:].lower()
        key_specs = [(f"pk_{tag}", "p", table["pk"])]
        key_specs += [(f"ak_{tag}_{n}", "u", key) for n, key in enumerate(table["alternate"], 1)]
        specifications = [(key, kind, operands, None, None) for key, kind, operands in key_specs]
        specifications += [(fk["name"], "f", fk["columns"], fk["reference"], fk["target"]) for fk in table["foreign_keys"]]
        specifications += [(name, "c", None, None, None) for name, _ in table["checks"]]
        for con, kind, operands, reference, target in specifications:
            expected_constraints.add((name, con))
            row = constraints.get((name, con), {})
            spec = {
                "kind": kind, "reference": reference, "target": target, "validated": True,
                "update_action": "a" if kind == "f" else " ",
                "delete_action": "a" if kind == "f" else " ",
                "match": "s" if kind == "f" else " ",
                "deferrable": False, "initially_deferred": False,
            }
            if kind != "c":
                spec["columns"] = operands
            equal(f"{name}.{con}", {key: row.get(key) for key in spec}, spec)
        index_specs = [(key, operands, True, True, None) for key, _, operands in key_specs]
        index_specs += [(ix["name"], ix["columns"], False, ix["unique"], ix["predicate"]) for ix in table["indexes"]]
        for ix, operands, by_key, unique, predicate in index_specs:
            expected_indexes.add((name, ix))
            row = indexes.get((name, ix), {})
            spec = {"columns": operands, "by_key": by_key, "unique": unique, "valid": True,
                    "nulls_not_distinct": False, "method": "btree", "key_count": len(operands)}
            equal(f"{name}.{ix}", {key: row.get(key) for key in spec}, spec)
            equal(f"{name}.{ix} predicate presence", row.get("predicate") is not None, predicate is not None)
    equal("column set", set(columns), expected_columns)
    equal("constraint set", set(constraints), expected_constraints)
    equal("index set", set(indexes), expected_indexes)
    domains = keyed(actual["domains"], "name", "check_name")
    for name, (typ, _) in DOMAIN_SPECS.items():
        key = (f"ldc_shared.{name}", f"{name}_check")
        expected = {"owner": "postgres", "type": typ, "required": False,
                    "default_value": None, "validated": True}
        equal("domain " + name, {k: domains.get(key, {}).get(k) for k in expected}, expected)
    equal("domain CHECK count", len(actual["domains"]), len(DOMAIN_SPECS))
    for field in ("policies", "acl_entries", "effective_grants"):
        equal(field, actual[field], [])
    if disposable:
        equal("default_acls", actual["default_acls"], [])
        equal("role prerequisites", actual["test_roles"], [
            {"name": role, "login": False, "superuser": False, "bypass": False,
             "createdb": False, "createrole": False, "has_membership": False} for role in TEST_ROLES
        ])
    equal("Supabase CLI migration history", actual["supabase_history"], not disposable)
    return errors


def expected_expressions(manifest):
    """Use PostgreSQL to canonicalize manifest expressions on the same operand types."""
    statements = ["BEGIN;", "SET LOCAL search_path = pg_catalog;"]
    for name, (typ, expression) in DOMAIN_SPECS.items():
        expected = "ldc_shared.runtime_expected_" + name
        statements.append(f"CREATE DOMAIN {expected} AS {typ} CHECK ({expression});")
        statements.append(f"""
SELECT 'domain ldc_shared.{name}'
FROM pg_constraint expected, pg_constraint actual
WHERE expected.contypid = '{expected}'::regtype
  AND actual.contypid = 'ldc_shared.{name}'::regtype
  AND pg_get_expr(expected.conbin, 0) IS DISTINCT FROM pg_get_expr(actual.conbin, 0);
""")
    for table in manifest["tables"]:
        rel = table["table"]
        for name, expression in table["checks"]:
            expected = "runtime_expected_" + name
            statements.append(f"ALTER TABLE {rel} ADD CONSTRAINT {expected} CHECK ({expression});")
            statements.append(f"""
SELECT '{rel}.{name}'
FROM pg_constraint expected, pg_constraint actual
WHERE expected.conrelid = '{rel}'::regclass AND expected.conname = '{expected}'
  AND actual.conrelid = expected.conrelid AND actual.conname = '{name}'
  AND pg_get_expr(expected.conbin, expected.conrelid)
      IS DISTINCT FROM pg_get_expr(actual.conbin, actual.conrelid);
""")
        for ix in table["indexes"]:
            name = ix["name"]
            expected = "runtime_expected_" + name
            unique = "UNIQUE " if ix["unique"] else ""
            operands = ", ".join(ix["columns"])
            where = " WHERE " + ix["predicate"] if ix["predicate"] else ""
            schema = rel.partition(".")[0]
            statements.append(f"CREATE {unique}INDEX {expected} ON {rel} ({operands}){where};")
            statements.append(f"""
SELECT '{rel}.{name}'
WHERE replace(pg_get_indexdef('{schema}.{expected}'::regclass), '{expected} ON ', '{name} ON ')
      IS DISTINCT FROM pg_get_indexdef('{schema}.{name}'::regclass);
""")
    for schema in manifest["schemas"]:
        statements.extend([
            f"CREATE TABLE {schema}.runtime_acl_probe (id bigint);",
            f"CREATE SEQUENCE {schema}.runtime_acl_sequence;",
            f"""
SELECT '{schema} default table or sequence grants'
WHERE EXISTS (
    SELECT 1 FROM pg_class c, LATERAL aclexplode(c.relacl) acl
    WHERE c.oid IN ('{schema}.runtime_acl_probe'::regclass, '{schema}.runtime_acl_sequence'::regclass)
      AND acl.grantee <> c.relowner
) OR EXISTS (
    SELECT 1 FROM pg_roles r WHERE r.rolname IN ('anon','authenticated','service_role')
    AND (has_table_privilege(r.oid, '{schema}.runtime_acl_probe', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN')
    OR has_sequence_privilege(r.oid, '{schema}.runtime_acl_sequence', 'SELECT, UPDATE, USAGE'))
);
""",
        ])
    return "\n".join(statements + ["ROLLBACK;"])


def row_counts(container, manifest):
    counts = "\nUNION ALL\n".join(
        f"SELECT '{table['table']}' AS relation, count(*) AS rows FROM {table['table']}"
        for table in manifest["tables"]
    )
    return json.loads(psql(container, f"SELECT jsonb_object_agg(relation, rows) FROM ({counts}) counts;"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("container")
    parser.add_argument("--fixture", action="store_true")
    parser.add_argument("--snapshot", type=Path, required=True)
    args = parser.parse_args()
    container = args.container
    require(re.fullmatch(r"ldc-006b-runtime-[0-9]{8}-[ab]", container), "Expected a disposable validation name")
    verify_isolation(container)
    manifest = json.loads((ROOT / "docs/database/implementation/006b_migration_manifest.json").read_text(encoding="utf-8"))
    target_check = guard(container)
    actual = json.loads(psql(container, target_check.encode("utf-8") + (TESTS / "006b_runtime_catalog.sql").read_bytes()))
    errors = compare_manifest(manifest, actual)
    if errors:
        raise SystemExit("Catalog mismatches:\n" + "\n".join(errors))
    mismatch = psql(container, target_check + expected_expressions(manifest))
    require(not mismatch, f"Expression, index or default ACL mismatches:\n{mismatch}")
    print("Validated domain and row CHECK expressions, full explicit index definitions and default ACL probes")
    role_counts = Counter(row["kind"] for row in actual["constraints"])
    actual_counts = Counter(row["name"].partition(".")[0] for row in actual["relations"])
    print("Schemas:", ", ".join(f"{name}={count}" for name, count in sorted(actual_counts.items())))
    print(f"Catalog: tables={len(actual['relations'])} columns={len(actual['columns'])} "
          f"PK={role_counts['p']} AK={role_counts['u']} FK={role_counts['f']} "
          f"row_checks={role_counts['c']} domain_checks={len(actual['domains'])} "
          f"explicit_indexes={sum(not i['by_key'] for i in actual['indexes'])} "
          f"RLS={sum(r['rls'] for r in actual['relations'])}")
    before = row_counts(container, manifest)
    require(not any(before.values()), "Unexpected application data before validation")
    if args.fixture:
        fixture = (TESTS / "006b_structural_checks.sql").read_bytes()
        # The existing fixture expects a legacy marker. Set it only after the same-session target check.
        payload = (target_check + "SET ldc.validation_target TO 'ldc-local';\n").encode("utf-8") + fixture
        psql(container, payload)
        require(row_counts(container, manifest) == before, "Fixture changed application data after rollback")
        print(f"Structural fixture passed. All {len(before)} application tables remain empty after rollback.")
    snapshot = (json.dumps(actual, sort_keys=True, indent=2) + "\n").encode("utf-8")
    args.snapshot.write_bytes(snapshot)
    print("Catalog SHA-256:", hashlib.sha256(snapshot).hexdigest())


if __name__ == "__main__":
    main()
