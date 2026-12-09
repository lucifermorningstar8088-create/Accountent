package com.accountent.core

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import com.accountent.db.AccountentDatabase
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class SqlDelightLocalFirstStoreTest {
    private fun mutation(id: String = "mutation-1") = OutboxMutation(
        mutationId = RecordId(id),
        businessId = RecordId("business-1"),
        entityType = "INVOICE",
        entityId = RecordId("invoice-1"),
        operation = "UPSERT",
        payloadJson = """{"invoiceId":"invoice-1"}""",
        createdAt = "2026-12-09T00:00:00Z"
    )

    @Test fun outboxPersistsAndAcknowledgementRemovesFromPending() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            AccountentDatabase.Schema.create(driver)
            val store = SqlDelightLocalFirstStore(AccountentDatabase(driver))
            store.enqueue(mutation())

            assertEquals(listOf(mutation()), store.pending())

            store.markSynced(RecordId("mutation-1"), 1)
            assertTrue(store.pending().isEmpty())
        } finally {
            driver.close()
        }
    }

    @Test fun failedMutationRetriesAndConflictIsHeldBack() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            AccountentDatabase.Schema.create(driver)
            val store = SqlDelightLocalFirstStore(AccountentDatabase(driver))
            store.enqueue(mutation())

            store.markFailed(RecordId("mutation-1"), "temporary network error")
            assertEquals(1, store.pending().single().attemptCount)

            store.markConflict(RecordId("mutation-1"), "revision conflict")
            assertTrue(store.pending().isEmpty())
        } finally {
            driver.close()
        }
    }
    @Test fun duplicateMutationIdIsIdempotentButDifferentPayloadIsRejected() = runTest {
        val driver = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)
        try {
            AccountentDatabase.Schema.create(driver)
            val store = SqlDelightLocalFirstStore(AccountentDatabase(driver))
            val original = mutation()
            store.enqueue(original)
            store.markFailed(original.mutationId, "temporary failure")

            store.enqueue(original)
            assertEquals(1, store.pending().single().attemptCount)

            assertFailsWith<IllegalArgumentException> {
                store.enqueue(original.copy(payloadJson = """{"invoiceId":"other"}"""))
            }
        } finally {
            driver.close()
        }
    }

}
