# Project Progress

Last updated: 2026-12-09

## Overall completion estimate: 51%

Milestone-based estimate of the complete usable product. The estimate includes party-ledger rules, tenant-scoped statement contract, SQL ledger queries and atomic stock movement/outbox persistence. It does not imply a complete billing app or live cloud sync.

## Completed
- Bulk 3 in progress on `feature/party-ledger-stock-movement-bulk-3`: added debit/credit party ledger calculation with overflow checks, tenant-scoped statement service contract, SQL statement rows for posted documents and payments, stock movement insert/value queries, stock movement validation and atomic stock movement + outbox write path. Added domain tests for ledger balances, tenant scoping contract, validation and transaction ordering. CI not yet verified.
- Accounting persistence bulk 2: added explicit business/document/payment metadata, SQLDelight payment/allocation insert queries, and a concrete transaction adapter that writes invoice header/lines, payment/allocation, journal and outbox inside SQLDelight transactions. Added in-memory SQLite commit/rollback integration tests. PR #12 CI pending.
- Accounting engine bulk 1: hardened GST arithmetic with rate bounds and overflow checks; added multi-line invoice calculation using milli-unit quantities and paise rounding; hardened payment allocations against overflow and cumulative over-allocation; added boundary tests. PR #11 merged after CI; its GST/invoice/payment validation changes are now in main.
- Product requirements, accounting invariants and privacy architecture.
- Kotlin Multiplatform domain foundation and tests.
- Initial Supabase schema, tenant RLS and posting guards.
- Existing CI run #73 passed Kotlin desktop tests, Android domain compilation and Supabase DB tests.
- Local-first outbox/sync contracts and validation tests added on feature branch.
- SQLDelight plugin/runtime configured; Android and JVM SQLite drivers added.
- Android private-app database driver factory and desktop file-backed SQLite driver factory added.
- Expanded local accounting schema for documents, payments, expenses, journals and stock movements.
- Added accounting journal/allocation validation.
- Added atomic invoice/payment posting use cases that persist record + ledger + outbox within one transaction contract.
- Added unit tests for balanced journals, invoice/payment posting order, and rollback on storage failure.
- Added SQLDelight outbox insert, pending selection, acknowledgement, retry and conflict persistence queries.
- Added `SqlDelightLocalFirstStore` and in-memory SQLite tests for durable outbox state.
- Fixed missing coroutine test dependency after CI exposed unresolved `runTest`; rerun on the latest PR head is pending.

## In progress
- Verify bulk 3 SQLDelight generation and Kotlin tests; correct any compile/test failures before merge.
- Implement/verify concrete SQLDelight party-ledger data-source mapping and end-to-end statement tests against SQLite.
- Generate SQLDelight database and verify Gradle build.
- Review and merge accounting engine bulk 1 only after CI passes.
- Complete verification of the SQLDelight accounting transaction adapter for invoices, payments, journals and atomic outbox writes.
- Supabase Auth/client integration, server-side mutation endpoint and sync.
- User-facing Android and Windows screens.

## Remaining major milestones
1. Complete accounting write/read repositories, including SQLDelight-backed party statements and stock valuation checks.
2. Android + Windows UI for core billing workflows.
3. Supabase Auth, RLS-aware sync, conflict detection and multi-device tests.
4. Reports, backup/restore, exports, invoice PDF/printing.
5. Full regression, APK/Windows installer and release hardening.

## Release status
Not production-ready. No live Supabase project is connected; no complete UI or installable release exists. CI passing only validates the current code checked by that run.
