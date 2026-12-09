package com.accountent.core

import kotlinx.datetime.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlinx.coroutines.test.runTest

class AccountingWriteContractsTest {
    private class FakeDatabase : LocalAccountingDatabase {
        val events = mutableListOf<String>()
        override suspend fun <T> transaction(block: suspend (AccountingTransaction) -> T): T {
            events += "begin"
            return try {
                val result = block(object : AccountingTransaction {
                    override suspend fun saveInvoice(invoice: Invoice) { events += "invoice" }
                    override suspend fun saveInvoiceLines(invoiceId: InvoiceId, lines: List<InvoiceLine>) { events += "lines" }
                    override suspend fun savePayment(payment: Payment) { events += "payment" }
                    override suspend fun saveAllocations(paymentId: PaymentId, allocations: List<PaymentAllocation>) { events += "allocations" }
                    override suspend fun saveJournal(entry: JournalEntry) { events += "journal" }
                    override suspend fun enqueue(mutation: OutboxMutation) { events += "outbox" }
                })
                events += "commit"
                result
            } catch (error: Throwable) {
                events += "rollback"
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

}
