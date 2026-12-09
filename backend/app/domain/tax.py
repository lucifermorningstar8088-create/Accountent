"""Indian GST calculations over integer-paise taxable amounts.

This module calculates tax only. Invoice-level discount allocation, inclusive
pricing and statutory round-off must be handled by explicit, separately tested
policies rather than hidden in these primitives.
"""
from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal, InvalidOperation, ROUND_HALF_UP

from app.domain.money import MoneyInputError, paise, percentage


@dataclass(frozen=True, slots=True)
class GSTBreakdown:
    taxable_paise: int
    rate_percent: Decimal
    cgst_paise: int
    sgst_paise: int
    igst_paise: int

    @property
    def total_tax_paise(self) -> int:
        return self.cgst_paise + self.sgst_paise + self.igst_paise

    @property
    def total_paise(self) -> int:
        return self.taxable_paise + self.total_tax_paise


def calculate_gst(
    taxable_paise: int,
    rate_percent: str | int | Decimal,
    *,
    interstate: bool,
) -> GSTBreakdown:
    """Calculate GST for a taxable value in paise.

    For intra-state transactions, the total GST is split into CGST and SGST.
    If an odd paise occurs, CGST receives the rounded-up half and SGST gets
    the remainder, ensuring component sum exactly equals total GST.
    """
    taxable = paise(taxable_paise)
    if taxable < 0:
        raise MoneyInputError("Taxable amount cannot be negative")
    if isinstance(rate_percent, bool) or isinstance(rate_percent, float):
        raise MoneyInputError("Use str, int, or Decimal for GST rate")
    try:
        rate = Decimal(rate_percent)
    except (InvalidOperation, TypeError, ValueError) as exc:
        raise MoneyInputError("Invalid GST rate") from exc
    if not rate.is_finite() or rate < 0:
        raise MoneyInputError("GST rate must be finite and non-negative")

    total_tax = percentage(taxable, rate)
    if interstate:
        cgst = sgst = 0
        igst = total_tax
    else:
        cgst = int((Decimal(total_tax) / Decimal(2)).quantize(Decimal("1"), rounding=ROUND_HALF_UP))
        sgst = total_tax - cgst
        igst = 0

    return GSTBreakdown(
        taxable_paise=taxable,
        rate_percent=rate,
        cgst_paise=cgst,
        sgst_paise=sgst,
        igst_paise=igst,
    )
