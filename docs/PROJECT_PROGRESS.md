# Project Progress

Last updated: 2026-12-09

## Overall completion estimate: 52%

Milestone-based estimate of the complete usable product. This is an engineering estimate, not a release-readiness score. The Python backend is currently a health-check scaffold only; live Supabase integration, accounting endpoints, client UI and synchronization remain unfinished.

## Completed milestones

- Bulk 3 (PR #14): party ledger calculation and statement contract, SQL statement queries, stock movement persistence and outbox atomicity were merged. Database tests passed, but domain desktop tests failed with a Kotlin redeclaration error for `LedgerSide`. Treat the bulk as merged but not fully verified; the failure must be corrected and CI rerun.
- Accounting engine bulk 1 (PR #11): GST/invoice/payment calculation hardening and boundary tests merged after CI.
- Accounting persistence bulk 2 (PR #12): SQLDelight transaction adapter for invoice/payment/journal/outbox persistence and SQLite transaction tests merged.
- Product requirements, accounting invariants and privacy architecture.
- Kotlin Multiplatform domain foundation and SQLDelight local-first persistence/outbox contracts.
- Initial Supabase schema, tenant RLS and posting guards.
- Python FastAPI API scaffold: versioned and unversioned health endpoints, API package/test structure.
- Docker backend scaffold: non-root image, Compose service, health check and Python CI workflow.

## In progress

- Bulk 4 (draft PR): establish the Python + Docker backend foundation while preserving Kotlin Android/Windows client and local-first database.
- Fix and rerun Kotlin domain CI after the merged Bulk 3 redeclaration failure.
- Implement authenticated Supabase access, tenant-aware accounting APIs and sync contracts.
- User-facing Android and Windows screens.

## Remaining major milestones

1. Correct and verify accounting domain and SQLDelight persistence, including ledger/stock integration.
2. Implement Python API authentication, authorization, migrations and Supabase PostgreSQL access.
3. Connect Kotlin clients to the API while retaining offline/local data and safe sync.
4. Android + Windows UI for core billing workflows.
5. Reports, backup/restore, exports, invoice PDF/printing.
6. Full regression, APK/Windows installer and release hardening.

## Release status

Not production-ready. No live Supabase project is connected to the Python API; no complete UI or installable release exists. CI passing validates only the code and jobs included in that run.
