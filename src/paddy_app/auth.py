"""Google OpenID Connect ID-token verification helpers.

This module verifies signed Google ID tokens only. It does not create a local
session or authorize access to any Paddy App workspace.
"""
from __future__ import annotations

import os
from dataclasses import dataclass

from google.auth.transport.requests import Request
from google.oauth2 import id_token


class InvalidGoogleToken(ValueError):
    """Raised when a Google ID token cannot be safely verified."""


@dataclass(frozen=True, slots=True)
class GoogleIdentity:
    """Minimal verified identity claims; never accept these from client JSON."""

    subject: str
    email: str


def verify_google_id_token(token: str) -> GoogleIdentity:
    """Verify signature, issuer, expiry and configured audience with Google."""
    if not token or not token.strip():
        raise InvalidGoogleToken("Invalid Google identity token")

    audience = os.environ.get("GOOGLE_CLIENT_ID")
    if not audience:
        raise RuntimeError("GOOGLE_CLIENT_ID is not configured")

    try:
        claims = id_token.verify_oauth2_token(
            token.strip(),
            Request(),
            audience=audience,
        )
    except Exception as exc:
        raise InvalidGoogleToken("Invalid Google identity token") from exc

    issuer = claims.get("iss")
    subject = claims.get("sub")
    email = claims.get("email")
    if (
        issuer not in {"accounts.google.com", "https://accounts.google.com"}
        or not isinstance(subject, str)
        or not subject.strip()
        or not isinstance(email, str)
        or not email.strip()
        or claims.get("email_verified") is not True
    ):
        raise InvalidGoogleToken("Invalid Google identity token")

    return GoogleIdentity(subject=subject, email=email.strip().lower())
