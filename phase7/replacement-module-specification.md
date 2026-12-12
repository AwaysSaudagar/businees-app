# Phase 7 — Workstream 7c: Replacement Module & Scope Specification

**Target Platform:** .NET 10 Windows Desktop (`net10.0-windows`)  
**Solution Layout:** 7 clean assemblies + 3 automated test assemblies

---

## 1. Solution & Project Boundary Map

| Project | Layer | Allowed Dependencies | Primary Responsibilities |
|---|---|---|---|
| `LedgerDesk.Domain` | Layer 3 (Domain) | *None* | Entities, value objects (`Money`, `Quantity`, `TaxRate`), enums, Chart of Accounts rules, accounting invariants |
| `LedgerDesk.Calculations` | Layer 4 (Calculation Engine) | `LedgerDesk.Domain` | Pure stateless `decimal` math: line-item pricing, GST exclusive/inclusive, MRP deemed tax, round-off, TDS/TCS, FIFO/WeightedAvg valuation |
| `LedgerDesk.Persistence` | Layer 6 (SQLite Persistence) | `LedgerDesk.Domain`, `Microsoft.Data.Sqlite` | Connection factory, WAL/FK pragma setup, `IUnitOfWork` (`BEGIN IMMEDIATE`), forward-only SQL migration runner, SQLite Online Backup/Restore |
| `LedgerDesk.DataAccess` | Layer 5 (Data Access) | `LedgerDesk.Domain`, `LedgerDesk.Persistence`, `Dapper` | Parameterized SQL repositories for companies, FYs, parties, items, vouchers, payments, stock, accounts, journals, audit logs |
| `LedgerDesk.Application` | Layer 2 (Application Services) | `Domain`, `Calculations`, `DataAccess`, `Persistence` | Transactional use-case orchestrators, FluentValidation validators, double-entry journal poster, numbering service, audit writer |
| `LedgerDesk.Reporting` | Layer 7 (Reporting & Export) | `Domain`, `Calculations`, `DataAccess`, `QuestPDF`, `ClosedXML` | Financial statements (P&L, Balance Sheet, Trial Balance, Cash Flow, Day Book, Party Statement, Stock Summary), GSTR-1/2/3B builders & GSTN JSON v3.2.2 export, PDF/Excel/ESC-POS renderers |
| `LedgerDesk.Desktop` | Layer 1 (Presentation - WPF) | `Application`, `Reporting`, `CommunityToolkit.Mvvm` | WPF Views, ViewModels, navigation shell, keyboard-driven voucher grid, dialogs, settings UI |
| `LedgerDesk.Calculations.Tests` | Unit Tests | `Calculations`, `Domain`, `xUnit` | Pure math unit & property tests (`RND-*`, `INC-*`, `MRP-*`, `TC-01..TC-16`) |
| `LedgerDesk.Integration.Tests` | Integration Tests | `Application`, `Persistence`, `DataAccess`, `Reporting` | In-memory/temp SQLite end-to-end accounting, FIFO, settlement, Balance Sheet & GSTR JSON tests |
| `LedgerDesk.Desktop.Tests` | ViewModel Tests | `Desktop`, `xUnit` | ViewModel command, reactive recalculation & validation tests (headless, no UI thread needed) |

---

## 2. Core Service Contracts & Boundaries

### 2.1 `ICalculationEngine` (`LedgerDesk.Calculations`)
- `LineCalculationResult CalculateLine(LineCalculationInput input)`
  - Supports `TaxInclusive` / `TaxExclusive`, `ActualTax` / `MrpDeemedTax`, `scaleMrpForUnit`, line discount (% or flat), CGST/SGST vs. IGST split by Place of Supply, percentage cess + per-unit additional cess, and negative exclusive-price guard (`MrpDeemedTax`).
- `VoucherCalculationResult CalculateVoucher(VoucherCalculationInput input)`
  - Aggregates line items + additional charges (`voucher_charges`), applies composite-scheme zero-tax rule when company is Composition dealer, computes TDS/TCS on taxable or gross base per configuration, applies transaction round-off (`Nearest` / `Floor` / `Ceiling` across `1, 5, 10, 50, 100, 1000`), and produces exact `voucher_tax_breakups`.
