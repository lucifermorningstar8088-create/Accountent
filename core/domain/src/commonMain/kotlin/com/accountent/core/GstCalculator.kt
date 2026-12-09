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
 * Arithmetic is checked and uses integer paise only.
 */
object GstCalculator {
    private const val BASIS = 10_000L

    private fun checkedAdd(a: Long, b: Long): Long {
        require(b >= 0 && a <= Long.MAX_VALUE - b) { "GST amount overflow" }
        return a + b
    }

    private fun checkedMultiply(a: Long, b: Long): Long {
        require(a >= 0 && b >= 0 && (b == 0L || a <= Long.MAX_VALUE / b)) {
            "GST amount overflow"
        }
        return a * b
    }

    private fun taxFor(taxable: Long, rate: Long): Long {
        // Split division before multiplication to avoid intermediate overflow.
        val whole = checkedMultiply(taxable / BASIS, rate)
        val fraction = (taxable % BASIS) * rate / BASIS
        return checkedAdd(whole, fraction)
    }

    fun calculate(
        unitPrice: Money,
        quantity: Long,
        rateBasisPoints: Int,
        mode: TaxMode,
        supply: SupplyType
    ): GstBreakdown {
        require(unitPrice.paise >= 0) { "Unit price cannot be negative" }
        require(quantity >= 0) { "Quantity cannot be negative" }
        require(rateBasisPoints in 0..10_000) { "GST rate must be between 0% and 100%" }

        val entered = checkedMultiply(unitPrice.paise, quantity)
        val rate = rateBasisPoints.toLong()
        val taxable = when (mode) {
            TaxMode.EXCLUSIVE -> entered
            TaxMode.INCLUSIVE -> {
                val denominator = BASIS + rate
                checkedAdd(
                    checkedMultiply(entered / denominator, BASIS),
                    (entered % denominator) * BASIS / denominator
                )
            }
        }
        val tax = when (mode) {
            TaxMode.EXCLUSIVE -> taxFor(taxable, rate)
            TaxMode.INCLUSIVE -> entered - taxable
        }
        val gross = when (mode) {
            TaxMode.EXCLUSIVE -> checkedAdd(taxable, tax)
            TaxMode.INCLUSIVE -> entered
        }
        val cgst = if (supply == SupplyType.INTRA_STATE) Money(tax / 2) else Money.ZERO
        val sgst = if (supply == SupplyType.INTRA_STATE) Money(tax - cgst.paise) else Money.ZERO
        val igst = if (supply == SupplyType.INTER_STATE) Money(tax) else Money.ZERO
        return GstBreakdown(Money(taxable), Money(tax), cgst, sgst, igst, Money(gross))
    }
}
