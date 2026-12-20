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

from run_isolated_postgres import DATABASE, ROOT

ROLES = {
    "LDC_TEST_DATABASE_URL": ("ldc_runtime_test", "ldc_app_runtime"),
    "LDC_TEST_WORKER_URL": ("ldc_worker_test", "ldc_worker_runtime"),
    "LDC_TEST_PEER_URL": ("ldc_worker_peer", "ldc_worker_runtime"),
    "LDC_TEST_FIXTURE_URL": ("ldc_fixture_test", None),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin", type=Path, required=True, help="Native PostgreSQL bin directory")
    parser.add_argument("--case", help="Restrict pytest to a case expression")
    parser.add_argument(
        "--upgrade",
        action="store_true",
        help="Load populated migration 014 before applying the membership migration",
    )
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Use run_isolated_postgres.py on platforms with the Docker test environment")
    pg = args.bin.resolve(strict=True)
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
                print("Verified disposable PostgreSQL with a local Unix socket and TCP disabled.", flush=True)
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
                migrations = sorted((ROOT / "supabase/migrations").glob("*.sql"))
                baseline = [migration for migration in migrations if migration.name < "20261220001900"]
                for migration in baseline if args.upgrade else migrations:
                    psql(migration.read_bytes())
                    print("Executed", migration.name, flush=True)
                test_env = dict(os.environ, LDC_TEST_CONTEXT_KEY=proof_key, LDC_TEST_CLUSTER=cluster)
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
                fixtures = ROOT / "backend/tests/integration"
                for file in ("008_009_fixture.sql", "010_011_fixture.sql"):
                    psql((fixtures / file).read_bytes())
                identity_fixtures = ROOT / "backend/tests/modules/identity"
                psql((identity_fixtures / "013a_identity_fixture.sql").read_bytes())
                finance_fixture = (identity_fixtures / "013a_membership_finance_fixture.sql").read_bytes()
                if args.upgrade:
                    # Prove the membership migration coexists with preinstalled Package E functions.
                    psql(finance_fixture)
                    for migration in migrations[len(baseline) :]:
                        psql(migration.read_bytes())
                        print("Upgraded populated disposable baseline with", migration.name, flush=True)
                else:
                    # Installing E with plain CREATE also detects namespace collisions after clean replay.
                    psql(finance_fixture)
                psql((identity_fixtures / "013a_membership_fixture.sql").read_bytes())
                options = ["-k", args.case] if args.case else []
                subprocess.run(
                    [
                        sys.executable,
                        "-B",
                        "-c",
                        "import asyncio, sys, pytest; asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy()); "
                        "raise SystemExit(pytest.main(sys.argv[1:]))",
                        "-q",
                        "-p",
                        "no:cacheprovider",
                        *options,
                    ],
                    cwd=ROOT / "backend",
                    env=test_env,
                    timeout=150,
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
