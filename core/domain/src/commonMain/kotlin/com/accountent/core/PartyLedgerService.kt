package com.accountent.core

data class PartyLedgerOpening(
    val amount: Money,
    val side: LedgerSide
)

interface PartyLedgerDataSource {
    /** Must scope by both party ID and business ID; never query by party alone. */
    suspend fun openingBalance(partyId: PartyId, businessId: RecordId): PartyLedgerOpening?
    suspend fun entries(partyId: PartyId, businessId: RecordId): List<PartyLedgerEntry>
}

data class PartyLedgerStatement(
    val partyId: PartyId,
    val businessId: RecordId,
    val openingBalance: PartyLedgerBalance,
    val entries: List<PartyLedgerEntry>,
    val closingBalance: PartyLedgerBalance
)

/**
 * Read use case for the party statement. The data source must enforce tenant
 * scope in every query, including opening balance and movement rows.
 */
class PartyLedgerService(private val source: PartyLedgerDataSource) {
    suspend fun statement(partyId: PartyId, businessId: RecordId): PartyLedgerStatement {
        require(partyId.value.isNotBlank()) { "Party ID is required" }
        require(businessId.value.isNotBlank()) { "Business ID is required" }
        val opening = requireNotNull(source.openingBalance(partyId, businessId)) {
            "Party not found for this business"
        }
        val rows = source.entries(partyId, businessId)
        val closing = PartyLedgerCalculator.closingBalance(opening.amount, opening.side, rows)
        return PartyLedgerStatement(
            partyId = partyId,
            businessId = businessId,
            openingBalance = PartyLedgerBalance(opening.amount, opening.side),
            entries = rows,
            closingBalance = closing
        )
    }
}

/** Validation for stock movement writes before they are persisted atomically. */
data class StockMovementCommand(
    val id: RecordId,
    val businessId: RecordId,
    val itemId: ItemId,
    val sourceType: String,
    val sourceId: RecordId,
    val quantityMilliUnits: Long,
    val unitCost: Money,
    val occurredAt: String
) {
    init {
        require(id.value.isNotBlank() && businessId.value.isNotBlank()) { "Movement and business IDs are required" }
        require(itemId.value.isNotBlank() && sourceId.value.isNotBlank()) { "Item and source IDs are required" }
        require(sourceType.isNotBlank()) { "Movement source type is required" }
        require(quantityMilliUnits != 0L) { "Stock movement quantity cannot be zero" }
        require(unitCost.paise >= 0) { "Stock unit cost cannot be negative" }
        require(occurredAt.isNotBlank()) { "Stock movement date is required" }
    }
}
