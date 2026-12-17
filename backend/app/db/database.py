"""Bounded PostgreSQL runtime connections and transaction-scoped signed identity."""

import asyncio
import hashlib
import hmac
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncConnection, AsyncEngine, create_async_engine

from app.core.config import Settings
from app.core.errors import forbidden, unavailable
from app.security.authentication import VerifiedIdentity
from app.security.authorization import Actor, ActorFacts

ROLE_CHECK = text("""
SELECT r.rolcanlogin AND current_user = session_user
   AND NOT (r.rolsuper OR r.rolbypassrls OR r.rolcreatedb OR r.rolcreaterole OR r.rolreplication)
   AND pg_catalog.pg_has_role(r.oid, to_regrole(:runtime_group), 'USAGE')
   AND NOT EXISTS (
       SELECT 1 FROM pg_catalog.pg_roles other
       WHERE other.oid <> r.oid AND other.rolname <> :runtime_group
         AND pg_catalog.pg_has_role(r.oid, other.oid, 'MEMBER')
   )
   AND NOT pg_catalog.has_database_privilege(r.oid, current_database(), 'CREATE')
   AND NOT EXISTS (
     SELECT 1 FROM pg_catalog.pg_namespace n
     WHERE n.nspname LIKE 'ldc%' AND
       (n.nspowner = r.oid OR pg_catalog.has_schema_privilege(r.oid, n.oid, 'CREATE'))
   )
FROM pg_catalog.pg_roles r WHERE r.rolname = current_user
""")
APPLICATION_SCOPE = "ldc-identity-v1"


def signed_context(
    secret: bytes, issuer: str, identity: VerifiedIdentity, pid: int, transaction: str, epoch: int
) -> str:
    descriptor = "\n".join(
        (
            APPLICATION_SCOPE,
            issuer,
            str(identity.subject),
            identity.email,
            str(pid),
            transaction,
            str(epoch),
        )
    )
    return hmac.new(secret, descriptor.encode("utf-8"), hashlib.sha256).hexdigest()


class Database:
    def __init__(self, settings: Settings, *, worker: bool = False) -> None:
        self.settings = settings
        self.worker = worker
        self.runtime_group = "ldc_worker_runtime" if worker else "ldc_app_runtime"
        self.engine: AsyncEngine | None = None
        credential = settings.worker_database_url if worker else settings.database_url
        if credential:
            self.engine = create_async_engine(
                credential.get_secret_value(),
                pool_size=settings.pool_size,
                max_overflow=settings.pool_overflow,
                pool_timeout=settings.io_timeout_seconds,
                pool_pre_ping=True,
                pool_recycle=300,
                hide_parameters=True,
                connect_args={
                    "connect_timeout": max(1, int(settings.io_timeout_seconds)),
                    "prepare_threshold": None,
                    "application_name": "ldc-fastapi",
                },
            )

    @asynccontextmanager
    async def transaction(self) -> AsyncIterator[AsyncConnection]:
        if self.engine is None:
            raise unavailable()
        try:
            async with self.engine.begin() as connection:
                async with asyncio.timeout(self.settings.io_timeout_seconds):
                    timeout = f"{int(self.settings.io_timeout_seconds * 1000)}ms"
                    await connection.execute(
                        text("SELECT pg_catalog.set_config('statement_timeout', :timeout, true)"),
                        {"timeout": timeout},
                    )
                    if await connection.scalar(ROLE_CHECK, {"runtime_group": self.runtime_group}) is not True:
                        raise unavailable()
                    yield connection
        except (SQLAlchemyError, TimeoutError, OSError):
            raise unavailable() from None

    async def ready(self) -> None:
        async with self.transaction() as connection:
            if (
                not self.worker
                and self.settings.auth_enabled
                and await connection.scalar(
                    text("""
                SELECT pg_catalog.has_function_privilege(
                    current_user, pg_catalog.to_regprocedure(
                        'ldc_access.current_actor(text,uuid,text,bigint,text)'
                    ), 'EXECUTE'
                )
            """)
                )
                is not True
            ):
                raise unavailable()

    async def actor_parameters(
        self, connection: AsyncConnection, identity: VerifiedIdentity, *, operation: str | None = None
    ) -> dict:
        secret = self.settings.context_key
        issuer = self.settings.issuer
        if self.worker or secret is None or issuer is None:
            raise unavailable()
        challenge = (
            await connection.execute(
                text("""
            SELECT pg_catalog.pg_backend_pid() AS pid,
                   pg_catalog.pg_current_xact_id()::text AS xid,
                   floor(extract(epoch FROM pg_catalog.clock_timestamp()))::bigint AS epoch
        """)
            )
        ).one()
        key = bytes.fromhex(secret.get_secret_value())
        proof = signed_context(
            key,
            issuer,
            identity,
            challenge.pid,
            challenge.xid,
            challenge.epoch,
        )
        parameters = {
            "issuer": issuer,
            "subject": str(identity.subject),
            "email": identity.email,
            "epoch": challenge.epoch,
            "proof": proof,
        }
        if operation is not None:
            if identity.email_confirmed_at is None:
                raise forbidden()
            confirmed = int(identity.email_confirmed_at.timestamp())
            descriptor = f"ldc-identity-command-v1\n{proof}\n{operation}\n{confirmed}\n{identity.aal}"
            parameters.update(
                confirmed=confirmed,
                aal=identity.aal,
                assurance=hmac.new(key, descriptor.encode("utf-8"), hashlib.sha256).hexdigest(),
            )
        return parameters

    async def resolve(self, connection: AsyncConnection, identity: VerifiedIdentity) -> Actor:
        data = await connection.scalar(
            text("""
            SELECT ldc_access.current_actor(:issuer, CAST(:subject AS uuid), :email, :epoch, :proof)
        """),
            await self.actor_parameters(connection, identity),
        )
        if data is None:
            raise forbidden()
        return Actor(identity, ActorFacts.model_validate(data))

    async def close(self) -> None:
        if self.engine is not None:
            await self.engine.dispose()
