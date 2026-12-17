"""Reusable route dependencies for the identity and authorization boundary."""

from collections.abc import AsyncIterator
from typing import Annotated
from uuid import UUID

from fastapi import Depends, Request
from fastapi.security import HTTPBearer
from sqlalchemy.ext.asyncio import AsyncConnection

from app.core.errors import forbidden
from app.security.authentication import VerifiedIdentity
from app.security.authorization import Actor

bearer = HTTPBearer(auto_error=False)


async def identity(request: Request, _bearer: Annotated[object, Depends(bearer)]) -> VerifiedIdentity:
    return await request.app.state.auth.authenticate(request.headers.getlist("authorization"))


AuthenticatedIdentity = Annotated[VerifiedIdentity, Depends(identity)]


async def connection(request: Request, _identity: AuthenticatedIdentity) -> AsyncIterator[AsyncConnection]:
    async with request.app.state.database.transaction() as connection:
        yield connection


IdentityConnection = Annotated[AsyncConnection, Depends(connection, scope="function")]


async def actor(
    request: Request, auth_identity: AuthenticatedIdentity, connection: IdentityConnection
) -> Actor:
    return await request.app.state.database.resolve(connection, auth_identity)


CurrentActor = Annotated[Actor, Depends(actor)]


def verified_student(current: CurrentActor) -> Actor:
    if not current.facts.student_verified:
        raise forbidden()
    return current


def active_member(current: Annotated[Actor, Depends(verified_student)]) -> Actor:
    if not current.facts.active_membership:
        raise forbidden()
    return current


def dues_satisfied(current: Annotated[Actor, Depends(active_member)]) -> Actor:
    if current.facts.dues_satisfied is not True:
        raise forbidden()
    return current


def privileged_mfa(current: CurrentActor) -> Actor:
    current.require_mfa()
    return current


def required_permission(permission: str, operation: str, scope: str):
    def dependency(current: CurrentActor) -> Actor:
        current.require_permission(permission, operation, scope)
        return current

    return dependency


def ownership(owner_dependency):
    """Build a guard using a dependency that resolves the authoritative resource owner."""

    def dependency(current: CurrentActor, owner: Annotated[UUID, Depends(owner_dependency)]) -> Actor:
        current.require_owner(owner)
        return current

    return dependency
