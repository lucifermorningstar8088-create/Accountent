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
}
