"""Unit tests for financial service input invariants."""
from decimal import Decimal

import pytest

from paddy_app.financial import AllocationInputError, _positive_amount


@pytest.mark.parametrize(
    ("value", "expected"),
    [
        ("0.01", Decimal("0.01")),
        ("125", Decimal("125")),
        (Decimal("12.30"), Decimal("12.30")),
        (7, Decimal("7")),
    ],
)
def test_positive_amount_accepts_money_precision(value, expected):
    assert _positive_amount(value) == expected


@pytest.mark.parametrize(
    "value",
    ["0", "-1", "1.001", "NaN", "Infinity", "not-money"],
)
def test_positive_amount_rejects_invalid_money(value):
    with pytest.raises(AllocationInputError):
        _positive_amount(value)
