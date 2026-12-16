"""Error contracts that never return provider or database exception text."""

from fastapi import Request
from fastapi.responses import JSONResponse


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str) -> None:
        super().__init__(code)
        self.status = status
        self.code = code
        self.message = message


def unauthenticated() -> ApiError:
    return ApiError(401, "unauthenticated", "A valid access token is required.")


def forbidden() -> ApiError:
    return ApiError(403, "forbidden", "This operation is unavailable for the current account.")


def unavailable() -> ApiError:
    return ApiError(503, "unavailable", "A required service is unavailable.")


def error_response(request: Request, error: ApiError) -> JSONResponse:
    headers = {"WWW-Authenticate": "Bearer"} if error.status == 401 else {}
    return JSONResponse(
        {"error": {"code": error.code, "message": error.message, "request_id": request.state.request_id}},
        status_code=error.status,
        headers=headers,
    )
