package com.accountent.core

import kotlin.test.Test
import kotlin.test.assertFailsWith

class AccountingValidationTest {
    @Test fun balancedJournalIsAccepted() {
        AccountingValidation.validateJournal(listOf(
            JournalLine("CASH", debit = Money(2500)),
            JournalLine("SALES", credit = Money(2500))
        ))
    }

    @Test fun unbalancedJournalIsRejected() {
        assertFailsWith<IllegalArgumentException> {
            AccountingValidation.validateJournal(listOf(
                JournalLine("CASH", debit = Money(2500)),
                JournalLine("SALES", credit = Money(2400))
            ))
        }
    }

    @Test fun journalLineCannotContainDebitAndCredit() {
        assertFailsWith<IllegalArgumentException> {
            AccountingValidation.validateJournal(listOf(
                JournalLine("CASH", debit = Money(100), credit = Money(100)),
                JournalLine("SALES", credit = Money(200))
            ))
        }
    }

    @Test fun allocationCannotExceedPayment() {
        assertFailsWith<IllegalArgumentException> {
            AccountingValidation.validateAllocation(Money(1000), listOf(Money(700), Money(400)))
        }
    }
}
