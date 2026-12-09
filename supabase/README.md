# Supabase setup

Accountent has schema/RLS migrations, atomic invoice/payment posting RPCs, and initial database safety tests. It is not connected to a live Supabase project, and migrations/tests have not yet been executed against PostgreSQL in this workflow.

## Development workflow

1. Install the Supabase CLI and Docker.
2. Start the local development stack with `supabase start`.
3. Review and apply migrations only to the local development database.
4. Run database tests with `supabase test db`.
5. Verify tenant access with owner, staff, read-only member, and unrelated user identities.
6. Add and run tests for posted-record immutability, concurrent allocations, duplicate retries, tax rounding, inventory/journal consistency, and restore behavior before production.
7. Configure clients with the project URL and publishable/anon key only. Never ship the service-role key in an Android APK, Windows build, repository, or CI artifact.

## Included

- `202612090001_initial_schema.sql`: business tables, indexes, RLS policies, and foundational guards.
- `202612090002_atomic_posting.sql`: transaction-scoped invoice and payment posting RPCs.
- `202612090003_validate_item_tax_rate.sql`: rejects invoice line GST rates that differ from the catalog item's rate and blocks inactive catalog items on new invoice lines.
- `202612090004_balanced_journal_guard.sql`: deferrable transaction-end validation requiring posted journal entries to have at least two lines and equal debit/credit totals; client-side journal mutations are revoked.
- `202612090005_invoice_journal_stock.sql`: extends invoice posting to create balanced journal lines and aggregated stock movements in the same transaction; stores per-line cost snapshots.
- `202612090006_payment_journal_posting.sql`: creates balanced payment journal entries with payment-method clearing accounts, AR/AP allocation, and customer/supplier advance balances; return-document settlement is deliberately blocked pending credit-note rules.
- `202612090007_payment_idempotency.sql`: serializes payment-number retries and returns the original payment only when the immutable payment/allocation payload matches.
- `tests/database/tenant_rls.test.sql`: basic tenant isolation and read-only role tests.
- `tests/database/item_tax_validation.test.sql`: validates server-side catalog GST enforcement.
- `tests/database/journal_balance.test.sql`: tests rejection of unbalanced and empty journal entries.
- `tests/database/invoice_journal_stock.test.sql`: checks a posted sale's journal totals, negative stock movement, and saved cost.
- `tests/database/payment_journal_posting.test.sql`: checks receipt journal balancing, allocation, advance treatment, invoice paid balance, and retry idempotency.

## Important limitations

- No live Supabase project is connected; no migration or SQL test has been run against PostgreSQL in this workflow.
- Invoice posting now creates journal entries and stock movements transactionally. Stock return valuation is provisional because original invoice linkage and return-specific cost reversal are not yet modeled.
- Return documents still require dedicated credit-note/accounting semantics and original-document linkage. Sale-return inventory cost currently uses the item's current purchase-price snapshot, not the original sale's cost.
- Duplicate/idempotent retries, tax rounding policy, and immutable audit trail need further work.
- Multi-device sync, change-feed cursor protocol, local SQLite outbox processing, and conflict resolution are not implemented.

Do not apply these migrations to production data until local PostgreSQL execution, automated database tests, and financial reconciliation tests pass.
