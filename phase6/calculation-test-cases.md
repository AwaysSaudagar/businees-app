# Phase 6 — Workstream 5: Calculation & Sandbox Verification Test Cases

All test cases below were executed automatically via `verify_phase6_sandbox.py` against `C:\REA-Workspace\Vyapar\phase6\sandbox-static-test.db` (SQLite 3 with `PRAGMA foreign_keys = ON`, `PRAGMA user_version = 111`, 84 tables + 1 view).

---

## 1. Tax & Invoice Calculation Test Matrix

| TC ID | Scenario | Inputs | Expected Formula Result | Sandbox / Python Result | Status |
|---|---|---|---|---|---|
| `TC-01` | **GST Exclusive — Intra-State (CGST + SGST) + Line Discount + Add. CESS + Round-Off** (`INV-001`) | Price `₹150` excl, Qty `15`, Disc `10%`, `GST@18%` (KA→KA), CESS `₹2/u`, Round-off ON | Gross `2250.00`, Disc `225.00`, Taxable `2025.00`, Tax `364.50` (`CGST 182.25 + SGST 182.25`), CESS `30.00`, Raw `2419.50`, RO `+0.50`, Grand `₹2,420.00` | Gross `2250.00`, Disc `225.00`, Tax `364.50` (`182.25 + 182.25`), CESS `30.00`, RO `+0.50`, Grand `₹2,420.00` | **PASS** |
| `TC-02` | **GST Exclusive — Inter-State (IGST) + Additional Charge with GST + Round-Off** (`PUR-001`) | Price `₹110` excl, Qty `20`, Disc `5%`, `IGST@18%` (MH→KA), AC1 Shipping `₹100 + 18% IGST = ₹118`, Round-off ON | Line: Gross `2200`, Disc `110`, Taxable `2090`, IGST `376.20`, LineTot `2466.20`; +AC1 `118.00` = `2584.20`; RO `-0.20`; Grand `₹2,584.00` | LineTot `2466.20`, AC1 `118.00` (tax `18.00`), RO `-0.20`, Grand `₹2,584.00` | **PASS** |
| `TC-03` | **GST Inclusive Back-Calculation** | Price `₹1,180` incl, Qty `2`, Disc `10%`, `GST@18%` | `exclPPU = 100×1180/118 = 1000.00`; Gross `2000.00`, Disc `200.00`, Taxable `1800.00`, GST `324.00`, Total `₹2,124.00` | `exclPPU=1000.0`, `disc=200.0`, `tax=324.0`, `total=2124.0` | **PASS** |
| `TC-04` | **TCS (0.1%) on Post-GST Total** | Taxable `₹10,000`, GST@18% `₹1,800`, Post-GST `₹11,800`, TCS `0.1%` | `TCS = 11800 × 0.1% = ₹11.80`; Grand Total `₹11,811.80` | `tcs=11.80`, `total_with_tcs=11811.80` | **PASS** |
| `TC-05` | **TDS (2%, Sec 194C(b)) on Pre-GST Base** | Taxable `₹10,000`, GST@18% `₹1,800`, Post-GST `₹11,800`, TDS `2%` | `TDS = 10000 × 2% = ₹200.00` (excludes GST!); Grand Payable `11800 - 200 = ₹11,600.00` | `tds=200.00`, `total_with_tds=11600.00` | **PASS** |
| `TC-06` | **Reverse Charge Purchase (RCM)** | Taxable `₹5,000`, GST@18% `₹900`, `txn_reverse_charge = 1` | Line Sum `5900.00`, `reverseChargeAmount = 900.00`, Payable to Supplier `5900 - 900 = ₹5,000.00` | `payable_to_supplier=5000.00`, `rcm_tax=900.00` | **PASS** |
| `TC-07` | **Composite Scheme (Trader 1%, Restaurant 5%, Service 6%)** | Turnover `₹100,000` | Invoice GST charged = `₹0.00`; GSTR-4 Composition Tax = `₹1,000` (1%) / `₹5,000` (5%) / `₹6,000` (6%) | `invoice_gst=0.0`, GSTR-4 tax `1000 / 5000 / 6000` | **PASS** |
| `TC-08` | **Sales Return (`CN-001`) & Purchase Return (`DN-001`)** | `CN-001`: 3×₹150, 10% disc, GST@18%, CESS ₹2/u; `DN-001`: 2×₹110, 5% disc, IGST@18% | `CN-001`: `483.90 + 0.10 RO = ₹484.00` (tax `72.90`, cess `6.00`); `DN-001`: `246.62 + 0.38 RO = ₹247.00` (tax `37.62`) | `CN-001 = 484.00`, `DN-001 = 247.00` | **PASS** |

