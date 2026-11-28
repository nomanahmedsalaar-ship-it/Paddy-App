"""Capability registry with audit logging for capability delegation (Phase 1.1).

Every delegation event is recorded by the (optionally injected) audit log,
and delegations are gated behind a valid Guardian session binding.
"""

from __future__ import annotations

import secrets
from dataclasses import dataclass
from typing import MutableMapping

from ..audit import DelegationAuditLog

__all__ = ["Capability", "CapabilityEvent", "CapabilityRegistry"]


class Capability:
    """A named capability owned by an agent."""

    def __init__(self, name: str, owner: str, description: str | None = None) -> None:
        self.name = name
        self.owner = owner
        self.description = description or f"Capability {name}"

    def __repr__(self) -> str:
        return f"Capability(name={self.name!r}, owner={self.owner!r})"


@dataclass(frozen=True)
class CapabilityEvent:
    """Immutable record of a single capability delegation."""

    capability: str
    delegator: str
    to_agent: str
    session_id: str
    user_id: str
    token: str
    scope: str | None = None
    reason: str | None = None


class CapabilityRegistry:
    """Registers capabilities and delegates them with Guardian-gated audit."""

    def __init__(
        self,
        *,
        audit: DelegationAuditLog | None = None,
        guardian: "Guardian | None" = None,
    ) -> None:
        self._audit = audit if audit is not None else DelegationAuditLog()
        self._guardian = guardian
        self._capabilities: MutableMapping[str, Capability] = {}

    def register(self, capability: Capability) -> None:
        """Register a capability. Only registered capabilities can be delegated."""
        self._capabilities[capability.name] = capability

    def delegate(
        self,
        delegator: str,
        session_id: str,
        user_id: str,
        capability: str,
        to_agent: str,
        *,
        reason: str | None = None,
        scope: str | None = None,
    ) -> CapabilityEvent:
        """Delegate a capability, validating the delegator's session binding."""
        if self._guardian is not None:
            self._guardian.validate(session_id, user_id)

        if capability not in self._capabilities:
            raise KeyError(
                f"unregistered capability: {capability!r}; register it first"
            )

        token = secrets.token_urlsafe(16)
        self._audit.log(
            event_type="capability.delegation",
            actor=delegator,
            action="delegate",
            resource=f"capability:{capability}",
            session_id=session_id,
            user_id=user_id,
            details={
                "capability": capability,
                "to_agent": to_agent,
                "reason": reason,
                "scope": scope,
                "delegation_token": token,
                "capability_grant": f"{capability}@{to_agent}",
            },
        )
        return CapabilityEvent(
            capability=capability,
            delegator=delegator,
            to_agent=to_agent,
            session_id=session_id,
            user_id=user_id,
            token=token,
            scope=scope,
            reason=reason,
        )
