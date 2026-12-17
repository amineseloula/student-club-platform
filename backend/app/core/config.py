"""Validated settings for independent local, staging and production instances."""

from ipaddress import ip_network
from pathlib import PureWindowsPath
from typing import Literal
from urllib.parse import urlsplit

from pydantic import Field, SecretStr, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="LDC_", hide_input_in_errors=True)

    environment: Literal["local", "staging", "production"] = "local"
    database_url: SecretStr | None = None
    worker_database_url: SecretStr | None = None
    pool_mode: Literal["direct", "session"] = "direct"
    pool_size: int = Field(default=4, ge=1, le=30)
    pool_overflow: int = Field(default=0, ge=0, le=20)
    io_timeout_seconds: float = Field(default=4, gt=0, le=30)
    auth_enabled: bool = False
    # Hosted activation remains separately approved under Q26/Q27/Q37.
    issuer: str | None = None
    publishable_key: SecretStr | None = None
    context_key: SecretStr | None = None
    jwt_algorithms: tuple[Literal["RS256", "ES256"], ...] = ("RS256", "ES256")
    jwks_ttl_seconds: int = Field(default=120, ge=10, le=600)
    cors_origins: tuple[str, ...] = ()
    trusted_proxies: tuple[str, ...] = ()
    docs_password: SecretStr | None = None
    max_body_bytes: int = Field(default=1_048_576, ge=1, le=16_777_216)
    rate_limit: int = Field(default=120, ge=1)
    rate_window_seconds: int = Field(default=60, ge=1, le=3600)
    rate_max_clients: int = Field(default=5000, ge=1, le=100_000)

    @model_validator(mode="after")
    def security_boundaries(self) -> "Settings":
        if self.worker_database_url and self.environment != "local":
            raise ValueError("Worker activation is restricted to local synthetic development")
        for credential in (self.database_url, self.worker_database_url):
            if credential is None:
                continue
            try:
                url = make_url(credential.get_secret_value())
            except Exception:
                raise ValueError("Invalid runtime database configuration") from None
            if (
                url.drivername != "postgresql+psycopg"
                or not url.username
                or url.username.split(".")[0] in {"postgres", "service_role", "supabase_admin"}
                or url.port == 6543
            ):
                raise ValueError("A restricted PostgreSQL psycopg runtime connection is required")
            # Only reviewed libpq parameters. No startup options, hosts overriding the URL,
            # fallback credentials, or alternative paths supplied through the DSN query.
            if set(url.query) - {"sslmode", "sslrootcert", "host"}:
                raise ValueError("Unexpected runtime database connection parameter")
            if self.environment == "local":
                host = url.query.get("host")
                if host is not None and (
                    not isinstance(host, str)
                    or not (
                        host.startswith("/")
                        or (len(host) > 2 and host[1:3] == ":/" and PureWindowsPath(host).is_absolute())
                    )
                ):
                    raise ValueError("An explicit local socket path is required in the query host")
                if (
                    credential is self.worker_database_url
                    and host is None
                    and url.host
                    not in {
                        "localhost",
                        "127.0.0.1",
                        "::1",
                    }
                ):
                    raise ValueError("A synthetic worker requires a local database")
            elif (
                "host" in url.query
                or not url.host
                or url.query.get("sslmode") != "verify-full"
                or not isinstance(url.query.get("sslrootcert"), str)
            ):
                raise ValueError("Hosted PostgreSQL requires TLS certificate and hostname verification")

        if self.environment != "local" and (self.auth_enabled or self.docs_password):
            raise ValueError("Hosted authentication and development documentation are disabled")
        if self.auth_enabled:
            if not self.issuer or not self.publishable_key or not self.context_key or not self.database_url:
                raise ValueError("Authentication requires all trusted runtime settings")
            runtime_url = make_url(self.database_url.get_secret_value())
            if "host" not in runtime_url.query and runtime_url.host not in {"localhost", "127.0.0.1", "::1"}:
                raise ValueError("Local authentication requires a Unix socket or loopback database")
            issuer = urlsplit(self.issuer)
            if (
                issuer.scheme != "https"
                or not issuer.hostname
                or issuer.username
                or issuer.password
                or issuer.path != "/auth/v1"
                or issuer.query
                or issuer.fragment
                or len(self.issuer) > 256
                or not self.jwt_algorithms
            ):
                raise ValueError("A trusted HTTPS Supabase Auth issuer and signing algorithms are required")
            key = self.publishable_key.get_secret_value()
            if not key.startswith("sb_publishable_"):
                raise ValueError("A Supabase publishable key is required")
            try:
                raw = bytes.fromhex(self.context_key.get_secret_value())
            except ValueError:
                raise ValueError("Invalid transaction proof key format") from None
            if len(raw) != 32:
                raise ValueError("The transaction proof key must contain 32 bytes")
        if self.docs_password and len(self.docs_password.get_secret_value()) < 16:
            raise ValueError("Development documentation requires a password of at least 16 characters")
        for address in self.trusted_proxies:
            network = ip_network(address, strict=False)
            if network.prefixlen == 0:
                raise ValueError("A trusted proxy must identify a specific host or subnet")
        for value in self.cors_origins:
            parsed = urlsplit(value)
            if (
                parsed.scheme not in ("http", "https")
                or not parsed.hostname
                or parsed.username
                or parsed.password
                or parsed.path
                or parsed.query
                or parsed.fragment
                or "*" in value
                or not value.isascii()
                or (self.environment != "local" and parsed.scheme != "https")
            ):
                raise ValueError("CORS origins must be exact origins for this environment")
        return self
