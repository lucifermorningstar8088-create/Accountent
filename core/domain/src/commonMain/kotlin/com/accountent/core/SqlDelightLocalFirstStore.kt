package com.accountent.core

import com.accountent.db.AccountentDatabase

/**
 * Durable SQLDelight implementation of the sync outbox.
 *
 * Each state change is persisted immediately. Business posting code must call
 * enqueue through its own AccountingTransaction implementation so the record
 * and outbox mutation share the same SQL transaction.
 */
class SqlDelightLocalFirstStore(
    private val database: AccountentDatabase
) : LocalFirstStore {

    override suspend fun enqueue(mutation: OutboxMutation) {
        val queries = database.localSyncOutboxQueries
        val existing = queries.selectOutboxByMutationId(mutation.mutationId.value)
            .executeAsOneOrNull()
        if (existing != null) {
            require(
                existing.businessId == mutation.businessId.value &&
                    existing.entityType == mutation.entityType &&
                    existing.entityId == mutation.entityId.value &&
                    existing.operation == mutation.operation &&
                    existing.payloadJson == mutation.payloadJson &&
                    existing.createdAt == mutation.createdAt
            ) { "Mutation ID already exists with different content" }
            return // idempotent retry: do not reset retry/conflict/sync state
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

    override suspend fun pending(limit: Int): List<OutboxMutation> {
        require(limit in 1..500) { "Outbox limit must be between 1 and 500" }
        return database.localSyncOutboxQueries.selectPendingOutbox(limit.toLong())
            .executeAsList()
            .map { row ->
                OutboxMutation(
                    mutationId = RecordId(row.mutationId),
                    businessId = RecordId(row.businessId),
                    entityType = row.entityType,
                    entityId = RecordId(row.entityId),
                    operation = row.operation,
                    payloadJson = row.payloadJson,
                    createdAt = row.createdAt,
                    attemptCount = row.attemptCount.toInt()
                )
            }
    }

    override suspend fun markSynced(mutationId: RecordId, serverRevision: Long) {
        require(serverRevision > 0) { "Server revision must be positive" }
        database.localSyncOutboxQueries.markOutboxSynced(
            serverRevision,
            mutationId.value
        )
    }

    override suspend fun markFailed(mutationId: RecordId, message: String) {
        require(message.isNotBlank()) { "Failure message is required" }
        database.localSyncOutboxQueries.recordOutboxFailure(
            message.take(MAX_ERROR_LENGTH),
            mutationId.value
        )
    }

    override suspend fun markConflict(mutationId: RecordId, message: String) {
        require(message.isNotBlank()) { "Conflict message is required" }
        database.localSyncOutboxQueries.markOutboxConflict(
            message.take(MAX_ERROR_LENGTH),
            mutationId.value
        )
    }

    private companion object {
        const val MAX_ERROR_LENGTH = 1000
    }
}