- `decimal RoundAmount(decimal value, int decimals, MidpointRounding mode = MidpointRounding.AwayFromZero)`
- `decimal GetPaymentStatusEpsilon(int decimals)` -> $10^{-(d+1)}$
- `PaymentStatus DeterminePaymentStatus(decimal grandTotal, decimal paidAmount, int decimals)`

### 2.2 `IVoucherService` (`LedgerDesk.Application`)
- `Task<Result<long>> CreateAndPostSaleAsync(CreateVoucherRequest req, CancellationToken ct)`
- `Task<Result<long>> CreateAndPostPurchaseAsync(CreateVoucherRequest req, CancellationToken ct)`
- `Task<Result<long>> CreateAndPostSalesReturnAsync(CreateReturnRequest req, CancellationToken ct)`
- `Task<Result<long>> CreateAndPostPurchaseReturnAsync(CreateReturnRequest req, CancellationToken ct)`
- `Task<Result<long>> RecordExpenseAsync(CreateExpenseRequest req, CancellationToken ct)`
- `Task<Result> CancelVoucherAsync(long voucherId, string reason, CancellationToken ct)` *(Reversing journal entry + reversing stock movement + unallocating settlements; never hard-deletes posted invoices so GSTR-1 Table 13 `cancel` counts remain auditable!)*

### 2.3 `IPaymentService` (`LedgerDesk.Application`)
- `Task<Result<long>> RecordReceiptAsync(RecordPaymentRequest req, CancellationToken ct)` *(Payment-In + multi-invoice allocation + settlement discount + party balance & `payment_status` update + balanced journal entry)*
- `Task<Result<long>> RecordPaymentOutAsync(RecordPaymentRequest req, CancellationToken ct)`
- `Task<Result> ClearOrBounceChequeAsync(long paymentId, ChequeAction action, DateOnly eventDate, CancellationToken ct)`

### 2.4 `IInventoryService` (`LedgerDesk.Application`)
- `Task<Result<long>> RecordStockAdjustmentAsync(StockAdjustmentRequest req, CancellationToken ct)`
- `Task<StockValuationSnapshot> GetStockSummaryAsync(DateOnly asOfDate, ValuationMethod method, CancellationToken ct)`
- Consumes FIFO `stock_lots` deterministically on outbound (`Sale`, `PurchaseReturn`, `AdjustReduce`) and creates layers on inbound (`Opening`, `Purchase`, `SalesReturn`, `AdjustAdd`).

### 2.5 `IAccountingLedgerService` (`LedgerDesk.Application`)
- `Task<Result<long>> PostJournalEntryAsync(JournalEntryRequest req, CancellationToken ct)`
  - **Hard Invariant:** Rejects any entry where $\sum \text{debit\_minor} \neq \sum \text{credit\_minor}$ or where `entry_date` falls in a locked `financial_years` period!
- `Task<Result<long>> RecordFixedAssetDepreciationAsync(DepreciationRequest req, CancellationToken ct)` *(Cr Fixed Asset, Dr Depreciation Expense)*

### 2.6 `IFinancialReportService` & `IGstReportService` (`LedgerDesk.Reporting`)
- **Financial Reports:**
  - `GetPartyStatementAsync(long partyId, DateOnly from, DateOnly to)`
  - `GetDayBookAsync(DateOnly from, DateOnly to)`
  - `GetTrialBalanceAsync(DateOnly from, DateOnly to)`
  - `GetProfitAndLossAsync(DateOnly from, DateOnly to)`
  - `GetBalanceSheetAsync(DateOnly from, DateOnly to)` *(Splits prior cumulative P&L into Retained Earnings `<= from - 1` and Current Period Net Profit `from..to`; verifies `Assets == Liabilities + Equity`)*
  - `GetCashFlowAsync(DateOnly from, DateOnly to)`
  - `GetStockSummaryAsync(DateOnly asOf)`
