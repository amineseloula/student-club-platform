"""Run the disposable PostgreSQL suite on a Windows host with AF_UNIX support."""

import argparse
import os
import secrets
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from time import sleep
from urllib.parse import urlencode

from run_isolated_postgres import (
    ACCEPTANCE_FIXTURE,
    COMMS_FIXTURE,
    CROSS_PACKAGE_FIXTURE,
    DATABASE,
    FOUNDATION_FIXTURES,
    GOVERNANCE_FIXTURE,
    LIFECYCLE_FIXTURE,
    MEMBERSHIP_CONTRACT_STUBS,
    MEMBERSHIP_FIXTURE,
    MODULE_FIXTURES,
    ROOT,
    migration_files,
)

ROLES = {
    "LDC_TEST_DATABASE_URL": ("ldc_runtime_test", "ldc_app_runtime"),
    "LDC_TEST_WORKER_URL": ("ldc_worker_test", "ldc_worker_runtime"),
    "LDC_TEST_PEER_URL": ("ldc_worker_peer", "ldc_worker_runtime"),
    "LDC_TEST_FIXTURE_URL": ("ldc_fixture_test", None),
}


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
    elif upgrade_from == 34:
        applied = {n for n in map(migration_number, migrations) if n <= 34}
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
    parser.add_argument("--bin", type=Path, required=True, help="Native PostgreSQL bin directory")
    parser.add_argument("--case", help="Restrict pytest to a case expression")
    browsers = parser.add_mutually_exclusive_group()
    browsers.add_argument(
        "--identity-browser",
        action="store_true",
        help="Run Package A browser tests against the disposable API",
    )
    browsers.add_argument(
        "--communications-browser",
        action="store_true",
        help="Run Package C browser tests against the disposable API and synthetic worker",
    )
    upgrade = parser.add_mutually_exclusive_group()
    upgrade.add_argument(
        "--upgrade",
        action="store_true",
        help="Populate migration 018 before upgrading",
    )
    upgrade.add_argument(
        "--upgrade-from",
        type=int,
        choices=(13, 19, 20, 30, 31, 32, 33, 34),
        help="Populate a selected baseline before upgrading (034 includes all integrated A/E migrations)",
    )
    parser.add_argument(
        "--membership-contract-stubs",
        action="store_true",
        help="Run Package A component tests on 019 with disposable finance doubles",
    )
    upgrade.add_argument(
        "--communications-upgrade-from",
        type=int,
        choices=(54, 55),
        help="Exercise registration delivery and publication across a populated Package C cutover",
    )
    args = parser.parse_args()
    browser = args.identity_browser or args.communications_browser
    if browser and (args.case or args.membership_contract_stubs):
        parser.error("Browser integration requires the complete schema and its own test selection")
    if os.name != "nt":
        parser.error("Use run_isolated_postgres.py on platforms with the Docker test environment")
    pg = args.bin.resolve(strict=True)
    migrations = migration_files()
    forward = args.communications_upgrade_from
    if forward:
        if browser or args.case or args.membership_contract_stubs:
            parser.error("The Package C cutover runs its own worker and lifecycle cases")
        cutover = {migration_number(m): m for m in migrations if 55 <= migration_number(m) <= 56}
        migrations = [m for m in migrations if migration_number(m) <= 54]
    if args.membership_contract_stubs and args.upgrade_from in {20, 30, 31, 32, 33}:
        parser.error("The membership contract doubles apply only through migration 019")
    if args.membership_contract_stubs:
        migrations = [m for m in migrations if migration_number(m) <= 19]
    baseline, steps = upgrade_plan(
        migrations,
        upgrade=args.upgrade,
        upgrade_from=args.upgrade_from,
        stubs=args.membership_contract_stubs,
        comms_fixture_at=54 if forward else 55,
    )
    cache = ROOT / ".cache"
    cache.mkdir(exist_ok=True)
    nonce = secrets.token_hex(5)
    cluster = f"ldc-008-009-pg-{nonce}"
    admin_secret = secrets.token_hex(24)
    proof_key = secrets.token_hex(32)
    port = 55483
    with TemporaryDirectory(prefix="013a-", dir=cache) as parent:
        # A short, known AF_UNIX pathname is needed on Windows.
        scratch = (cache / f"013a-pg-{nonce}").resolve()
        assert scratch.parent == cache.resolve() and not scratch.exists()
        scratch.mkdir()
        # TemporaryDirectory handles the cluster files. The socket is the only file created in scratch.
        data = (Path(parent) / "data").resolve()
        password_file = Path(parent) / "init-password"
        password_file.write_text(admin_secret + "\n", encoding="ascii")
        subprocess.run(
            [
                pg / "initdb.exe",
                "-D",
                data,
                "-U",
                "postgres",
                "--auth-local=scram-sha-256",
                "--auth-host=reject",
                "--locale=C",
                "--encoding=UTF8",
                f"--pwfile={password_file}",
            ],
            check=True,
            timeout=45,
            stdout=subprocess.DEVNULL,
        )
        password_file.unlink()
        env = dict(os.environ, PGPASSWORD=admin_secret)
        client = [
            pg / "psql.exe",
            "-X",
            "-w",
            "-qAt",
            "-v",
            "ON_ERROR_STOP=1",
            "-h",
            scratch.as_posix(),
            "-p",
            str(port),
            "-U",
            "postgres",
        ]

        def psql(sql, *, database=DATABASE, atomic=True):
            return (
                subprocess.check_output(
                    [*client, "-d", database, *(["-1"] if atomic else []), "-f", "-"],
                    input=sql.encode("utf-8") if isinstance(sql, str) else sql,
                    env=env,
                    timeout=30,
                )
                .decode()
                .strip()
            )

        with (Path(parent) / "postgres.log").open("wb") as log:
            server = subprocess.Popen(
                [
                    pg / "postgres.exe",
                    "-D",
                    data,
                    "-p",
                    str(port),
                    "-c",
                    "listen_addresses=",
                    "-c",
                    f"unix_socket_directories={scratch.as_posix()}",
                    "-c",
                    f"cluster_name={cluster}",
                ],
                stdout=log,
                stderr=subprocess.STDOUT,
                creationflags=subprocess.CREATE_NO_WINDOW,
            )
            try:
                ready = subprocess.run(
                    [pg / "pg_isready.exe", "-h", scratch.as_posix(), "-p", str(port)],
                    stdout=subprocess.DEVNULL,
                    timeout=3,
                    check=False,
                )
                for _ in range(30):
                    if ready.returncode == 0 or server.poll() is not None:
                        break
                    ready = subprocess.run(
                        [pg / "pg_isready.exe", "-t", "1", "-h", scratch.as_posix(), "-p", str(port)],
                        stdout=subprocess.DEVNULL,
                        timeout=3,
                        check=False,
                    )
                    if ready.returncode:
                        sleep(0.1)
                ready.check_returncode()
                expected = f"postgres|{cluster}|t"
                check = (
                    "SELECT current_database(), current_setting('cluster_name'), "
                    "inet_server_addr() IS NULL AND current_setting('listen_addresses') = '';"
                )
                assert psql(check, database="postgres") == expected
                psql(f"CREATE DATABASE {DATABASE};", database="postgres", atomic=False)
                assert psql(check) == f"{DATABASE}|{cluster}|t"
                version = psql("SHOW server_version;")
                print(
                    f"Verified disposable PostgreSQL {version} with a local Unix socket and TCP disabled.",
                    flush=True,
                )
                psql("""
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
                """)

                def migrate(batch, message):
                    for migration in batch:
                        psql(migration.read_bytes())
                        print(message, migration.name, flush=True)

                migrate(baseline, "Executed")
                test_env = dict(os.environ, LDC_TEST_CONTEXT_KEY=proof_key, LDC_TEST_CLUSTER=cluster)
                if args.upgrade_from in {13, 34}:
                    psql(COMMS_FIXTURE.with_name("013c_legacy_contact_fixture.sql").read_bytes())
                    test_env["LDC_TEST_COMMS_LEGACY"] = "1"
                for variable, (role, group) in ROLES.items():
                    password = secrets.token_hex(24)
                    psql(
                        f"CREATE ROLE {role} LOGIN PASSWORD '{password}';"
                        + (f"GRANT {group} TO {role};" if group else "")
                    )
                    query = urlencode({"host": scratch.as_posix()})
                    test_env[variable] = f"postgresql+psycopg://{role}:{password}@:{port}/{DATABASE}?{query}"
                psql(
                    "INSERT INTO ldc_access.identity_trust (issuer,proof_key) VALUES "
                    f"('https://auth.fixture.invalid/auth/v1',decode('{proof_key}','hex'));"
                )
                # Fixtures load at migration-number boundaries (see upgrade_plan), never at list positions.
                for kind, files in steps:
                    if kind == "migrate":
                        migrate(files, "Upgraded populated disposable baseline with")
                    else:
                        for fixture in files:
                            psql(fixture.read_bytes())
                if forward:
                    from communications_upgrade import verify_cutover

                    verify_cutover(forward, cutover, psql, test_env, ROOT / "backend")
                    return
                options = ["-k", args.case] if args.case else []
                if args.membership_contract_stubs:
                    options.append("tests/modules/identity/test_membership_lifecycle.py")
                if args.communications_browser:
                    options.append("--communications")
                test_driver = (
                    "import sys, runpy; sys.path.insert(0, 'tests'); runpy.run_path('tests/run_identity_browser.py', run_name='__main__')"
                    if browser
                    else "import asyncio, sys, pytest; asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy()); "
                    "raise SystemExit(pytest.main(sys.argv[1:]))"
                )
                subprocess.run(
                    [
                        sys.executable,
                        "-B",
                        "-c",
                        test_driver,
                        *([] if browser else ["-q", "-p", "no:cacheprovider"]),
                        *options,
                    ],
                    cwd=ROOT / "backend",
                    env=test_env,
                    # The complete suite took 121-138 s on Windows in the independent review; keep headroom.
                    timeout=240 if browser else 300,
                    check=True,
                )
            finally:
                if server.poll() is None:
                    subprocess.run(
                        [pg / "pg_ctl.exe", "-D", data, "-m", "fast", "stop"], check=True, timeout=30
                    )
                    server.wait(timeout=15)
                scratch.rmdir()


if __name__ == "__main__":
    main()
