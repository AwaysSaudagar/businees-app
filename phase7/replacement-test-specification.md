# Phase 7 — Workstream 8: Independent Replacement Test Specification

**Purpose:** Convert all recovered accounting, inventory, tax, and reporting business rules into an executable, independent xUnit test specification for the .NET 10 replacement application (`LedgerDesk`).  
**Reference Preservation:** All **16 Phase 6 test cases (`TC-01..TC-16`)** and all **Phase 7 edge-case suites (`RND-*`, `INC-*`, `MRP-*`, `GST-*`, `BS-*`)** are preserved as reference evidence and explicitly mapped to automated replacement test IDs below.

---

## 1. Test Pyramid & Automation Strategy

| Test Tier | Assembly | Execution Target | Scope |
|---|---|---|---|
| **Tier 1: Pure Unit Tests** | `LedgerDesk.Calculations.Tests` | `< 1s` (in-memory, zero I/O) | Rounding (`MyDouble` rules vs. `.NET decimal`), GST inclusive/exclusive, MRP deemed tax, TDS/TCS, composite scheme, payment-status epsilon, FIFO valuation |
| **Tier 2: Integration & Ledger Tests** | `LedgerDesk.Integration.Tests` | `< 10s` (ephemeral SQLite WAL DBs) | Full `IUnitOfWork` persistence, migrations, voucher posting, settlement allocations, double-entry Balance Sheet equation, GSTR-1 JSON v3.2.2 validation, backup/restore |
| **Tier 3: ViewModel & Workflow Tests** | `LedgerDesk.Desktop.Tests` | `< 3s` (headless MVVM) | Reactive invoice grid recalculation, negative MRP-tax blocking, FY lock UI guards, validation error messaging |

---

## 2. Payment Status Enum Reconciliation (Observed vs. Replacement)

| Semantic State | Vyapar Legacy Enum (`txn_payment_status`, Phase 6 `TC-09`) | Replacement Enum (`PaymentStatus`) | Settlement Boundary Rule ($\varepsilon = 10^{-(d+1)}$) |
|---|---|---|---|
| No payment applied (`paid < ε`) | `1` (`UNPAID`) | `1` (`Unpaid`) | `balance_minor >= grand_total_minor - eps` |
| Fully settled (`balance < ε`) | `2` (`PAID`) | `2` (`Paid`) | `balance_minor <= eps` |
| Partially settled (`ε <= paid < total - ε`) | `3` (`PARTIAL`) | `3` (`Partial`) | Otherwise (`0 < paid < grand_total`) |

*(Aligning the numeric values `1 = Unpaid, 2 = Paid, 3 = Partial` eliminates translation errors when migrating or comparing test vectors.)*

---

## 3. Master Test Plan Across All 14 Functional Domains

### Domain 1 — Company Setup, Multi-Company & Migrations (`CMP`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-CMP-01` | Normal | Create new offline company | Name, State `29` (Karnataka), Regular GSTIN, FY `2025-26` | Isolated `company.db` created, `PRAGMA foreign_keys = 1`, `journal_mode = wal`, default COA (Assets/Liabilities/Equity/Income/Expense), GST slabs, 5 TDS + 5 TCS IT Act 2025 seeds, and FY `2025-26` seeded; registered in `registry.db` |
| `TST-CMP-02` | Normal | Multi-company isolation & switching | Create Company A & Company B; post sale in A; switch to B | Company B reports zero vouchers/parties/items; switching closes pool A cleanly |
| `TST-CMP-03` | Boundary | Backup & verified restore | Create `.abak` via Online Backup API -> mutate live DB -> restore `.abak` | SHA-256 verified, `PRAGMA integrity_check = ok`, pre-mutation state 100% restored |
| `TST-CMP-04` | Negative | Corrupt backup file rejected | Tamper 1 byte in `.abak` archive and attempt restore | Restore aborts before touching active DB; returns `ChecksumMismatch` |

