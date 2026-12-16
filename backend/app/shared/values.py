"""Strict, reusable values for business inputs and transport contracts."""

import re
from collections.abc import Callable, Mapping
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import Literal
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from pydantic import BaseModel, ConfigDict, Field, model_validator

TZ = ZoneInfo("Africa/Algiers")
Language = Literal["en", "fr", "ar"]


def utc_now() -> datetime:
    return datetime.now(UTC)


def utc(value: datetime) -> datetime:
    if value.utcoffset() is None:
        raise ValueError("A timezone-aware datetime is required")
    return value.astimezone(UTC)


def algiers(value: datetime) -> datetime:
    return utc(value).astimezone(TZ)


def schedule_algiers(wall_time: datetime) -> datetime:
    if wall_time.tzinfo is not None:
        raise ValueError("Supply an Africa/Algiers wall time without an offset")
    candidates = {wall_time.replace(tzinfo=TZ, fold=fold).astimezone(UTC) for fold in (0, 1)}
    valid = [value for value in candidates if value.astimezone(TZ).replace(tzinfo=None) == wall_time]
    if len(valid) != 1:
        raise ValueError("The local wall time is ambiguous or unavailable")
    return valid[0]


def dzd(value: Decimal | str) -> Decimal:
    # Accept only exact, ordinary decimal input. No implicit currency rounding.
    if isinstance(value, str):
        if not re.fullmatch(r"-?(0|[1-9][0-9]{0,17})([.][0-9]{1,2})?", value):
            raise ValueError("A DZD amount must have at most two decimal places")
        value = Decimal(value)
    if not isinstance(value, Decimal) or not value.is_finite():
        raise ValueError("A finite exact decimal is required")
    if value.as_tuple().exponent < -2 or abs(value) >= Decimal("1e18"):
        raise ValueError("Amount is outside the supported DZD representation")
    return value.quantize(Decimal("0.01"))


def new_id() -> UUID:
    return uuid4()


def localized[T](variants: Mapping[Language, T], requested: Language | None = None) -> tuple[Language, T]:
    order = dict.fromkeys((requested or "en", "en", "fr", "ar"))
    for language in order:
        if language in variants:
            return language, variants[language]
    raise LookupError("No authorized language variant")


def direction(language: Language) -> Literal["ltr", "rtl"]:
    return "rtl" if language == "ar" else "ltr"


class PageWindow(BaseModel):
    model_config = ConfigDict(extra="forbid")
    limit: int = Field(default=20, ge=1, le=100)
    before: datetime | None = None
    before_id: UUID | None = None

    @model_validator(mode="after")
    def paired(self) -> "PageWindow":
        if (self.before is None) != (self.before_id is None):
            raise ValueError("Both cursor fields are required")
        if self.before is not None:
            self.before = utc(self.before)
        return self


class Page[T](BaseModel):
    items: list[T]
    next_before: datetime | None = None
    next_id: UUID | None = None


def allowed_name[T](name: str, fields: Mapping[str, T]) -> T:
    try:
        return fields[name]
    except KeyError:
        raise ValueError("Unsupported sort or filter field") from None


def retry_delay(attempt: int, random_fraction: Callable[[], float]) -> timedelta:
    if not 1 <= attempt <= 20:
        raise ValueError("Invalid attempt number")
    jitter = random_fraction()
    if not 0 <= jitter <= 1:
        raise ValueError("Invalid jitter")
    base = min(900, 2**attempt)
    return timedelta(seconds=min(900, int(base * (0.5 + jitter / 2))))
