package com.accountent.core

enum class TaxMode { EXCLUSIVE, INCLUSIVE }
enum class SupplyType { INTRA_STATE, INTER_STATE }

data class GstBreakdown(
    val taxableValue: Money,
    val totalTax: Money,
    val cgst: Money,
    val sgst: Money,
    val igst: Money,
    val gross: Money
)

/**
 * Pure GST calculation. Rate is basis points: 18% = 1800.
 * Inclusive tax is extracted from the entered gross price.
 */
object GstCalculator {
    fun calculate(unitPrice: Money, quantity: Long, rateBasisPoints: Int,
                 mode: TaxMode, supply: SupplyType): GstBreakdown {
        require(quantity >= 0) { "Quantity cannot be negative" }
        require(rateBasisPoints >= 0) { "Tax rate cannot be negative" }
        val entered = unitPrice.multiply(quantity)
        val taxable = when (mode) {
            TaxMode.EXCLUSIVE -> entered
            TaxMode.INCLUSIVE -> Money(entered.paise * 10_000L / (10_000L + rateBasisPoints))
        }
        val gross = when (mode) {
            TaxMode.EXCLUSIVE -> Money(taxable.paise + taxable.paise * rateBasisPoints / 10_000L)
            TaxMode.INCLUSIVE -> entered
        }
        val tax = Money(gross.paise - taxable.paise)
        val cgst = if (supply == SupplyType.INTRA_STATE) Money(tax.paise / 2) else Money.ZERO
        val sgst = if (supply == SupplyType.INTRA_STATE) Money(tax.paise - cgst.paise) else Money.ZERO
        val igst = if (supply == SupplyType.INTER_STATE) tax else Money.ZERO
        return GstBreakdown(taxable, tax, cgst, sgst, igst, gross)
    }
}
