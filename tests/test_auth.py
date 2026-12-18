"""Tests for fail-closed Google identity-token verification."""

import pytest

from paddy_app import auth


def valid_claims() -> dict[str, object]:
    return {
        "iss": "https://accounts.google.com",
        "sub": "google-stable-subject-123",
        "email": "Munshi@Example.com",
        "email_verified": True,
    }


def test_verifies_token_for_configured_audience(monkeypatch) -> None:
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "configured-client-id")
    calls: dict[str, object] = {}

    def verify(token, request, audience):
        calls.update(token=token, request=request, audience=audience)
        return valid_claims()

    monkeypatch.setattr(auth.id_token, "verify_oauth2_token", verify)

    identity = auth.verify_google_id_token(" signed.jwt ")

    assert identity == auth.GoogleIdentity(
        subject="google-stable-subject-123",
        email="munshi@example.com",
    )
    assert calls["token"] == "signed.jwt"
    assert calls["audience"] == "configured-client-id"


def test_missing_client_id_fails_closed(monkeypatch) -> None:
    monkeypatch.delenv("GOOGLE_CLIENT_ID", raising=False)

    with pytest.raises(RuntimeError, match="GOOGLE_CLIENT_ID"):
        auth.verify_google_id_token("signed.jwt")


@pytest.mark.parametrize(
    "claims",
    [
        {**valid_claims(), "iss": "https://attacker.example"},
        {**valid_claims(), "sub": ""},
        {**valid_claims(), "email": " "},
        {**valid_claims(), "email_verified": False},
        {key: value for key, value in valid_claims().items() if key != "sub"},
    ],
)
def test_rejects_untrusted_or_incomplete_claims(monkeypatch, claims) -> None:
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "configured-client-id")
    monkeypatch.setattr(
        auth.id_token,
        "verify_oauth2_token",
        lambda token, request, audience: claims,
    )

    with pytest.raises(auth.InvalidGoogleToken):
        auth.verify_google_id_token("signed.jwt")


def test_rejects_invalid_signature_or_expired_token(monkeypatch) -> None:
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "configured-client-id")

    def reject(token, request, audience):
        raise ValueError("sensitive verifier detail")

    monkeypatch.setattr(auth.id_token, "verify_oauth2_token", reject)

    with pytest.raises(auth.InvalidGoogleToken) as error:
        auth.verify_google_id_token("tampered.jwt")

    assert "sensitive" not in str(error.value)


def test_rejects_empty_token_before_verification(monkeypatch) -> None:
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "configured-client-id")
    monkeypatch.setattr(
        auth.id_token,
        "verify_oauth2_token",
        lambda *args, **kwargs: pytest.fail("verifier must not be called"),
    )

    with pytest.raises(auth.InvalidGoogleToken):
        auth.verify_google_id_token("  ")
