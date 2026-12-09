package com.accountent.core

/**
 * Validates payment allocations before a database transaction persists them.
 * The repository layer must save payment, allocations and ledger entries atomically.
 */
object PaymentRules {
    private fun checkedAdd(total: Long, amount: Long): Long {
        require(amount >= 0 && total <= Long.MAX_VALUE - amount) { "Payment allocation total overflow" }
        return total + amount
    }

    fun validateAllocation(
        payment: Payment,
        allocations: List<PaymentAllocation>,
        invoiceOutstanding: Map<InvoiceId, Money>
    ) {
        require(payment.amount.paise > 0) { "Payment must be greater than zero" }
        require(allocations.all { it.paymentId == payment.id }) { "Allocation payment ID mismatch" }
        require(allocations.all { it.amount.paise > 0 }) { "Allocation must be positive" }

        var allocatedTotal = 0L
        val byInvoice = mutableMapOf<InvoiceId, Long>()
        allocations.forEach { allocation ->
            allocatedTotal = checkedAdd(allocatedTotal, allocation.amount.paise)
            byInvoice[allocation.invoiceId] = checkedAdd(
                byInvoice[allocation.invoiceId] ?: 0L,
                allocation.amount.paise
            )
        }
        require(allocatedTotal <= payment.amount.paise) {
            "Allocated amount cannot exceed payment"
        }
        byInvoice.forEach { (invoiceId, amount) ->
            val outstanding = invoiceOutstanding[invoiceId] ?: error("Invoice not found")
            require(outstanding.paise >= 0) { "Invoice outstanding cannot be negative" }
            require(amount <= outstanding.paise) {
                "Allocation cannot exceed invoice outstanding"
            }
        }
    }
}
