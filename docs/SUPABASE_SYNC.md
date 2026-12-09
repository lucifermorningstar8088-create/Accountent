# Supabase cloud sync architecture

Supabase is the selected cloud backend for Accountent. It provides managed PostgreSQL, authentication and realtime change notifications. The local SQLite database remains the offline-first working database on Android and Windows.

## Responsibilities

- **Local SQLite:** fast reads/writes, invoice drafting and billing while offline, local sync queue.
- **Supabase Auth:** user sign-in and session management.
- **Supabase PostgreSQL:** shared authoritative cloud data for the business/workspace.
- **Row Level Security (RLS):** tenant isolation. Every business-owned row must be accessible only to authenticated members of that business.
- **Realtime:** optional notification that remote rows changed. Realtime is a wake-up signal; clients still fetch and reconcile rows through the sync protocol.
- **Storage:** private invoice/backup files only if later required. Use private buckets and signed URLs, never public business-document buckets by default.

## Tenant and authorization model

Use a workspace/business boundary:

- `businesses`: business profile and owner user ID.
- `business_members`: business ID, user ID and role (OWNER, ADMIN, STAFF, READ_ONLY).
- Business tables include `business_id` and have RLS enabled.
- Policies verify the authenticated user is an active member of the row's business and that their role permits the operation.
- A user must not be able to change `business_id`, role, ownership or financial permissions by editing client requests.

For initial MVP, each business can have one owner and multiple devices signed into that owner's account. Multi-user staff access can be enabled by the same membership model later.

## Sync protocol

1. App commits a business change to SQLite and an outbox row in the same local transaction.
2. Sync worker sends queued mutations over an authenticated TLS connection using stable UUIDs and an idempotency key.
3. Backend validates authorization, payload and business rules, then applies a mutation in a PostgreSQL transaction.
4. Server returns canonical row data and server revision/timestamp.
5. Client applies canonical changes to SQLite and marks the outbox item acknowledged.
6. Realtime events notify other devices; they fetch changes since their last sync cursor.
7. Retries use the same IDs and idempotency keys. Duplicate delivery must not duplicate invoices, payments or stock movements.

Do not rely on device clocks to resolve accounting conflicts. Store server revision/updated timestamp for sync bookkeeping, but never silently last-write-wins posted financial documents.

## Conflict policy

- Drafts and non-financial preferences may use a defined merge strategy.
- Posted invoices, payments, allocations, journal entries and stock movements are immutable; corrections create void/reversal/adjustment records.
- If two devices edit the same draft, preserve both versions or show a conflict UI rather than silently discarding one.
- The app must display pending sync, last successful sync and sync errors.

## Security requirements

- Never put the Supabase service-role key in Android, Windows, repository files, CI logs or public configuration. Client apps use only the publishable/anon key with Auth and strict RLS.
- Keep secrets out of Git; use environment variables or a secret manager for server-side functions.
- Require authenticated access and RLS for every business table, including storage objects.
- Use private project access, strong account security, database backups and tested restore procedures.
- Provide data export and deletion workflows, with explicit confirmation and backup guidance.
- No analytics/telemetry unless explicitly added with clear consent.

## Deployment and cost

Supabase project setup, billing plan selection, region choice and secrets must be done in the user's own Supabase account. The project should be configured for India-region data residency if the selected plan and availability support it; verify region options before creating production data. Do not store live business data until RLS tests and backup/restore checks pass.

## Implementation sequence

1. Add SQL migrations for business, membership, parties, items, invoices, invoice lines, payments, allocations, stock movements, journal entries, audit events and sync metadata.
2. Add RLS policies and automated authorization tests before exposing tables to client apps.
3. Add local SQLite migrations and outbox repository.
4. Implement authenticated sync worker and server-side validation/transactions.
5. Add realtime invalidation, conflict UI, export/restore and end-to-end multi-device tests.
