# Local storage schema (SQLite)

This is the first-pass relational contract for the local database. It is intentionally database-neutral at the domain boundary and will be implemented with SQLite on Android and Windows. IDs are UUID strings generated on-device. Monetary values are integer paise; tax rates are integer basis points (18% = 1800). Timestamps are UTC ISO-8601 strings.

## Tables

### business_profile
- id TEXT PRIMARY KEY
- legal_name TEXT NOT NULL
- trade_name TEXT
- gstin TEXT
- state_code TEXT NOT NULL
- address_json TEXT NOT NULL DEFAULT '{}'
- invoice_prefix TEXT NOT NULL DEFAULT 'INV'
- next_invoice_number INTEGER NOT NULL DEFAULT 1
- updated_at TEXT NOT NULL

### parties
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- party_type TEXT NOT NULL CHECK party_type IN ('CUSTOMER','SUPPLIER','BOTH')
- name TEXT NOT NULL
- phone TEXT
- email TEXT
- gstin TEXT
- state_code TEXT
- opening_balance_paise INTEGER NOT NULL DEFAULT 0
- opening_balance_side TEXT NOT NULL CHECK opening_balance_side IN ('DEBIT','CREDIT')
- is_active INTEGER NOT NULL DEFAULT 1
- created_at TEXT NOT NULL
- updated_at TEXT NOT NULL

### items
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- name TEXT NOT NULL
- item_type TEXT NOT NULL CHECK item_type IN ('GOODS','SERVICE')
- hsn_sac TEXT
- unit_code TEXT NOT NULL DEFAULT 'PCS'
- sale_price_paise INTEGER NOT NULL DEFAULT 0
- purchase_price_paise INTEGER NOT NULL DEFAULT 0
- gst_rate_bps INTEGER NOT NULL DEFAULT 0
- track_stock INTEGER NOT NULL DEFAULT 1
- is_active INTEGER NOT NULL DEFAULT 1
- created_at TEXT NOT NULL
- updated_at TEXT NOT NULL

### invoices
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- party_id TEXT NOT NULL REFERENCES parties(id)
- invoice_number TEXT NOT NULL
- document_type TEXT NOT NULL CHECK document_type IN ('SALE','PURCHASE','SALE_RETURN','PURCHASE_RETURN','QUOTE')
- status TEXT NOT NULL CHECK status IN ('DRAFT','POSTED','VOID')
- invoice_date TEXT NOT NULL
- due_date TEXT
- place_of_supply_state_code TEXT
- subtotal_paise INTEGER NOT NULL
- discount_paise INTEGER NOT NULL DEFAULT 0
- tax_paise INTEGER NOT NULL
- total_paise INTEGER NOT NULL
- paid_paise INTEGER NOT NULL DEFAULT 0
- notes TEXT
- created_at TEXT NOT NULL
- updated_at TEXT NOT NULL
- UNIQUE(business_id, invoice_number, document_type)

### invoice_lines
- id TEXT PRIMARY KEY
- invoice_id TEXT NOT NULL REFERENCES invoices(id) ON DELETE CASCADE
- item_id TEXT REFERENCES items(id)
- description TEXT NOT NULL
- quantity_milli INTEGER NOT NULL
- unit_code TEXT NOT NULL
- unit_price_paise INTEGER NOT NULL
- discount_paise INTEGER NOT NULL DEFAULT 0
- gst_rate_bps INTEGER NOT NULL DEFAULT 0
- taxable_paise INTEGER NOT NULL
- cgst_paise INTEGER NOT NULL DEFAULT 0
- sgst_paise INTEGER NOT NULL DEFAULT 0
- igst_paise INTEGER NOT NULL DEFAULT 0
- line_total_paise INTEGER NOT NULL

