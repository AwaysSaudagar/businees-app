# Phase 7 — Workstream 7a: Replacement Windows Desktop Architecture Blueprint (.NET 10)

**Target Stack:** .NET 10 (`net10.0-windows`), SQLite (`Microsoft.Data.Sqlite`), Offline-First Desktop Architecture  
**Design Principle:** Clean-room independent architecture derived from recovered accounting, inventory, and Indian GST functional requirements — zero proprietary source code, assets, or Electron/JS runtime dependencies.

---

## 1. UI Framework Evaluation: WPF vs. WinForms on .NET 10

Reproducing Vyapar's Electron + React + jQuery + Kotlin Multiplatform hybrid runtime is unnecessary and adds severe memory overhead (~350–600 MB RAM) and bundler complexity. A native **.NET 10 Windows desktop application** delivers instant startup, low memory footprint (~60–120 MB), native Windows printing, and single-language type safety (`C# 14` + `decimal`).

### 1.1 Weighted Evaluation Matrix

| Criterion | Weight | WPF (`net10.0-windows` + MVVM) | WinForms (`net10.0-windows` + MVP) | Notes |
|---|---|---|---|---|
| **1. Complexity of business forms** (multi-line GST invoices, live tax/discount/round-off recalculation, dynamic columns) | 20% | **5 / 5** — Declarative two-way data binding (`INotifyPropertyChanged` via `CommunityToolkit.Mvvm`), `ObservableCollection`, validation adorners, clean dynamic visibility | **3 / 5** — Manual event wiring (`CellValueChanged`, `Validating`) grows brittle on complex invoice editors | Invoice entry is the highest-frequency screen in an accounting app |
| **2. Data grids** (10k+ transactions, inline editing, keyboard Tab/Enter speed, sorting/grouping) | 20% | **4 / 5** — Virtualized `DataGrid` (`EnableRowVirtualization`, `VirtualizingPanel.VirtualizationMode="Recycling"`), clean cell templates & grouping | **4 / 5** — `DataGridView` virtual mode is battle-tested and fast, though custom cell editors & styling are clunky | Both handle 50k+ rows well with virtualization |
| **3. Reporting** (financial statements, GST tables, drill-downs) | 15% | **5 / 5** — Hierarchical `TreeView`/`DataGrid` (essential for COA Balance Sheet & P&L drill-down), clean PDF preview hosting | **3.5 / 5** — Flat grids work well, but expandable tree-tables require custom owner-draw or third-party controls | COA Balance Sheet requires collapsible parent/child hierarchies |
| **4. Printing** (A4 GST tax invoices, 58mm/80mm thermal POS receipts, export to PDF/Excel) | 15% | **5 / 5** — Decoupled via **QuestPDF** (A4/A5 PDF & print), **ESC/POS** raw printer service (thermal), **ClosedXML** (Excel) | **5 / 5** — Same decoupled Reporting & Export layer (`QuestPDF` + `ClosedXML` + `ESC/POS`) | Printing should NEVER depend on UI framework visuals |
| **5. Navigation** (sidebar, multi-tab or modal voucher workflows, keyboard shortcuts `Alt+S`, `F2`, `Esc`) | 10% | **5 / 5** — `CommandBindings`, `InputBindings`, `ContentControl`/`DataTemplate` view routing, crisp Per-Monitor V2 DPI scaling | **3 / 5** — MDI/Panel swapping works, but Per-Monitor High-DPI scaling across 125%/150%/200% monitors remains fragile | Modern Windows laptops default to 125%–150% DPI |
| **6. Maintainability** (testability, separation of concerns, refactoring safety) | 10% | **5 / 5** — ViewModels are 100% plain C# unit-testable without creating UI windows or message loops | **3.5 / 5** — Requires disciplined MVP interfaces to prevent business logic leaking into `*.Designer.cs` / code-behind | Strict MVVM prevents UI/business entanglement |
| **7. Solo developer productivity** | 10% | **4 / 5** — Slightly steeper initial XAML setup, then dramatically faster once base styles/templates/VM conventions exist | **4.5 / 5** — Fastest day-1 form drag-and-drop, slower long-term on complex reactive screens | Modern `CommunityToolkit.Mvvm` source generators cut WPF boilerplate by ~60% |
| **Weighted Score** | **100%** | **4.70 / 5.00 (Recommended)** | **3.75 / 5.00** | |

### 1.2 Architectural Decision

> [!IMPORTANT]
> **Recommended Presentation Framework:** **WPF on .NET 10 (`net10.0-windows`) with MVVM (`CommunityToolkit.Mvvm`)**.  
> **Fallback Option:** Because all business logic, accounting rules, tax calculations, persistence, and reporting live in UI-agnostic `.NET 10` class libraries (Layers 2–7), **WinForms** remains a 100% viable drop-in Presentation Layer if the team prefers immediate WinForms designer familiarity.

