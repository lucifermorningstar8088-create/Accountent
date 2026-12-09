package com.accountent.core

/**
 * Validates payment allocations before a database transaction persists them.
 * The repository layer must save payment, allocations and ledger entries atomically.
 */
object PaymentRules {
    fun validateAllocation(payment: Payment, allocations: List<PaymentAllocation>,
                           invoiceOutstanding: Map<InvoiceId, Money>) {
        require(payment.amount.paise > 0) { "Payment must be greater than zero" }
        require(allocations.all { it.paymentId == payment.id }) { "Allocation payment ID mismatch" }
        require(allocations.all { it.amount.paise > 0 }) { "Allocation must be positive" }
        require(allocations.sumOf { it.amount.paise } <= payment.amount.paise) {
            "Allocated amount cannot exceed payment"
        }
        allocations.forEach { allocation ->
            val outstanding = invoiceOutstanding[allocation.invoiceId]
                ?: error("Invoice not found")
            require(allocation.amount.paise <= outstanding.paise) {
                "Allocation cannot exceed invoice outstanding"
            }
        }
    }
}
