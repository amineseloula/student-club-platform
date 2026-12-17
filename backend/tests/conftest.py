"""Synthetic Supabase JWT and live user-endpoint doubles for the local test suite."""

import json
import os
import re
import time
from datetime import UTC, datetime
from types import SimpleNamespace
from uuid import UUID

import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from sqlalchemy import text
from sqlalchemy.engine import make_url

from app.core.config import Settings
from app.db.database import Database
from app.security.authentication import VerifiedIdentity

ISSUER = "https://auth.fixture.invalid/auth/v1"
CONTEXT_KEY = "ab" * 32


def fixture_id(n: int) -> UUID:
    return UUID(f"00000000-0000-4000-8000-{n:012d}")


class Provider:
    def __init__(self):
        self.keys = {}
        self.published = []
        self.emails = {}
        self.jwks_calls = 0
        self.unavailable = False
        self.add_key("fixture-primary")

    def add_key(self, name):
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        self.keys[name] = key
        self.published.append(name)

    def token(self, subject=1, *, kid="fixture-primary", signing_key=None, extra=None):
        now = int(time.time())
        claims = {
            "iss": ISSUER,
            "aud": "authenticated",
            "sub": str(fixture_id(subject)),
            "iat": now,
            "exp": now + 300,
            "session_id": str(fixture_id(8000 + subject)),
            "role": "authenticated",
            "aal": "aal2",
            "amr": [{"method": "totp", "timestamp": now - 20}],
            "is_anonymous": False,
            "user_metadata": {"is_admin": True, "email_verified": True},
        } | (extra or {})
        return jwt.encode(claims, signing_key or self.keys[kid], algorithm="RS256", headers={"kid": kid})

    def __call__(self, request):
        if request.url.path.endswith("/.well-known/jwks.json"):
            self.jwks_calls += 1
            if self.unavailable:
                return httpx.Response(503)
            keys = [
                json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(self.keys[name].public_key()))
                | {"kid": name, "alg": "RS256", "use": "sig"}
                for name in self.published
            ]
            return httpx.Response(200, json={"keys": keys})
        assert request.url.path == "/auth/v1/user"
        assert request.headers["apikey"] == "sb_publishable_fixture"
        token = request.headers["Authorization"].split(" ")[1]
        subject = UUID(jwt.decode(token, options={"verify_signature": False})["sub"])
        number = int(str(subject).split("-")[-1])
        email, timestamp = self.emails.get(number, (f"fixture{number}@estin.dz", "2020-01-01T00:00:00+00:00"))
        return httpx.Response(
            200,
            json={
                "id": str(subject),
                "email": email,
                "email_confirmed_at": timestamp,
                "is_anonymous": False,
            },
        )


@pytest.fixture
def provider():
    instance = Provider()
    return SimpleNamespace(state=instance, transport=httpx.MockTransport(instance))


def verified(n, aal="aal2"):
    return VerifiedIdentity(
        fixture_id(n), fixture_id(8000 + n), f"fixture{n}@estin.dz", aal, datetime.now(UTC)
    )


@pytest.fixture
async def target():
    url = os.environ.get("LDC_TEST_DATABASE_URL")
    key = os.environ.get("LDC_TEST_CONTEXT_KEY")
    cluster = os.environ.get("LDC_TEST_CLUSTER")
    if not url or not key or not cluster:
        pytest.skip("Requires the guarded disposable socket-only PostgreSQL runner")
    assert re.fullmatch(r"ldc-008-009-pg-[a-f0-9]{10}", cluster)
    parsed = make_url(url)
    assert parsed.username == "ldc_runtime_test" and parsed.database == "ldc_008_009_validation"
    socket = parsed.query.get("host", "")
    assert parsed.host is None and set(parsed.query) == {"host"}
    assert socket == "/ldc-socket" or re.fullmatch(r"[A-Za-z]:/.+/\.cache/013a-pg-[a-f0-9]{10}", socket)
    settings = Settings(
        database_url=url,
        auth_enabled=True,
        issuer=ISSUER,
        publishable_key="sb_publishable_fixture",
        context_key=key,
        pool_size=1,
    )
    db = Database(settings)
    try:
        async with db.transaction() as conn:
            true_target = (
                await conn.execute(
                    text("""
                SELECT current_database(), current_setting('cluster_name'),
                       inet_server_addr() IS NULL AND current_setting('listen_addresses') = ''
            """)
                )
            ).one()
            assert tuple(true_target) == ("ldc_008_009_validation", cluster, True)
        yield settings, db
    finally:
        await db.close()