---

## 2. Ledger, Settlement, Inventory & Report SQL Verification Matrix

| TC ID | Verification Check | Recovered Static SQL / Rule | Expected Value | Sandbox SQLite Output | Status |
|---|---|---|---|---|---|
| `TC-09` | **Payment Status Transitions (`UNPAID -> PARTIAL -> PAID`)** | `setPaymentStatusBasedOnAmount(curBal, total)` | `PUR-001`: `PARTIAL (3)` (`1584`) → after `PAY-001` (`1584`) → `PAID (2)` (`0.00`); `INV-001`: `PARTIAL (3)` (`1420`) → after `RCP-001` (`1000+20`) → `PARTIAL (3)` (`400.00`) | Exact match on `txn_current_balance` and `txn_payment_status` | **PASS** |
| `TC-10` | **Party Balance Reconciliation (`kb_names.amount` vs. `getExpectedNameBalance`)** | Sum over `kb_transactions` grouped by `(txn_name_id, txn_type)` | Customer Alpha: `+1420 - 1020 - 484 = -84.00`; Supplier Beta: `-1584 + 1584 + 247 = +247.00` | SQL calc `{6: -84.0, 7: 247.0}` == `kb_names.amount` `{6: -84.0, 7: 247.0}` | **PASS** |
| `TC-11` | **Stock Quantity Reconciliation (`kb_items.item_stock_quantity` vs. `getSelectQueryForItemExpectedData`)** | `10 (Open) + 20 (Pur) - 15 (Sale) + 3 (SR) - 2 (PR) - 1 (AdjReduce)` | `15.0` units | SQL `[(1, 15.0)]` == `kb_items` `[(1, 15.0)]` | **PASS** |
| `TC-12` | **FIFO Inventory Valuation (`getPurchaseLineItemList` + `getItemStockValue`)** | Remaining 15 units valued from newest purchase layer (`PUR-001`: ITC-eligible net `2090 / 20 = ₹104.50/unit`) | `15 × ₹104.50 = ₹1,567.50` | SQL FIFO = `₹1,567.50` == `kb_items.item_stock_value` | **PASS** |
| `TC-13` | **Cash-in-Hand Aggregation (`getCashInHandAmount`)** | `txn_payment_mapping` joined to `kb_paymentTypes ('CASH')`: `+1000 (Sale) +1000 (CashIn) -1000 (Pur) -1584 (CashOut) -500 (Rent)` | `-₹1,084.00` (no opening cash seeded) | SQL `-1084.00` | **PASS** |
| `TC-14` | **GSTR-3B Unified Tax Unpivot (`getTransactionsTaxDetailsQuery`)** | Line taxes + AC1 tax (`CROSS JOIN slot 0..3`) | Net Output GST `364.50 - 72.90 = ₹291.60` (`CGST 145.80 + SGST 145.80`); Net Output CESS `30 - 6 = ₹24.00`; Net Input IGST `376.20 + 18.00 - 37.62 = ₹356.58` | Output GST `291.60`, CGST `145.80`, SGST `145.80`, CESS `24.00`, Input IGST `356.58` | **PASS** |
| `TC-15` | **P&L Transaction & Expense Categorization (`getProfitAndLossReportDataForTransactions`)** | Group by `txn_type` + `LEFT JOIN kb_names` on `name_expense_type` | Sale `2420`, SaleRet `484`, Pur `2584`, PurRet `247`, PayInDisc `20`, Indirect Expense (`type=2`) `500` | Exact match on all 6 `txn_type` buckets and expense bucket `('2', 500.0)` | **PASS** |
| `TC-16` | **Schema Constraint Enforcement (`audit_trails.device_id NOT NULL`)** | Insert into `audit_trails` without `device_id` fails; with `device_id` passes | `IntegrityError` without `device_id`; succeeds with `device_id` | Confirmed during sandbox run | **PASS** |

---

## 3. Mismatches & Deviations Recorded

- **Static-to-Sandbox Mismatches:** **0 mismatches** across all 16 test cases (`TC-01` through `TC-16`).
- **Live GUI vs. Static Sandbox Delta:** Not yet measured because no live Vyapar GUI company `.vyp` exists on disk (tracked as `UQ-P6-01` in `phase6-unresolved-questions.md`).

