"""Exercise FastAPI and PostgreSQL in isolated Docker containers, sharing only a Unix socket."""

import argparse
import hashlib
import json
import os
import re
import secrets
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOCKER = ["docker", "--context", "desktop-linux"]
DATABASE = "ldc_008_009_validation"
DB_IMAGE = "sha256:1fe65f6411963e7aee04b9bbf4dbec784879cf179e447ca54b040454bb01e6a7"
TEST_IMAGE = "ldc-008-009-test:20261216"
PYTHON_IMAGE = "python:3.13-slim@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7"
FOUNDATION_FIXTURES = (
    ROOT / "backend/tests/integration/008_009_fixture.sql",
    ROOT / "backend/tests/integration/010_011_fixture.sql",
)
MODULE_FIXTURES = (
    ROOT / "backend/tests/modules/identity/013a_identity_fixture.sql",
    ROOT / "backend/tests/modules/finance/013e_finance_fixture.sql",
)
MEMBERSHIP_FIXTURE = ROOT / "backend/tests/modules/identity/013a_membership_fixture.sql"
MEMBERSHIP_CONTRACT_STUBS = MEMBERSHIP_FIXTURE.with_name("013a_membership_finance_fixture.sql")
GOVERNANCE_FIXTURE = MEMBERSHIP_FIXTURE.with_name("013a_governance_fixture.sql")
LIFECYCLE_FIXTURE = MEMBERSHIP_FIXTURE.with_name("013a_lifecycle_fixture.sql")
CROSS_PACKAGE_FIXTURE = MEMBERSHIP_FIXTURE.with_name("013a_cross_package_fixture.sql")
ACCEPTANCE_FIXTURE = MEMBERSHIP_FIXTURE.with_name("013a_acceptance_fixture.sql")
COMMS_FIXTURE = ROOT / "backend/tests/modules/communications/050c_communications_fixture.sql"


CONTENT_FIXTURE = ROOT / "backend/tests/modules/content/062_content_fixture.sql"


def migration_files():
    manifest = json.loads((ROOT / "docs/database/implementation/006b_migration_manifest.json").read_text())
    files = sorted((ROOT / "supabase/migrations").glob("*.sql"))
    assert [file.name for file in files] == [
        *manifest["migrations"],
        "20261216001000_security_runtime_groups.sql",
        "20261216001100_security_private_storage_policies.sql",
        "20261216001200_signed_identity_interface.sql",
        "20261216001300_shared_service_interfaces.sql",
        "20261217001400_account_and_student_verification.sql",
        "20261220001500_finance_obligations_and_receipts.sql",
        "20261220001600_finance_verification_and_coverage.sql",
        "20261220001700_finance_relief_refunds_posting.sql",
        "20261220001800_finance_budgets_reports_exports.sql",
        "20261220001900_membership_lifecycle.sql",
        "20261220002000_membership_finance_integration.sql",
        "20261220002100_finance_audit_money_safety.sql",
        "20261220002200_finance_audit_callers_fees_holds.sql",
        "20261220002300_finance_audit_reconciliation_corrections.sql",
        "20261220002400_finance_audit_statements_exports.sql",
        "20261220002500_finance_audit_round2_refunds_fees.sql",
        "20261220002600_finance_audit_round2_frozen_statements.sql",
        "20261220002700_finance_audit_round3_refund_authority_balances.sql",
        "20261220002800_finance_audit_round4_refund_case_closure.sql",
        "20261220002900_finance_audit_round5_refund_lifecycle.sql",
        "20261220003000_roles_permissions_governance.sql",
        "20261220003100_account_lifecycle_and_privacy.sql",
        "20261220003200_identity_cross_package_contracts.sql",
        "20261220003300_identity_workspaces.sql",
        "20261221003400_identity_acceptance_corrections.sql",
        "20261226005000_comms_owner_and_announcements.sql",
        "20261226005100_comms_preferences_inbox_and_notices.sql",
        "20261226005200_comms_event_reminders.sql",
        "20261226005300_comms_contact_and_correspondence.sql",
        "20261226005400_comms_dispatch_integration.sql",
        "20261226005500_comms_final_acceptance.sql",
        "20261226005600_comms_terminal_corrections.sql",
        "20261226006000_content_foundation_and_cms.sql",
        "20261226006100_content_gallery_consent_media.sql",
        "20261226006200_content_profile_image_and_contracts.sql",
        "20261226006300_content_publication_and_delivery.sql",
        "20261226006400_content_review_and_access.sql",
        "20261226006500_content_album_management.sql",
        "20261229004000_events_owner_and_catalog.sql",
        "20261229004100_events_registrations_fifo_and_paid.sql",
        "20261229004200_events_attendance_feedback_certificates.sql",
    ]
    return files


