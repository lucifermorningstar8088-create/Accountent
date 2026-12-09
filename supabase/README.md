# Supabase setup

Accountent has schema/RLS migrations and atomic invoice/payment posting RPCs. It is not connected to a live Supabase project, and these migrations have not yet been executed against PostgreSQL.

## Development workflow

1. Install the Supabase CLI and Docker on a development machine.
2. Start a local development stack with `supabase start`.
3. Review the migrations in `migrations/`; apply them only to the local development database.
4. Run database tests with `supabase test db`.
5. Verify tenant access with at least two authenticated users and roles, including owner, staff, read-only member, and unrelated user.
6. Add and run tests for posted-record immutability, concurrent allocation, duplicate retries, tax rounding, inventory/journal consistency, and restore behavior before production.
7. Configure clients with the Supabase project URL and publishable/anon key only. Never ship the service-role key in an Android APK, Windows build, repository, or CI artifact.

## Included

- `202612090001_initial_schema.sql`: business tables, indexes, RLS policies, and foundational guards.
- `202612090002_atomic_posting.sql`: transaction-scoped invoice and payment posting RPCs.
- `tests/database/tenant_rls.test.sql`: basic tenant isolation and read-only role tests.

## Important limitations

- No live Supabase project is connected; no migration or SQL test has been run against PostgreSQL in this workflow.
- Atomic posting currently does not create journal entries or stock movements in the same transaction.
- Return documents still require dedicated credit-note and accounting semantics.
- Item GST rate validation, duplicate/idempotent retry handling, tax rounding policy, and immutable audit trail need further work.
- Multi-device sync, change-feed cursor protocol, local SQLite outbox processing, and conflict resolution are not implemented.

Do not apply these migrations to production data until local PostgreSQL execution, database tests, and financial reconciliation tests pass.
