# Project Progress

Last updated: 2026-12-09

## Overall completion estimate: 39%

Milestone-based estimate of the complete usable product. The increase reflects accounting schema, models, validation and atomic posting contracts/use cases; it does not imply a complete billing app or live cloud sync.

## Completed
- Product requirements, accounting invariants and privacy architecture.
- Kotlin Multiplatform domain foundation and tests.
- Initial Supabase schema, tenant RLS and posting guards.
- Existing CI run #73 passed Kotlin desktop tests, Android domain compilation and Supabase DB tests.
- Local-first outbox/sync contracts and validation tests added on feature branch.
- SQLDelight plugin/runtime configured; Android and JVM SQLite drivers added.
- Android private-app database driver factory and desktop file-backed SQLite driver factory added.\n- Expanded local accounting schema for documents, payments, expenses, journals and stock movements.\n- Added accounting journal/allocation validation.\n- Added atomic invoice/payment posting use cases that persist record + ledger + outbox within one transaction contract.\n- Added unit tests for balanced journals, invoice/payment posting order, and rollback on storage failure.
- Fixed missing coroutine test dependency after CI exposed unresolved `runTest`; rerun on the latest PR head is pending.

## In progress
- Generate SQLDelight database and verify Gradle build.
- Implement database repositories and atomic transaction + outbox persistence.
- Supabase Auth/client integration, server-side mutation endpoint and sync.
- User-facing Android and Windows screens.

## Remaining major milestones
1. Complete schema for invoices, invoice lines, payments, allocations, journal and stock movements.
2. Repository layer with atomic posting and durable outbox.
3. Android + Windows UI for core billing workflows.
4. Supabase Auth, RLS-aware sync, conflict detection and multi-device tests.
5. Reports, backup/restore, exports, invoice PDF/printing.
6. Full regression, APK/Windows installer and release hardening.

## Release status
Not production-ready. No live Supabase project is connected; no complete UI or installable release exists. CI passing only validates the current code checked by that run.
