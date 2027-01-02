"""Tests for safe AI-generated entry draft proposals."""
from __future__ import annotations

import json

import pytest

from paddy_app import munshi_ai


def test_provider_must_be_explicitly_configured(monkeypatch):
    monkeypatch.delenv("PADDY_AI_PROVIDER", raising=False)
    with pytest.raises(munshi_ai.DraftAIUnavailable):
        munshi_ai.converse("purchase", [{"role": "user", "content": "Ali se dhan"}])


def test_purchase_draft_sanitizes_fields_and_never_saves(monkeypatch):
    monkeypatch.setenv("PADDY_AI_PROVIDER", "gemini")
    monkeypatch.setenv("PADDY_AI_API_KEY", "server-secret")
    monkeypatch.setenv("PADDY_AI_MODEL", "configured-model")
    monkeypatch.setattr(
        munshi_ai,
        "_generate",
        lambda *_: json.dumps(
            {
                "reply": "Rate bhi bata dein.",
                "fields": {
                    "party": "Ali",
                    "variety": "IRRI-6",
                    "quantity": 100,
                    "unit": "Maund",
                    "rate": 3200,
                    "paid": None,
                },
            }
        ),
    )

    result = munshi_ai.converse(
        "purchase", [{"role": "user", "content": "Ali se 100 maund IRRI-6"}]
    )

    assert result["fields"]["party"] == "Ali"
    assert result["fields"]["quantity"] == 100
    assert result["missing"] == []
    assert result["ready"] is True
    assert result["saved"] is False


def test_sale_requires_paid_and_rejects_unknown_unit(monkeypatch):
    monkeypatch.setenv("PADDY_AI_PROVIDER", "openai")
    monkeypatch.setenv("PADDY_AI_API_KEY", "server-secret")
    monkeypatch.setenv("PADDY_AI_MODEL", "configured-model")
    monkeypatch.setattr(
        munshi_ai,
        "_generate",
        lambda *_: json.dumps(
            {
                "reply": "Kitni payment mili?",
                "fields": {
                    "party": "Akram",
                    "variety": "IRRI-6",
                    "quantity": 50,
                    "unit": "Truck",
                    "rate": 3500,
                    "paid": None,
                },
            }
        ),
    )

    result = munshi_ai.converse(
        "sale", [{"role": "user", "content": "Akram ko 50 maund becha"}]
    )

    assert result["fields"]["unit"] is None
    assert "unit" in result["missing"]
    assert "paid" in result["missing"]
    assert result["ready"] is False
    assert result["saved"] is False
