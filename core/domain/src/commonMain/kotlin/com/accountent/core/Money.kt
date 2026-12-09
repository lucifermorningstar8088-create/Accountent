package com.accountent.core

/**
 * Monetary values are stored as integer paise to avoid floating-point drift.
 * Example: INR 123.45 is 12_345 paise.
 */
@JvmInline
value class Money(val paise: Long) {
    operator fun plus(other: Money) = Money(Math.addExact(paise, other.paise))
    operator fun minus(other: Money) = Money(Math.subtractExact(paise, other.paise))
    fun multiply(quantity: Long) = Money(Math.multiplyExact(paise, quantity))
    fun isNegative() = paise < 0
    companion object { val ZERO = Money(0) }
}

data class Quantity(val milliUnits: Long) {
    companion object { val ZERO = Quantity(0) }
}
