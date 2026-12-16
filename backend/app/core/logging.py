"""Only fixed-schema request metadata passes to the application log."""

import json
import logging

logger = logging.getLogger("ldc.request")


def configure_request_logging() -> None:
    logger.setLevel(logging.INFO)
    if not logger.hasHandlers():
        handler = logging.StreamHandler()
        handler.setFormatter(logging.Formatter("%(message)s"))
        logger.addHandler(handler)


def request_log(request_id: str, method: str, route: str, status: int, duration_ms: float) -> None:
    allowed_methods = {"GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"}
    logger.info(
        json.dumps(
            {
                "event": "http_request",
                "request_id": request_id,
                "method": method if method in allowed_methods else "OTHER",
                "route": route,
                "status": status,
                "duration_ms": round(duration_ms, 2),
            },
            separators=(",", ":"),
        )
    )
