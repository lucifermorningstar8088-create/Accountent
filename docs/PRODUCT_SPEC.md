# Accountent — Product Specification

## Product goal
Build an original, privacy-first billing, accounting, and inventory application for Indian small businesses. It should run on Android and Windows, work offline, and synchronize through the owner's Supabase project, with the owner controlling the project/account and access.

This project uses common business requirements as product inspiration. It must **not copy** EasyBill / Modern Kallaa Petti source code, assets, branding, exact screen layouts, distinctive wording, or implementation. Accountent must have its own code, UI system, product identity, and workflows.

## Platforms
- Android phone: touch-first interface, quick billing, stock and party lookup.
- Windows desktop: keyboard/mouse-first interface, larger workspace, accounting and reports.
- Shared domain rules and data model across platforms.

## Privacy and ownership
- Local-first: each device can create and save records while offline.
- No mandatory third-party cloud account or vendor-hosted database.
- Owner-operated sync endpoint (preferably Windows PC / owner-managed server).
- TLS for network sync, strong device/session authentication, and encrypted backups.
- No advertising SDKs, analytics trackers, or hidden telemetry.
- Clearly disclose any platform services needed for optional features.
- Export all business data in documented formats; owner can restore or migrate it.

## Core business modules
1. Business profile, financial year, GST and non-GST settings.
2. Item/service catalogue, units, HSN/SAC, tax rates, barcode and reorder level.
3. Customer and supplier records with opening balances and running ledger.
4. Sales invoices, quotations, purchase bills, sales/purchase returns.
5. GST calculations: CGST/SGST or IGST by place-of-supply rules, inclusive/exclusive pricing, discounts, round-off, and bill-level payment status.
6. Receipts and payments with allocation to outstanding invoices; expenses and cash/bank accounts.
7. Inventory movement ledger, stock adjustments, purchase cost and stock valuation.
8. Reports: sales/purchase register, day book, party balances, stock summary, cash flow, GST summaries and profit/loss.
9. Invoice PDF, print/share, configurable invoice numbering, business logo and signature.
10. Backup/restore, audit log, app lock and data export.

## Sync behavior\n- Android and Windows authenticate to the same business workspace in the owner's Supabase project.
- Local database is the immediate source for the device UI; no blank/zero flash during refresh.
- Changes are queued in a durable outbox and synchronized in the background when connected.
- Every mutation has a stable UUID and idempotency key to prevent duplicate invoices/payments.
- Server acknowledges committed changes; failed changes remain queued with visible status.
- Conflict policy must be explicit. Financial documents are never silently overwritten; use revision checks and corrective entries/returns where appropriate.
- Sync status per device and last successful sync time.
- A device can be revoked by the owner.
- If the owner's server is offline, devices continue working locally and sync later. Cross-device stock availability cannot be guaranteed while devices are disconnected.

## Suggested technical direction
- Kotlin + Compose Multiplatform for Android and Windows, with separate adaptive Android and desktop UI.
- Shared domain layer for accounting/GST calculations and validation.
- SQLite local storage with a migration framework; evaluate SQLDelight for multiplatform persistence.
- Self-hosted sync service and PostgreSQL or SQLite server storage, selected after a technical spike.
- Versioned schema migrations, automated unit tests, integration tests and backup/restore tests.
- Do not commit secrets, signing keys, production database files, or private customer data.

## Development milestones
1. Architecture and privacy threat model.
2. Shared domain model and accounting invariants.
3. Local database, migrations and backup/restore.
4. Android + Windows shell and original design system.
5. Items, parties, sales/purchases and payments.
6. Inventory and reports.
7. Owner-controlled sync, conflict handling and device management.
8. PDF/printing, hardening, test suite and release builds.

## Accounting invariants
- A payment must update its payment record, party ledger and invoice balance from one transaction.
- Sales/purchases, returns and payment allocations must be traceable and auditable.
- Editing or deleting a posted financial document must not silently corrupt historical balances.
- Reports must be derived from the same source-of-truth entries as ledgers.
- Opening balances, stock movements and cash/bank movements must reconcile.
