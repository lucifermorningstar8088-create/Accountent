package com.accountent.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class InvoiceCalculatorTest {
    @Test fun calculatesMultiLineIntraStateInvoice() {
        val result = InvoiceCalculator.calculate(
            listOf(
                InvoiceLine(null, "Product A", 1_000, Money(10_000), 1_800, TaxMode.EXCLUSIVE),
                InvoiceLine(null, "Product B", 1_000, Money(5_000), 500, TaxMode.EXCLUSIVE)
            ),
            SupplyType.INTRA_STATE
        )
        assertEquals(15_000, result.taxableValue.paise)
        assertEquals(2_050, result.totalTax.paise)
        assertEquals(1_025, result.cgst.paise)
        assertEquals(1_025, result.sgst.paise)
        assertEquals(17_050, result.grandTotal.paise)
        assertEquals(2, result.lines.size)
    }

    @Test fun rejectsEmptyInvoiceAndInvalidQuantity() {
        assertFailsWith<IllegalArgumentException> {
            InvoiceCalculator.calculate(emptyList(), SupplyType.INTER_STATE)
        }
        assertFailsWith<IllegalArgumentException> {
            InvoiceCalculator.calculate(
                listOf(InvoiceLine(null, "Invalid", 0, Money(100), 0, TaxMode.EXCLUSIVE)),
                SupplyType.INTER_STATE
            )
        }
    }

    @Test fun milliUnitQuantityRoundsExtendedPriceToPaisa() {
        val result = InvoiceCalculator.calculate(
            listOf(InvoiceLine(null, "Fractional", 1_500, Money(101), 0, TaxMode.EXCLUSIVE)),
            SupplyType.INTER_STATE
        )
        assertEquals(152, result.grandTotal.paise)
    }

    @Test fun rejectsNegativePriceAndRateAboveHundredPercent() {
        assertFailsWith<IllegalArgumentException> {
            GstCalculator.calculate(Money(-1), 1, 0, TaxMode.EXCLUSIVE, SupplyType.INTER_STATE)
        }
        assertFailsWith<IllegalArgumentException> {
            GstCalculator.calculate(Money(100), 1, 10_001, TaxMode.EXCLUSIVE, SupplyType.INTER_STATE)
        }
    }

    @Test fun detectsMultiplicationOverflow() {
        assertFailsWith<IllegalArgumentException> {
            GstCalculator.calculate(Money(Long.MAX_VALUE), 2, 0, TaxMode.EXCLUSIVE, SupplyType.INTER_STATE)
        }
    }
}
