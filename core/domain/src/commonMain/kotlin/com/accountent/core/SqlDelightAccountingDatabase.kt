package com.accountent.core

import com.accountent.db.AccountentDatabase

/**
 * Concrete local accounting writer. All writes made by the transaction adapter,
 * including the outbox insert, are executed inside SQLDelight's SQLite tx.
 *
 * Business IDs are required on posted documents/payments to enforce tenant scope.
 * This adapter deliberately does not perform network work.
 */
class SqlDelightAccountingDatabase(
    private val database: AccountentDatabase
) : LocalAccountingDatabase {

    override fun <T> transaction(block: (AccountingTransaction) -> T): T {
        // SQLDelight's generated transaction API returns Unit, so capture the
        // callback result while letting exceptions escape and trigger rollback.
        val unset = Any()
        var result: Any? = unset
        database.transaction {
            val tx = SqlAccountingTransaction(database)
            result = block(tx)
        }
        check(result !== unset) { "SQLDelight transaction callback did not execute" }
        @Suppress("UNCHECKED_CAST")
        return result as T
    }

    private class SqlAccountingTransaction(
        private val database: AccountentDatabase
    ) : AccountingTransaction {
        private var businessId: String? = null
        private var currentInvoice: Invoice? = null

        private val queries get() = database.localFirstQueries

        override fun saveInvoice(invoice: Invoice) {
            val business = requireNotNull(invoice.businessId) {
                "Invoice businessId is required for database persistence"
            }
            require(invoice.revision > 0) { "Invoice revision must be positive" }
            businessId = business.value
            currentInvoice = invoice
            val totals = InvoiceCalculator.calculate(invoice.lines, invoice.supplyType)
            queries.insertLocalDocument(
                invoice.id.value,
                business.value,
                invoice.partyId.value,
                invoice.documentType.name,
                invoice.number,
                invoice.status.name,
                invoice.issuedAt.toString(),
                invoice.dueDate?.toString(),
                totals.taxableValue.paise,
                0L,
                totals.totalTax.paise,
                totals.grandTotal.paise,
                0L,
                invoice.revision,
                invoice.issuedAt.toString(),
                invoice.issuedAt.toString()
            )
        }

        override fun saveInvoiceLines(invoiceId: InvoiceId, lines: List<InvoiceLine>) {
            val invoice = requireNotNull(currentInvoice) {
                "Invoice header must be saved before its lines"
            }
            require(invoice.id == invoiceId) { "Invoice lines do not match active invoice" }
            val totals = InvoiceCalculator.calculate(lines, invoice.supplyType)
            queries.deleteLocalDocumentLines(invoiceId.value)
            totals.lines.forEachIndexed { index, row ->
                val line = row.source
                queries.insertLocalDocumentLine(
                    "${invoiceId.value}:line:$index",
                    invoiceId.value,
                    line.itemId?.value,
                    line.description,
                    line.quantityMilliUnits,
                    "PCS",
                    line.unitPrice.paise,
                    0L,
                    line.taxRateBasisPoints.toLong(),
                    row.tax.taxableValue.paise,
                    row.tax.cgst.paise,
                    row.tax.sgst.paise,
                    row.tax.igst.paise,
                    row.tax.gross.paise
                )
            }
        }

        override fun savePayment(payment: Payment) {
            val business = requireNotNull(payment.businessId) {
                "Payment businessId is required for database persistence"
            }
            require(payment.revision > 0) { "Payment revision must be positive" }
            businessId = business.value
            queries.insertLocalPayment(
                payment.id.value,
                business.value,
                payment.partyId.value,
                payment.paymentNumber,
                payment.direction.name,
                payment.method.name,
                payment.amount.paise,
                payment.receivedAt.toString(),
                payment.reference,
                "POSTED",
                payment.revision,
                payment.receivedAt.toString()
            )
        }

        override fun saveAllocations(paymentId: PaymentId, allocations: List<PaymentAllocation>) {
            require(allocations.all { it.paymentId == paymentId }) {
                "Payment allocations do not match active payment"
            }
            allocations.forEach { allocation ->
                queries.insertLocalPaymentAllocation(
                    "${paymentId.value}:invoice:${allocation.invoiceId.value}",
                    paymentId.value,
                    allocation.invoiceId.value,
                    allocation.amount.paise
                )
            }
        }

        override fun saveStockMovement(movement: StockMovementCommand) {
            // Stock-only transactions have no invoice/payment to establish scope.
            // Set the business context before enqueue() validates the outbox.
            businessId = movement.businessId.value
            queries.insertLocalStockMovement(
                movement.id.value,
                movement.businessId.value,
                movement.itemId.value,
                movement.sourceType,
                movement.sourceId.value,
                movement.quantityMilliUnits,
                movement.unitCost.paise,
                movement.occurredAt,
                movement.occurredAt
            )
        }

        override fun saveJournal(entry: JournalEntry) {
            val business = requireNotNull(businessId) {
                "Invoice or payment must be saved before its journal"
            }
            queries.insertLocalJournalEntry(
                entry.id.value,
                business,
                entry.sourceType,
                entry.sourceId.value,
                entry.date.toString(),
                null,
                "POSTED",
                entry.date.toString()
            )
            entry.lines.forEachIndexed { index, line ->
                queries.insertLocalJournalLine(
                    "${entry.id.value}:line:$index",
                    entry.id.value,
                    line.accountCode,
                    line.debit.paise,
                    line.credit.paise
                )
            }
        }

        override fun enqueue(mutation: OutboxMutation) {
            require(mutation.businessId.value == businessId) {
                "Outbox business ID must match the posted record's business"
            }
            queries.insertOutbox(
                mutation.mutationId.value,
                mutation.businessId.value,
                mutation.entityType,
                mutation.entityId.value,
                mutation.operation,
                mutation.payloadJson,
                mutation.createdAt,
                mutation.attemptCount.toLong()
            )
        }
    }
}
