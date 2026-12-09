# Full Python + Docker migration plan

## Goal
Deliver one Python application codebase for Android and Windows, plus Python server services deployed with Docker Compose. Keep the owner's Supabase PostgreSQL project as the shared cloud database. Preserve accounting behavior and existing data.

## Target layout
```text
backend/app/{api,domain,db,auth,sync,workers}/
client/accountent/              shared Python/Flet app
client/platform/{android,windows}/ packaging configurations
tests/{domain,api,sync}/
```

Docker is for backend, worker and reproducible development services. Android and Windows clients are Python-based packaged applications; Docker is not installed or required on Android. Pin and validate the client packaging toolchain in CI before release.

## Phases and acceptance gates

### 0. Baseline and inventory
- Inventory Kotlin modules, SQLDelight schema/migrations, domain models, routes and tests.
- Inspect current database schema and identify compatibility/data migration requirements.
- Produce a field-by-field model mapping.
- Gate: no unknown financial tables or data-loss paths.

### 1. Python accounting domain parity
- Use Decimal for money and rounding; never binary float for financial values.
- Port GST/tax calculations, invoice totals, payment allocation, party ledger, inventory movements and stock valuation.
- Preserve ledger balance, posted-document immutability, stable IDs and reversal/return invariants.
- Add regression tests against existing implementation behavior.
- Gate: parity tests pass before client/API adoption.

### 2. API, authentication and database
- Add versioned FastAPI routers and validated request/response schemas.
- Validate Supabase Auth JWTs server-side. Derive tenant/business identity from verified claims and membership, not client-supplied owner IDs.
- Use SQLAlchemy/Alembic where appropriate; keep Supabase migrations explicit and reviewed.
- Enforce tenant isolation with RLS plus application authorization.
- Keep service-role credentials only in server secrets.
- Gate: CRUD/auth integration tests, RLS isolation and migration/rollback checks pass.

### 3. Python Android and Windows clients
- Build shared Flet UI with responsive layouts and platform-specific navigation where needed.
- Package Android as APK; test clean install, permissions, persistence and navigation.
- Package Windows as executable/installer; test data paths, update and backup behavior.
- Keep presentation, domain and persistence layers separated.
- Gate: clean-device smoke tests on both platforms.

### 4. Offline storage and sync
- SQLite provides immediate local reads/writes.
- Commit local data and outbox operation atomically.
- Use UUIDs, operation IDs, idempotency keys and monotonic sync cursors.
- Retry safely with backoff; prevent duplicate invoices/payments.
- Posted financial records use append/reversal semantics, not silent overwrite.
- Show pending/syncing/synced/conflict/failed states.
- Gate: offline, restart recovery, replay, partial failure and multi-device conflict tests pass.

### 5. Data migration and cutover
- Create a read-only export and verified restore point.
- Build versioned migration with dry-run, row counts, checksums and error report.
- Import without deleting or rewriting source.
- Compare invoice counts, ledger balances, payment allocations and stock quantities.
- Keep rollback until parity confirmed.
- Gate: zero unexplained financial variance and successful backup restore.

### 6. Release and legacy removal
- Build signed APK and Windows installer from pinned dependencies.
- CI: lint/type checks, domain/API/sync tests, Docker build and packaging smoke tests.
- Remove Kotlin/SQLDelight only after feature parity, data migration and release acceptance.
- Gate: no critical defects; upgrade and restore documented.

## Security and reliability
- No secrets in Git, APK/EXE, client logs or fixtures.
- Authorize every tenant-scoped server operation.
- Financial writes are transactional and auditable.
- Migrations are versioned; backups encrypted and restore-tested.
- Health checks distinguish liveness from database readiness.
- Background jobs stop cleanly and use bounded retries.

## Verified baseline
This document defines the migration plan only. The repository currently has a FastAPI/Docker health-check scaffold and Kotlin/SQLDelight code. Python accounting domain, Flet clients, Supabase Auth/database integration and offline sync are not complete.