def docker(*args, data=None, env=None):
    return subprocess.check_output([*DOCKER, *args], input=data, env=env, timeout=180).decode().strip()


def isolation(name):
    (info,) = json.loads(docker("inspect", name))
    host, bridge = info["HostConfig"], info["NetworkSettings"]
    assert info["Config"]["Labels"]["ldc.validation.task"] == "008-009"
    assert host["NetworkMode"] == "none" and not host["Privileged"]
    assert not host["PublishAllPorts"] and not host["PortBindings"] and not bridge["Ports"]
    assert docker("exec", name, "ls", "/sys/class/net") == "lo"
    return info


def build_test_image():
    # Only dependency metadata enters the build. Application code and tests are mounted
    # later, read-only, in a network-disabled container.
    with tempfile.TemporaryDirectory(prefix="ldc-008-deps-") as directory:
        context = Path(directory)
        (context / "pyproject.toml").write_bytes((ROOT / "backend/pyproject.toml").read_bytes())
        (context / "Dockerfile").write_text(
            f"FROM {PYTHON_IMAGE}\nWORKDIR /build\nCOPY pyproject.toml .\n"
            "RUN python -m pip install --no-cache-dir '.[test]'\nWORKDIR /suite\n",
            encoding="utf-8",
        )
        subprocess.run([*DOCKER, "build", "--tag", TEST_IMAGE, directory], check=True, timeout=300)


def migration_number(migration):
    """The team sequence number of a migration file: 20261220002500_x.sql -> 25."""
    return int(migration.name[8:14]) // 100