- **GST Reports:**
  - `BuildGstr1Async(DateOnly from, DateOnly to, Gstr1Options opts)` + `ExportGstr1JsonAsync(...)` (`version: "GST3.2.2"`, automatic `2024-08-01` ₹1L vs ₹2.5L B2CL/CDNUR threshold, B2B/B2C HSN Table 12 split, Table 13 Document Issued)
  - `BuildGstr2Async(DateOnly from, DateOnly to)` + `ExportGstr2ExcelAsync(...)`
  - `BuildGstr3BAsync(DateOnly from, DateOnly to)` + `ExportGstr3BExcelAsync(...)` (Tables 3.1, 3.2, 4, 5)

### 2.7 `ICompanyWorkspaceService` & `IBackupService` (`LedgerDesk.Application` / `LedgerDesk.Persistence`)
- Multi-company create, open, switch, rename, archive (`registry.db`).
- Financial-year create, switch default, soft-lock / unlock (with audit trail).
- Atomic hot backup (`.abak` ZIP with SHA-256 manifest) and verified restore.

---

## 3. Initial Implementation Scope vs. Deferred Features

| Feature Area | Classification | Rationale |
|---|---|---|
| Multi-company offline workspace + SQLite WAL + migrations + backup/restore | **v1.0 (Initial Release)** | Core desktop foundation |
| Financial Years + FY prefix rotation + Soft Period Lock | **v1.0 (Initial Release)** | Safe multi-year operations without destructive pruning |
| Parties (Customer/Supplier, GSTIN, State, Opening Balance, Statement) | **v1.0 (Initial Release)** | Core master & AR/AP tracking |
| Inventory Items (Goods/Services, HSN/SAC, Base + Secondary Units, FIFO Stock Valuation, Stock Adjustments) | **v1.0 (Initial Release)** | Core inventory & COGS |
| Sales Invoice, Purchase Invoice, Sales Return (Credit Note), Purchase Return (Debit Note), Expenses | **v1.0 (Initial Release)** | Core operational vouchers |
| GST Calculation Engine (Inclusive/Exclusive, CGST/SGST/IGST, Cess, Additional Charges, Discounts, Round-off, Composite, TDS/TCS, MRP Deemed Tax engine support) | **v1.0 (Initial Release)** | Statutory billing accuracy |
| Payment-In, Payment-Out, Partial/Full Allocations, Settlement Discounts, Cash/Bank/Cheque tracking | **v1.0 (Initial Release)** | Core receivables/payables settlement |
| Atomic Double-Entry General Ledger + Manual Journal Entries | **v1.0 (Initial Release)** | Guarantees balanced Trial Balance & Balance Sheet by design |
| Core Financial Reports (Party Statement, Day Book, P&L, Balance Sheet, Cash Flow, Stock Summary) + PDF/Excel Export + A4/Thermal Printing | **v1.0 (Initial Release)** | Essential business & CA reporting |
| GST Reports (GSTR-1 + GSTN JSON v3.2.2, GSTR-2 Excel, GSTR-3B Tables 3.1/3.2/4/5) | **v1.0 (Initial Release)** | Essential Indian GST compliance |
| **CloseBook ("Archive & Roll Forward to New Company File")** | **v2.0 (Deferred — Later Release)** | Continuous multi-FY ledger + soft lock fully serves v1; non-destructive FY split added cleanly in v2 |
| Batch / Serial Number / Manufacturing BOM tracking | **v2.0 (Deferred — Later Release)** | Adds high UI/schema surface; clean extension tables can plug into `stock_movements` later |
| Fixed Assets & Automated Depreciation Schedules | **v2.0 (Deferred — Later Release)** | Schema table (`fixed_asset_events`) reserved; manual JE handles fixed assets in v1 |
| Sale/Purchase Orders, Estimates/Quotations, Delivery Challans | **v2.0 (Deferred — Later Release)** | Non-posting workflow documents layered cleanly on top of `vouchers` |
| Multi-currency & FX revaluation | **v2.0 (Deferred — Later Release)** | Scaled exchange-rate support ready; single base currency in v1 |
| Cloud Sync, Online Store, WhatsApp/SMS, Payment Gateway, e-Invoice/e-Way Bill live APIs, Loyalty, Van Sale | **Out of Scope** | Explicit offline-first desktop replacement boundary |

