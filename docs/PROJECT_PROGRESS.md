# Project Progress

Last updated: 2026-12-09

## Overall completion estimate: 34%

Milestone-based estimate of the complete usable product. The increase reflects SQLDelight configuration and platform SQLite driver factories; it does not imply a complete billing app or live cloud sync.

## Completed
- Product requirements, accounting invariants and privacy architecture.
- Kotlin Multiplatform domain foundation and tests.
- Initial Supabase schema, tenant RLS and posting guards.
- Existing CI run #73 passed Kotlin desktop tests, Android domain compilation and Supabase DB tests.
- Local-first outbox/sync contracts and validation tests added on feature branch.
- SQLDelight plugin/runtime configured; Android and JVM SQLite drivers added.
- Android private-app database driver factory and desktop file-backed SQLite driver factory added.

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
