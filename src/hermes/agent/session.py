"""Agent session identity and Guardian validation (Phase 1.1).

Provides cryptographically secure session_id / user_id generation and an
authoritative Guardian that validates session_id/user_id bindings on every
agent transition.
"""

import secrets
import time
from dataclasses import dataclass, field
from typing import MutableMapping

__all__ = [
    "Guardian",
    "GuardianValidationError",
    "Session",
    "SessionRegistry",
    "generate_session_id",
    "generate_user_id",
    "validate_guardian_binding",
]


class GuardianValidationError(Exception):
    """Raised when a session_id/user_id binding fails Guardian validation."""

    def __init__(self, message: str, *, session_id: str | None = None) -> None:
        super().__init__(message)
        self.session_id = session_id


def generate_session_id() -> str:
    """Cryptographically secure, unpredictable session identifier.

    256 bits of OS-provided randomness (secrets), base64url-encoded to 43
    characters. Supercedes uuid4() for this purpose; secrets is the canonical
    crypto randomness source and is not affected by the urandom state or
    MT19937 state used by the uuid module.
    """
    return secrets.token_urlsafe(32)


def generate_user_id() -> str:
    """Cryptographically secure, unpredictable user identifier."""
    return secrets.token_urlsafe(32)


@dataclass(frozen=True)
class Session:
    """A typed, isolated agent session bound to a user."""

    session_id: str
    user_id: str
    agent: str = "default"
    created_at: float = field(default_factory=time.time)


class SessionRegistry:
    """Stores approved session_id -> user_id bindings and validates them."""

    def __init__(self) -> None:
        self._bindings: MutableMapping[str, str] = {}

    def register(self, session_id: str, user_id: str) -> None:
        """Register (or re-register) an approved session/user binding.

        A binding is immutable: once a session is bound to a user, it cannot
        be bound to a different user in the same session (replay / hijack
        protection).
        """
        if session_id in self._bindings and self._bindings[session_id] != user_id:
            raise GuardianValidationError(
                f"session_id {session_id!r} already bound to a different user",
                session_id=session_id,
            )
        self._bindings[session_id] = user_id

    def contains(self, session_id: str) -> bool:
        return session_id in self._bindings

    def get_user_id(self, session_id: str) -> str:
        try:
            return self._bindings[session_id]
        except KeyError:
            raise GuardianValidationError(
                f"unknown session_id: {session_id!r}", session_id=session_id
            ) from None

    def validate(self, session_id: str, user_id: str) -> bool:
        """Guardian check: does session_id bind to user_id?

        Raises :class:`GuardianValidationError` for both unknown sessions and
        mismatched users so that every invalid binding is a hard, auditable
        rejection (fail-fast) rather than a silent ``False``.
        """
        stored = self._bindings.get(session_id)
        if stored is None:
            raise GuardianValidationError(
                f"unknown session_id: {session_id!r}", session_id=session_id
            )
        if stored != user_id:
            raise GuardianValidationError(
                f"session_id {session_id!r} bound to a different user",
                session_id=session_id,
            )
        return True


def validate_guardian_binding(
    session_id: str, user_id: str, registry: SessionRegistry
) -> bool:
    """Standalone helper: validate a session/user binding against a registry."""
    return registry.validate(session_id, user_id)


class Guardian:
    """Authoritative Guardian enforcement boundary for session bindings.

    The Guardian checks that a session_id/user_id pair is bound to the same
    user on every agent transition (the get_decision-style validation from
    P0). It is the enforcement point that prevents cross-user session
    contamination and session hijacking.
    """

    def __init__(self, registry: SessionRegistry | None = None) -> None:
        self._registry = registry if registry is not None else SessionRegistry()

    def register_session(self, session_id: str, user_id: str) -> None:
        self._registry.register(session_id, user_id)

    def validate(self, session_id: str, user_id: str) -> bool:
        return self._registry.validate(session_id, user_id)

    def is_bound(self, session_id: str) -> bool:
        return self._registry.contains(session_id)
