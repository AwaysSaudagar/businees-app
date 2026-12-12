# Phase 7 — Workstream 7b: Replacement SQLite Database Design

**Design Philosophy:** Clean-room, normalized, double-entry-backed SQLite schema derived from recovered functional requirements. Deliberately replaces Vyapar's legacy 84-table, 100-column `kb_transactions` monolith and `DOUBLE` monetary storage with **26 cohesive tables**, exact scaled-integer monetary arithmetic, strict foreign keys, and atomic double-entry journal enforcement.

---

## 1. Core Storage & Integrity Conventions

### 1.1 SQLite Connection Pragmas (Applied on Every Connection Open)
```sql
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;
```

### 1.2 Exact Monetary & Quantity Representation (Zero IEEE-754 Drift)
| Data Domain | SQLite Storage Type | Scaling Convention | Range & Precision |
|---|---|---|---|
| **Money / Tax / Balances** (`*_minor`) | `INTEGER` (64-bit signed) | **Scaled by `10,000`** ($10^4$, 4 decimal places: `₹100.00 = 1000000`) | Exact up to $\pm 922,337,203,685,477.5807$; native SQL `SUM()` with **zero** floating-point drift; supports 0-, 2-, 3-, and 4-decimal currencies |
| **Quantities** (`*_qty_scaled`) | `INTEGER` (64-bit signed) | **Scaled by `10,000`** (4 decimal places, e.g., `1.2500 kg = 12500`) | Exact weight/volume/unit math |
| **Rates / Percentages** (`*_bps` or `*_rate_scaled`) | `INTEGER` (64-bit signed) | **Scaled by `10,000`** (`18.00% = 180000`, `0.25% = 2500`) | Exact fractional GST/TDS/TCS rates |
| **Exchange Rates** | `INTEGER` (64-bit signed) | **Scaled by `1,000,000`** (6 decimal places) | Exact multi-currency conversion |
| **Dates** | `TEXT` | ISO-8601 `YYYY-MM-DD` (business dates) and `YYYY-MM-DDTHH:MM:SSZ` (UTC timestamps) | Lexicographically sortable and human-readable |

### 1.3 Key Structural Improvements Over Vyapar's Legacy Schema
1. **Normalized Operational Tables vs. 100-Column Monolith:** Separates `vouchers` (invoices/returns/expenses), `payments`, `stock_adjustments`, and `journal_entries` instead of stuffing 64 overloaded `txn_type` values into one table with nullable columns (`ac1..ac3`, `txn_return_*`, `txn_po_*`).
2. **True Double-Entry General Ledger:** Every financial event writes a balanced `journal_entries` + `journal_lines` set ($\sum \text{debit\_minor} = \sum \text{credit\_minor}$), guaranteeing `Assets == Liabilities + Equity` without `<= 0.01` / `<= 0.10` display hacks.
3. **Explicit Party & Stock Sub-Ledgers:** Party balances and item stock quantities are derived from immutable ledger entries (`payment_allocations`, `journal_lines`, `stock_movements`, `stock_lots`) with optional indexed cached summary columns updated strictly inside the same SQLite transaction.
4. **No Proprietary Tombstone Tables:** Because financial years use date-ranged `financial_years` with soft locking instead of destructive condensation, no `kb_closed_link_txn_table` workaround is needed.

---

## 2. Entity Relationship Diagram

```mermaid
erDiagram
    companies ||--o{ financial_years : has
    companies ||--o{ document_series : configures
    companies ||--o{ accounts : owns
    companies ||--o{ parties : tracks
    companies ||--o{ items : catalogs
    companies ||--o{ tax_rates : defines
    companies ||--o{ withholding_tax_rates : defines

    units ||--o{ items : base_unit
    units ||--o{ item_unit_conversions : converts
    items ||--o{ item_unit_conversions : has
    item_categories ||--o{ items : groups

    financial_years ||--o{ vouchers : scopes
    parties ||--o{ vouchers : counterparty
    vouchers ||--o{ voucher_lines : contains
    vouchers ||--o{ voucher_charges : has
    vouchers ||--o{ voucher_tax_breakups : summarizes
    items ||--o{ voucher_lines : billed_item
    tax_rates ||--o{ voucher_lines : taxed_by
    withholding_tax_rates ||--o{ vouchers : tds_or_tcs

    parties ||--o{ payments : pays_or_receives
    accounts ||--o{ payments : cash_or_bank_account
    payments ||--o{ payment_allocations : settles
    vouchers ||--o{ payment_allocations : settled_by

    items ||--o{ stock_movements : tracks
    items ||--o{ stock_lots : fifo_layers
    vouchers ||--o{ stock_movements : triggers

    financial_years ||--o{ journal_entries : scopes
    vouchers ||--o| journal_entries : posts
    payments ||--o| journal_entries : posts
    journal_entries ||--o{ journal_lines : balances
    accounts ||--o{ journal_lines : debits_or_credits
```