### Domain 2 — Customers & Suppliers (`PTY`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-PTY-01` | Normal | Create Customer & Supplier with GSTIN | `Customer Alpha` (`29...`, Opening +₹5,000 Dr), `Supplier Beta` (`27...`, Opening -₹3,000 Cr) | Persisted; opening balanced JE posted (`Dr AR 5000 / Cr OBE 5000`, `Dr OBE 3000 / Cr AP 3000`) |
| `TST-PTY-02` | Boundary | Party acting as both Customer & Supplier | `party_role = Both`; post Sale ₹1,000 + Purchase ₹600 | Net Receivable = `+₹400.00` |
| `TST-PTY-03` | Negative | Invalid 15-char GSTIN rejected | GSTIN `"29INVALID"` for Registered party | Validation fails with `InvalidGstin` error; unregistered allows blank GSTIN |
| `TST-PTY-04` | Negative | Delete party with posted vouchers | Attempt delete on party referenced by `INV-001` | Blocked cleanly (suggest soft deactivate `is_active = 0`) |

### Domain 3 — Inventory & Units (`INV`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-INV-01` | Normal | Create Goods item with opening stock | HSN `8471`, Base `PCS`, Open Qty `10` @ ₹600 | `items.current_stock_qty_scaled = 100000`, 1 FIFO `stock_lots` layer (`qty=10, cost=600`), opening JE `Dr Inventory 6000 / Cr OBE 6000` |
| `TST-INV-02` | Normal | Secondary unit conversion | Base `BOX`, Secondary `PCS`, conversion `10`; sell `4 PCS` | Stock decrements by `0.4 BOX`; `scaleMrpForUnit` divides Box MRP by `10` |
| `TST-INV-03` | Normal | Service item (`item_type = Service`) | Bill `5` hours consulting @ ₹1,000 | Zero `stock_movements` created; GSTR-1 HSN emits `uqc = "NA"`, `qty = 0` |
| `TST-INV-04` | Negative | Zero/negative conversion rate or duplicate SKU | Conversion `0` or existing SKU | Rejected by validator and DB `CHECK`/`UNIQUE` constraints |

### Domain 4 — Purchase Invoices (`PUR`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-PUR-01` | Normal | Inter-State Purchase + Shipping AC1 + Round-Off (`TC-02`) | `20 × ₹110`, 5% disc, IGST 18%, AC1 ₹100 + 18% IGST, RO ON | Taxable ₹2,090, IGST ₹376.20, AC1 ₹118 (IGST ₹18), RO `-₹0.20`, Grand `₹2,584.00`; FIFO lot added (`qty=20, cost=₹104.50`); balanced JE posted |
| `TST-PUR-02` | Normal | Reverse Charge Purchase (`TC-06`) | Taxable ₹5,000, GST 18% (`₹900`), `is_reverse_charge = true` | Payable to Supplier = `₹5,000.00`; RCM Liability = `₹900.00`; Input ITC = `₹900.00` (if eligible) |
| `TST-PUR-03` | Normal | Ineligible ITC Sec 17(5) purchase | Taxable ₹10,000, GST 18% (`₹1,800`), `Ineligible17_5` | Cost capitalized/expensed at ₹11,800 (unit cost includes non-creditable tax); GSTR-2 Availed ITC = `0.00`; GSTR-3B Table 4(D)(1) = `₹1,800.00` |
| `TST-PUR-04` | Negative | Duplicate supplier bill in same FY warning/constraint | Duplicate `(fy, Purchase, voucher_number)` | Rejected cleanly without partial DB writes |

### Domain 5 — Sales Invoices (`SAL`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-SAL-01` | Normal | Intra-State Sale + Line Disc + CESS + RO (`TC-01`) | `15 × ₹150`, 10% disc, GST 18%, Add. CESS ₹2/u, RO ON | Taxable ₹2,025, CGST ₹182.25, SGST ₹182.25, CESS ₹30, RO `+₹0.50`, Grand `₹2,420.00`; FIFO consumes 15 units; balanced JE posted |
| `TST-SAL-02` | Normal | Tax-Inclusive back-calculation (`TC-03`) | `2 × ₹1,180` incl, 10% disc, GST 18% | Excl PPU `₹1,000.00`, Disc `₹200.00`, Taxable `₹1,800.00`, GST `₹324.00`, Total `₹2,124.00` |
| `TST-SAL-03` | Normal | Cancel posted Sales Invoice | Cancel `INV-001` with reason | Status = `Cancelled`; reversing JE & reversing stock movement created; preserved for GSTR-1 Table 13 `cancel` count |
| `TST-SAL-04` | Negative | Zero-line or negative-quantity invoice | 0 lines or `qty = -1` | Validation fails cleanly before DB transaction starts |

