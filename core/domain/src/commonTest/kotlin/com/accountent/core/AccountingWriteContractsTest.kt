package com.accountent.core

import kotlinx.datetime.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlinx.coroutines.test.runTest

class AccountingWriteContractsTest {
    private class FakeDatabase(private val failOn: String? = null) : LocalAccountingDatabase {
        val events = mutableListOf<String>()
        private fun record(event: String) {
            events += event
            if (event == failOn) error("Simulated storage failure at $event")
        }
        override fun <T> transaction(block: (AccountingTransaction) -> T): T {
            record("begin")
            return try {
                val result = block(object : AccountingTransaction {
                    override fun saveInvoice(invoice: Invoice) { record("invoice") }
                    override fun saveInvoiceLines(invoiceId: InvoiceId, lines: List<InvoiceLine>) { record("lines") }
                    override fun savePayment(payment: Payment) { record("payment") }
                    override fun saveAllocations(paymentId: PaymentId, allocations: List<PaymentAllocation>) { record("allocations") }
                    override fun saveStockMovement(movement: StockMovementCommand) { record("stock") }
                    override fun saveJournal(entry: JournalEntry) { record("journal") }
                    override fun enqueue(mutation: OutboxMutation) { record("outbox") }
                })
                record("commit")
                result
            } catch (error: Throwable) {
                record("rollback")
                throw error
            }
        }
    }

    private fun invoice() = Invoice(
        id = InvoiceId("inv-1"),
        partyId = PartyId("party-1"),
        number = "INV-001",
        issuedAt = Instant.parse("2026-12-09T00:00:00Z"),
        lines = listOf(InvoiceLine(null, "Item", 1000, Money(500), 0, TaxMode.EXCLUSIVE)),
        status = DocumentStatus.POSTED
    )

    private fun journal(sourceType: String, sourceId: String) = JournalEntry(
        RecordId("je-1"), sourceType, RecordId(sourceId),
        Instant.parse("2026-12-09T00:00:00Z"),
        listOf(JournalLine("AR", debit = Money(500)), JournalLine("SALES", credit = Money(500)))
    )

    private fun mutation(type: String, id: String) = OutboxMutation(
        RecordId("mut-1"), RecordId("biz-1"), type, RecordId(id),
        "UPSERT", "{}", "2026-12-09T00:00:00Z"
    )

    @Test fun invoiceAndLedgerAndOutboxCommitInOneTransaction() = runTest {
        val db = FakeDatabase()
        val service = AccountingWriteService(db)
        service.postInvoice(PostInvoiceCommand(invoice(), journal("INVOICE", "inv-1"), mutation("INVOICE", "inv-1")))
        assertEquals(listOf("begin", "invoice", "lines", "journal", "outbox", "commit"), db.events)
    }

    @Test fun invalidInvoiceDoesNotOpenTransaction() = runTest {
        val db = FakeDatabase()
        val service = AccountingWriteService(db)
        val invalid = invoice().copy(lines = emptyList())
        assertFailsWith<IllegalArgumentException> {
            service.postInvoice(PostInvoiceCommand(invalid, journal("INVOICE", "inv-1"), mutation("INVOICE", "inv-1")))
        }
        assertEquals(emptyList(), db.events)
    }

    @Test fun paymentLedgerAndOutboxAreCommittedTogether() = runTest {
        val db = FakeDatabase()
        val service = AccountingWriteService(db)
        val payment = Payment(
            PaymentId("pay-1"), PartyId("party-1"), Money(300),
            Instant.parse("2026-12-09T00:00:00Z")
        )
        val paymentJournal = JournalEntry(
            RecordId("je-pay-1"), "PAYMENT", RecordId("pay-1"),
            Instant.parse("2026-12-09T00:00:00Z"),
            listOf(JournalLine("CASH", debit = Money(300)), JournalLine("AR", credit = Money(300)))
        )
        val mutation = OutboxMutation(
            RecordId("mut-pay-1"), RecordId("biz-1"), "PAYMENT", RecordId("pay-1"),
            "UPSERT", "{}", "2026-12-09T00:00:00Z"
        )
        service.recordPayment(RecordPaymentCommand(
            payment,
            listOf(PaymentAllocation(payment.id, InvoiceId("inv-1"), Money(300))),
            paymentJournal,
            mutation
        ))
        assertEquals(listOf("begin", "payment", "allocations", "journal", "outbox", "commit"), db.events)
    }

    @Test fun storageFailureRollsBackAndPropagates() = runTest {
        val db = FakeDatabase(failOn = "outbox")
        val service = AccountingWriteService(db)
        val error = assertFailsWith<IllegalStateException> {
            service.postInvoice(PostInvoiceCommand(invoice(), journal("INVOICE", "inv-1"), mutation("INVOICE", "inv-1")))
        }
        assertEquals("Simulated storage failure at outbox", error.message)
        assertEquals(listOf("begin", "invoice", "lines", "journal", "outbox", "rollback"), db.events)
    }

    @Test fun stockMovementAndOutboxCommitAtomically() = runTest {
        val db = FakeDatabase()
        val service = AccountingWriteService(db)
        val movement = StockMovementCommand(
            RecordId("move-1"), RecordId("biz-1"), ItemId("item-1"),
            "PURCHASE", RecordId("doc-1"), 2_000, Money(1250),
            "2026-12-09T00:00:00Z"
        )
        service.recordStockMovement(RecordStockMovementCommand(movement, mutation("STOCK_MOVEMENT", "move-1")))
        assertEquals(listOf("begin", "stock", "outbox", "commit"), db.events)
    }


}
