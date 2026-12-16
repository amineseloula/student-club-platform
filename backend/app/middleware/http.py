"""Outer ASGI access boundary. No URL, query, body or header values are logged."""

import asyncio
import time
from collections import OrderedDict
from ipaddress import ip_address, ip_network
from uuid import uuid4

from starlette.requests import Request
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.core.config import Settings
from app.core.errors import ApiError, error_response
from app.core.logging import request_log


class RequestBoundary:
    def __init__(self, app: ASGIApp, settings: Settings) -> None:
        self.app = app
        self.settings = settings
        self.proxies = tuple(ip_network(value, strict=False) for value in settings.trusted_proxies)
        self.clients: OrderedDict[str, tuple[float, int]] = OrderedDict()

    def client_key(self, scope: Scope, request: Request) -> str:
        peer = scope.get("client")
        if not peer:
            return "unknown"
        try:
            address = ip_address(peer[0])
        except ValueError:
            return "unknown"
        if not any(address in network for network in self.proxies):
            return str(address)
        forwarded = request.headers.getlist("x-forwarded-for")
        if len(forwarded) != 1 or len(forwarded[0]) > 512:
            return str(address)
        try:
            hops = [ip_address(value.strip()) for value in forwarded[0].split(",")]
        except ValueError:
            return str(address)
        return next(
            (str(hop) for hop in reversed(hops) if not any(hop in network for network in self.proxies)),
            str(address),
        )

    def permit(self, client: str, now: float) -> bool:
        window = self.settings.rate_window_seconds
        while self.clients and now - next(iter(self.clients.values()))[0] >= window:
            self.clients.popitem(last=False)
        state = self.clients.get(client)
        if state is None:
            if len(self.clients) >= self.settings.rate_max_clients:
                return False
            self.clients[client] = (now, 1)
            return True
        deadline, count = state
        if count >= self.settings.rate_limit:
            return False
        self.clients[client] = (deadline, count + 1)
        return True

    async def body(self, request: Request, receive: Receive) -> bytes:
        lengths = request.headers.getlist("content-length")
        if len(lengths) > 1 or (
            lengths and (len(lengths[0]) > 12 or not lengths[0].isascii() or not lengths[0].isdecimal())
        ):
            raise ApiError(422, "invalid_request", "The request is invalid.")
        limit = self.settings.max_body_bytes
        if lengths and int(lengths[0]) > limit:
            raise ApiError(413, "body_too_large", "The request body exceeds its limit.")
        body = bytearray()
        try:
            async with asyncio.timeout(self.settings.io_timeout_seconds):
                while True:
                    message = await receive()
                    if message["type"] == "http.disconnect":
                        raise ApiError(400, "disconnected", "The request was interrupted.")
                    chunk = message.get("body", b"")
                    if len(body) + len(chunk) > limit:
                        raise ApiError(413, "body_too_large", "The request body exceeds its limit.")
                    body.extend(chunk)
                    if not message.get("more_body"):
                        break
        except TimeoutError:
            raise ApiError(408, "request_timeout", "The request body timed out.") from None
        return bytes(body)

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        started = time.monotonic()
        request_id = str(uuid4())
        scope.setdefault("state", {})["request_id"] = request_id
        request = Request(scope)
        status = 500
        response_started = False

        async def decorated(message: Message) -> None:
            nonlocal status, response_started
            if message["type"] == "http.response.start":
                status = message["status"]
                response_started = True
                extra = {
                    b"x-request-id": request_id.encode("ascii"),
                    b"server-timing": f"app;dur={(time.monotonic() - started) * 1000:.2f}".encode("ascii"),
                    b"x-content-type-options": b"nosniff",
                    b"x-frame-options": b"DENY",
                    b"referrer-policy": b"no-referrer",
                    b"cache-control": b"no-store",
                    b"permissions-policy": b"camera=(), microphone=(), geolocation=()",
                }
                if self.settings.environment != "local":
                    extra[b"strict-transport-security"] = b"max-age=31536000"
                    extra[b"content-security-policy"] = b"default-src 'none'; frame-ancestors 'none'"
                headers = [
                    (key, value) for key, value in message.get("headers", []) if key.lower() not in extra
                ]
                # Errors answered before the inner CORS app still follow the same exact allowlist.
                origin = request.headers.get("origin")
                if origin in self.settings.cors_origins and not any(
                    key == b"access-control-allow-origin" for key, _ in headers
                ):
                    headers.extend(
                        [
                            (b"access-control-allow-origin", origin.encode("ascii")),
                            (b"access-control-expose-headers", b"X-Request-ID, Server-Timing"),
                            (b"vary", b"Origin"),
                        ]
                    )
                message["headers"] = headers + list(extra.items())
            await send(message)

        try:
            if not self.permit(self.client_key(scope, request), started):
                response = error_response(request, ApiError(429, "rate_limited", "Too many requests."))
                response.headers["Retry-After"] = str(self.settings.rate_window_seconds)
                await response(scope, receive, decorated)
                return
            body = await self.body(request, receive)
            delivered = False

            async def replay() -> Message:
                nonlocal delivered
                if not delivered:
                    delivered = True
                    return {"type": "http.request", "body": body, "more_body": False}
                return await receive()

            await self.app(scope, replay, decorated)
        except ApiError as exc:
            if not response_started:
                await error_response(request, exc)(scope, receive, decorated)
            else:
                raise
        except Exception:
            if response_started:
                return
            await error_response(request, ApiError(500, "internal_error", "The request failed."))(
                scope, receive, decorated
            )
        finally:
            route = getattr(scope.get("route"), "path", "unmatched")
            request_log(request_id, scope["method"], route, status, (time.monotonic() - started) * 1000)
