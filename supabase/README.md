# Supabase setup

This repository contains the initial schema migration for Accountent. It is not yet connected to a live Supabase project.

## Development workflow

1. Install the Supabase CLI and Docker on a development machine.
2. Create a temporary development project or run Supabase locally.
3. Review `migrations/202612090001_initial_schema.sql` and apply it only to the development database.
4. Verify that RLS is enabled on every exposed table and test requests as at least two separate authenticated users.
5. Confirm user A cannot read, insert, update or delete user B's business records, including nested invoice lines, payments, allocations, inventory, journals, audit events and outbox rows.
6. Add database tests for tenant isolation, business role permissions, posted-record immutability, ownership protection and idempotent IDs before using production data.
7. Configure the app with the Supabase project URL and publishable/anon key only. Never ship the service-role key in an Android APK, Windows build, repository, or CI artifact.

## Current limits

- This is schema/RLS groundwork, not a completed sync implementation.
- Posting an invoice/payment atomically with allocations, journal rows and stock movements must be implemented through a validated database RPC or trusted server transaction. Do not rely on several independent client REST writes for a financial posting.
- The migration does not yet implement invoice/payment posting RPCs, balance validation triggers, change-feed cursor protocol, or multi-device sync.
- Do not run this migration against a production business database until automated RLS and restore tests pass.