### payments
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- party_id TEXT NOT NULL REFERENCES parties(id)
- payment_number TEXT NOT NULL
- direction TEXT NOT NULL CHECK direction IN ('RECEIVED','PAID')
- payment_method TEXT NOT NULL CHECK payment_method IN ('CASH','UPI','BANK','CHEQUE','CARD','OTHER')
- amount_paise INTEGER NOT NULL CHECK amount_paise > 0
- payment_date TEXT NOT NULL
- reference TEXT
- notes TEXT
- status TEXT NOT NULL CHECK status IN ('POSTED','VOID')
- created_at TEXT NOT NULL
- UNIQUE(business_id, payment_number)

### payment_allocations
- id TEXT PRIMARY KEY
- payment_id TEXT NOT NULL REFERENCES payments(id)
- invoice_id TEXT NOT NULL REFERENCES invoices(id)
- amount_paise INTEGER NOT NULL CHECK amount_paise > 0
- created_at TEXT NOT NULL
- UNIQUE(payment_id, invoice_id)

### stock_movements
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- item_id TEXT NOT NULL REFERENCES items(id)
- source_type TEXT NOT NULL
- source_id TEXT NOT NULL
- quantity_milli INTEGER NOT NULL
- unit_cost_paise INTEGER NOT NULL DEFAULT 0
- movement_date TEXT NOT NULL
- created_at TEXT NOT NULL
- UNIQUE(source_type, source_id, item_id)

### journal_entries
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- source_type TEXT NOT NULL
- source_id TEXT NOT NULL
- entry_date TEXT NOT NULL
- memo TEXT
- status TEXT NOT NULL CHECK status IN ('POSTED','REVERSED')
- created_at TEXT NOT NULL
- UNIQUE(source_type, source_id)

### journal_lines
- id TEXT PRIMARY KEY
- journal_entry_id TEXT NOT NULL REFERENCES journal_entries(id) ON DELETE CASCADE
- account_code TEXT NOT NULL
- debit_paise INTEGER NOT NULL DEFAULT 0
- credit_paise INTEGER NOT NULL DEFAULT 0
- CHECK ((debit_paise > 0 AND credit_paise = 0) OR (credit_paise > 0 AND debit_paise = 0))

### audit_events
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- entity_type TEXT NOT NULL
- entity_id TEXT NOT NULL
- action TEXT NOT NULL
- before_json TEXT
- after_json TEXT
- occurred_at TEXT NOT NULL

### sync_outbox
- id TEXT PRIMARY KEY
- business_id TEXT NOT NULL REFERENCES business_profile(id)
- entity_type TEXT NOT NULL
- entity_id TEXT NOT NULL
- operation TEXT NOT NULL CHECK operation IN ('UPSERT','TOMBSTONE')
- payload_json TEXT NOT NULL
- created_at TEXT NOT NULL
- attempt_count INTEGER NOT NULL DEFAULT 0
- last_error TEXT
- UNIQUE(entity_type, entity_id, operation)

## Required transaction boundaries

1. Posting an invoice, its lines, journal entry/lines, stock movements, audit event and sync outbox row is one transaction.
2. Recording a payment, its allocations, invoice paid-balance updates, journal entry/lines, audit event and outbox row is one transaction.
3. Validate allocation totals against payment amount and invoice outstanding before committing.
4. Never hard-delete a posted invoice or payment. Use a void/reversal flow that creates an audit event and compensating accounting entries.
5. Balance journal entries before commit: total debits must equal total credits.
6. Stock on hand is derived from stock movements; do not store a second mutable stock total as the source of truth.
7. The sync worker sends stable IDs and idempotency keys. A retry must not create a duplicate invoice, payment or stock movement.
8. Financial records are append-only after posting. Conflicts require explicit review; never silently overwrite a posted record.
9. Keep customer ledger, supplier ledger and cash/bank ledger as views/projections over opening balances, posted documents, payments and journal entries. Do not maintain separate unlinked copies of payment data.
10. Schema changes must use numbered migrations and be tested from the previous released schema.
