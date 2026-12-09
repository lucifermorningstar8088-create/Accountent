package com.accountent.core

data class CalculatedInvoiceLine(
    val source: InvoiceLine,
    val tax: GstBreakdown
)

data class InvoiceTotals(
    val lines: List<CalculatedInvoiceLine>,
    val taxableValue: Money,
    val totalTax: Money,
    val cgst: Money,
    val sgst: Money,
    val igst: Money,
    val grandTotal: Money
)

/**
 * Quantity is stored in milli-units (1000 = one unit). Each extended line
 * amount is rounded half-up to the nearest paise before GST and invoice totals.
 */
object InvoiceCalculator {
    private fun add(total: Long, amount: Long): Long {
        require(amount >= 0 && total <= Long.MAX_VALUE - amount) { "Invoice total overflow" }
        return total + amount
    }

    private fun multiplyMilli(unitPrice: Money, quantityMilli: Long): Money {
        require(unitPrice.paise >= 0) { "Unit price cannot be negative" }
        require(quantityMilli > 0) { "Invoice quantity must be positive" }
        val price = unitPrice.paise
        val whole = price / 1_000L
        val remainder = price % 1_000L
        require(whole == 0L || quantityMilli <= Long.MAX_VALUE / whole) {
            "Invoice line amount overflow"
        }
        val wholeAmount = whole * quantityMilli
        val fractionalWhole = (remainder * (quantityMilli / 1_000L))
        val fractionalRemainder = remainder * (quantityMilli % 1_000L)
        val fractionalRounded = (fractionalRemainder + 500L) / 1_000L
        val fractional = add(fractionalWhole, fractionalRounded)
        return Money(add(wholeAmount, fractional))
    }

    fun calculate(lines: List<InvoiceLine>, supply: SupplyType): InvoiceTotals {
        require(lines.isNotEmpty()) { "Invoice must contain at least one line" }
        val calculated = lines.map { line ->
            require(line.description.isNotBlank()) { "Invoice line description is required" }
            require(line.taxRateBasisPoints in 0..10_000) { "GST rate is out of range" }
            val extendedPrice = multiplyMilli(line.unitPrice, line.quantityMilliUnits)
            CalculatedInvoiceLine(
                line,
                GstCalculator.calculate(
                    extendedPrice,
                    1L,
                    line.taxRateBasisPoints,
                    line.taxMode,
                    supply
                )
            )
        }
        var taxable = 0L
        var tax = 0L
        var cgst = 0L
        var sgst = 0L
        var igst = 0L
        var gross = 0L
        calculated.forEach { row ->
            taxable = add(taxable, row.tax.taxableValue.paise)
            tax = add(tax, row.tax.totalTax.paise)
            cgst = add(cgst, row.tax.cgst.paise)
            sgst = add(sgst, row.tax.sgst.paise)
            igst = add(igst, row.tax.igst.paise)
            gross = add(gross, row.tax.gross.paise)
        }
        return InvoiceTotals(
            calculated, Money(taxable), Money(tax), Money(cgst),
            Money(sgst), Money(igst), Money(gross)
        )
    }
}