---

## 2. Seven-Layer Architecture

```mermaid
flowchart TD
    L1["1. Presentation Layer (WPF Views + ViewModels / Pluggable WinForms)"]
    L2["2. Application / Service Layer (Use-Case Orchestrators, UnitOfWork, Validation)"]
    L3["3. Domain / Accounting Layer (Entities, Double-Entry Posting Rules, Invariants)"]
    L4["4. Calculation Engine (Pure Stateless C# decimal: GST, MRP Tax, Rounding, TDS/TCS, FIFO)"]
    L5["5. Data Access Layer (Repositories, Parameterized SQL / Dapper, Query Objects)"]
    L6["6. SQLite Persistence Layer (Microsoft.Data.Sqlite, WAL, Migrations, Backup API)"]
    L7["7. Reporting & Export Layer (P&L, Balance Sheet, GSTR-1/2/3B JSON, QuestPDF, ClosedXML)"]

    L1 --> L2
    L1 --> L7
    L2 --> L3
    L2 --> L4
    L2 --> L5
    L3 --> L4
    L5 --> L6
    L7 --> L4
    L7 --> L5
```

### Layer Responsibilities & Dependency Rule
Dependencies point strictly **inward/downward**; Layer 3 (Domain) and Layer 4 (Calculation Engine) have **zero external dependencies** (no SQLite, no UI, no file I/O).

1. **Presentation Layer (`App.Desktop.Wpf`):** Views, ViewModels, keyboard shortcuts, input masking, dialog services, and navigation shell. Never writes SQL or performs accounting math directly.
2. **Application / Service Layer (`App.Application`):** Coarse-grained transactional use cases (`SalesInvoiceService`, `PurchaseInvoiceService`, `PaymentService`, `InventoryService`, `PartyService`, `CompanyService`). Coordinates validation, calculation engine calls, double-entry posting, stock movement updates, audit logging, and `IUnitOfWork` commit/rollback.
3. **Domain / Accounting Layer (`App.Domain`):** Rich domain entities, strongly-typed enums (`VoucherType`, `PaymentStatus`, `AccountGroup`, `TaxCalculationMode`, `ItcEligibility`), Chart of Accounts posting policies, and accounting invariants (e.g., $\sum \text{Dr} = \sum \text{Cr}$).
4. **Calculation Engine (`App.Calculations`):** Pure, deterministic, side-effect-free `decimal` calculators:
   - Line-item pricing & tax (inclusive/exclusive, `ActualTax` & `MrpDeemedTax`, unit scaling, discounts, cess).
   - GST CGST/SGST vs. IGST Place-of-Supply splitter & Composite scheme handler.
   - Invoice round-off (`Nearest`, `Floor`, `Ceiling` across increments `1, 5, 10, 50, 100, 1000`).
   - TDS/TCS withholding calculator.
   - FIFO / Weighted-Average stock valuation calculator.
5. **Data Access Layer (`App.DataAccess`):** Explicit parameterized SQL repositories (`Microsoft.Data.Sqlite` + lightweight `Dapper` mapping). No heavy ORM magic hiding SQLite locks or N+1 queries.
6. **SQLite Persistence Layer (`App.Persistence.Sqlite`):** Connection factory (`PRAGMA foreign_keys = ON; PRAGMA journal_mode = WAL; PRAGMA busy_timeout = 5000;`), `IUnitOfWork` (`BEGIN IMMEDIATE` write transactions), embedded forward-only migration runner, and atomic Online Backup/Restore engine.
7. **Reporting & Export Layer (`App.Reporting`):**
   - Financial Reports (Trial Balance, P&L, Balance Sheet, Cash Flow, Day Book, Party Statement, Stock Summary).
   - Indian GST Compliance Builders (GSTR-1 post-processor & GSTN JSON v3.2.2 serializer with 2024-08-01 ₹1L B2CL rule, GSTR-2 Excel workbook, GSTR-3B Tables 3.1/3.2/4/5).
   - Document & Export Renderers (**QuestPDF** for invoices/reports, **ClosedXML** for `.xlsx`, **System.Text.Json** for GSTR-1 `.json`, **ESC/POS** raw thermal printing).

---

## 3. Cross-Cutting Architecture Specifications