---

## 3. Complete Table Inventory (26 Tables — Company Database)

### 3.1 System & Configuration (5 Tables)

| # | Table Name | Purpose | Key Columns & Constraints |
|---|---|---|---|
| 1 | `schema_migrations` | Forward-only migration tracking | `version PK`, `name NOT NULL`, `sha256 NOT NULL`, `applied_utc NOT NULL` |
| 2 | `company_profile` | Single-row company legal/GST identity | `id CHECK(id=1)`, `legal_name`, `trade_name`, `gstin`, `state_code`, `gst_registration_type` (`Regular`/`Composition`/`Unregistered`), `currency_code`, `currency_decimals` (default `2`), `address_json`, `logo_path` |
| 3 | `company_settings` | Typed key-value settings | `setting_key PK`, `setting_value NOT NULL`, `updated_utc` (rounding mode/increment, stock valuation method `FIFO`/`WeightedAvg`, MRP deemed-tax toggle, GST cutoff rules) |
| 4 | `financial_years` | First-class FY boundaries & locks | `id PK`, `label UNIQUE`, `start_date`, `end_date`, `is_default`, `is_locked`, `locked_utc`, `CHECK(start_date < end_date)` |
| 5 | `document_series` | FY-scoped voucher numbering & prefixes | `id PK`, `financial_year_id FK`, `voucher_type`, `prefix`, `next_number`, `padding_width`, `is_default`, `UNIQUE(financial_year_id, voucher_type, prefix)` |

### 3.2 Master Data: Parties, Inventory & Taxes (8 Tables)

| # | Table Name | Purpose | Key Columns & Constraints |
|---|---|---|---|
| 6 | `parties` | Customers, Suppliers, or Both | `id PK`, `party_code UNIQUE`, `name NOT NULL`, `party_role` (`Customer`/`Supplier`/`Both`), `gstin`, `gst_registration_type`, `state_code`, `phone`, `email`, `billing_address`, `shipping_address`, `credit_limit_minor`, `credit_days`, `opening_balance_minor` (signed: +Receivable / -Payable), `opening_balance_date`, `is_active` |
| 7 | `units` | Measurement units + GST UQC codes | `id PK`, `code UNIQUE` (e.g. `PCS`, `KG`, `BOX`), `name`, `gst_uqc` (`NOS`, `KGS`, `BOX`, `NA`) |
| 8 | `item_categories` | Product/service categories | `id PK`, `name UNIQUE`, `parent_id FK NULL` |
| 9 | `items` | Goods, Services, and Fixed Assets | `id PK`, `sku UNIQUE`, `name NOT NULL`, `item_type` (`Goods`/`Service`/`FixedAsset`), `category_id FK`, `hsn_sac_code`, `base_unit_id FK`, `sale_price_minor`, `sale_tax_inclusive` (`0`/`1`), `purchase_price_minor`, `purchase_tax_inclusive`, `mrp_minor`, `tax_calculation_mode` (`0=Actual`/`1=MrpDeemed`), `default_tax_rate_id FK`, `opening_qty_scaled`, `opening_unit_cost_minor`, `min_stock_qty_scaled`, `current_stock_qty_scaled`, `is_active` |
| 10 | `item_unit_conversions` | Secondary unit conversion factors | `id PK`, `item_id FK`, `secondary_unit_id FK`, `conversion_rate_scaled` (`> 0`), `UNIQUE(item_id, secondary_unit_id)` |
| 11 | `tax_rates` | GST slabs & supply categories | `id PK`, `name UNIQUE`, `supply_category` (`Taxable`/`ZeroRated`/`NilRated`/`Exempt`/`NonGst`), `total_rate_scaled`, `cgst_rate_scaled`, `sgst_rate_scaled`, `igst_rate_scaled`, `cess_rate_scaled`, `is_system`, `is_active` |
| 12 | `withholding_tax_rates` | Data-driven TDS & TCS sections (IT Act 2025) | `id PK`, `tax_kind` (`TDS`/`TCS`), `section_code`, `statutory_reference`, `name`, `rate_scaled`, `effective_from`, `effective_to`, `is_active`, `UNIQUE(tax_kind, section_code)` |
| 13 | `expense_categories` | Direct & Indirect expense heads linked to COA | `id PK`, `name UNIQUE`, `account_id FK -> accounts(id)`, `is_direct_expense` |

