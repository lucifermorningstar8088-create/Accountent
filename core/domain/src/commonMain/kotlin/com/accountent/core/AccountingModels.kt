package com.accountent.core

import kotlinx.datetime.Instant

@JvmInline value class RecordId(val value: String)
@JvmInline value class PartyId(val value: String)
@JvmInline value class ItemId(val value: String)
@JvmInline value class InvoiceId(val value: String)
@JvmInline value class PaymentId(val value: String)

enum class PartyType { CUSTOMER, SUPPLIER, BOTH }
enum class DocumentStatus { DRAFT, POSTED, VOID }

data class Party(
    val id: PartyId,
    val name: String,
    val type: PartyType,
    val phone: String? = null,
    val openingBalance: Money = Money.ZERO
)

data class InvoiceLine(
    val itemId: ItemId?,
    val description: String,
    val quantityMilliUnits: Long,
    val unitPrice: Money,
    val taxRateBasisPoints: Int,
    val taxMode: TaxMode
)

data class Invoice(
    val id: InvoiceId,
    val partyId: PartyId,
    val number: String,
    val issuedAt: Instant,
    val lines: List<InvoiceLine>,
    val status: DocumentStatus,
    val revision: Long = 1,
    /** Required by persistent adapters; null keeps older domain-only callers source-compatible. */
    val businessId: RecordId? = null,
    val documentType: DocumentType = DocumentType.SALE,
    val supplyType: SupplyType = SupplyType.INTRA_STATE,
    val dueDate: Instant? = null
)

data class Payment(
    val id: PaymentId,
    val partyId: PartyId,
    val amount: Money,
    val receivedAt: Instant,
    val reference: String? = null,
    val revision: Long = 1,
    /** Required by persistent adapters; null keeps older domain-only callers source-compatible. */
    val businessId: RecordId? = null,
    val paymentNumber: String = id.value,
    val direction: PaymentDirection = PaymentDirection.RECEIVED,
    val method: PaymentMethod = PaymentMethod.CASH
)

data class PaymentAllocation(
    val paymentId: PaymentId,
    val invoiceId: InvoiceId,
    val amount: Money
)

data class StockMovement(
    val id: RecordId,
    val itemId: ItemId,
    val quantityMilliUnits: Long,
    val occurredAt: Instant,
    val sourceDocumentId: RecordId,
    val note: String? = null
)
