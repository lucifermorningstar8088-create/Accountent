# Domain rules and accounting invariants

These rules must be enforced by the domain and persistence layers, not only by UI validation.

## Money and quantity
- Persist money as integer paise; never use binary floating point for accounting values.
- Persist fractional quantities using a documented fixed precision.
- Define and test the rounding policy for GST, line discounts, invoice discounts and round-off before release.
- Validate overflow and unreasonable values at input boundaries.

## Documents and ledger
- Draft documents may be edited; posted documents are immutable in the audit history.
- Corrections to posted documents use a reversal, credit/debit note or adjustment entry.
- A posting operation must create the document, stock movements, ledger entries and tax summary in one database transaction.
- Every financial record has a stable UUID, creation timestamp, revision and originating device ID.

## Payments
- A payment record, its allocations, party ledger entry and invoice outstanding updates must commit atomically.
- Allocation total cannot exceed payment amount or invoice outstanding.
- Unallocated payment remains visible as party advance/credit.
- Payment date and invoice date are separate fields and must not be silently substituted.

## Inventory
- Stock is derived from a movement ledger, not a manually overwritten display total.
- Sales reduce stock; purchases increase stock; returns and adjustments create explicit movements.
- Negative stock behavior must be a business setting with a clear warning.
- Offline devices can temporarily disagree about available stock; sync must detect and surface this condition.

## Sync and conflict handling
- Each local change enters a durable outbox before the UI reports it as saved.
- Server processing is idempotent by mutation UUID.
- Duplicate retries must never create duplicate invoices, payments or stock movements.
- Use revision checks. Never silently overwrite posted financial records.
- Deleting a device revokes its sync credentials; local data remains until the owner removes it.

## Privacy
- No vendor cloud is required.
- Sync endpoint is owner-controlled and authenticated.
- All network traffic uses TLS; backups are encrypted with a key controlled by the owner.
- No analytics, ad SDKs or hidden telemetry.
