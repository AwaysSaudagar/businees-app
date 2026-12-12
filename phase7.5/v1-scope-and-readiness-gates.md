# LedgerDesk — Phase 7.5 Scope, Operations, Milestones & Readiness Gates (`G1`, `G8`, `G9`)

**Status:** DESIGN CORRECTIONS DOCUMENTED — REVIEW AND APPROVAL REQUIRED BEFORE PHASE 8

---

## 1. Revised v1.0 Scope Boundary (`G8`)

### 1.1 Approved v1.0 Feature Set
| Functional Area | Included v1.0 Capabilities |
|---|---|
| **Company Management** | Multiple local offline companies (`registry.db` + isolated `Companies/<dir>/company.db`), company profile, financial-year setup, FY soft-lock (and audited privileged reopen), workspace backup & verified restore |
| **Master Data** | Customers, Suppliers, Items (Goods & Services), Units & conversions, Item Categories, Effective-dated Tax Rates, Chart of Accounts, Expense Categories |
| **Billing** | Sales invoices, Purchase invoices, Sales returns (Credit Notes), Purchase returns (Debit Notes), Expense vouchers, FY-scoped invoice numbering (`document_series`), PDF (QuestPDF) and thermal printing |
| **Inventory (FIFO Only)** | Opening stock, purchases, sales, **FIFO valuation behind `IStockValuationStrategy`** (Weighted Average deferred), sales returns restoring original cost, purchase returns reversing purchase lot, stock adjustment documents (`stock_adjustments` + lines), stock valuation summary |
| **Payments & Banking** | Receipts (Payment-In), Payments (Payment-Out), many-to-many invoice allocation, partial settlements, party advances/overpayments, contra transfers (`bank_transfers`), cheque status & bounce workflow (`payment_events`, subject to agreed client scope) |
| **Double-Entry Accounting** | Atomic GL (`journal_entries` + `journal_lines`), automatic voucher/payment/stock posting, manual journal entries (usable for manual depreciation in v1), controlled reversals, Day Book, General Ledger, Trial Balance, Profit & Loss, Balance Sheet, Cash/Bank Book |
| **Tax & Statutory Exports** | GST engine (CGST/SGST/IGST/Cess, inclusive/exclusive, freight capitalization/expense, optional MRP deemed-tax policy), GSTR-1 export (after official GSTN schema validation), Purchase Register & ITC Reconciliation export, GSTR-3B working report (subject to CA validation), effective-dated TDS/TCS rules (subject to approved v1 scope) |

### 1.2 Explicitly Deferred (Out of v1.0 Scope)
- Weighted Average stock valuation (interface ready, implementation deferred)
- Automated fixed-asset depreciation schedules & advanced fixed-asset lifecycle
- Manufacturing / Bill of Materials (BOM)
- Batch and serial number tracking
- Sales orders, Purchase orders, Estimates/Quotations, Delivery challans
- Multi-currency accounting & FX revaluation
- Destructive CloseBook database condensation / FY archive splitting
- Voucher binary attachments (`voucher_attachments` omitted from v1 schema unless separately approved)
- Cloud synchronization, web portal, multi-user concurrent access, advanced bank reconciliation, automatic live tax-law downloads

---

## 2. SQLite Operational & Backup/Restore Contract (`G3`)

### 2.1 Connection & Durability Standards
- **Applied & Verified on Every Connection Open:**
  ```sql
  PRAGMA foreign_keys = ON;
  PRAGMA busy_timeout = 5000;
  PRAGMA temp_store = MEMORY;
  PRAGMA synchronous = FULL;
  ```
