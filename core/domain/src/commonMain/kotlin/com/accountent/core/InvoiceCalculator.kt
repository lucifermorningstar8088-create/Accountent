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
 * Deterministic invoice arithmetic. Values are rounded at each line to paise,
 * then line totals are summed. This keeps printed lines and invoice total aligned.
 */
object InvoiceCalculator {
    private fun add(total: Long, amount: Long): Long {
        require(amount >= 0 && total <= Long.MAX_VALUE - amount) { "Invoice total overflow" }
        return total + amount
    }

    fun calculate(lines: List<InvoiceLine>, supply: SupplyType): InvoiceTotals {
        require(lines.isNotEmpty()) { "Invoice must contain at least one line" }
        val calculated = lines.map { line ->
            require(line.description.isNotBlank()) { "Invoice line description is required" }
            require(line.quantityMilliUnits > 0) { "Invoice quantity must be positive" }
            require(line.taxRateBasisPoints in 0..10_000) { "GST rate is out of range" }
            CalculatedInvoiceLine(
                line,
                GstCalculator.calculate(
                    line.unitPrice,
                    line.quantityMilliUnits,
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
