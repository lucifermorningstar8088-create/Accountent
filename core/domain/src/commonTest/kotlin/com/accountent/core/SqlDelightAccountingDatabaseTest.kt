package com.accountent.core

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.accountent.db.AccountentDatabase
import kotlinx.coroutines.test.runTest
import kotlinx.datetime.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class SqlDelightAccountingDatabaseTest {
    private fun database(driver: JdbcSqliteDriver): AccountentDatabase {
        AccountentDatabase.Schema.create(driver)
        val db = AccountentDatabase(driver)
        db.localFirstQueries.insertLocalBusinessProfile(
            "biz-1", "Test Business", null, "24", "2026-12-09T00:00:00Z"
        )
        db.localFirstQueries.insertLocalParty(
            "party-1", "biz-1", "CUSTOMER", "Test Customer", null,
            0L, "DEBIT", 1L, "2026-12-09T00:00:00Z"
        )
        return db
    }

    private fun invoice(id: String, number: String = id) = Invoice(
        id = InvoiceId(id),
        partyId = PartyId("party-1"),
        number = number,
        issuedAt = Instant.parse("2026-12-09T00:00:00Z"),
        lines = listOf(
            InvoiceLine(null, "Test item", 1_000, Money(10_000), 1_800, TaxMode.EXCLUSIVE)
        ),
        status = DocumentStatus.POSTED,
        businessId = RecordId("biz-1"),
        documentType = DocumentType.SALE,
        supplyType = SupplyType.INTRA_STATE
    )

    private fun journal(id: String, source: String) = JournalEntry(
        RecordId(id), "INVOICE", RecordId(source),
        Instant.parse("2026-12-09T00:00:00Z"),
        listOf(
            JournalLine("AR", debit = Money(11_800)),
            JournalLine("SALES", credit = Money(11_800))
        )
    )

    private fun mutation(id: String, invoiceId: String) = OutboxMutation(
        RecordId(id), RecordId("biz-1"), "INVOICE", RecordId(invoiceId),
        "UPSERT", """{"invoiceId":"$invoiceId"}""", "2026-12-09T00:00:00Z"
    )

    @Test fun postingPersistsDocumentLinesJournalAndOutbox() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            val db = database(driver)
            val writer = AccountingWriteService(SqlDelightAccountingDatabase(db))
            writer.postInvoice(
                PostInvoiceCommand(invoice("inv-1"), journal("journal-1", "inv-1"), mutation("mut-1", "inv-1"))
            )
            val q = db.localFirstQueries
            assertEquals(1L, q.countLocalDocuments().executeAsOne())
            assertEquals(1L, q.countLocalDocumentLines().executeAsOne())
            assertEquals(1L, q.countLocalJournalEntries().executeAsOne())
            assertEquals(1L, q.countLocalOutbox().executeAsOne())
        } finally {
            driver.close()
        }
    }

    @Test fun journalFailureRollsBackInvoiceLinesAndOutbox() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            val db = database(driver)
            val writer = AccountingWriteService(SqlDelightAccountingDatabase(db))
            writer.postInvoice(
                PostInvoiceCommand(invoice("inv-1"), journal("journal-1", "inv-1"), mutation("mut-1", "inv-1"))
            )
            assertFailsWith<Throwable> {
                writer.postInvoice(
                    PostInvoiceCommand(invoice("inv-2"), journal("journal-1", "inv-2"), mutation("mut-2", "inv-2"))
                )
            }
            val q = db.localFirstQueries
            assertEquals(1L, q.countLocalDocuments().executeAsOne())
            assertEquals(1L, q.countLocalDocumentLines().executeAsOne())
            assertEquals(1L, q.countLocalJournalEntries().executeAsOne())
            assertEquals(1L, q.countLocalOutbox().executeAsOne())
        } finally {
            driver.close()
        }
    }
    @Test fun paymentAllocationsJournalAndOutboxCommitTogether() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            val db = database(driver)
            val writer = AccountingWriteService(SqlDelightAccountingDatabase(db))
            writer.postInvoice(
                PostInvoiceCommand(invoice("inv-1"), journal("journal-1", "inv-1"), mutation("mut-1", "inv-1"))
            )
            val payment = Payment(
                id = PaymentId("pay-1"),
                partyId = PartyId("party-1"),
                amount = Money(3_000),
                receivedAt = Instant.parse("2026-12-09T00:00:00Z"),
                businessId = RecordId("biz-1"),
                paymentNumber = "REC-001",
                direction = PaymentDirection.RECEIVED,
                method = PaymentMethod.UPI
            )
            val paymentJournal = JournalEntry(
                RecordId("journal-pay-1"), "PAYMENT", RecordId("pay-1"),
                payment.receivedAt,
                listOf(
                    JournalLine("BANK", debit = Money(3_000)),
                    JournalLine("AR", credit = Money(3_000))
                )
            )
            val paymentMutation = OutboxMutation(
                RecordId("mut-pay-1"), RecordId("biz-1"), "PAYMENT", RecordId("pay-1"),
                "UPSERT", """{"paymentId":"pay-1"}""", "2026-12-09T00:00:00Z"
            )
            writer.recordPayment(
                RecordPaymentCommand(
                    payment,
                    listOf(PaymentAllocation(payment.id, InvoiceId("inv-1"), Money(3_000))),
                    paymentJournal,
                    paymentMutation
                )
            )
            val q = db.localFirstQueries
            assertEquals(1L, q.countLocalPayments().executeAsOne())
            assertEquals(2L, q.countLocalJournalEntries().executeAsOne())
            assertEquals(2L, q.countLocalOutbox().executeAsOne())
        } finally {
            driver.close()
        }
    }

    @Test fun partyStatementReadsPostedInvoicesAndPaymentsFromSqlite() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            val db = database(driver)
            val writer = AccountingWriteService(SqlDelightAccountingDatabase(db))
            writer.postInvoice(
                PostInvoiceCommand(invoice("inv-ledger"), journal("journal-ledger", "inv-ledger"),
                    mutation("mut-ledger", "inv-ledger"))
            )
            val payment = Payment(
                PaymentId("pay-ledger"), PartyId("party-1"), Money(3_000),
                Instant.parse("2026-12-09T00:00:00Z"), businessId = RecordId("biz-1"),
                paymentNumber = "REC-LEDGER", direction = PaymentDirection.RECEIVED
            )
            val paymentJournal = JournalEntry(
                RecordId("journal-pay-ledger"), "PAYMENT", RecordId("pay-ledger"),
                payment.receivedAt,
                listOf(JournalLine("CASH", debit = Money(3_000)), JournalLine("AR", credit = Money(3_000)))
            )
            writer.recordPayment(RecordPaymentCommand(
                payment, listOf(PaymentAllocation(payment.id, InvoiceId("inv-ledger"), Money(3_000))),
                paymentJournal,
                OutboxMutation(RecordId("mut-pay-ledger"), RecordId("biz-1"), "PAYMENT",
                    RecordId("pay-ledger"), "UPSERT", "{}", "2026-12-09T00:00:00Z")
            ))
            val statement = PartyLedgerService(SqlDelightPartyLedgerDataSource(db))
                .statement(PartyId("party-1"), RecordId("biz-1"))
            assertEquals(2, statement.entries.size)
            assertEquals(Money(8_800), statement.closingBalance.amount)
            assertEquals(LedgerSide.DEBIT, statement.closingBalance.side)
        } finally {
            driver.close()
        }
    }

    @Test fun stockMovementAndOutboxArePersistedInSqlite() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            val db = database(driver)
            println("stock-test: inserting item")
            db.localFirstQueries.insertLocalItem(
                "item-1", "biz-1", "Stock item", "GOODS", "PCS",
                2_000L, 1_250L, 0L, 1L, "2026-12-09T00:00:00Z"
            )
            println("stock-test: constructing movement")
            val movement = StockMovementCommand(
                RecordId("movement-1"), RecordId("biz-1"), ItemId("item-1"),
                "PURCHASE", RecordId("purchase-1"), 2_000, Money(1_250),
                "2026-12-09T00:00:00Z"
            )
            val outbox = OutboxMutation(
                RecordId("mut-stock-1"), RecordId("biz-1"), "STOCK_MOVEMENT",
                movement.id, "UPSERT", "{}", "2026-12-09T00:00:00Z"
            )
            println("stock-test: recording movement and outbox")
            AccountingWriteService(SqlDelightAccountingDatabase(db))
                .recordStockMovement(RecordStockMovementCommand(movement, outbox))
            println("stock-test: verifying stock quantity")
            assertEquals(2_000L, db.localFirstQueries.getItemStockMilli("item-1").executeAsOne())
            println("stock-test: verifying stock valuation")
            assertEquals(2_500L, db.localFirstQueries.getItemStockValuePaise("item-1", "biz-1").executeAsOne())
            assertEquals(1L, db.localFirstQueries.countLocalOutbox().executeAsOne())
        } finally {
            driver.close()
        }
    }


}
