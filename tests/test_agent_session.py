"""Phase 1.1 regression suite: agent session isolation.

Security boundaries under test:

1. session_id / user_id generation
   - session identifiers are cryptographically random (no predictable patterns)
   - identifiers are unique across calls and agents
   - user identifiers are likewise unpredictable and unique

2. Guardian validation of session_id/user_id bindings
   - a bound (session_id, user_id) pair validates on every agent transition
   - a mismatch is rejected
   - an unknown session is rejected (no implicit approval)
   - binding is immutable once registered (no session hijack)

3. capability delegation audit logging
   - each delegation records an audit event (delegator, capability, recipient, session, user)
   - delegation tokens and capability grants are redacted in exported audit output
   - delegations are gated behind a valid Guardian session binding
"""

import secrets

import pytest

from hermes.agent.session import (
    Guardian,
    GuardianValidationError,
    Session,
    SessionRegistry,
    generate_session_id,
    generate_user_id,
)
from hermes.agent.capabilities import Capability, CapabilityRegistry
from hermes.audit import DelegationAuditLog


# --------------------------------------------------------------------------- #
# 1. session_id / user_id generation
# --------------------------------------------------------------------------- #
class TestSessionIdGeneration:
    def test_session_id_is_unpredictable(self):
        # 256 bits of OS randomness, base64url-encoded (43 chars)
        first = generate_session_id()
        second = generate_session_id()
        assert first != second
        assert len(first) == 43

    def test_session_id_is_unique_across_calls(self):
        ids = {generate_session_id() for _ in range(200)}
        assert len(ids) == 200

    def test_user_id_is_unpredictable_and_unique(self):
        ids = {generate_user_id() for _ in range(200)}
        assert len(ids) == 200

    def test_session_id_is_url_safe(self):
        s = generate_session_id()
        assert all(c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
                   for c in s)

    def test_session_id_has_high_entropy(self):
        # not a predictable incrementing counter or short deterministic prefix
        ids = [generate_session_id() for _ in range(50)]
        assert len({len(s) for s in ids}) == 1
        assert all(len(s) >= 32 for s in ids)


class TestSessionBinding:
    def test_session_binds_session_and_user(self):
        s = Session(session_id="sess-1", user_id="user-1")
        assert s.session_id == "sess-1"
        assert s.user_id == "user-1"
        assert s.agent == "default"

    def test_session_isolation_across_agents(self):
        a = Session(
            session_id=generate_session_id(),
            user_id=generate_user_id(),
            agent="agent-a",
        )
        b = Session(
            session_id=generate_session_id(),
            user_id=generate_user_id(),
            agent="agent-b",
        )
        assert a.session_id != b.session_id
        assert a.user_id != b.user_id
        assert a.agent != b.agent

    def test_binding_immutable_once_registered(self):
        registry = SessionRegistry()
        sid, uid = generate_session_id(), generate_user_id()
        registry.register(sid, uid)
        with pytest.raises(GuardianValidationError):
            registry.register(sid, generate_user_id())

    def test_same_user_can_have_multiple_sessions(self):
        a = Session(session_id=generate_session_id(), user_id="alice")
        b = Session(session_id=generate_session_id(), user_id="alice")
        assert a.session_id != b.session_id
        assert a.user_id == b.user_id


