# Phase 7 — Unresolved Questions, Risk Register & Implementation Roadmap

**Phase Status:** COMPLETE (6 of 7 Phase 6 unresolved questions statically closed; 1 live-GUI limitation explicitly retained)

---

## 1. Phase 6 Unresolved Questions Closure Ledger

| ID | Description | Phase 7 Status | Resolution Evidence |
|---|---|---|---|
| `UQ-P6-01` | Live Vyapar GUI-created `.vyp` database comparison vs. static `sandbox-static-test.db` | **OPEN (Retained — Non-Blocking)** | `%APPDATA%\Vyaparapp\BusinessNames\company_list.json` is empty `[]`; no live `.vyp` exists on host. Guided user capture & 8-point diff checklist documented in `live-database-comparison.md`. |
| `UQ-P6-02` | `MyDouble` rounding modes, `safeCeil`, `AMOUNT_DB_DECIMALS`, `getPaymentStatusEpsilon` | **CLOSED** | 100% recovered from `utilities-...8eec98.bundle.js` (`Mod 0x8d713`, `Mod 0xaff43`) + `constantsAccounting.js` (`Mod 0x4b852`). Documented in `rounding-and-precision-analysis.md`. |
| `UQ-P6-03` | MRP-based deemed tax (`calculateLineItem`, `LineItemTaxCalculationTypeEnum`, `isTaxCalculationTypeDeemedTax`) | **CLOSED** | 100% recovered from `vyapar-shared-core` (`Mod 0xe851f`, `0x83aae`, `0x5a062`, `0x9e93b`, `0xcbaf9`, `0xdcb67`, `0x7371e`). Documented in `mrp-deemed-tax-analysis.md`. |
| `UQ-P6-04` | GSTR-1/2/3B post-processing, B2CL thresholds, HSN split, and GSTN JSON export schema | **CLOSED** | 100% recovered from `GSTR1ReportHelper`, `GSTR1ReportController`, `GSTR2ReportController`, `GSTR3ReportHelper`, `GSTR3ReportController` (including `2024-08-01` ₹1L B2CL cutoff and JSON `version: "GST3.2.2"`). Documented in `gst-report-post-processing.md`. |
| `UQ-P6-05` | Balance Sheet assembly (New COA engine + Legacy engine), depreciation, JEs, opening balance equity, rounding snaps | **CLOSED** | 100% recovered from `BalanceSheetNew_tsx`, `OldBalanceSheetController_js`, `COAccountManager` (`Mod 0xf221d`), `Mod 0x815c6`, `Mod 0xf2fe4`, `Mod 0xacdb7`. Documented in `balance-sheet-reconciliation.md`. |
| `UQ-P6-06` | Exact 5 default TDS seed rows and 5 default TCS seed rows | **CLOSED** | 100% recovered from `vyapar-shared-core` (`_0x5bc95b`, `_0x34dcf9`, Income-tax Act 2025 sections `392`, `393(1)`, `394(1)`). Documented in `tds-tcs-seed-analysis.md`. |
| `UQ-P6-07` | CloseBook workflow, `kb_closed_link_txn_table`, opening balance links, FY rollover & scope classification | **CLOSED** | 100% recovered from `features_closebook_index_ts.bundle.js`, `CloseBookConstants`, and `dbManager_main.js`; classified as **Required for later release (v2.0)** while v1 delivers FY filtering, FY prefixes, and soft period locking. Documented in `closebook-financial-year-analysis.md`. |

---

## 2. Residual Open Questions & Pre-Implementation Decisions

