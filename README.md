# Accountent

**An original, privacy-first billing, accounting and inventory system for Android and Windows.**

Accountent is designed for Indian small businesses that need GST/non-GST billing, party ledgers, payment tracking, inventory and reports. The owner uses their own Supabase project for cloud sync; business data belongs to that project's PostgreSQL database.

## Target architecture: Python + Docker

- **Android client:** Python application (Flet UI), packaged as an Android APK.
- **Windows client:** Python application (Flet UI), packaged as a Windows desktop executable/installer.
- **Business logic:** Python domain layer with tested money, GST, invoice, payment, ledger and stock rules.
- **API:** Python 3.12 + FastAPI for authenticated operations and device synchronization.
- **Local storage:** SQLite on each device for offline-first work.
- **Cloud database:** owner-controlled Supabase PostgreSQL, Supabase Auth and Row Level Security.
- **Services:** Docker Compose for API and background sync/maintenance workers.

Docker is for server/development services, not for running containers on Android phones. Android and Windows clients are Python-based packaged applications. Flet's platform packaging uses its platform runtime; it does not mean Docker runs on the mobile device.

## Migration status

The migration is in progress, not complete. The repository still contains Kotlin/SQLDelight domain and client code. The existing Python FastAPI + Docker service is only a health-check scaffold; it does not yet provide accounting APIs, Supabase authentication/database access or sync.

The Kotlin implementation is a reference for existing behavior and data compatibility. It must be audited and ported with parity tests before any legacy module is removed. No silent data/schema reset is acceptable.

See [docs/PYTHON_MIGRATION.md](docs/PYTHON_MIGRATION.md) for the phased migration and acceptance gates.

## Product principles

- Android and Windows support with platform-appropriate interfaces.
- Local-first billing: continue working without internet.
- Owner-controlled synchronization between devices.
- Self-hosted backend and owner-controlled Supabase database.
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

Each device keeps a local SQLite database. Changes will be queued and synced to the owner's Supabase project over authenticated TLS, with Auth and Row Level Security (RLS). Supabase Realtime may notify devices of changes, while the sync worker fetches and reconciles canonical rows. Financial changes use stable IDs and idempotent processing to prevent duplicate payments or invoices. If the internet or Supabase is unavailable, local work continues and sync resumes later. Never place a service-role key in client apps or the repository.

## Development status

- [x] Product requirements and privacy-first architecture
- [x] Initial Python FastAPI + Docker backend scaffold
- [ ] Audit existing Kotlin/domain/schema and document compatibility mapping
- [ ] Port accounting domain to Python with parity tests
- [ ] Supabase API authentication and database access
- [ ] Python/Flet Android and Windows clients
- [ ] Local SQLite, migrations and encrypted backup
- [ ] Authenticated sync worker, idempotency and conflict handling
- [ ] End-to-end accounting, sync and restore tests
- [ ] APK and Windows installer release validation

See [docs/PRODUCT_SPEC.md](docs/PRODUCT_SPEC.md) for product requirements and [docs/DOMAIN_RULES.md](docs/DOMAIN_RULES.md) for accounting invariants.

## Run the Python API

See [backend/README.md](backend/README.md) for local Python and Docker instructions.

## Current warning

This is an early development scaffold, **not a usable billing release yet**. The API currently exposes health endpoints only. Do not enter live business records until builds, accounting tests, backup/restore and sync behavior have been verified.

## License

License selection is pending. Third-party dependencies will be reviewed and their licenses recorded before release.