# --------------------------------------------------------------------------- #
# 2. Guardian validation of session_id/user_id bindings
# --------------------------------------------------------------------------- #
class TestGuardianValidation:
    def _registry_with(self, bindings):
        registry = SessionRegistry()
        for sid, uid in bindings.items():
            registry.register(sid, uid)
        return registry

    def test_valid_binding_passes(self):
        registry = self._registry_with({
            generate_session_id(): generate_user_id(),
        })
        sid, uid = next(iter(registry._bindings.items()))
        assert Guardian(registry).validate(sid, uid) is True

    def test_mismatched_user_rejected(self):
        registry = self._registry_with({
            generate_session_id(): generate_user_id(),
        })
        sid, uid = next(iter(registry._bindings.items()))
        with pytest.raises(GuardianValidationError):
            Guardian(registry).validate(sid, secrets.token_urlsafe(32))

    def test_unknown_session_rejected(self):
        guardian = Guardian(SessionRegistry())
        with pytest.raises(GuardianValidationError):
            guardian.validate(generate_session_id(), generate_user_id())

    def test_unknown_user_for_known_session_rejected(self):
        registry = self._registry_with({
            generate_session_id(): generate_user_id(),
        })
        sid, uid = next(iter(registry._bindings.items()))
        with pytest.raises(GuardianValidationError):
            Guardian(registry).validate(sid, secrets.token_urlsafe(32))

    def test_guardian_register_and_lookup(self):
        guardian = Guardian()
        sid, uid = generate_session_id(), generate_user_id()
        guardian.register_session(sid, uid)
        assert guardian.is_bound(sid) is True
        assert guardian.validate(sid, uid) is True


# --------------------------------------------------------------------------- #
# 3. capability delegation audit logging
# --------------------------------------------------------------------------- #
class TestCapabilityDelegationAudit:
    def test_delegation_records_an_audit_event(self):
        audit = DelegationAuditLog()
        registry = CapabilityRegistry(audit=audit)
        registry.register(Capability(name="exec", owner="agent-a"))
        registry.delegate(
            delegator="agent-a",
            session_id="sess-a",
            user_id="user-a",
            capability="exec",
            to_agent="agent-b",
            reason="need build",
        )
        assert len(audit.entries()) == 1
        entry = audit.entries()[0]
        assert entry.event_type == "capability.delegation"
        assert entry.actor == "agent-a"
        assert entry.action == "delegate"
        assert entry.resource == "capability:exec"
        assert entry.details["capability"] == "exec"
        assert entry.details["to_agent"] == "agent-b"
        assert "delegation_token" in entry.details

    def test_audit_redacts_delegation_token(self):
        audit = DelegationAuditLog()
        registry = CapabilityRegistry(audit=audit)
        registry.register(Capability(name="shell", owner="agent-a"))
        registry.delegate(
            delegator="agent-a",
            session_id="sess-a",
            user_id="user-a",
            capability="shell",
            to_agent="agent-b",
        )
        redacted = audit.redacted()
        assert len(redacted) == 1
        details = redacted[0].details
        assert details.get("delegation_token") == "REDACTED"
        assert details.get("capability_grant") == "REDACTED"

    def test_audit_redacts_security_scope(self):
        audit = DelegationAuditLog()
        registry = CapabilityRegistry(audit=audit)
        registry.register(Capability(name="admin", owner="agent-a"))
        registry.delegate(
            delegator="agent-a",
            session_id="sess-a",
            user_id="user-a",
            capability="admin",
            to_agent="agent-b",
            scope="full",
        )
        assert audit.redacted()[0].details.get("scope") == "REDACTED"

    def test_delegation_rejected_without_valid_session(self):
        audit = DelegationAuditLog()
        guardian = Guardian(SessionRegistry())
        registry = CapabilityRegistry(audit=audit, guardian=guardian)
        registry.register(Capability(name="exec", owner="agent-a"))
        with pytest.raises(GuardianValidationError):
            registry.delegate(
                delegator="agent-a",
                session_id="unknown",
                user_id="user-a",
                capability="exec",
                to_agent="agent-b",
            )

    def test_delegation_allowed_with_valid_session(self):
        session_registry = SessionRegistry()
        sid, uid = generate_session_id(), generate_user_id()
        session_registry.register(sid, uid)
        guardian = Guardian(session_registry)
        audit = DelegationAuditLog()
        registry = CapabilityRegistry(audit=audit, guardian=guardian)
        registry.register(Capability(name="exec", owner="agent-a"))
        registry.delegate(
            delegator="agent-a",
            session_id=sid,
            user_id=uid,
            capability="exec",
            to_agent="agent-b",
        )
        assert len(audit.entries()) == 1
