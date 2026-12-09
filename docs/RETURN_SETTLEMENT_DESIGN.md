# Return and Credit-Note Settlement Design

## Status
Design baseline only. Do not implement or deploy return settlement until the accounting cases and database tests in this document are reviewed.

## Goals
- Link every sale return to its original posted sale invoice and every purchase return to its original posted purchase invoice.
- Preserve the original invoice line's historical inventory cost for returned goods.
- Prevent return quantities and values from exceeding the eligible original invoice line, accounting for previous posted returns.
- Keep return document posting, tax reversal, stock movement, journal entries, and settlement balance atomic.
- Distinguish a credit note that reduces an outstanding invoice from a refund/credit owed to the party.

## Document linkage
Add an explicit original-document reference to return invoices (or a dedicated return-document relation if constraints require it):
- SALE_RETURN must reference a posted SALE for the same business and customer.
- PURCHASE_RETURN must reference a posted PURCHASE for the same business and supplier.
- Return lines must reference the original invoice line for tracked catalog goods; the server copies description, unit, GST rate and historical unit cost from the source line.
- Validate returned quantity against original quantity minus all previously posted return quantities, under a lock to prevent concurrent over-return.
- Returns without a source invoice may be supported later only as a separate, audited inventory/financial adjustment workflow, never as a silent default.

## Settlement accounting
A posted return is a credit document, not a new payment:
- SALE_RETURN reverses sales revenue and output GST and credits the customer's receivable up to the amount available. Any excess becomes a customer credit balance.
- PURCHASE_RETURN reverses purchase expense/stock value and input GST and reduces supplier payable up to the amount available. Any excess becomes a supplier credit receivable.
- The return's open/settled/credit balance must be computed from explicit allocations and refund/settlement records, not by editing the original invoice's payment history.
- Customer refunds and supplier refunds use separate payment/settlement direction and journal mappings. Do not overload RECEIVED/PAID payment semantics until the schema can represent REFUND_OUT and REFUND_IN safely.
- A return can be applied to the original invoice or another eligible open invoice for the same party only through an explicit allocation. Unallocated credit remains visible on the party ledger.

## Inventory costing
- SALE_RETURN stock additions use the original sale line's saved unit_cost_paise, not today's catalog purchase price.
- PURCHASE_RETURN stock reductions use the original purchase line's historical cost.
- Store exact line-level cost snapshots and aggregate movement cost using a documented integer rounding rule.
- Never infer cost from a current item master price after posting.

## Required tests
1. Sale return reduces AR and reverses the correct GST components.
2. Purchase return reduces AP and reverses input GST.
3. Return quantity cannot exceed original quantity after prior returns.
4. Two concurrent return attempts cannot over-return.
5. Return of a sale uses original cost snapshot even after item purchase price changes.
6. Return of a purchase uses original purchase cost.
7. Return credit exceeding open invoice balance creates party credit, not a negative payment allocation.
8. Customer refund and supplier refund post balanced journals and correct cash/bank direction.
9. Exact retry is idempotent; reuse of the same return number with different payload fails.
10. Any validation/journal/stock failure rolls back all return records and balances.

## Release gate
The design is not production-ready until the migrations apply from an empty local Supabase database, all database tests pass, and migration rollback/recovery behavior is documented. No production project is connected at this stage.
