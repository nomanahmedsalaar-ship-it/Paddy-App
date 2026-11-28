"""Audit logging for capability delegation (Phase 1.1), extending P0 redaction.

P0 guarantees that query-string secrets, API keys, JWTs and connection-string
credentials are redacted in the audit log. This module extends that guarantee
to capability delegation events: delegation tokens, capability grants and
security scopes are redacted in exported audit output so sensitive grant
material never leaves the trusted boundary.
"""

import time
from dataclasses import dataclass, field
from typing import Any, MutableMapping

__all__ = ["AuditEntry", "DelegationAuditLog"]

# Keys whose values are always redacted in exported audit output.
_REDACT_KEYS = frozenset(
    {
        "token",
        "secret",
        "password",
        "apikey",
        "api_key",
        "authorization",
        "delegation_token",
        "capability_grant",
        "scope",
        "connection_string",
        "jwt",
        "private_key",
    }
)


@dataclass
class AuditEntry:
    ts: float
    event_type: str
    actor: str
    action: str
    resource: str
    session_id: str
    user_id: str
    details: MutableMapping[str, Any] = field(default_factory=dict)

    def redact(self) -> "AuditEntry":
        """Return a copy whose sensitive detail values are redacted."""
        redacted = dict(self.details)
        for key in self.details:
            if key.lower() in _REDACT_KEYS:
                redacted[key] = "REDACTED"
        return AuditEntry(
            ts=self.ts,
            event_type=self.event_type,
            actor=self.actor,
            action=self.action,
            resource=self.resource,
            session_id=self.session_id,
            user_id=self.user_id,
            details=redacted,
        )


class DelegationAuditLog:
    """Append-only audit log for capability delegation events."""

    def __init__(self) -> None:
        self._entries: list[AuditEntry] = []

    def log(
        self,
        event_type: str,
        actor: str,
        action: str,
        resource: str,
        session_id: str,
        user_id: str,
        details: MutableMapping[str, Any],
    ) -> AuditEntry:
        entry = AuditEntry(
            ts=time.time(),
            event_type=event_type,
            actor=actor,
            action=action,
            resource=resource,
            session_id=session_id,
            user_id=user_id,
            details=details,
        )
        self._entries.append(entry)
        return entry

    def entries(self) -> list[AuditEntry]:
        return list(self._entries)

    def redacted(self) -> list[AuditEntry]:
        """Exported audit entries with sensitive values redacted."""
        return [entry.redact() for entry in self._entries]