### Domain 6 — Sales Return & Purchase Return (`RET`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-RET-01` | Normal | Sales Return / Credit Note (`TC-08`) | `CN-001`: `3 × ₹150`, 10% disc, GST 18%, CESS ₹2/u, RO ON | Grand `₹484.00` (Tax ₹72.90, CESS ₹6.00, RO +₹0.10); stock `+3`; party receivable `-₹484.00`; GSTR-1 CDNR (`ntty: "C"`) |
| `TST-RET-02` | Normal | Purchase Return / Debit Note (`TC-08`) | `DN-001`: `2 × ₹110`, 5% disc, IGST 18%, RO ON | Grand `₹247.00` (IGST ₹37.62, RO +₹0.38); stock `-2`; party payable `-₹247.00`; GSTR-2 CDNR (`D`) |
| `TST-RET-03` | Negative | Return quantity exceeds original invoiced quantity | Return `20` units against 15-unit `INV-001` | Blocked by return-quantity guard |

### Domain 7 — Payment-In & Payment-Out (`PAY`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-PAY-01` | Normal | Partial & Full settlement transitions (`TC-09`) | `PUR-001` (₹2,584, paid ₹1,000 -> `Partial(3)`) + `PAY-001` ₹1,584 -> `Paid(2)`; `INV-001` (₹2,420, paid ₹1,000 -> `Partial(3)`) + `RCP-001` (₹1,000 cash + ₹20 discount) -> `Partial(3)` bal ₹400 | Exact `payment_allocations`, `balance_minor`, `payment_status`, and JE posting (`Dr Discount Allowed ₹20`) |
| `TST-PAY-02` | Boundary | Settlement within epsilon ($\varepsilon = 0.001$) | Invoice ₹100.000, paid ₹99.9995 (diff `0.0005 < 0.001`) | Status transitions to `Paid (2)` |
| `TST-PAY-03` | Normal | Cheque lifecycle (Open -> Cleared -> Bounced) | Receipt via Cheque ₹5,000 -> Clear -> Bounce | Open sits in Undeposited Cheques; Clear moves to Bank; Bounce reverses allocation & re-opens invoice |
| `TST-PAY-04` | Negative | Over-allocation to single invoice | Allocate ₹500 to invoice with ₹400 remaining balance | Rejected (`AllocationExceedsInvoiceBalance`) |

### Domain 8 — Party Outstanding Balances (`BAL`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-BAL-01` | Normal | Full party ledger reconciliation (`TC-10`) | Replay `INV-001`, `RCP-001`, `CN-001` on Alpha; `PUR-001`, `PAY-001`, `DN-001` on Beta | Alpha = `-₹84.00` (credit advance); Beta = `+₹247.00` (debit advance); matches Party Statement closing balance 100% |
| `TST-BAL-02` | Boundary | Unallocated advance payment | Receipt ₹10,000 with 0 allocations | Party balance `-₹10,000.00`; `payments.unallocated_minor = 100000000`; available for later allocation |

### Domain 9 — GST Calculations, Rounding & MRP Deemed Tax (`TAX`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-TAX-01` | Boundary | Rounding modes & increments (`RND-01..13`, `INC-01..16`) | Halfway (`+2.5`, `-2.5`, `-0.5`, `1.005`), `0`, `1e-12`, `999999999.995`, increments `1/5/10/50/100/1000`, `0/2/3/4` decimals | Exact `.NET decimal` `AwayFromZero` (`1.005 -> 1.01`, `-2.5 -> -3`), exact `Nearest`/`Floor`/`Ceiling` increments, exact $\varepsilon = 10^{-(d+1)}$ |
| `TST-TAX-02` | Normal | MRP Deemed Tax inclusive & exclusive (`MRP-01`, `MRP-02`, `MRP-03`) | MRP ₹118, GST 18%: Incl SP ₹100 (Qty 10); Excl SP ₹80 (Qty 5, Disc ₹40); Secondary Box MRP ₹1,180 conv 10 | Tax strictly fixed at ₹18/unit (`₹180`, `₹90`, `₹72`); selling discounts do NOT reduce deemed tax |
| `TST-TAX-03` | Negative | MRP Deemed Tax inclusive SP < deemed tax (`MRP-04`) | MRP ₹118, Incl SP ₹15, GST 18% | Rejected (`SellingPriceBelowDeemedTax`) |
| `TST-TAX-04` | Normal | Composition Scheme (`TC-07`) | Company `Composition`, Turnover ₹1,00,000 | Invoice GST = `₹0.00`; Composition liability `1% / 5% / 6%` |

