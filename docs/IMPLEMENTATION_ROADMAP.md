# Fast implementation roadmap

## Working branch
`feature/local-first-foundation` (created from main; changes are staged as feature commits).

## Bulk phases
1. Shared offline-first contracts and outbox state machine.
2. SQLite schema and platform database adapters.
3. Authenticated Supabase client + server authorization tests.
4. Invoice/payment/party/item repositories and atomic posting.
5. Android Compose UI, then Windows Compose Desktop UI.
6. Background sync, conflict resolution and realtime invalidation.
7. Reports, PDF, backup/restore, release builds and end-to-end tests.

## Safety gate
Do not claim production-ready or enter live customer records until migrations, RLS, backup/restore, offline mode, duplicate retry, Android build, Windows build and cross-device sync tests pass.

## Phase 1 delivered in this branch
- Common Kotlin outbox mutation and sync acknowledgement models.
- Platform-neutral local store and authenticated gateway interfaces.
- Sync coordinator with bounded batch, unknown-ack rejection and accepted/rejected/conflict state handling.
- Initial SQLDelight-compatible local SQLite schema draft for business profile, parties, items and durable outbox.
- Unit tests for outbox validation.
- Next: configure SQLDelight plugin/runtime and implement Android/desktop database drivers, then wire real Supabase Auth and API.