### 3.3 Operational Vouchers & Settlements (6 Tables)

| # | Table Name | Purpose | Key Columns & Constraints |
|---|---|---|---|
| 14 | `vouchers` | Sales, Purchases, Credit/Debit Notes, Expenses | `id PK`, `financial_year_id FK`, `voucher_type` (`Sale`, `Purchase`, `SalesReturn`, `PurchaseReturn`, `Expense`, `FixedAssetPurchase`, `FixedAssetSale`), `voucher_number NOT NULL`, `voucher_date`, `due_date`, `party_id FK`, `original_voucher_id FK NULL` (for returns), `original_voucher_number`, `original_voucher_date`, `place_of_supply_code`, `is_inter_state`, `is_reverse_charge`, `is_tax_inclusive`, `subtotal_minor`, `discount_minor`, `taxable_minor`, `cgst_minor`, `sgst_minor`, `igst_minor`, `cess_minor`, `additional_cess_minor`, `charges_minor`, `round_off_minor`, `tds_rate_id FK NULL`, `tds_minor`, `tcs_rate_id FK NULL`, `tcs_minor`, `grand_total_minor`, `paid_minor`, `balance_minor`, `payment_status` (`1=Unpaid`, `2=Partial`, `3=Paid`), `status` (`Draft`, `Posted`, `Cancelled`), `notes`, `UNIQUE(financial_year_id, voucher_type, voucher_number)` |
| 15 | `voucher_lines` | Invoice & return line items | `id PK`, `voucher_id FK ON DELETE CASCADE`, `line_no`, `item_id FK`, `description`, `hsn_sac_code`, `unit_id FK`, `unit_conversion_scaled`, `qty_scaled`, `free_qty_scaled`, `unit_price_minor`, `mrp_minor`, `tax_calculation_mode`, `discount_percent_scaled`, `discount_minor`, `taxable_minor`, `tax_rate_id FK`, `cgst_minor`, `sgst_minor`, `igst_minor`, `cess_minor`, `additional_cess_minor`, `itc_eligibility` (`EligibleInputs`, `EligibleServices`, `EligibleCapitalGoods`, `Ineligible17_5`, `IneligibleOther`), `line_total_minor` |
| 16 | `voucher_charges` | Unlimited additional charges (freight, packing, etc.) with SAC & GST | `id PK`, `voucher_id FK ON DELETE CASCADE`, `charge_name`, `sac_code`, `taxable_minor`, `tax_rate_id FK NULL`, `cgst_minor`, `sgst_minor`, `igst_minor`, `cess_minor`, `itc_eligibility`, `total_minor` |
| 17 | `voucher_tax_breakups` | Pre-aggregated per-voucher GST rate buckets (fast GSTR-1/2/3B) | `id PK`, `voucher_id FK ON DELETE CASCADE`, `tax_rate_id FK`, `gst_rate_scaled`, `taxable_minor`, `cgst_minor`, `sgst_minor`, `igst_minor`, `cess_minor`, `itc_eligibility` |
| 18 | `payments` | Payment-In, Payment-Out, Bank Transfers, Opening Settlements | `id PK`, `financial_year_id FK`, `payment_type` (`Receipt`, `Payment`, `ContraTransfer`), `payment_number`, `payment_date`, `party_id FK NULL`, `account_id FK -> accounts(id)` (Cash/Bank), `payment_mode` (`Cash`, `BankTransfer`, `UPI`, `Card`, `Cheque`), `reference_no`, `cheque_status` (`None`, `Open`, `Cleared`, `Bounced`), `cheque_clear_date`, `amount_minor`, `discount_minor`, `unallocated_minor`, `status` (`Posted`, `Cancelled`), `notes` |
| 19 | `payment_allocations` | Many-to-many invoice settlement links (clean replacement for `kb_txn_links`) | `id PK`, `payment_id FK`, `voucher_id FK`, `allocated_minor CHECK(allocated_minor > 0)`, `discount_minor`, `created_utc` |

### 3.4 Inventory & Stock Valuation (2 Tables)

| # | Table Name | Purpose | Key Columns & Constraints |
|---|---|---|---|
| 20 | `stock_movements` | Immutable inventory movement ledger | `id PK`, `item_id FK`, `movement_date`, `movement_type` (`Opening`, `Purchase`, `Sale`, `SalesReturn`, `PurchaseReturn`, `AdjustAdd`, `AdjustReduce`), `source_voucher_id FK NULL`, `source_line_id FK NULL`, `qty_delta_scaled` (signed), `unit_cost_minor`, `total_cost_minor`, `notes` |
| 21 | `stock_lots` | FIFO cost layers for exact COGS & closing stock valuation | `id PK`, `item_id FK`, `receipt_date`, `source_movement_id FK`, `initial_qty_scaled`, `remaining_qty_scaled CHECK(remaining_qty_scaled >= 0)`, `unit_cost_minor` |

