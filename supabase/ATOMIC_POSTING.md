# Atomic posting RPC contract

Migration `202612090002_atomic_posting.sql` adds:

- `post_invoice(...)`: validates business access and party ownership, calculates line amounts and GST on the server, creates the posted invoice and lines in one database transaction.
- `post_payment(...)`: validates party/invoice relationships, locks target invoices, validates direction and outstanding amounts, records allocations, and updates invoice paid balances transactionally.

## Client contract

Use Supabase RPC calls for posted invoices and payments. Do not create a posted invoice by independent REST inserts, and do not update invoice paid balances from the client. Keep offline changes in the local SQLite outbox; sync worker submits one validated posting command when online.

## Not yet production-validated

- Migration and functions have not been run against a live or local Supabase PostgreSQL instance in this workflow.
- Automated SQL tests for role isolation, duplicate/idempotent retries, concurrent payment allocation, GST edge cases and rollback behavior are not yet included.
- Returns currently need dedicated credit-note/accounting semantics; do not treat sale or purchase returns as ordinary positive invoices in a production ledger.
- Journal entries, stock movements, tax rounding policy, invoice number reservation and immutable audit trails still need to be integrated into the posting transaction.
- Invoice line GST rates are currently supplied in the RPC payload. The app must snapshot rates from the selected item and server-side validation should be tightened to enforce item/HSN policy before production.

Do not apply to a production database until migration execution and automated database tests pass.