| ID | Category | Question / Decision Needed Before Implementation | Default Recommendation |
|---|---|---|---|
| `UQ-P7-01` | Verification (inherited `UQ-P6-01`) | Do you want to create an offline test company in Vyapar GUI to run the 8-point live `.vyp` diff before starting Phase 8? | **Optional / Non-blocking.** Independent schema does not depend on `.vyp` internals. |
| `UQ-P7-02` | Minor Static Detail | In `tds-tcs-seed-analysis.md`, TCS seed #5 (`SECTION_RC_1083`, `Sportswear & equipment sale`) statutory section token `_0x271405(0x45b)` was verified under `394(1)` and inferred to match `SECTION_RC_1082` (`394(1)[Sl.6.D(b)]`). | Confirm against latest CBDT notification when seeding `withholding_tax_rates` (table is data-driven and user-editable). |
| `UQ-P7-03` | Product Decision (UI Framework) | Confirm **WPF (.NET 10 + CommunityToolkit.Mvvm)** (recommended, scored 4.70/5) vs. **WinForms (.NET 10 + MVP)** (scored 3.75/5, matches existing `WinFormsApp1` repo name). | **WPF + MVVM** for complex invoice grids, hierarchical Balance Sheet tree, and Per-Monitor High-DPI support. |
| `UQ-P7-04` | Product Decision (Data Migration) | Does v1.0 need a one-way **Import from Excel/CSV** (Parties, Items, Opening Balances), or only fresh company creation? | Include CSV/Excel master import in Phase 8 Milestone 4 (clean, format-agnostic, zero proprietary coupling). |
| `UQ-P7-05` | Product Decision (Stock Valuation) | Should v1.0 support **FIFO only** (matching Vyapar's default) or both **FIFO and Weighted Average**? | Implement **FIFO** in v1.0 with `IStockValuationStrategy` interface so Weighted Average is a clean drop-in later. |

---

## 3. Recommended Implementation Sequence (Next Phase — Phase 8+)

Execute strictly **bottom-up** so every business rule is verified by automated tests before building UI screens:

1. **Milestone 1 — Solution Scaffold, Domain & Pure Calculation Engine (Week 1):**
   - Create `.NET 10` solution (`LedgerDesk.sln`) with the 7 clean projects + 3 test projects.
   - Implement `LedgerDesk.Domain` value objects (`Money` scaled $10^4$, `Quantity`, `TaxRate`, `PaymentStatus`, COA enums).
   - Implement `LedgerDesk.Calculations` + pass 100% of `TST-TAX-*`, `TST-WHT-*`, `RND-*`, `INC-*`, `MRP-*`, and `TC-01..TC-08` unit tests.
2. **Milestone 2 — SQLite Persistence, Migrations & Data Access (Week 2):**
   - Implement `0001_initial_schema.sql` (26 tables + indexes + `registry.db`), WAL/FK connection factory, `IUnitOfWork` (`BEGIN IMMEDIATE`), Online Backup/Restore (`.abak`), and Dapper repositories.
   - Pass `TST-CMP-*` and `TC-16` integration tests.
3. **Milestone 3 — Core Application Services & Double-Entry Posting (Weeks 3–4):**
   - Implement Company/FY, Party, Item/FIFO Stock, Sales/Purchase/Return/Expense Voucher, Payment-In/Out Allocation, and Atomic Double-Entry Journal Services.
   - Pass `TST-PTY-*`, `TST-INV-*`, `TST-PUR-*`, `TST-SAL-*`, `TST-RET-*`, `TST-PAY-*`, `TST-BAL-*`, `TST-STK-*`, `TST-FYR-*`, and `TC-09..TC-13`.
4. **Milestone 4 — Financial & GST Reporting Engine + Exports (Week 5):**
   - Implement Party Statement, Day Book, Trial Balance, P&L, Balance Sheet (verifying exact `Assets == Liabilities + Equity`), Cash Flow, Stock Summary, GSTR-1 (+ GSTN JSON v3.2.2), GSTR-2 Excel, GSTR-3B, and QuestPDF A4 Invoice + ESC/POS Thermal templates.
   - Pass `TST-FIN-*`, `TST-GSTR-*`, `TC-14`, `TC-15`, `GST-01..09`, and `BS-01..03`.
5. **Milestone 5 — WPF Desktop Presentation Shell & Voucher Workflows (Weeks 6–8):**
   - Build WPF MVVM shell (Company Selector, Dashboard, Party/Item Masters, Keyboard-First Sales/Purchase Invoice Editor, Payments, Reports Viewer, Backup/Settings).
   - Run ViewModel test suite (`LedgerDesk.Desktop.Tests`) and end-to-end UAT acceptance testing.