def upgrade_plan(migrations, *, upgrade=False, upgrade_from=None, stubs=False, comms_fixture_at=55):
    """Choose the baseline and the populated upgrade steps by migration number, never by list position.

    Returns (baseline, steps). Each step is ("migrate", files) or ("fixtures", files). A fixture group is
    loaded as soon as the migrations it needs are applied: right after the baseline when the baseline already
    has them, otherwise after applying the pending migrations up to the one it needs, in filename order.
    Migrations a baseline lacks but that are older than its newest one (for example 021-026 on a database
    that already has 030-032) are applied after the fixtures that the baseline already supports.
    """
    if upgrade:
        applied = {n for n in map(migration_number, migrations) if n <= 18}
    elif upgrade_from in {34, 56, 63, 64}:
        applied = {n for n in map(migration_number, migrations) if n <= upgrade_from}
    elif upgrade_from and upgrade_from >= 30:
        applied = {n for n in map(migration_number, migrations) if n <= 20 or 30 <= n <= upgrade_from}
    elif upgrade_from:
        applied = {n for n in map(migration_number, migrations) if n <= upgrade_from}
    else:
        applied = set(map(migration_number, migrations))
    baseline = [m for m in migrations if migration_number(m) in applied]
    pending = [m for m in migrations if migration_number(m) not in applied]
    groups = [(13, list(FOUNDATION_FIXTURES)), (18, list(MODULE_FIXTURES))]
    if stubs:
        groups.append((18, [MEMBERSHIP_CONTRACT_STUBS]))
    groups.append((19, [MEMBERSHIP_FIXTURE]))
    if not stubs:
        groups += [
            (30, [GOVERNANCE_FIXTURE]),
            (31, [LIFECYCLE_FIXTURE]),
            (32, [CROSS_PACKAGE_FIXTURE]),
            (34, [ACCEPTANCE_FIXTURE]),
            (comms_fixture_at, [COMMS_FIXTURE]),
        ]
    if not stubs and any(migration_number(m) >= 62 for m in migrations):
        groups.append((62, [CONTENT_FIXTURE]))
        groups.append((63, [CONTENT_FIXTURE.with_name("063_content_acceptance_fixture.sql")]))
    if upgrade_from in {13, 34, 56}:
        groups.insert(-2, (56, [CONTENT_FIXTURE.with_name("056_content_history.sql")]))
        groups.append((63, [CONTENT_FIXTURE.with_name("063_content_preservation.sql")]))
    if not stubs and any(migration_number(m) == 64 for m in migrations):
        if upgrade_from == 63:
            groups.append((63, [CONTENT_FIXTURE.with_name("063_before_correction.sql")]))
        groups.append((64, [CONTENT_FIXTURE.with_name("064_content_checks.sql")]))
    if not stubs and any(migration_number(m) == 65 for m in migrations):
        if upgrade_from == 64:
            groups.append((64, [CONTENT_FIXTURE.with_name("064_before_album_management.sql")]))
        groups.append((65, [CONTENT_FIXTURE.with_name("065_album_checks.sql")]))
    steps = []
    for needed, fixtures in groups:
        if needed not in applied:
            batch = [m for m in pending if migration_number(m) <= needed]
            pending = [m for m in pending if m not in batch]
            applied |= set(map(migration_number, batch))
            if batch:
                steps.append(("migrate", batch))
        assert needed in applied, f"Fixtures need migration {needed:03d}"
        steps.append(("fixtures", fixtures))
    if pending:
        steps.append(("migrate", pending))
    return baseline, steps


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="Build the pinned Python test image first")
    parser.add_argument("--case", help="Restrict pytest to a case expression")
    parser.add_argument(
        "--membership-contract-stubs",
        action="store_true",
        help="Run Package A component tests on 019 with disposable finance doubles",
    )
    parser.add_argument("--upgrade-from", type=int, choices=(13, 34, 56, 63, 64))
    parser.add_argument("--content-tests", action="store_true", help="Run every Package D PostgreSQL test")
    args = parser.parse_args()
    if args.upgrade_from and args.membership_contract_stubs:
        parser.error("Package D upgrade plans require the integrated schema")
    assert docker("context", "inspect", "desktop-linux", "--format", "{{.Endpoints.docker.Host}}") == (
        "npipe:////./pipe/dockerDesktopLinuxEngine"
    )
    assert docker("info", "--format", "{{.Name}} {{.OSType}}") == "docker-desktop linux"
    if args.build:
        build_test_image()
    nonce = secrets.token_hex(5)
    name = f"ldc-008-009-pg-{nonce}"
    tests = f"ldc-008-009-py-{nonce}"
    volume = f"ldc-008-009-socket-{nonce}"
    socket = "/ldc-socket"
    data = "/ldc-test/pg"
    password = secrets.token_hex(24)
    worker_password = secrets.token_hex(24)
    peer_password = secrets.token_hex(24)
    fixture_password = secrets.token_hex(24)
    key = secrets.token_hex(32)
    files = migration_files()
    if args.membership_contract_stubs:
        files = files[:19]

    def psql(source, *options):
        payload = source.encode("utf-8") if isinstance(source, str) else source
        return docker(
            "exec",
            "-i",
            "-u",
            "postgres",
            name,
            "psql",
            "-X",
            "-w",
            "-qAt",
            "-v",
            "ON_ERROR_STOP=1",
            "-h",
            socket,
            "-d",
            DATABASE,
            *options,
            "-f",
            "-",
            data=payload,
        )

    docker("volume", "create", "--label", "ldc.validation.task=008-009", volume)
    socket_mount = f"type=volume,src={volume},dst={socket}"
    created = []
    try:
        db_id = docker(
            "create",
            "--pull",
            "never",
            "--network",
            "none",
            "--label",
            "ldc.validation.task=008-009",
            "--tmpfs",
            "/ldc-test:rw,nosuid,nodev,size=1g",
            "--mount",
            socket_mount,
            "--name",
            name,
            "--entrypoint",
            "/bin/sh",
            DB_IMAGE,
            "-c",
            "exec sleep infinity",
        )
        created.append((name, db_id))
        docker("start", name)
        pg = isolation(name)
        assert set(pg["HostConfig"]["Tmpfs"]) == {"/ldc-test"}
        assert [(m["Name"], m["Destination"]) for m in pg["Mounts"]] == [(volume, socket)]
        docker("exec", name, "/bin/sh", "-ec", f"mkdir -m 700 {data}; chown postgres {data} {socket}")
        docker(
            "exec",
            "-u",
            "postgres",
            name,
            "initdb",
            "-D",
            data,
            "--auth-local=peer",
            "--auth-host=reject",
            "--locale=C",
            "--encoding=UTF8",
        )
        docker(
            "exec",
            "-u",
            "postgres",
            name,
            "/bin/sh",
            "-ec",
            f"printf 'local all ldc_runtime_test,ldc_worker_test,ldc_worker_peer,ldc_fixture_test scram-sha-256\\n' > {data}/pg_hba.test; "
            f"cat {data}/pg_hba.conf >> {data}/pg_hba.test; mv {data}/pg_hba.test {data}/pg_hba.conf",
        )
        docker(
            "exec",
            "-u",
            "postgres",
            name,
            "pg_ctl",
            "-D",
            data,
            "-l",
            "/ldc-test/postgres.log",
            "-o",
            f"-c listen_addresses='' -c unix_socket_directories={socket} -c cluster_name={name}",
            "-w",
            "start",
        )
        docker("exec", "-u", "postgres", name, "createdb", "-h", socket, DATABASE)
        target = psql(
            "SELECT current_database(), current_setting('cluster_name'), "
            "current_setting('server_version'), inet_server_addr() IS NULL;"
        )
        assert target == f"{DATABASE}|{name}|17.12|t", target
        print("Verified socket-only PostgreSQL 17.12 and isolated disposable target.", flush=True)
        psql(
            """
            CREATE ROLE anon NOLOGIN;
            CREATE ROLE authenticated NOLOGIN;
            CREATE ROLE service_role NOLOGIN BYPASSRLS;
            CREATE ROLE supabase_auth_admin NOLOGIN;
            CREATE SCHEMA storage;
            CREATE TABLE storage.buckets (id text PRIMARY KEY);
            CREATE TABLE storage.objects (id text PRIMARY KEY, bucket_id text REFERENCES storage.buckets);
            ALTER TABLE storage.buckets ENABLE ROW LEVEL SECURITY;
            ALTER TABLE storage.objects ENABLE ROW LEVEL SECURITY;
            CREATE SCHEMA extensions;
            CREATE EXTENSION pgcrypto WITH SCHEMA extensions;
        """,
            "-1",
        )
        baseline, steps = upgrade_plan(
            files, upgrade_from=args.upgrade_from, stubs=args.membership_contract_stubs
        )
        for file in baseline:
            content = file.read_bytes()
            psql(content, "-1")
            print("Executed", file.name, hashlib.sha256(content).hexdigest()[:12], flush=True)
        psql(
            "CREATE ROLE ldc_runtime_test LOGIN PASSWORD '" + password + "';\n"
            "GRANT ldc_app_runtime TO ldc_runtime_test;\n"
            "CREATE ROLE ldc_worker_test LOGIN PASSWORD '" + worker_password + "';\n"
            "CREATE ROLE ldc_worker_peer LOGIN PASSWORD '" + peer_password + "';\n"
            "GRANT ldc_worker_runtime TO ldc_worker_test,ldc_worker_peer;\n"
            "CREATE ROLE ldc_fixture_test LOGIN PASSWORD '" + fixture_password + "';\n"
            "INSERT INTO ldc_access.identity_trust (issuer,proof_key) VALUES "
            "('https://auth.fixture.invalid/auth/v1',decode('" + key + "','hex'));\n",
            "-1",
        )
        if args.upgrade_from in {13, 34}:
            psql(COMMS_FIXTURE.with_name("013c_legacy_contact_fixture.sql").read_bytes(), "-1")
        for kind, batch in steps:
            for file in batch:
                psql(file.read_bytes(), "-1")
                print(kind, file.name, flush=True)
        env = dict(
            os.environ,
            LDC_TEST_DATABASE_URL=f"postgresql+psycopg://ldc_runtime_test:{password}@/{DATABASE}?host={socket}",
            LDC_TEST_CONTEXT_KEY=key,
            LDC_TEST_CLUSTER=name,
            LDC_TEST_WORKER_URL=f"postgresql+psycopg://ldc_worker_test:{worker_password}@/{DATABASE}?host={socket}",
            LDC_TEST_PEER_URL=f"postgresql+psycopg://ldc_worker_peer:{peer_password}@/{DATABASE}?host={socket}",
            LDC_TEST_FIXTURE_URL=f"postgresql+psycopg://ldc_fixture_test:{fixture_password}@/{DATABASE}?host={socket}",
            PYTHONDONTWRITEBYTECODE="1",
        )
        if args.upgrade_from in {13, 34}:
            env["LDC_TEST_COMMS_LEGACY"] = "1"
        mounts = [
            f"type=bind,src={ROOT / 'backend' / file},dst=/suite/{file},readonly"
            for file in ("app", "tests", "pyproject.toml")
        ]
        test_id = docker(
            "create",
            "--pull",
            "never",
            "--network",
            "none",
            "--label",
            "ldc.validation.task=008-009",
            "--name",
            tests,
            "--mount",
            socket_mount + ",readonly",
            *(value for mount in mounts for value in ("--mount", mount)),
            *(
                value
                for k in (
                    "LDC_TEST_DATABASE_URL",
                    "LDC_TEST_CONTEXT_KEY",
                    "LDC_TEST_CLUSTER",
                    *(["LDC_TEST_COMMS_LEGACY"] if "LDC_TEST_COMMS_LEGACY" in env else []),
                    "LDC_TEST_WORKER_URL",
                    "LDC_TEST_PEER_URL",
                    "LDC_TEST_FIXTURE_URL",
                    "PYTHONDONTWRITEBYTECODE",
                )
                for value in ("--env", k)
            ),
            "--entrypoint",
            "/bin/sh",
            TEST_IMAGE,
            "-c",
            "exec sleep infinity",
            env=env,
        )
        created.append((tests, test_id))
        docker("start", tests)
        test_info = isolation(tests)
        assert all(not mount["RW"] for mount in test_info["Mounts"])
        options = ["-k", args.case] if args.case else []
        if args.content_tests:
            options.extend(["tests/modules/content", "-m", "postgres"])
        if args.membership_contract_stubs:
            options.append("tests/modules/identity/test_membership_lifecycle.py")
        result = subprocess.run(
            [
                *DOCKER,
                "exec",
                tests,
                "python",
                "-B",
                "-m",
                "pytest",
                "-q",
                "-p",
                "no:cacheprovider",
                *options,
            ],
            check=False,
            timeout=300,
        )
        result.check_returncode()
    finally:
        for container, identifier in reversed(created):
            observed = docker("inspect", container, "--format", "{{.Id}}")
            assert re.fullmatch(r"[a-f0-9]{64}", observed) and observed == identifier
            docker("rm", "-f", container)
        (evidence,) = json.loads(docker("volume", "inspect", volume))
        assert evidence["Name"] == volume and evidence["Labels"]["ldc.validation.task"] == "008-009"
        docker("volume", "rm", volume)
        print("Removed only the two task containers and their temporary socket volume.", flush=True)


if __name__ == "__main__":
    main()
