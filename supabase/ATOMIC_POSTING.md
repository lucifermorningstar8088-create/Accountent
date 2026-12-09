# Atomic posting RPC contract

Migration `202612090002_atomic_posting.sql` adds:

- `post_invoice(...)`: validates business access and party ownership, calculates line amounts and GST server-side, and creates the posted invoice and lines in one database transaction.
- `post_payment(...)`: validates party/invoice relationships, locks target invoices, validates direction and outstanding amounts, records allocations, and updates invoice paid balances transactionally.

Migration `202612090003_validate_item_tax_rate.sql` adds a database trigger that rejects catalog-linked invoice lines when the supplied GST rate differs from the item's saved rate. It also prevents inactive items from being used on newly posted invoice lines. A database test covers this rejection.

Migration `202612090004_balanced_journal_guard.sql` adds deferred database constraints: a posted journal entry must contain at least two lines and total debits must equal total credits at transaction commit. This permits an accounting RPC to insert the entry header and lines in one transaction. Direct journal table mutations by authenticated clients are revoked.

Migration `202612090005_invoice_journal_stock.sql` extends `post_invoice(...)` so invoice header, invoice lines, double-entry journal, and aggregated stock movements are committed or rolled back together. It records a unit-cost snapshot on invoice lines. Sales debit receivables and credit revenue/output tax; purchases debit purchase/input tax and credit payables; return types use separate return accounts and reverse the corresponding tax accounts.

## Client contract

Use Supabase RPC calls for posted invoices and payments. Do not create a posted invoice through independent REST inserts, and do not update invoice paid balances from the client. Keep offline changes in the local SQLite outbox; the sync worker submits one validated posting command when online.

## Not yet production-validated

- Migrations and functions have not been run against a local or live Supabase PostgreSQL instance in this workflow.
- Initial database tests cover basic tenant isolation, read-only access, item GST validation, journal balance rejection, and sale posting journal/stock results.
- Returns require dedicated credit-note/accounting semantics; do not treat returns as ordinary positive invoices in a production ledger.
- Inventory costing for sale returns uses the current catalog purchase price because original-sale linkage and return cost reversal are not implemented.
- Duplicate/idempotent retries, invoice number reservation, concurrent allocation tests, rounding policy, and immutable audit trails need further work.
- The catalog GST trigger locks the item row while validating it, but a complete tax policy still needs review for HSN/SAC, exemptions, and applicable document types.

Do not apply these migrations to production until local PostgreSQL execution, automated database tests, and financial reconciliation tests pass.
