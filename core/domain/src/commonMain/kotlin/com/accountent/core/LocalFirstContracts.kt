package com.accountent.core

/**
 * Platform storage and sync contracts shared by Android and Windows.
 * Implementations must persist mutations and outbox records atomically.
 */
enum class SyncState { LOCAL_ONLY, PENDING, SYNCED, CONFLICT, FAILED }

data class SyncMetadata(
    val state: SyncState = SyncState.LOCAL_ONLY,
    val revision: Long = 0,
    val lastError: String? = null
)

data class OutboxMutation(
    val mutationId: RecordId,
    val businessId: RecordId,
    val entityType: String,
    val entityId: RecordId,
    val operation: String,
    val payloadJson: String,
    val createdAt: String,
    val attemptCount: Int = 0
) {
    init {
        require(entityType.isNotBlank()) { "Entity type is required" }
        require(operation in setOf("UPSERT", "TOMBSTONE")) { "Unsupported outbox operation" }
        require(payloadJson.isNotBlank()) { "Outbox payload is required" }
        require(attemptCount >= 0) { "Attempt count cannot be negative" }
    }
}

/**
 * Adapter contract: SQLite implementation must use one transaction for
 * business-record persistence + enqueue(). Never acknowledge before commit.
 */
interface LocalFirstStore {
    suspend fun enqueue(mutation: OutboxMutation)
    suspend fun pending(limit: Int = 100): List<OutboxMutation>
    suspend fun markSynced(mutationId: RecordId, serverRevision: Long)
    suspend fun markFailed(mutationId: RecordId, message: String)
    suspend fun markConflict(mutationId: RecordId, message: String)
}

/** Authenticated sync API. Implementations must use TLS and stable idempotency IDs. */
interface SyncGateway {
    suspend fun push(mutations: List<OutboxMutation>): List<SyncAcknowledgement>
}

data class SyncAcknowledgement(
    val mutationId: RecordId,
    val accepted: Boolean,
    val serverRevision: Long? = null,
    val conflict: Boolean = false,
    val message: String? = null
)

class SyncCoordinator(
    private val store: LocalFirstStore,
    private val gateway: SyncGateway
) {
    suspend fun synchronize(batchSize: Int = 100): Int {
        require(batchSize in 1..500) { "Batch size must be between 1 and 500" }
        val batch = store.pending(batchSize)
        if (batch.isEmpty()) return 0
        val acknowledgements = gateway.push(batch)
        val knownIds = batch.map { it.mutationId }.toSet()
        require(acknowledgements.all { it.mutationId in knownIds }) {
            "Sync gateway returned an unknown mutation ID"
        }
        acknowledgements.forEach { ack ->
            when {
                ack.accepted && ack.serverRevision != null ->
                    store.markSynced(ack.mutationId, ack.serverRevision)
                ack.conflict ->
                    store.markConflict(ack.mutationId, ack.message ?: "Revision conflict")
                else ->
                    store.markFailed(ack.mutationId, ack.message ?: "Server rejected mutation")
            }
        }
        return acknowledgements.count { it.accepted && it.serverRevision != null }
    }
}
