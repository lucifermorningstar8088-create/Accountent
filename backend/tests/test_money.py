from decimal import Decimal

import pytest

from app.domain.money import MoneyInputError, format_rupees, paise, percentage, to_paise


@pytest.mark.parametrize(
    ("rupees", "expected"),
    [
        ("0", 0),
        ("1", 100),
        ("12.34", 1234),
        ("0.005", 1),
        ("-0.005", -1),
        (Decimal("999999999999.99"), 99999999999999),
    ],
)
def test_to_paise_rounds_half_up(rupees, expected):
    assert to_paise(rupees) == expected


@pytest.mark.parametrize("invalid", [True, False, 1.25, float("nan"), "NaN", "Infinity"])
def test_to_paise_rejects_invalid_or_float_values(invalid):
    with pytest.raises(MoneyInputError):
        to_paise(invalid)


def test_format_rupees_handles_sign_and_padding():
    assert format_rupees(0) == "0.00"
    assert format_rupees(7) == "0.07"
    assert format_rupees(1234) == "12.34"
    assert format_rupees(-1234) == "-12.34"


def test_raw_paise_requires_integer():
    assert paise(105) == 105
    with pytest.raises(MoneyInputError):
        paise(1.5)


@pytest.mark.parametrize(
    ("amount", "rate", "expected"),
    [(10000, "18", 1800), (10001, "18", 1800), (1, "50", 1), (-10000, "5", -500)],
)
def test_percentage_rounds_to_paise(amount, rate, expected):
    assert percentage(amount, rate) == expected


def test_percentage_rejects_negative_rate_and_float():
    with pytest.raises(MoneyInputError):
        percentage(100, "-1")
    with pytest.raises(MoneyInputError):
        percentage(100, 18.0)
