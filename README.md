# Accountent

**An original, privacy-first billing, accounting and inventory application for Android and Windows.**

Accountent is being designed for Indian small businesses that need GST/non-GST billing, party ledgers, payment tracking, inventory and reports. The owner will use their own Supabase project for cloud sync; business data is stored in that project's PostgreSQL database.

## Product principles

- Android and Windows support with platform-appropriate interfaces.
- Local-first billing: continue working without internet.
- Owner-controlled synchronization between devices.
- Self-hosted sync service; no mandatory vendor cloud.
- Private backups, data export and restore.
- No advertising or hidden analytics.
- Accounting correctness and traceable financial records.

## Original implementation

Accountent is an independent project. It may take inspiration from common small-business billing workflows found in products such as EasyBill / Modern Kallaa Petti, but it will **not copy their source code, assets, branding, exact layouts, distinctive text or implementation**. Accountent will use its own architecture, design system and product identity.

## Planned modules

- Business profile and GST settings
- Items/services, HSN/SAC, units, barcode and stock alerts
- Customer/supplier profiles and ledgers
- Sales invoices, quotations, purchases and returns
- Receipts, payments, invoice allocation and expenses
- Inventory movements and stock valuation
- GST, sales, purchase, day book, cash flow and profit/loss reports
- PDF invoices, print/share, backup/restore and audit history
- Device-to-device sync with visible status and conflict handling

## Privacy and sync

Each device keeps a local SQLite database. Changes are queued and synced to the owner's Supabase project over authenticated TLS, with Auth and Row Level Security (RLS). Supabase Realtime may notify devices of changes, while the sync worker fetches and reconciles canonical rows. Financial changes use stable IDs and idempotent processing to prevent duplicate payments or invoices. If the internet or Supabase is unavailable, local work continues and sync resumes later. Never place a service-role key in client apps or the repository.

## Development status

- [x] Product requirements and privacy-first architecture
- [x] Kotlin Multiplatform domain module scaffold (Android + JVM/Windows target)
- [x] Core money, GST calculation, party/invoice/payment/stock models
- [x] Payment allocation validation and starter unit tests
- [ ] Run Gradle build and tests in CI
- [ ] Local database, migrations and encrypted backup
- [ ] Android and Windows UI
- [ ] Supabase schema, Auth and RLS policies\n- [ ] Local SQLite database, migrations and outbox\n- [ ] Authenticated Supabase sync worker and realtime invalidation
- [ ] End-to-end sync, accounting and restore tests

See [docs/PRODUCT_SPEC.md](docs/PRODUCT_SPEC.md) for product requirements and [docs/DOMAIN_RULES.md](docs/DOMAIN_RULES.md) for accounting invariants.

## Current warning

This is an early development scaffold, **not a usable billing release yet**. Do not enter live business records until builds, tests, backup/restore and sync behavior have been verified.

## License

License selection is pending. Third-party dependencies will be reviewed and their licenses recorded before release.
