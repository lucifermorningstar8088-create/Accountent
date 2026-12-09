# Fast implementation roadmap

## Active branch
`feature/local-first-foundation`

## Bulk phases
1. Shared offline-first contracts and outbox state machine.
2. SQLDelight configuration, SQLite drivers and schema.
3. Atomic repositories for parties/items/invoices/payments.
4. Supabase Auth + RLS-safe sync, idempotency and conflict handling.
5. Android Compose UI and Windows Compose Desktop UI.
6. Reports, PDF, backup/restore, release builds and end-to-end tests.

## Phase 1 and persistence bootstrap delivered
- Common Kotlin outbox mutation and sync acknowledgement models.
- Platform-neutral local store and authenticated gateway interfaces.
- Sync coordinator with bounded batches, unknown-ack rejection and status handling.
- SQLDelight-compatible local tables for business profile, parties, items and outbox.
- SQLDelight plugin/runtime plus Android and JVM SQLite drivers.
- Android private-storage driver factory and desktop file-backed driver factory.
- Unit tests for outbox validation.

## Next
Run the branch CI and fix generated SQLDelight/build issues. Then add complete financial tables and transactional repositories. No live Supabase credentials are committed or required in the source.
