# Project Progress

Last updated: 2026-12-09

## Overall completion estimate: 30%

This is a milestone-based estimate of the complete usable product, not a line-of-code estimate. It is intentionally conservative because there is currently no user-facing app screen, offline SQLite repository, sync worker, or installable release.

## Completed
- Product requirements and domain accounting rules documented.
- Kotlin multiplatform domain foundation and tests added.
- Initial Supabase schema and tenant RLS policies added.
- Invoice posting creates tax calculations, journal entries and stock movements transactionally.
- Payment posting creates balanced journals, allocations and customer/supplier advances.
- Payment-number retry safety added.
- CI database suite passed: 5 files, 21 tests.
- Kotlin desktop domain tests and Android domain compilation passed.
- Return/credit-note settlement design written; implementation is not yet done.
- Added a fail-closed database guard: unsupported sale/purchase returns cannot post until source-document linkage and correct credit/refund settlement exist. Added two regression tests.
- Fixed a posted-invoice line loophole: after the posting journal exists, extra invoice lines are rejected. Added a regression test; original line edits/deletes were already blocked.
- Added a database policy hardening migration: authenticated clients can create/update invoices and invoice lines only while draft; payments, allocations, stock movements and journal records are writable only through trusted posting functions. Added direct-write rejection tests; CI verification is pending.

## In progress
- CI output hardening: local Supabase startup logs can contain development credentials. The workflow now suppresses successful startup logs and avoids printing credential-bearing logs on failure. New CI run must verify this change.

## Remaining major milestones
1. Return and credit-note settlement, original invoice/line linkage, historical cost and refund flows.
2. Local SQLite repositories and durable outbox for offline-first operation.
3. Android and Windows desktop UI with working sales, purchase, party, payment, inventory and ledger workflows.
4. Supabase authenticated client integration, sync worker, conflict detection and retry.
5. Reports, backup/restore, exports and operational settings.
6. Full regression tests, Android APK and Windows package, release checks.

## Release status
Not production-ready. No live Supabase project is connected; no APK/EXE or complete UI exists. CI passing validates the current foundation only, not the entire product.