### 3.5 Double-Entry General Ledger & Audit (5 Tables)

| # | Table Name | Purpose | Key Columns & Constraints |
|---|---|---|---|
| 22 | `accounts` | Hierarchical Chart of Accounts (Assets, Liabilities, Equity, Income, Expense) | `id PK`, `code UNIQUE`, `name NOT NULL`, `parent_id FK NULL`, `account_class` (`Asset`, `Liability`, `Equity`, `Income`, `Expense`), `sub_type` (`Cash`, `Bank`, `AccountsReceivable`, `AccountsPayable`, `Inventory`, `FixedAsset`, `InputGst`, `OutputGst`, `TdsPayable`, `TdsReceivable`, `TcsPayable`, `TcsReceivable`, `Sales`, `Cogs`, `DirectExpense`, `IndirectExpense`, `Depreciation`, `OpeningBalanceEquity`, `RetainedEarnings`, etc.), `normal_side` (`Debit`/`Credit`), `is_system`, `is_active` |
| 23 | `journal_entries` | Atomic double-entry voucher headers | `id PK`, `financial_year_id FK`, `entry_number`, `entry_date`, `source_type` (`Voucher`, `Payment`, `StockAdjustment`, `Depreciation`, `OpeningBalance`, `Manual`), `source_id NULL`, `narration`, `is_reversed`, `reversed_by_entry_id FK NULL`, `created_utc` |
| 24 | `journal_lines` | Balanced Debit/Credit legs ($\sum \text{debit} = \sum \text{credit}$) | `id PK`, `journal_entry_id FK ON DELETE CASCADE`, `account_id FK`, `party_id FK NULL`, `debit_minor CHECK(debit_minor >= 0)`, `credit_minor CHECK(credit_minor >= 0)`, `CHECK((debit_minor = 0 AND credit_minor > 0) OR (credit_minor = 0 AND debit_minor > 0))` |
| 25 | `fixed_asset_events` | Depreciation, Appreciation & Disposal history | `id PK`, `item_id FK`, `event_date`, `event_type` (`Opening`, `Purchase`, `Depreciation`, `Appreciation`, `Disposal`), `amount_minor`, `journal_entry_id FK`, `notes` |
| 26 | `audit_logs` | Immutable action trail (append-only) | `id PK`, `event_utc`, `entity_type`, `entity_id`, `action` (`Create`, `Update`, `Cancel`, `LockFy`, `Backup`, `Restore`), `summary_json` (non-sensitive diff summary) |

---

## 4. High-Impact Index Strategy

```sql
CREATE INDEX idx_vouchers_fy_type_date   ON vouchers(financial_year_id, voucher_type, voucher_date);
CREATE INDEX idx_vouchers_party_status   ON vouchers(party_id, payment_status, status);
CREATE INDEX idx_voucher_lines_voucher   ON voucher_lines(voucher_id);
CREATE INDEX idx_voucher_lines_item      ON voucher_lines(item_id);
CREATE INDEX idx_payments_party_date     ON payments(party_id, payment_date);
CREATE INDEX idx_allocations_voucher     ON payment_allocations(voucher_id);
CREATE INDEX idx_allocations_payment     ON payment_allocations(payment_id);
CREATE INDEX idx_stock_movements_item_dt ON stock_movements(item_id, movement_date, id);
CREATE INDEX idx_stock_lots_fifo         ON stock_lots(item_id, receipt_date, id) WHERE remaining_qty_scaled > 0;
CREATE INDEX idx_journal_entries_date    ON journal_entries(entry_date, financial_year_id);
CREATE INDEX idx_journal_lines_account   ON journal_lines(account_id, journal_entry_id);
CREATE INDEX idx_journal_lines_party     ON journal_lines(party_id) WHERE party_id IS NOT NULL;
```

---

## 5. Registry Database (`registry.db`, 1 Table)

Stored in `%LOCALAPPDATA%\<AppName>\registry.db`:
```sql
CREATE TABLE companies_registry (
    company_uuid      TEXT PRIMARY KEY,
    display_name      TEXT NOT NULL,
    gstin             TEXT DEFAULT '',
    state_code        TEXT DEFAULT '',
    db_relative_path  TEXT NOT NULL UNIQUE,
    created_utc       TEXT NOT NULL,
    last_opened_utc   TEXT NOT NULL,
    is_archived       INTEGER NOT NULL DEFAULT 0
);
```

