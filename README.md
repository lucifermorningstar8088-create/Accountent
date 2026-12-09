# Accountent

**An original, privacy-first billing, accounting and inventory application for Android and Windows.**

Accountent is being designed for Indian small businesses that need GST/non-GST billing, party ledgers, payment tracking, inventory and reports without handing business data to a third-party cloud provider.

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

Each device keeps a local database. Changes are queued and synced to an endpoint controlled by the owner over an authenticated encrypted connection. Financial changes use unique IDs and idempotent processing to prevent duplicate payments or invoices. If the server is unavailable, local work continues and sync resumes later.

For the full requirements and technical direction, see [docs/PRODUCT_SPEC.md](docs/PRODUCT_SPEC.md).

## Current status

**Planning/specification stage.** This repository currently contains the product specification; the application source, builds and sync service have not been implemented yet. Do not use this project for live accounting until releases are built, tested and verified.

## License

License selection is pending. Third-party dependencies will be reviewed and their licenses recorded before release.
