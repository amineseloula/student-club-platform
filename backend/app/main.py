"""Application factory and transport-independent startup and cleanup."""

import asyncio
import secrets
from contextlib import asynccontextmanager
from typing import Annotated

import httpx
from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.openapi.docs import get_swagger_ui_html
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.cors import CORSMiddleware

from app.api.v1.routes import router
from app.core.config import Settings
from app.core.errors import ApiError, error_response, unavailable
from app.core.logging import configure_request_logging
from app.db.database import Database
from app.middleware.http import RequestBoundary
from app.modules.communications.synthetic_files import SyntheticAnnouncementFiles
from app.security.authentication import SupabaseAuth


def create_app(settings: Settings | None = None, *, auth_transport: httpx.AsyncBaseTransport | None = None):
    options = settings if settings is not None else Settings()
    configure_request_logging()

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        database = Database(options)
        async with httpx.AsyncClient(
            timeout=options.io_timeout_seconds,
            transport=auth_transport,
            follow_redirects=False,
            trust_env=False,
        ) as client:
            app.state.database = database
            app.state.auth = SupabaseAuth(options, client)
            app.state.announcement_files = None
            if options.environment == "local" and options.issuer == "https://auth.fixture.invalid/auth/v1":
                app.state.announcement_files = SyntheticAnnouncementFiles()
                await app.state.announcement_files.prepare()
            try:
                yield
            finally:
                await database.close()

    app = FastAPI(
        title="LDC API",
        version="1.0.0",
        lifespan=lifespan,
        docs_url=None,
        redoc_url=None,
        openapi_url=None,
        debug=False,
    )

    @app.exception_handler(ApiError)
    async def domain_error(request: Request, error: ApiError):
        return error_response(request, error)

    @app.exception_handler(RequestValidationError)
    async def validation_error(request: Request, error: RequestValidationError):
        return error_response(request, ApiError(422, "invalid_request", "The request is invalid."))

    @app.exception_handler(StarletteHTTPException)
    async def http_error(request: Request, error: StarletteHTTPException):
        result = error_response(
            request, ApiError(error.status_code, "request_rejected", "The request was rejected.")
        )
        for key in ("WWW-Authenticate", "Allow"):
            if error.headers and key in error.headers:
                result.headers[key] = error.headers[key]
        return result

    @app.exception_handler(Exception)
    async def unexpected_error(request: Request, error: Exception):
        return error_response(request, ApiError(500, "internal_error", "The request failed."))

    @app.get("/health/live", tags=["health"])
    async def live():
        return {"status": "ok"}

    @app.get("/health/ready", tags=["health"])
    async def ready(request: Request):
        try:
            async with asyncio.timeout(options.io_timeout_seconds):
                await request.app.state.database.ready()
                if options.auth_enabled:
                    await request.app.state.auth.ready()
        except TimeoutError:
            raise unavailable() from None
        return {"status": "ready"}

    if options.docs_password:
        basic = HTTPBasic(auto_error=False, realm="ldc-development")

        def docs_access(credentials: Annotated[HTTPBasicCredentials | None, Depends(basic)]):
            expected = options.docs_password.get_secret_value()
            if (
                credentials is None
                or not secrets.compare_digest(credentials.username.encode(), b"developer")
                or not secrets.compare_digest(credentials.password.encode(), expected.encode())
            ):
                raise HTTPException(401, headers={"WWW-Authenticate": 'Basic realm="ldc-development"'})

        @app.get("/docs", include_in_schema=False, dependencies=[Depends(docs_access)])
        async def docs():
            return get_swagger_ui_html(openapi_url="/openapi.json", title="LDC development API")

        @app.get("/openapi.json", include_in_schema=False, dependencies=[Depends(docs_access)])
        async def openapi():
            return app.openapi()

    app.include_router(router)
    # Add this only outside the framework error handler, so validation, CORS preflights and
    # errors have the same request IDs, anti-caching headers and sanitized access logs.
    cors = CORSMiddleware(
        app,
        allow_origins=list(options.cors_origins),
        allow_credentials=False,
        allow_methods=["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Idempotency-Key"],
        expose_headers=["X-Request-ID", "Server-Timing"],
    )
    return RequestBoundary(cors, options)
