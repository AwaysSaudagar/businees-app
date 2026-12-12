# LedgerDesk — Phase 7.5 Master Specification & Correction Ledger

**Status:** DESIGN CORRECTIONS DOCUMENTED — REVIEW AND SIGN-OFF REQUIRED BEFORE PHASE 8  
**Target Platform:** Windows Desktop (.NET 10, `net10.0-windows`, WPF + MVVM, SQLite)  
**Authoritative Scope:** Supersedes conflicting conventions in Phase 7 deliverables (`C:\REA-Workspace\Vyapar\phase7\`), which remain preserved untouched as historical reverse-engineering deliverables.

---

## 1. Phase 7.5 Artifact Index (Gate Coverage Map)

| Artifact | Path | Readiness Gate(s) Covered |
|---|---|---|
| Master Specification & Delta Ledger | `phase7.5\phase7.5-master-specification.md` | `G1` (Architecture ADR & Dependency Inversion) |
| Numeric, Scaling & Rounding Spec | `phase7.5\numeric-and-rounding-spec.md` | `G2` (Numeric Model, Overflow, Rounding, Settlement Ticks) |
| Revised Executable SQLite Schema | `phase7.5\revised-sqlite-schema.sql` | `G3` (30 SQLite Tables, 10 Triggers, 19 Indexes — Mechanically Validated) |
| Accounting, FIFO & Tax Rules Spec | `phase7.5\accounting-and-fifo-posting-spec.md` | `G4` (Accounting), `G5` (FIFO Layers & Returns), `G6` (Tax/Statutory Ownership) |
| Authoritative Test Fixtures & Matrix | `phase7.5\authoritative-test-fixtures.md` | `G7` (Corrected Deterministic Fixtures + 24 Mandatory Tests) |
| v1 Scope, Milestones & Readiness Gates | `phase7.5\v1-scope-and-readiness-gates.md` | `G8` (v1/Deferred Boundary), `G9` (Delivery Safeguards & Gate Sign-Off) |

---

## 2. Phase 7 -> Phase 7.5 Correction Delta Ledger

Every inconsistency identified between Phase 7a/7b/7c/Workstream 8 and production accounting standards has been resolved explicitly:

| # | Area | Phase 7 Draft Issue | Phase 7.5 Authoritative Correction | Gate |
|---|---|---|---|---|
| 1 | **UI Framework** | WinForms vs. WPF left as an open product-owner choice (`UQ-P7-03`) | **WPF + MVVM (`CommunityToolkit.Mvvm`) is FINAL.** Existing `WinFormsApp1` remains separate and will NOT be converted into production. | `G1` |
| 2 | **Dependency Direction** | Phase 7c allowed `Application` to reference `DataAccess` and `Persistence` directly | Strict dependency inversion: `LedgerDesk.Application` depends ONLY on `Domain`, `Calculations`, and inward-owned **abstractions** (repository/UoW interfaces). Implementations live in `Persistence` / `DataAccess` and are wired in the composition root (`Desktop`). | `G1` |
| 3 | **Column Naming (`_minor`, `_bps`)** | Used `*_minor` for $10^4$-scaled currency and `*_bps` for $10^4$-scaled percentages | Superseded by explicit names: `*_money_scaled` (`MONEY_SCALE = 10,000`), `*_quantity_scaled` (`QUANTITY_SCALE = 10,000`), and `*_percentage_scaled` (`RATE_SCALE = 10,000`, dividing by `1,000,000`). Basis points (`*_rate_bps`) reserved strictly for genuine 1/100th-percent (`18% = 1,800`). | `G2` |
| 4 | **Settlement Tolerance** | Suggested floating/decimal epsilon smaller than or decoupled from storage ticks | Settlement tolerance defined explicitly in integer storage ticks (1 tick = ₹0.0001). Explicitly covers all 7 settlement states (unsettled, partial, full, overpayment/advance, credit balance, zero-value invoice, reversal/cancellation). Overpayments NEVER disappear silently. | `G2` |
| 5 | **Rounding Policy** | Single default `MidpointRounding.AwayFromZero` across all stages | Separated into **8 explicit rounding contexts** (line discount, line GST, voucher tax aggregation, additional charges, multi-item allocation, final invoice rounding, ledger posting, report display); policy snapshot persisted on each voucher (`rounding_policy_json`). | `G2` |
| 6 | **Effective-Dated Tax & WHT Rates** | `tax_rates` had no effective dates; `withholding_tax_rates` had `UNIQUE(tax_kind, section_code)` | Both `tax_rates` and `withholding_tax_rates` are **effective-dated** (`effective_from`, `effective_to`), versioned, and never overwrite historical rates. `withholding_tax_rates` includes Act, statutory section, single/aggregate thresholds, calculation base, eligibility JSON, source reference, and rule version. | `G3`, `G6` |
| 7 | **Historical Voucher Snapshots** | Line items lacked explicit tax-rate/party snapshots & `voucher_tax_breakups` lacked uniqueness | `vouchers` and `voucher_lines` persist full party, description, HSN/SAC, unit, price, and applied tax-rate snapshots. `voucher_tax_breakups` enforces a 6-column `UNIQUE` grouping key. | `G3` |
| 8 | **FIFO Return Cost Restoration** | `stock_lots` alone could not trace which layers an outbound sale consumed | Added **`stock_lot_allocations`** table recording exact layer-by-layer consumption and restoration (`Consumption`, `SalesReturnRestore`, `PurchaseReturnReverse`, `AdjustmentReduce`, `ReversalRestore`). | `G3`, `G5` |
| 9 | **Contra Transfers & Stock Adjustments** | Single-account `payments` row could not accurately model two-account contra transfer; stock adjustments lacked document header/lines | Added dedicated **`bank_transfers`** (`from_account_id <> to_account_id`), **`stock_adjustments` + `stock_adjustment_lines`**, and conditional **`payment_events`**. Excluded unapproved tables (`voucher_attachments`, `fixed_asset_events`) from v1 DDL. | `G3`, `G8` |
| 10 | **GL Immutability & Duplicate Posting** | Enforced only in application code | Enforced in **both** application posting service AND SQLite triggers (`trg_journal_entries_post_balance_check`, `trg_journal_entries_immutable_update`, `trg_journal_entries_no_delete`, `trg_journal_lines_no_mutate_posted_*`, `trg_journal_entries_locked_fy_insert`, plus `UNIQUE(posting_key)`). | `G3`, `G4` |
| 11 | **SQLite Durability** | Defaulted to `PRAGMA synchronous = NORMAL` without risk analysis | Explicitly documented durability trade-off; **`PRAGMA synchronous = FULL`** selected as financial-data default with WAL mode + verified `PRAGMA foreign_keys = ON` on every connection. | `G3` |
| 12 | **Accounting Fixture Corrections** | `TST-PUR-01` ignored freight capitalization (`₹104.50` vs `₹109.50`); `TST-BAL-01` mixed immediate cash and standalone receipt datasets; `TST-STK-01` omitted explicit return-layer rules | All 7 fixtures corrected and mechanically verified in Python (`TST-PUR-01` capitalized `₹109.50` + separate expensed `TST-PUR-01B` `₹104.50`; `TST-BAL-01` Alpha `₹916 Dr` & Beta `₹753 Cr`; `TST-STK-01` full layer trace = `15 @ ₹104.50 = ₹1,567.50`). | `G7` |

---

## 3. Architecture Decision Record (`G1`)

### 3.1 Final Technology Stack
- **Runtime / TFM:** `.NET 10` (`net10.0-windows`)
- **Presentation:** `WPF` + `MVVM` (`CommunityToolkit.Mvvm`)
- **Database & Access:** `SQLite` via `Microsoft.Data.Sqlite` + `Dapper`
- **Reporting & Exports:** `QuestPDF` (PDF/print), `ClosedXML` (Excel), `System.Text.Json` (GST JSON)
- **Logging:** `Serilog` (rolling local files, no PII/secrets)
- **Testing:** `xUnit` + `NSubstitute` (or `Moq`)
- **Deployment:** Offline-first standalone Windows desktop application (multi-company local storage)

### 3.2 Approved Solution Layout (`LedgerDesk.sln`)

```text
LedgerDesk/
├── src/
│   ├── LedgerDesk.Domain/          # Entities, Value Objects, Enums, Invariants, Core Interfaces (0 project refs)
│   ├── LedgerDesk.Calculations/    # Pure stateless decimal math (refs: Domain)
│   ├── LedgerDesk.Persistence/     # SQLite connection factory, WAL, Migrations, UoW, Backup (refs: Domain)
│   ├── LedgerDesk.DataAccess/      # Dapper repositories & query objects (refs: Domain, Persistence)
│   ├── LedgerDesk.Application/     # Use-case services, Posting orchestrators, Abstractions (refs: Domain, Calculations)
│   ├── LedgerDesk.Reporting/       # Report builders, QuestPDF, ClosedXML, GST serializers (refs: Domain, Calculations, DataAccess)
│   └── LedgerDesk.Desktop/         # WPF Views, ViewModels, DI Composition Root (refs: Application, Reporting, Persistence*, DataAccess*)
├── tests/
│   ├── LedgerDesk.Calculations.Tests/
│   ├── LedgerDesk.Integration.Tests/
│   └── LedgerDesk.Desktop.Tests/
├── docs/
│   ├── architecture/
│   ├── database/
│   ├── accounting/
│   ├── testing/
│   └── decisions/
├── scripts/
└── README.md
```
*\*Note on Composition Root: Only `LedgerDesk.Desktop` (specifically its startup DI registrar) registers `Persistence` and `DataAccess` concrete implementations against `Domain`/`Application` interfaces. ViewModels and Views depend strictly on `Application` and `Reporting` interfaces.*

### 3.3 Dependency Inversion Enforcement Rules
1. `LedgerDesk.Domain` has **zero** dependencies on WPF, SQLite, Dapper, QuestPDF, ClosedXML, or Serilog.
2. `LedgerDesk.Calculations` never touches SQLite, files, system clock (accepts dates as parameters), or UI.
3. `LedgerDesk.Application` owns use-case & repository/UoW abstractions (or consumes `Domain` abstractions) and never imports `Microsoft.Data.Sqlite` or `Dapper`.
4. `LedgerDesk.Reporting` separates data retrieval, calculation delegation (`LedgerDesk.Calculations`), presentation mapping, and file serialization — a PDF/Excel layout change can never alter accounting totals.
5. `LedgerDesk.Desktop` ViewModels never construct SQL, never call `SqliteConnection`, and never compute GST/FIFO math inline.