### 3.1 Transaction Boundaries
- Every business operation runs inside a single SQLite `BEGIN IMMEDIATE` transaction via `IUnitOfWork`:
  - **Example — Post Sales Invoice:**
    1. Validate financial year is unlocked and invoice number is unique.
    2. Compute line items, taxes, round-off, and TDS/TCS via `CalculationEngine`.
    3. Insert `vouchers` + `voucher_lines` + `voucher_tax_breakups`.
    4. Insert `stock_movements` + consume FIFO `stock_lots` (updating `items.current_stock_qty` atomically).
    5. Insert `payment_records` + `payment_allocations` (if immediate cash/bank receipt > 0) and compute `payment_status` using $\varepsilon = 10^{-(d+1)}$.
    6. Post balanced double-entry `journal_entries` + `journal_lines` (Dr Cash/AR + Dr Discount Allowed; Cr Sales + Cr Output CGST/SGST/IGST/Cess + Cr Round-Off; Dr COGS / Cr Inventory).
    7. Insert immutable `audit_logs` record.
    8. `COMMIT` (or full `ROLLBACK` on any validation/constraint/I/O failure).

### 3.2 Error Handling
- **Domain/Validation Failures:** Returned via typed `Result<T>` (`ErrorCode`, `Field`, `UserMessage`) — never thrown for routine input validation.
- **Invariant / Infrastructure Failures:** Typed exceptions (`AccountingImbalanceException`, `PeriodLockedException`, `InsufficientStockException`, `DatabaseMigrationException`) caught at the Application boundary, rolled back atomically, logged with correlation ID, and translated into clear user-friendly dialogs.
- **Global Unhandled Exception Handler:** Captures `DispatcherUnhandledException`, `AppDomain.UnhandledException`, and `TaskScheduler.UnobservedTaskException`, writes crash context to log file, and protects open SQLite connections cleanly.

### 3.3 Structured Logging
- Uses **Serilog** writing structured JSON/compact text to `%LOCALAPPDATA%\<AppName>\Logs\app-YYYYMMDD.log` with 30-day rolling retention and 50 MB size cap.
- **Privacy & Security Rule:** Never log customer PII, GSTINs, bank account numbers, invoice monetary payloads, or encryption keys at `Information` level — log only anonymized entity IDs, operation names, durations, and error diagnostics.

### 3.4 Backup and Restore
- **Hot Backup (Zero Lock Corruption):** Uses SQLite's native `SqliteConnection.BackupDatabase()` Online Backup API (never raw `File.Copy` on an active WAL database, which risks corrupting uncommitted `-wal` frames!).
- **Archive Format (`.abak` ZIP):** Contains `company.db` + `manifest.json` (`appVersion`, `schemaVersion`, `companyUuid`, `createdUtc`, `sha256`).
- **Verified Restore:** Extracts to temp folder -> verifies SHA-256 -> runs `PRAGMA integrity_check;` -> validates `schemaVersion <= currentAppSchemaVersion` -> backs up current file to `.pre-restore.bak` -> atomically swaps and runs forward migrations if older.
- **Auto-Backup Policy:** Configurable automatic daily/on-exit local backup with retention of last N snapshots.

### 3.5 Database Migration Strategy
- Embedded sequential SQL scripts (`0001_initial_schema.sql`, `0002_...sql`) tracked in `schema_migrations(version INTEGER PRIMARY KEY, name TEXT, sha256 TEXT, applied_utc TEXT)`.
- **Pre-Migration Safety:** Before applying any pending migration on company open, automatically creates a pre-migration backup snapshot (`<company>_pre_v<N>.abak`).
- Each migration runs inside an exclusive SQLite transaction; on failure, rolls back cleanly and refuses to open the DB half-migrated.

### 3.6 Offline-First & Multi-Company Architecture
- **100% Offline:** Zero network calls required for startup, company creation, invoicing, GST JSON generation, printing, or reporting.
- **Directory Layout (`%LOCALAPPDATA%\<AppName>\`):**
  - `registry.db` — Small SQLite registry of local companies (`company_id`, `display_name`, `db_file_path`, `last_opened_utc`, `gstin`, `state_code`, `is_archived`).
  - `Companies\<company_uuid>\company.db` — Completely isolated SQLite database per company (eliminating cross-company data leakage and simplifying per-company backup/export!).
  - `Companies\<company_uuid>\Attachments\` — Optional scanned bills/logos stored outside the SQLite blob table to keep DB lean and fast.
- **Company Switching:** Cleanly disposes active DI company scope, closes active SQLite pool (`SqliteConnection.ClearPool`), opens target company DB, runs migrations if needed, and rebuilds fresh caches.

### 3.7 Financial-Year Handling
- First-class `financial_years` table inside each company DB (`id`, `label` e.g. `"FY 2025-26"`, `start_date`, `end_date`, `is_default`, `is_locked`, `locked_utc`).
- **v1.0 Capabilities:** Multi-FY continuous ledger, FY-specific invoice prefix series (`document_series`), instant FY switching in reports, automatic Retained Earnings rollover on Balance Sheet (`<= fy.start_date - 1`), and Soft Period Lock preventing edits/deletes on locked years.
- **v2.0 Deferred Capability:** Optional non-destructive "Roll Forward to New Company Archive" exporting opening journal entries and closing stock lots into a new company DB while keeping the historical company DB intact.

