from decimal import Decimal

import pytest

from app.domain.money import MoneyInputError
from app.domain.tax import calculate_gst


def test_intrastate_gst_splits_total_and_preserves_sum():
    result = calculate_gst(10000, "18", interstate=False)
    assert result.cgst_paise == 900
    assert result.sgst_paise == 900
    assert result.igst_paise == 0
    assert result.total_tax_paise == 1800
    assert result.total_paise == 11800


def test_interstate_gst_uses_igst_only():
    result = calculate_gst(10000, Decimal("5"), interstate=True)
    assert (result.cgst_paise, result.sgst_paise, result.igst_paise) == (0, 0, 500)
    assert result.total_paise == 10500


def test_odd_paise_split_is_deterministic_and_balanced():
    result = calculate_gst(1, "100", interstate=False)
    assert result.cgst_paise == 1
    assert result.sgst_paise == 0
    assert result.total_tax_paise == 1


@pytest.mark.parametrize("rate", ["-1", "NaN", "Infinity", 18.0, True])
def test_invalid_rate_is_rejected(rate):
    with pytest.raises(MoneyInputError):
        calculate_gst(100, rate, interstate=False)


def test_negative_taxable_amount_is_rejected():
    with pytest.raises(MoneyInputError):
        calculate_gst(-1, "18", interstate=False)
