package com.accountent.core

/**
 * All methods in an AccountingTransaction are committed or rolled back together.
 * Platform adapters must implement this using one SQLite transaction.
 */
interface AccountingTransaction {
    fun saveInvoice(invoice: Invoice)
    fun saveInvoiceLines(invoiceId: InvoiceId, lines: List<InvoiceLine>)
    fun savePayment(payment: Payment)
    fun saveAllocations(paymentId: PaymentId, allocations: List<PaymentAllocation>)
    fun saveStockMovement(movement: StockMovementCommand)
    fun saveJournal(entry: JournalEntry)
    fun enqueue(mutation: OutboxMutation)
}

interface LocalAccountingDatabase {
    fun <T> transaction(block: (AccountingTransaction) -> T): T
}

data class PostInvoiceCommand(
    val invoice: Invoice,
    val journal: JournalEntry,
    val outboxMutation: OutboxMutation
)

data class RecordPaymentCommand(
    val payment: Payment,
    val allocations: List<PaymentAllocation>,
    val journal: JournalEntry,
    val outboxMutation: OutboxMutation
)

data class RecordStockMovementCommand(
    val movement: StockMovementCommand,
    val outboxMutation: OutboxMutation
)

/**
 * Use cases guarantee that local business records, ledger entries and sync
 * mutations are written atomically. Network calls must never occur in this tx.
 */
class AccountingWriteService(private val database: LocalAccountingDatabase) {
    suspend fun postInvoice(command: PostInvoiceCommand) {
        val invoice = command.invoice
        require(invoice.status == DocumentStatus.POSTED) { "Only posted invoices can be journaled" }
        require(invoice.number.isNotBlank()) { "Invoice number is required" }
        require(invoice.lines.isNotEmpty()) { "Invoice must contain at least one line" }
        invoice.lines.forEach { line ->
            require(line.description.isNotBlank()) { "Invoice line description is required" }
            require(line.quantityMilliUnits > 0) { "Invoice line quantity must be positive" }
            require(line.unitPrice.paise >= 0) { "Invoice line price cannot be negative" }
            require(line.taxRateBasisPoints in 0..10_000) { "GST rate is out of range" }
        }
        validateSourceMutation(command.outboxMutation, "INVOICE", invoice.id.value)
        validateJournalSource(command.journal, "INVOICE", invoice.id.value)
        AccountingValidation.validateJournal(command.journal.lines)
        database.transaction { tx ->
            tx.saveInvoice(invoice)
            tx.saveInvoiceLines(invoice.id, invoice.lines)
            tx.saveJournal(command.journal)
            tx.enqueue(command.outboxMutation)
        }
    }

    suspend fun recordPayment(command: RecordPaymentCommand) {
        val payment = command.payment
        require(payment.amount.paise > 0) { "Payment amount must be positive" }
        require(command.allocations.all { it.paymentId == payment.id }) {
            "Allocation payment ID does not match"
        }
        AccountingValidation.validateAllocation(payment.amount, command.allocations.map { it.amount })
        validateSourceMutation(command.outboxMutation, "PAYMENT", payment.id.value)
        validateJournalSource(command.journal, "PAYMENT", payment.id.value)
        AccountingValidation.validateJournal(command.journal.lines)
        database.transaction { tx ->
            tx.savePayment(payment)
            tx.saveAllocations(payment.id, command.allocations)
            tx.saveJournal(command.journal)
            tx.enqueue(command.outboxMutation)
        }
    }


    suspend fun recordStockMovement(command: RecordStockMovementCommand) {
        val movement = command.movement
        validateSourceMutation(command.outboxMutation, "STOCK_MOVEMENT", movement.id.value)
        require(command.outboxMutation.businessId == movement.businessId) {
            "Stock movement outbox business ID must match"
        }
        database.transaction { tx ->
            tx.saveStockMovement(movement)
            tx.enqueue(command.outboxMutation)
        }
    }

    private fun validateSourceMutation(mutation: OutboxMutation, type: String, id: String) {
        require(mutation.entityType == type && mutation.entityId.value == id) {
            "Outbox mutation must refer to the posted record"
        }
        require(mutation.operation == "UPSERT") { "Posting requires an UPSERT mutation" }
    }

    private fun validateJournalSource(entry: JournalEntry, type: String, id: String) {
        require(entry.sourceType == type && entry.sourceId.value == id) {
            "Journal source must refer to the posted record"
        }
    }
}
