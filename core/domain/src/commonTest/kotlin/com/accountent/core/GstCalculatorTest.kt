package com.accountent.core

import kotlin.test.Test
import kotlin.test.assertEquals

class GstCalculatorTest {
    @Test fun intraStateExclusiveSplitsTax() {
        val result = GstCalculator.calculate(
            Money(10_000), 1, 1_800, TaxMode.EXCLUSIVE, SupplyType.INTRA_STATE
        )
        assertEquals(10_000, result.taxableValue.paise)
        assertEquals(1_800, result.totalTax.paise)
        assertEquals(900, result.cgst.paise)
        assertEquals(900, result.sgst.paise)
        assertEquals(11_800, result.gross.paise)
    }

    @Test fun interStateTaxUsesIgst() {
        val result = GstCalculator.calculate(
            Money(10_000), 1, 1_800, TaxMode.EXCLUSIVE, SupplyType.INTER_STATE
        )
        assertEquals(1_800, result.igst.paise)
        assertEquals(0, result.cgst.paise)
        assertEquals(0, result.sgst.paise)
    }

    @Test fun inclusivePriceKeepsEnteredGross() {
        val result = GstCalculator.calculate(
            Money(11_800), 1, 1_800, TaxMode.INCLUSIVE, SupplyType.INTER_STATE
        )
        assertEquals(11_800, result.gross.paise)
        assertEquals(10_000, result.taxableValue.paise)
        assertEquals(1_800, result.totalTax.paise)
    }
}