### Domain 10 — TDS & TCS Withholding (`WHT`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-WHT-01` | Normal | TCS on post-GST invoice total (`TC-04`) | Taxable ₹10,000 + GST ₹1,800 = ₹11,800; TCS `0.1%` | TCS = `₹11.80`; Grand Receivable = `₹11,811.80`; JE credits `TCS Payable ₹11.80` |
| `TST-WHT-02` | Normal | TDS on pre-GST taxable base (`TC-05`) | Taxable ₹10,000 + GST ₹1,800 = ₹11,800; TDS `2%` (`SECTION_RC_1024`) | TDS = `₹200.00` (on ₹10,000, excluding GST!); Net Payable = `₹11,600.00`; JE credits `TDS Payable ₹200.00` |
| `TST-WHT-03` | Regression | IT Act 2025 default seed verification (`UQ-P6-06`) | Fresh company DB | Exact 5 TDS rows (`392`, `393(1)` 1%/1%/2%/2%/10%) & 5 TCS rows (`394(1)` 2%/2%/2%/1%/1%) present |

### Domain 11 — Stock Valuation (`STK`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-STK-01` | Normal | Stock quantity & FIFO valuation (`TC-11`, `TC-12`) | Open 10 @ ₹100 + Pur 20 @ ₹104.50 - Sale 15 + SR 3 - PR 2 - AdjReduce 1 | Final Qty = `15.0` units; FIFO closing value = `15 × ₹104.50 = ₹1,567.50` |
| `TST-STK-02` | Boundary | Multi-layer FIFO depletion across 3 purchase costs | Lots: 5 @ ₹100, 5 @ ₹120, 5 @ ₹150; Sell 12 units | COGS = `5×100 + 5×120 + 2×150 = ₹1,400.00`; Remaining = `3 × ₹150 = ₹450.00` |
| `TST-STK-03` | Negative | Stock adjustment reducing below zero (when negative stock disabled) | Current qty `5`, Reduce `8` | Blocked with `InsufficientStockException` |

### Domain 12 — Financial Reports (`FIN`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-FIN-01` | Normal | Balance Sheet exact accounting equation (`BS-01`) | Full trading + GST + Fixed Asset Depreciation cycle | `Assets == Liabilities + Equity == ₹1,48,000.00` (`Diff == 0.00m`, zero snap required) |
| `TST-FIN-02` | Regression | Eliminate IEEE-754 1-paisa drift (`BS-02`) | Large balances around `₹1,48,000.01` | Exact `decimal` arithmetic produces `0.01m` cleanly (no binary64 `0.01000000000931` bug) |
| `TST-FIN-03` | Negative | Reject unbalanced manual Journal Entry (`BS-03`) | Manual JE `Dr Cash 1000 / Cr Sales 900` | Rejected with `AccountingImbalanceException` before commit |
| `TST-FIN-04` | Normal | P&L, Cash Flow & Day Book (`TC-13`, `TC-15`) | Replay sandbox dataset | Exact Cash-in-Hand (`-₹1,084.00`), P&L Sales/Purchases/Returns/Discount/Indirect Expense buckets match |

### Domain 13 — GST Compliance Reports (`GSTR`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-GSTR-01` | Boundary | GSTR-1 B2CL/B2CS `2024-08-01` cutover (`GST-03..06`) | Unreg Inter-State ₹1,50,000 on `2024-07-31` vs `2024-08-01`; ₹1,00,000 vs ₹1,00,001 on `2024-08-01` | `2024-07-31` -> `B2CS`; `2024-08-01` ₹1,00,000 -> `B2CS`; `2024-08-01` ₹1,00,001 & ₹1,50,000 -> `B2CL` |
| `TST-GSTR-02` | Normal | GSTR-1 Portal JSON v3.2.2 serialization (`GST-01..09`) | Mix of B2B, B2CL, B2CS, CDNR, CDNUR, Nil/Exempt, Goods & Service HSN, Cancelled Sale | Valid JSON with `version: "GST3.2.2"`, `hsn.hsn_b2b` & `hsn.hsn_b2c` split, `doc_issue` net/cancel counts, exact 2-decimal formatting |
| `TST-GSTR-03` | Normal | GSTR-3B Tables 3.1, 3.2, 4, 5 (`TC-14`) | Replay sandbox sales/returns/purchases/RCM/ineligible ITC | Net Output GST `₹291.60` (CGST `145.80`, SGST `145.80`), CESS `24.00`, Input IGST `356.58`, Table 4(A)(3)/(5) & 4(D)(1) exact |
| `TST-GSTR-04` | Normal | GSTR-2 13-sheet Excel export | Registered & unregistered purchases + purchase returns + ineligible ITC | `ClosedXML` workbook validates all sheets; ineligible ITC shows `0.00` in Availed ITC columns |

