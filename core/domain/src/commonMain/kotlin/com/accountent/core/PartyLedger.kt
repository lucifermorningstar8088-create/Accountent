package com.accountent.core

/**
 * A party ledger is expressed in debit/credit terms. A positive closing
 * balance is debit (normally receivable); a negative one is credit
 * (normally payable). All amounts are integer paise.
 */
enum class LedgerSide { DEBIT, CREDIT }

data class PartyLedgerEntry(
    val id: String,
    val date: String,
    val description: String,
    val debit: Money = Money.ZERO,
    val credit: Money = Money.ZERO
) {
    init {
        require(id.isNotBlank()) { "Ledger entry ID is required" }
        require(date.isNotBlank()) { "Ledger entry date is required" }
        require(description.isNotBlank()) { "Ledger description is required" }
        require(debit.paise >= 0 && credit.paise >= 0) { "Ledger amounts cannot be negative" }
        require(debit.paise == 0L || credit.paise == 0L) {
            "A ledger row cannot contain both debit and credit"
        }
    }
}

data class PartyLedgerBalance(
    val amount: Money,
    val side: LedgerSide
) {
    /** Signed convention: debit is positive, credit is negative. */
    val signedPaise: Long
        get() = if (side == LedgerSide.DEBIT) amount.paise else -amount.paise
}

object PartyLedgerCalculator {
    fun closingBalance(
        openingAmount: Money,
        openingSide: LedgerSide,
        entries: List<PartyLedgerEntry>
    ): PartyLedgerBalance {
        require(openingAmount.paise >= 0) { "Opening balance amount must be non-negative" }
        var balance = if (openingSide == LedgerSide.DEBIT) openingAmount.paise else -openingAmount.paise
        entries.forEach { entry ->
            balance = checkedAdd(balance, entry.debit.paise)
            balance = checkedAdd(balance, -entry.credit.paise)
        }
        require(balance != Long.MIN_VALUE) { "Ledger balance magnitude overflow" }
        return if (balance >= 0) {
            PartyLedgerBalance(Money(balance), LedgerSide.DEBIT)
        } else {
            PartyLedgerBalance(Money(-balance), LedgerSide.CREDIT)
        }
    }

    private fun checkedAdd(a: Long, b: Long): Long {
        if (b > 0) require(a <= Long.MAX_VALUE - b) { "Ledger balance overflow" }
        if (b < 0) require(a >= Long.MIN_VALUE - b) { "Ledger balance overflow" }
        return a + b
    }
}
