import time

import httpx
import pytest
from conftest import CONTEXT_KEY, ISSUER
from cryptography.hazmat.primitives.asymmetric import rsa

from app.core.config import Settings
from app.core.errors import ApiError
from app.security.authentication import SupabaseAuth


@pytest.fixture
async def auth(provider):
    settings = Settings(
        auth_enabled=True,
        database_url="postgresql+psycopg://runtime@127.0.0.1/fixture",
        issuer=ISSUER,
        publishable_key="sb_publishable_fixture",
        context_key=CONTEXT_KEY,
    )
    async with httpx.AsyncClient(transport=provider.transport) as client:
        yield SupabaseAuth(settings, client)


def header(token):
    return ["Bearer " + token]


@pytest.mark.parametrize("headers", [[], ["Basic x"], ["Bearer invalid"], ["Bearer a.b.c", "Bearer d.e.f"]])
async def test_missing_and_malformed_tokens(auth, headers):
    with pytest.raises(ApiError) as denied:
        await auth.authenticate(headers)
    assert denied.value.status == 401


@pytest.mark.parametrize(
    "extra",
    [
        {"exp": 1},
        {"iss": "https://other.invalid/auth/v1"},
        {"aud": "other"},
        {"role": "service_role"},
        {"sub": "invalid"},
        {"is_anonymous": True},
    ],
)
async def test_invalid_claims(auth, provider, extra):
    with pytest.raises(ApiError) as denied:
        await auth.authenticate(header(provider.state.token(extra=extra)))
    assert denied.value.status == 401


async def test_token_not_yet_valid(auth, provider):
    token = provider.state.token(extra={"nbf": int(time.time()) + 100})
    with pytest.raises(ApiError) as denied:
        await auth.authenticate(header(token))
    assert denied.value.status == 401


async def test_signature_and_rotation(auth, provider):
    valid = await auth.authenticate(header(provider.state.token()))
    assert valid.email == "fixture1@estin.dz" and valid.aal == "aal2"
    with pytest.raises(ApiError) as denied:
        await auth.authenticate(
            header(
                provider.state.token(
                    signing_key=rsa.generate_private_key(public_exponent=65537, key_size=2048)
                )
            )
        )
    assert denied.value.status == 401
    provider.state.add_key("fixture-rotated")
    await auth.authenticate(header(provider.state.token(kid="fixture-rotated")))
    assert provider.state.jwks_calls == 2
    provider.state.published = ["fixture-rotated"]
    auth.until = 0
    with pytest.raises(ApiError) as retired:
        await auth.authenticate(header(provider.state.token()))
    assert retired.value.status == 401


@pytest.mark.parametrize(
    "email,confirmed",
    [
        ("fixture1@estin.dz", None),
        ("fixture1@sub.estin.dz", "2020-01-01T00:00:00+00:00"),
        ("fixture1@estin.dz.other.invalid", "2020-01-01T00:00:00+00:00"),
    ],
)
async def test_authoritative_confirmation(auth, provider, email, confirmed):
    provider.state.emails[1] = (email, confirmed)
    with pytest.raises(ApiError) as denied:
        await auth.authenticate(header(provider.state.token(extra={"email": "fixture1@estin.dz"})))
    assert denied.value.status == 403


async def test_unavailable_key_and_amr(auth, provider):
    provider.state.unavailable = True
    with pytest.raises(ApiError) as down:
        await auth.authenticate(header(provider.state.token()))
    assert down.value.status == 503
    provider.state.unavailable = False
    auth.retry_after = 0
    actor = await auth.authenticate(
        header(
            provider.state.token(extra={"amr": [{"method": "token_refresh", "timestamp": int(time.time())}]})
        )
    )
    assert actor.mfa_at is None
