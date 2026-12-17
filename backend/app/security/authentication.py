"""Validate a Supabase user token before consulting the live Auth user record."""

import asyncio
import re
import time
from dataclasses import dataclass
from datetime import UTC, datetime
from uuid import UUID

import httpx
import jwt

from app.core.config import Settings
from app.core.errors import forbidden, unauthenticated, unavailable

KEY_ID = re.compile(r"[A-Za-z0-9._-]{1,128}")
EMAIL = re.compile(r"[A-Za-z0-9.!#$%&'*+/=?^_\x60{|}~-]{1,64}@estin\.dz", re.ASCII | re.IGNORECASE)


@dataclass(frozen=True)
class VerifiedIdentity:
    subject: UUID
    session_id: UUID
    email: str
    aal: str
    mfa_at: datetime | None
    email_confirmed_at: datetime | None = None


class SupabaseAuth:
    def __init__(self, settings: Settings, client: httpx.AsyncClient) -> None:
        self.settings = settings
        self.client = client
        self.keys: dict[tuple[str, str], jwt.PyJWK] = {}
        self.until = 0.0
        self.last_unknown_refresh = float("-inf")
        self.retry_after = 0.0
        self.lock = asyncio.Lock()

    async def key(self, kid: str, alg: str) -> jwt.PyJWK:
        lookup = (kid, alg)
        async with self.lock:
            now = time.monotonic()
            fresh = now < self.until
            if fresh and lookup in self.keys:
                return self.keys[lookup]
            if now < self.retry_after:
                raise unavailable()
            if fresh and now - self.last_unknown_refresh < 5:
                raise unauthenticated()
            if fresh:
                self.last_unknown_refresh = now
            await self.refresh()
            if lookup not in self.keys:
                raise unauthenticated()
            return self.keys[lookup]

    async def refresh(self) -> None:
        try:
            response = await self.client.get(f"{self.settings.issuer}/.well-known/jwks.json")
            response.raise_for_status()
            entries = response.json()["keys"]
            if not isinstance(entries, list) or len(entries) > 32:
                raise ValueError("Unexpected JWKS shape")
            keys = {}
            for jwk in entries:
                if not isinstance(jwk, dict):
                    raise ValueError("Unexpected signing key")
                identifier, algorithm = jwk.get("kid"), jwk.get("alg")
                if (
                    algorithm not in self.settings.jwt_algorithms
                    or not isinstance(identifier, str)
                    or not KEY_ID.fullmatch(identifier)
                    or jwk.get("use", "sig") != "sig"
                    or jwk.get("d") is not None
                ):
                    continue
                pair = (identifier, algorithm)
                if pair in keys:
                    raise ValueError("Duplicate signing key")
                parsed = jwt.PyJWK.from_dict(jwk, algorithm=algorithm)
                if algorithm == "RS256" and getattr(parsed.key, "key_size", 0) < 2048:
                    continue
                if algorithm == "ES256" and jwk.get("crv") != "P-256":
                    continue
                keys[pair] = parsed
            self.keys = keys
            self.until = time.monotonic() + self.settings.jwks_ttl_seconds
        except (httpx.HTTPError, jwt.PyJWTError, KeyError, ValueError, TypeError):
            self.retry_after = time.monotonic() + 3
            raise unavailable() from None

    async def ready(self) -> None:
        async with self.lock:
            if time.monotonic() >= self.until:
                if time.monotonic() < self.retry_after:
                    raise unavailable()
                await self.refresh()
            if not self.keys:
                raise unavailable()

    async def authenticate(self, headers: list[str]) -> VerifiedIdentity:
        if not self.settings.auth_enabled:
            raise unavailable()
        if len(headers) != 1 or len(headers[0]) > 8192:
            raise unauthenticated()
        fields = headers[0].split()
        if len(fields) != 2 or fields[0].lower() != "bearer" or fields[1].count(".") != 2:
            raise unauthenticated()
        token = fields[1]
        try:
            header = jwt.get_unverified_header(token)
            kid, alg = header.get("kid"), header.get("alg")
            if (
                alg not in self.settings.jwt_algorithms
                or not isinstance(kid, str)
                or not KEY_ID.fullmatch(kid)
                or any(k in header for k in ("crit", "jku", "jwk", "x5u"))
            ):
                raise unauthenticated()
            key = await self.key(kid, alg)
            claims = jwt.decode(
                token,
                key.key,
                algorithms=[alg],
                issuer=self.settings.issuer,
                audience="authenticated",
                leeway=5,
                options={
                    "require": ["iss", "sub", "aud", "exp", "iat", "session_id"],
                    "strict_aud": True,
                },
            )
            if (
                any(type(claims[k]) is not int for k in ("iat", "exp"))
                or ("nbf" in claims and type(claims["nbf"]) is not int)
                or claims["exp"] <= claims["iat"]
                or claims.get("role") != "authenticated"
                or claims.get("is_anonymous") is not False
                or not isinstance(claims["session_id"], str)
            ):
                raise unauthenticated()
            subject, session = UUID(claims["sub"]), UUID(claims["session_id"])
            if not subject.int or not session.int:
                raise unauthenticated()
        except (jwt.PyJWTError, ValueError, TypeError, OverflowError):
            raise unauthenticated() from None

        # User-editable metadata and JWT email/roles do not authorize database access.
        assert self.settings.publishable_key is not None
        try:
            response = await self.client.get(
                f"{self.settings.issuer}/user",
                headers={
                    "apikey": self.settings.publishable_key.get_secret_value(),
                    "Authorization": f"Bearer {token}",
                },
            )
            if response.status_code in (401, 403, 404):
                raise unauthenticated()
            response.raise_for_status()
            user = response.json()
            if UUID(user["id"]) != subject or user.get("is_anonymous") is not False:
                raise unauthenticated()
            email, confirmed = user.get("email"), user.get("email_confirmed_at")
            if not isinstance(email, str) or not EMAIL.fullmatch(email) or not isinstance(confirmed, str):
                raise forbidden()
            try:
                verified_at = datetime.fromisoformat(confirmed)
            except ValueError:
                raise forbidden() from None
            if verified_at.tzinfo is None or verified_at > datetime.now(UTC):
                raise forbidden()
        except (httpx.HTTPError, KeyError, ValueError, TypeError, AttributeError):
            raise unavailable() from None
        aal = "aal2" if claims.get("aal") == "aal2" else "aal1"
        methods = claims.get("amr")
        instants = (
            [
                item["timestamp"]
                for item in methods
                if isinstance(item, dict)
                and item.get("method") == "totp"
                and type(item.get("timestamp")) is int
                and 0 < item["timestamp"] <= claims["iat"]
            ]
            if isinstance(methods, list) and aal == "aal2"
            else []
        )
        mfa_at = datetime.fromtimestamp(max(instants), UTC) if instants else None
        return VerifiedIdentity(subject, session, email.lower(), aal, mfa_at, verified_at)