### Domain 14 — Financial-Year Closing & Rollover (`FYR`)
| Test ID | Type | Scenario | Input / Action | Expected Assertion |
|---|---|---|---|---|
| `TST-FYR-01` | Normal | Cross-FY Retained Earnings rollover | Post ₹25,000 net profit in `FY 2024-25` and ₹10,000 in `FY 2025-26`; run BS for `FY 2025-26` | BS shows `Retained Earnings = ₹25,000.00`, `Current Period Net Profit = ₹10,000.00`; Assets == Liab + Equity |
| `TST-FYR-02` | Normal | FY prefix series rotation | Add `FY 2026-27` with prefix `INV/26-27/` starting at `1` | New sales invoices auto-number `INV/26-27/0001` without colliding with `FY 2025-26` |
| `TST-FYR-03` | Negative | Soft Period Lock enforcement | Lock `FY 2024-25`; attempt create/edit/cancel voucher dated `2025-03-15` | Blocked with `PeriodLockedException`; audit log records lock event |

---

## 4. Phase 6 (`TC-01..TC-16`) & Phase 7 Traceability Matrix

| Reference Evidence ID | Original Scope | Mapped Replacement Test ID(s) |
|---|---|---|
| `TC-01` | GST Exclusive Intra-State + Disc + CESS + RO | `TST-SAL-01` |
| `TC-02` | GST Exclusive Inter-State + AC1 + RO | `TST-PUR-01` |
| `TC-03` | GST Inclusive Back-Calculation | `TST-SAL-02` |
| `TC-04` | TCS (0.1%) on Post-GST Total | `TST-WHT-01` |
| `TC-05` | TDS (2%) on Pre-GST Base | `TST-WHT-02` |
| `TC-06` | Reverse Charge Purchase (RCM) | `TST-PUR-02` |
| `TC-07` | Composite Scheme (1%/5%/6%) | `TST-TAX-04` |
| `TC-08` | Sales Return (`CN-001`) & Purchase Return (`DN-001`) | `TST-RET-01`, `TST-RET-02` |
| `TC-09` | Payment Status Transitions (`1/2/3`) | `TST-PAY-01`, `TST-PAY-02` |
| `TC-10` | Party Balance Reconciliation | `TST-BAL-01` |
| `TC-11` | Stock Quantity Reconciliation | `TST-STK-01` |
| `TC-12` | FIFO Inventory Valuation | `TST-STK-01`, `TST-STK-02` |
| `TC-13` | Cash-in-Hand Aggregation | `TST-FIN-04` |
| `TC-14` | GSTR-3B Unified Tax Unpivot | `TST-GSTR-03` |
| `TC-15` | P&L Transaction & Expense Categorization | `TST-FIN-04` |
| `TC-16` | Schema Constraint Enforcement (`NOT NULL`/FKs) | `TST-CMP-01`, `TST-INV-04`, `TST-FIN-03` |
| `RND-01..13`, `INC-01..16` | Phase 7 Workstream 1 Rounding & Epsilon | `TST-TAX-01`, `TST-PAY-02` |
| `MRP-01..05` | Phase 7 Workstream 2 MRP Deemed Tax | `TST-TAX-02`, `TST-TAX-03` |
| `GST-01..09` | Phase 7 Workstream 3 GSTR-1/2/3B Post-Processing | `TST-GSTR-01`, `TST-GSTR-02`, `TST-GSTR-04` |
| `BS-01..03` | Phase 7 Workstream 4 Balance Sheet Equation | `TST-FIN-01`, `TST-FIN-02`, `TST-FIN-03` |

