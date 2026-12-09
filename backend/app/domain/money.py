"""Integer-paise money primitives for Accountent.

Accounting values are represented as integer paise. Decimal is accepted only
at input boundaries; floats are deliberately rejected to avoid binary rounding.
"""
from __future__ import annotations

from decimal import Decimal, InvalidOperation, ROUND_HALF_UP
from typing import SupportsInt

PAISE_PER_RUPEE = 100
_PAISE = Decimal(PAISE_PER_RUPEE)


class MoneyInputError(ValueError):
    """Raised when a value cannot be represented safely as money."""


def to_paise(value: str | int | Decimal) -> int:
    """Convert rupees to integer paise using half-up rounding.

    Integers are interpreted as rupees (e.g. 10 -> 1000 paise).
    Use paise() when a raw paise integer is already available.
    """
    if isinstance(value, bool) or isinstance(value, float):
        raise MoneyInputError("Use str, int, or Decimal; float/bool are not valid money input")
    try:
        rupees = Decimal(value)
    except (InvalidOperation, TypeError, ValueError) as exc:
        raise MoneyInputError("Invalid rupee amount") from exc
    if not rupees.is_finite():
        raise MoneyInputError("Money amount must be finite")
    return int((rupees * _PAISE).quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def paise(value: int) -> int:
    """Validate and return a raw integer-paise amount."""
    if isinstance(value, bool) or not isinstance(value, int):
        raise MoneyInputError("Paise must be an integer")
    return value


def format_rupees(amount_paise: int) -> str:
    """Format integer paise as a fixed two-decimal rupee amount."""
    value = paise(amount_paise)
    sign = "-" if value < 0 else ""
    absolute = abs(value)
    return f"{sign}{absolute // PAISE_PER_RUPEE}.{absolute % PAISE_PER_RUPEE:02d}"


def percentage(amount_paise: int, rate: str | int | Decimal) -> int:
    """Calculate a percentage of an amount, rounding to the nearest paise."""
    amount = Decimal(paise(amount_paise))
    if isinstance(rate, bool) or isinstance(rate, float):
        raise MoneyInputError("Use str, int, or Decimal for percentage rate")
    try:
        percent = Decimal(rate)
    except (InvalidOperation, TypeError, ValueError) as exc:
        raise MoneyInputError("Invalid percentage rate") from exc
    if not percent.is_finite() or percent < 0:
        raise MoneyInputError("Percentage rate must be finite and non-negative")
    result = (amount * percent / Decimal(100)).quantize(Decimal("1"), rounding=ROUND_HALF_UP)
    return int(result)