- **Initialized on Database Creation:** `PRAGMA journal_mode = WAL;`
- **Durability Rationale:** `PRAGMA synchronous = FULL` is chosen over `NORMAL` for v1 financial accounting to guarantee zero committed-transaction loss on abrupt Windows power failure/BSOD; write throughput in single-user desktop WAL mode remains sub-millisecond per voucher.
- **Path Safety:** `registry.db` stores relative paths (`Companies\<uuid>\company.db`). Every path resolution verifies canonical full path starts strictly within `%LOCALAPPDATA%\LedgerDesk\Companies\` — rejecting `..`, UNC paths, symlinks, or drive escapes.

### 2.2 Workspace Backup & Verified Restore Protocol
- **Atomic Workspace Archive (`.abak` ZIP):** Captures consistent Online Backup snapshots (`SqliteConnection.BackupDatabase`) of BOTH `registry.db` metadata for the company AND `company.db`, plus `manifest.json` (`appVersion`, `schemaVersion`, `companyId`, `createdAtUtc`, `dbSha256`, `registryEntrySha256`).
- **8-Step Safe Restore:**
  1. Validate ZIP structure and `manifest.json` schema.
  2. Verify SHA-256 checksums of extracted payloads.
  3. Open staged DB read-only and execute `PRAGMA integrity_check;` and `PRAGMA foreign_key_check;`.
  4. Verify `schemaVersion <= currentAppSchemaVersion` (forward migrations run only after staging passes).
  5. Close active company scope and clear SQLite connection pools (`SqliteConnection.ClearPool`).
  6. Move existing live DB to `.pre-restore.<timestamp>.bak`.
  7. Atomically move staged DB into place and update `registry.db`.
  8. Reopen workspace, run pending forward migrations if applicable, and verify read health before removing staging temp files.

---

## 3. Phase 8 Implementation Sequence (Authorized Only After Gate Sign-Off)

| Milestone | Scope | Exit Acceptance Criteria |
|---|---|---|
| **M1 — Solution Foundation** | Create `LedgerDesk.sln`, 7 `src/` projects, 3 `tests/` projects, DI composition root, Serilog, CI/build script, `docs/` | Clean `dotnet build` & `dotnet test` pass with zero dependency-rule violations |
| **M2 — Domain & Calculations** | `Money`, `Quantity`, `PercentageRate`, `TaxAmount`, 8-context rounding, GST, MRP deemed tax, FIFO calculator, effective-dated TDS/TCS | 100% pass on `LedgerDesk.Calculations.Tests` (`TST-PUR-01`, `01B`, `SAL-01/02`, `RET-01/02`, `STK-01`, `RND-*`, `MRP-*`) |
| **M3 — SQLite Persistence** | `registry.db`, `company.db` migration `0001`, checksum-verified migration runner, WAL/FK/FULL connection factory, `IUnitOfWork`, Dapper repositories, `.abak` backup/restore | 100% pass on `DB-001..003`, `FY-001..002`, `BKP-001..002`, `CMP-001` using file-backed temp SQLite DBs |
| **M4 — Accounting Engine** | COA seeder, 11-step atomic journal poster, voucher/payment/stock/contra posting, controlled reversal workflow, FY lock, idempotency | 100% pass on `JRN-001..004`, `PAY-001..004`, `STK-001..004`, `TAX-001..002`, `TST-BAL-01`, `RPT-001..002` |
| **M5 — First Vertical Slice** | End-to-end WPF + SQLite flow: Company Setup -> Party -> Item -> Purchase -> Sale -> Receipt -> Stock -> Journals -> Invoice PDF & Ledger Reports | Full vertical slice reconciles to exact `0` tick across invoices, payments, stock lots, journals, Trial Balance, and Balance Sheet (incl. rollback & reversal) |
| **M6 — Remaining v1 Features** | Returns, Expenses, Contra Transfers, Stock Adjustments, Cheque workflow, P&L, Balance Sheet, Cash Flow, GST reports/exports (validated), Thermal print | Every feature backed by deterministic fixtures, ViewModel tests, and client acceptance sign-off |

---

## 4. Client Delivery Safeguards (`G9`)

Before committing to a production client release:
1. Freeze v1.0 scope and explicit exclusions in writing.
2. Obtain written client sign-off on invoice, return, payment, and accounting workflows.
3. Obtain independent review of GST, GSTR-1/3B exports, and effective-dated TDS/TCS rules by a qualified Chartered Accountant / tax professional.
4. Validate exported GSTR-1 JSON files against the official GSTN offline tool / schema validator.
5. Approve deterministic acceptance datasets (`TST-PUR-01`..`TST-STK-01` + client sample invoices).
6. Document client vs. vendor responsibilities for backup schedules, restore drills, and external data migration.
7. Establish written support period, defect triage SLA, and post-delivery statutory update process (without guaranteeing feature parity with Vyapar).

---

## 5. Formal Implementation Readiness Gate Sign-Off Register (`G1–G9`)

| Gate | Requirement | Supporting Phase 7.5 Artifact | Technical Validation Status | Owner Sign-Off |
|---|---|---|---|---|
| **G1 — Architecture** | WPF + MVVM final; dependency-inverted 7+3 solution layout | `phase7.5-master-specification.md` | **READY** | *[Pending Review]* |
| **G2 — Numeric Model** | `MONEY/QTY/RATE_SCALE=10,000`, `*_money_scaled`, checked math, 8-context rounding, tick settlement | `numeric-and-rounding-spec.md` | **READY** | *[Pending Review]* |
| **G3 — Database** | 30-table SQLite DDL, triggers, indexes, effective-dated tax/WHT, WAL+FULL, `.abak` backup/restore | `revised-sqlite-schema.sql` *(SQLite-executed & verified)* | **READY** | *[Pending Review]* |
| **G4 — Accounting** | 11-step atomic posting, immutable GL triggers, controlled reversals, FY locking, polymorphic source integrity | `accounting-and-fifo-posting-spec.md` | **READY** | *[Pending Review]* |
| **G5 — Inventory** | FIFO-only `IStockValuationStrategy`, `stock_lot_allocations`, return-cost restoration, strict backdating policy | `accounting-and-fifo-posting-spec.md` | **READY** | *[Pending Review]* |
| **G6 — Tax & Statutory** | Effective-dated GST & TDS/TCS rules, source references, GSTN/CA validation gate | `accounting-and-fifo-posting-spec.md` | **READY** | *[Pending Review]* |
| **G7 — Tests** | Corrected deterministic fixtures (`TST-PUR-01`, `BAL-01`, `STK-01`) + 24 mandatory tests | `authoritative-test-fixtures.md` *(Python-verified)* | **READY** | *[Pending Review]* |
| **G8 — Scope** | Approved v1 vs. deferred feature boundary, FIFO-only, optional tables gated | `v1-scope-and-readiness-gates.md` | **READY** | *[Pending Review]* |
| **G9 — Delivery** | 6-milestone Phase 8 plan, vertical-slice exit criteria, 10 client delivery safeguards | `v1-scope-and-readiness-gates.md` | **READY** | *[Pending Review]* |

