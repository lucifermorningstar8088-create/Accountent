package com.accountent.core

import kotlinx.datetime.Instant
import kotlin.test.Test
import kotlin.test.assertFailsWith

class PaymentRulesTest {
    private val payment = Payment(
        PaymentId("pay"), PartyId("party"), Money(1_000),
        Instant.parse("2026-12-09T00:00:00Z")
    )

    @Test fun allocationsToSameInvoiceCannotExceedItsOutstanding() {
        val invoice = InvoiceId("invoice")
        assertFailsWith<IllegalArgumentException> {
            PaymentRules.validateAllocation(
                payment,
                listOf(
                    PaymentAllocation(payment.id, invoice, Money(600)),
                    PaymentAllocation(payment.id, invoice, Money(500))
                ),
                mapOf(invoice to Money(1_000))
            )
        }
    }

    @Test fun allocationTotalOverflowIsRejected() {
        val first = InvoiceId("first")
        val second = InvoiceId("second")
        assertFailsWith<IllegalArgumentException> {
            PaymentRules.validateAllocation(
                payment.copy(amount = Money(Long.MAX_VALUE)),
                listOf(
                    PaymentAllocation(payment.id, first, Money(Long.MAX_VALUE)),
                    PaymentAllocation(payment.id, second, Money(1))
                ),
                mapOf(first to Money(Long.MAX_VALUE), second to Money(Long.MAX_VALUE))
            )
        }
    }
}
