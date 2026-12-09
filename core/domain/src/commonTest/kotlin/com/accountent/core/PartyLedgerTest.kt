package com.accountent.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlinx.coroutines.test.runTest

class PartyLedgerTest {
    @Test fun openingDebitAndPaymentsReduceReceivable() {
        val balance = PartyLedgerCalculator.closingBalance(
            Money(12_000),
            LedgerSide.DEBIT,
            listOf(
                PartyLedgerEntry("inv-1", "2026-12-01", "Sales invoice", debit = Money(8_000)),
                PartyLedgerEntry("pay-1", "2026-12-02", "Payment received", credit = Money(5_000))
            )
        )
        assertEquals(Money(15_000), balance.amount)
        assertEquals(LedgerSide.DEBIT, balance.side)
        assertEquals(15_000, balance.signedPaise)
    }

    @Test fun supplierCreditBalanceAndPaymentReducePayable() {
        val balance = PartyLedgerCalculator.closingBalance(
            Money(20_000),
            LedgerSide.CREDIT,
            listOf(PartyLedgerEntry("payment", "2026-12-02", "Paid to supplier", debit = Money(7_500)))
        )
        assertEquals(Money(12_500), balance.amount)
        assertEquals(LedgerSide.CREDIT, balance.side)
        assertEquals(-12_500, balance.signedPaise)
    }

    @Test fun ledgerRowCannotContainBothSidesOrNegativeAmounts() {
        assertFailsWith<IllegalArgumentException> {
            PartyLedgerEntry("bad", "2026-12-01", "Invalid", debit = Money(10), credit = Money(10))
        }
        assertFailsWith<IllegalArgumentException> {
            PartyLedgerEntry("bad", "2026-12-01", "Invalid", debit = Money(-1))
        }
    }

    @Test fun rejectsBalanceOverflow() {
        assertFailsWith<IllegalArgumentException> {
            PartyLedgerCalculator.closingBalance(
                Money(Long.MAX_VALUE), LedgerSide.DEBIT,
                listOf(PartyLedgerEntry("extra", "2026-12-01", "Overflow", debit = Money(1)))
            )
        }
    }
    @Test fun partyLedgerServiceScopesRequestsAndReturnsStatement() = runTest {
        var requestedParty: PartyId? = null
        var requestedBusiness: RecordId? = null
        val source = object : PartyLedgerDataSource {
            override suspend fun openingBalance(partyId: PartyId, businessId: RecordId): PartyLedgerOpening? {
                requestedParty = partyId
                requestedBusiness = businessId
                return PartyLedgerOpening(Money(1_000), LedgerSide.DEBIT)
            }
            override suspend fun entries(partyId: PartyId, businessId: RecordId) =
                listOf(PartyLedgerEntry("payment", "2026-12-02", "Receipt", credit = Money(400)))
        }
        val statement = PartyLedgerService(source).statement(PartyId("party-a"), RecordId("biz-a"))
        assertEquals(PartyId("party-a"), requestedParty)
        assertEquals(RecordId("biz-a"), requestedBusiness)
        assertEquals(Money(600), statement.closingBalance.amount)
        assertEquals(LedgerSide.DEBIT, statement.closingBalance.side)
        assertEquals(1, statement.entries.size)
    }

    @Test fun stockMovementRejectsZeroQuantityAndNegativeCost() {
        assertFailsWith<IllegalArgumentException> {
            StockMovementCommand(RecordId("m1"), RecordId("b1"), ItemId("i1"), "PURCHASE",
                RecordId("doc1"), 0, Money(10), "2026-12-01")
        }
        assertFailsWith<IllegalArgumentException> {
            StockMovementCommand(RecordId("m2"), RecordId("b1"), ItemId("i1"), "PURCHASE",
                RecordId("doc1"), 1_000, Money(-1), "2026-12-01")
        }
    }

}
