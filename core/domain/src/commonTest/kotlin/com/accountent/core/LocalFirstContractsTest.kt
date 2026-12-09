package com.accountent.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class LocalFirstContractsTest {
    @Test
    fun outboxRejectsUnsupportedOperation() {
        assertFailsWith<IllegalArgumentException> {
            OutboxMutation(RecordId("m1"), RecordId("b1"), "INVOICE", RecordId("i1"),
                "DELETE", "{}", "2026-12-09T00:00:00Z")
        }
    }

    @Test
    fun outboxRejectsNegativeRetryCount() {
        assertFailsWith<IllegalArgumentException> {
            OutboxMutation(RecordId("m1"), RecordId("b1"), "INVOICE", RecordId("i1"),
                "UPSERT", "{}", "2026-12-09T00:00:00Z", -1)
        }
    }

    @Test
    fun acknowledgementCountOnlyCountsAcceptedCanonicalMutations() {
        val accepted = SyncAcknowledgement(RecordId("m1"), true, 3)
        val rejected = SyncAcknowledgement(RecordId("m2"), false, message = "RLS")
        assertEquals(true, accepted.accepted && accepted.serverRevision != null)
        assertEquals(false, rejected.accepted && rejected.serverRevision != null)
    }
}
