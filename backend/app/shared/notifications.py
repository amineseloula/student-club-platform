"""Synthetic-only notification wording and a process-local capture adapter."""

from dataclasses import dataclass
from uuid import UUID

from app.shared.values import Language, localized


class RetryableDelivery(Exception):
    """The adapter knows that no effect was submitted."""


class UncertainDelivery(Exception):
    """The adapter cannot determine whether an external effect occurred."""


@dataclass(frozen=True)
class Message:
    delivery_id: UUID
    locale: Language
    text: str


SYNTHETIC_WORDING: dict[Language, str] = {
    "en": "A synthetic LDC notification is ready.",
    "fr": "Une notification de test LDC est disponible.",
    "ar": "إشعار تجريبي من النادي متاح.",
}


def render_synthetic(delivery_id: UUID, language: Language) -> Message:
    actual, wording = localized(SYNTHETIC_WORDING, language)
    return Message(delivery_id, actual, wording)


class CaptureTransport:
    """Records only synthetic messages in memory. No addresses, credentials or network."""

    def __init__(self) -> None:
        self.deliveries: dict[UUID, Message] = {}

    async def send(self, message: Message) -> None:
        previous = self.deliveries.setdefault(message.delivery_id, message)
        if previous != message:
            raise UncertainDelivery()
