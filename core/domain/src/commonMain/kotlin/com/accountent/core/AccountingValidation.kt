package com.accountent.core

import kotlinx.datetime.Instant

enum class DocumentType { SALE, PURCHASE, SALE_RETURN, PURCHASE_RETURN, QUOTE }
enum class PaymentDirection { RECEIVED, PAID }
enum class PaymentMethod { CASH, UPI, BANK, CHEQUE, CARD, OTHER }
enum class LedgerSide { DEBIT, CREDIT }

data class BusinessProfile(
    val id: RecordId,
    val legalName: String,
    val stateCode: String,
    val gstin: String? = null
)

data class AccountingDocument(
    val id: InvoiceId,
    val partyId: PartyId,
    val number: String,
    val type: DocumentType,
    val status: DocumentStatus,
    val date: Instant,
    val total: Money,
    val paid: Money = Money.ZERO
) {
    val outstanding: Money get() = total - paid
}

data class Expense(
    val id: RecordId,
    val category: String,
    val description: String,
    val amount: Money,
    val method: PaymentMethod,
    val date: Instant
)

data class JournalLine(
    val accountCode: String,
    val debit: Money = Money.ZERO,
    val credit: Money = Money.ZERO
)

data class JournalEntry(
    val id: RecordId,
    val sourceType: String,
    val sourceId: RecordId,
    val date: Instant,
    val lines: List<JournalLine>
)

object AccountingValidation {\n    private fun checkedAdd(left: Long, right: Long): Long {\n        require(right >= 0 && left <= Long.MAX_VALUE - right) { "Accounting total overflow" }\n        return left + right\n    }
    fun validateJournal(lines: List<JournalLine>) {
        require(lines.size >= 2) { "Journal entry requires at least two lines" }
        lines.forEach {
            require(it.accountCode.isNotBlank()) { "Account code is required" }
            require(it.debit.paise >= 0 && it.credit.paise >= 0) { "Journal amounts cannot be negative" }
            require((it.debit.paise > 0) xor (it.credit.paise > 0)) {
                "Each journal line must contain either debit or credit"
            }
        }
        val debitTotal = lines.fold(0L) { total, line -> checkedAdd(total, line.debit.paise) }
        val creditTotal = lines.fold(0L) { total, line -> checkedAdd(total, line.credit.paise) }
        require(debitTotal == creditTotal) { "Journal entry is not balanced" }
    }

    fun validateAllocation(paymentAmount: Money, allocations: List<Money>) {
        require(paymentAmount.paise > 0) { "Payment amount must be positive" }
        require(allocations.all { it.paise > 0 }) { "Allocation amounts must be positive" }
        val allocated = allocations.fold(0L) { total, amount -> checkedAdd(total, amount.paise) }
        require(allocated <= paymentAmount.paise) { "Allocations exceed payment amount" }
    }
}
