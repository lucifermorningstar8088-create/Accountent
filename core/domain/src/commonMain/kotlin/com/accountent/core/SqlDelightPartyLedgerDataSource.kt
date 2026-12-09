package com.accountent.core

import com.accountent.db.AccountentDatabase

/**
 * SQLDelight-backed party statement reader. Each query includes business ID
 * in its predicate so a party's ledger cannot cross tenant boundaries.
 */
class SqlDelightPartyLedgerDataSource(
    private val database: AccountentDatabase
) : PartyLedgerDataSource {
    override suspend fun openingBalance(
        partyId: PartyId,
        businessId: RecordId
    ): PartyLedgerOpening? {
        val row = database.localFirstQueries
            .getPartyOpeningBalance(partyId.value, businessId.value)
            .executeAsOneOrNull() ?: return null
        val side = when (row.openingBalanceSide) {
            "DEBIT" -> LedgerSide.DEBIT
            "CREDIT" -> LedgerSide.CREDIT
            else -> error("Invalid stored opening balance side")
        }
        return PartyLedgerOpening(Money(row.openingBalancePaise), side)
    }

    override suspend fun entries(
        partyId: PartyId,
        businessId: RecordId
    ): List<PartyLedgerEntry> =
        database.localFirstQueries
            .getPartyLedgerEntries(
                partyId.value,
                businessId.value,
                partyId.value,
                businessId.value
            )
            .executeAsList()
            .map { row ->
                PartyLedgerEntry(
                    id = row.id,
                    date = row.entryDate,
                    description = row.description,
                    debit = Money(row.debitPaise),
                    credit = Money(row.creditPaise)
                )
            }
}
