# LedgerDesk — Phase 7.5 Authoritative Test Fixtures & Verification Matrix (Gate `G7`)

**Status:** Mechanically verified in Python (`MONEY_SCALE = 10,000`, `QUANTITY_SCALE = 10,000`, `RATE_SCALE = 10,000`) — supersedes any inconsistent fixture numbers from Phase 7.  
**Policy:** Every fixture below is an authoritative regression baseline. Any future change to an expected value requires a written change record explaining the accounting or statutory basis.

---

## 1. Test Fixture Completeness Policy

Every financial integration test in `LedgerDesk.Integration.Tests` MUST explicitly declare:
1. Complete initial database state (Company profile, FY, COA, tax rates, parties, items).
2. All opening balances and opening stock layers.
3. All source vouchers (lines, charges, tax breakups, rounding policy).
4. All payment allocations, discounts, write-offs, and unallocated advances.
5. All inventory movements (`stock_movements`, `stock_lots`, `stock_lot_allocations`).
6. Exact expected double-entry `journal_entries` + `journal_lines` ($\sum \text{Dr} \equiv \sum \text{Cr}$).
7. Exact expected party balances, stock layers, Trial Balance, P&L, and Balance Sheet totals.

Tests MUST NEVER depend on unspecified hidden transactions or unexplained adjustment entries.

---

## 2. Corrected Deterministic Calculation & Accounting Fixtures

### 2.1 `TST-PUR-01` — Inter-State Purchase with Capitalized Freight (Authoritative)
- **Inputs:** Qty `20`, Unit Price `₹110.00` Excl, Discount `5%`, Goods IGST `18%` (recoverable), Freight `₹100.00` + `18%` IGST (recoverable), Freight `cost_treatment = 'CapitalizeToInventory'`, Final Round-Off `-₹0.20`.
- **Expected Calculations:**
  | Component | Decimal Value | `*_money_scaled` (`×10,000`) |
  |---|---|---|
  | Gross goods (`20 × 110`) | `₹2,200.00` | `22,000,000` |
  | Line discount (`5%`) | `₹110.00` | `1,100,000` |
  | Goods taxable value | `₹2,090.00` | `20,900,000` |
  | Goods IGST (`18%`) | `₹376.20` | `3,762,000` |
  | Freight taxable value | `₹100.00` | `1,000,000` |
  | Freight IGST (`18%`) | `₹18.00` | `180,000` |
  | Total before round-off | `₹2,584.20` | `25,842,000` |
  | Round-off | `-₹0.20` | `-2,000` |
  | **Invoice Grand Total** | **`₹2,584.00`** | **`25,840,000`** |
  | **Capitalized Inventory Cost** (`2,090 + 100`) | **`₹2,190.00`** | **`21,900,000`** |
  | **FIFO Lot Landed Unit Cost** (`2,190 / 20`) | **`₹109.50`** | **`1,095,000`** |
- **Expected Balanced Journal Entry (`Dr = Cr = ₹2,584.20`):**
  - `Dr Inventory Asset`: `₹2,190.00`
  - `Dr Input IGST`: `₹394.20` (`376.20 + 18.00`)
  - `Cr Accounts Payable (Beta)`: `₹2,584.00`
  - `Cr Round-Off (Income)`: `₹0.20`

### 2.2 `TST-PUR-01B` — Inter-State Purchase with Expensed Freight (Separate Fixture)
- Identical inputs to `TST-PUR-01`, except Freight `cost_treatment = 'Expense'`.
- **Expected Differences:**
  - **Inventory Cost:** `₹2,090.00` -> **FIFO Lot Unit Cost = `₹104.50`** (`1,045,000`).
  - **Journal Entry (`Dr = Cr = ₹2,584.20`):** `Dr Inventory ₹2,090.00`, `Dr Freight-In Expense ₹100.00`, `Dr Input IGST ₹394.20`, `Cr AP ₹2,584.00`, `Cr Round-Off ₹0.20`.

### 2.3 `TST-SAL-01` — Intra-State Sale with Discount, Cess & Round-Off
- **Inputs:** Qty `15`, Unit Price `₹150.00` Excl, Discount `10%`, Intra-State GST `18%` (`9% CGST + 9% SGST`), Additional Cess `₹2.00/unit`, Final Round-Off `+₹0.50`.
- **Expected Values:** Gross `₹2,250.00`, Discount `₹225.00`, Taxable `₹2,025.00`, CGST `₹182.25`, SGST `₹182.25`, Cess `₹30.00`, Pre-RO `₹2,419.50`, Round-Off `+₹0.50`, **Grand Total = `₹2,420.00`** (`24,200,000`).
- **Expected Revenue/Tax Journal (`Dr = Cr = ₹2,420.00`):** `Dr AR (Alpha) ₹2,420.00` / `Cr Sales ₹2,025.00`, `Cr Output CGST ₹182.25`, `Cr Output SGST ₹182.25`, `Cr Output Cess ₹30.00`, `Cr Round-Off ₹0.50` (+ FIFO COGS entry `Dr COGS / Cr Inventory`).

### 2.4 `TST-SAL-02` — Tax-Inclusive Sale Back-Calculation
- **Inputs:** Qty `2`, Tax-Inclusive Unit Price `₹1,180.00`, GST `18%`, Discount `10%` of exclusive taxable base.
- **Expected Values:** Gross Inclusive `₹2,360.00`, Exclusive Base before discount `₹2,000.00`, Discount `₹200.00`, Net Taxable `₹1,800.00`, GST `₹324.00`, **Final Invoice = `₹2,124.00`** (`21,240,000`).

### 2.5 `TST-RET-01` — Intra-State Sales Return (Credit Note)
- **Inputs:** Qty `3`, Unit Price `₹150.00`, Discount `10%` (`₹45.00`), Taxable `₹405.00`, GST `18%` (`₹72.90` = `36.45 CGST + 36.45 SGST`), Cess `₹2/unit` (`₹6.00`), Pre-RO `₹483.90`, Round-Off `+₹0.10`.
- **Expected Final Credit Note:** **`₹484.00`** (`4,840,000`).

### 2.6 `TST-RET-02` — Inter-State Purchase Return (Debit Note)
- **Inputs:** Qty `2`, Unit Price `₹110.00`, Discount `5%` (`₹11.00`), Taxable `₹209.00`, IGST `18%` (`₹37.62`), Pre-RO `₹246.62`, Round-Off `+₹0.38`.
- **Expected Final Debit Note:** **`₹247.00`** (`2,470,000`).

### 2.7 `TST-BAL-01` — Corrected Party Balances (No Hidden Immediate Cash)
- **Party Alpha (Customer):** Opening `₹0.00` -> Sales Invoice `+₹2,420.00` -> Cash Receipt `-₹1,000.00` -> Settlement Discount `-₹20.00` -> Sales Return `-₹484.00`.
  - **Expected Closing Balance:** **`₹916.00` Debit (Receivable)** (`+9,160,000`).
- **Party Beta (Supplier):** Opening `₹0.00` -> Purchase Invoice `-₹2,584.00` -> Payment-Out `+₹1,584.00` -> Purchase Return `+₹247.00`.
  - **Expected Closing Balance:** **`₹753.00` Credit (Payable)** (`-7,530,000`).
- **Separate Advance Fixture (`TST-BAL-01B`):** If Alpha's cash receipt is **`₹2,000.00`** + `₹20.00` discount against `₹2,420.00` invoice + `₹484.00` return -> Closing Balance = **`₹84.00` Credit Advance** (`-840,000`). Datasets `TST-BAL-01` and `TST-BAL-01B` are strictly separate tests.

### 2.8 `TST-STK-01` — Explicit FIFO Layer-by-Layer Trace & Return Restoration
- **Explicit Preconditions:**
  - Opening Stock: `10` units @ `₹600.00` -> **Lot #1** (`orig=10, rem=10, cost=600.00`, value `₹6,000.00`).
  - Purchase (`TST-PUR-01B`, freight expensed): `20` units @ `₹104.50` -> **Lot #2** (`orig=20, rem=20, cost=104.50`, value `₹2,090.00`).
- **Step-by-Step Movements & Assertions:**
  1. **Sale (`15` units):** FIFO allocates `10` from Lot #1 (`₹6,000.00`) + `5` from Lot #2 (`₹522.50`) -> Total COGS = **`₹6,522.50`**. Two `stock_lot_allocations` rows persisted (`alloc#1: Lot1, qty=10, 600.00`; `alloc#2: Lot2, qty=5, 104.50`). Lot #1 `rem=0`; Lot #2 `rem=15`.
  2. **Sales Return (`3` units, explicitly restored from `alloc#2` purchase layer):** Restores `3` units to Lot #2 (`allocation_kind = 'SalesReturnRestore'`, `reference_allocation_id = alloc#2`, cost `₹313.50`). Lot #2 `rem=18`.
  3. **Purchase Return (`2` units from Lot #2):** Deducts `2` units from Lot #2 (`allocation_kind = 'PurchaseReturnReverse'`, cost `₹209.00`). Lot #2 `rem=16`.
  4. **Stock Adjustment (`-1` unit from Lot #2):** Deducts `1` unit from Lot #2 (`allocation_kind = 'AdjustmentReduce'`, cost `₹104.50`). Lot #2 `rem=15`.
- **Final Assertions:**
  - Closing Quantity = **`15.0000` units** (`150,000` scaled).
  - Lot #1 `remaining_quantity_scaled = 0`; Lot #2 `remaining_quantity_scaled = 150,000` (`15 × ₹104.50`).
  - **Closing Stock Valuation = `₹1,567.50`** (`15,675,000`).
  - All 5 `stock_lot_allocations` rows explicitly verified!

---

## 3. Mandatory New Automated Test Cases (24 Cases Across 3 Test Projects)

| Test ID | Project | Scenario | Expected Verification |
|---|---|---|---|
| `DB-001` | `Integration.Tests` | Insert row with invalid FK (e.g., nonexistent `financial_year_id`) | SQLite aborts with `FOREIGN KEY constraint failed` *(verified in Phase 7.5 script)* |
| `DB-002` | `Integration.Tests` | Simulated mid-transaction failure during multi-table invoice post | Full rollback; zero orphan rows in `vouchers`, `stock_movements`, `journal_entries` |
| `DB-003` | `Integration.Tests` | Modify SQL of an already-applied migration script (altered SHA-256) | Migration runner refuses startup with `MigrationChecksumMismatchException` |
| `JRN-001` | `Integration.Tests` | Attempt to post journal entry where `SUM(Dr) != SUM(Cr)` | Rejected by BOTH service and SQLite `JRN_UNBALANCED` trigger *(verified)* |
| `JRN-002` | `Integration.Tests` | Attempt to post same `posting_key` twice (idempotency test) | Rejected cleanly by `UNIQUE(posting_key)` *(verified)* |
| `JRN-003` | `Integration.Tests` | Attempt `UPDATE` or `DELETE` on posted `journal_entries` or `journal_lines` | Rejected by `JRN_IMMUTABLE` triggers *(verified)* |
| `JRN-004` | `Integration.Tests` | Attempt journal insert/post in a `Locked` financial year | Rejected by `FY_LOCKED` trigger *(verified)* |
| `PAY-001` | `Integration.Tests` | Single receipt allocated across two open invoices | Both `payment_allocations` recorded; both invoice balances & statuses updated atomically |
| `PAY-002` | `Integration.Tests` | Two sequential receipts against one invoice | Remaining balance equals `grand_total - sum(allocations)` to the exact tick |
| `PAY-003` | `Integration.Tests` | Receipt amount exceeds total allocated invoice balances | Excess preserved explicitly in `cached_unallocated_money_scaled` & Party Advance |
| `PAY-004` | `Integration.Tests` | Cheque bounce after prior allocation | Reversal JE posted, `payment_allocations.is_reversed = 1`, invoice re-opened, `payment_events` logged |
| `STK-001` | `Calculations` + `Integration` | Multi-layer FIFO sale across 2+ purchase lots | Exact `stock_lot_allocations` rows and COGS journal entry |
| `STK-002` | `Integration.Tests` | Linked sales return after FIFO sale | Original sale lot restored (`SalesReturnRestore`), exact original COGS reversed |
| `STK-003` | `Integration.Tests` | Linked purchase return against original purchase lot | Original purchase lot decremented (`PurchaseReturnReverse`) |
| `STK-004` | `Integration.Tests` | Backdated stock movement prior to existing posted lot allocation | Rejected with `BackdatedStockConflictException` per v1 strict policy |
| `TAX-001` | `Integration.Tests` | Add new effective-dated GST rate (e.g., 12% -> 18% from `2026-04-01`) | Old invoices retain `12%` snapshot; new invoices pick `18%` automatically |
| `TAX-002` | `Calculations` + `Integration` | TDS/TCS voucher on FY boundary date | Effective-dated rule from `withholding_tax_rates` selected accurately |
| `FY-001` | `Integration.Tests` | Attempt voucher or payment posting inside a `Locked` FY | Rejected; audit log untouched for failed write |
| `FY-002` | `Integration.Tests` | Insert overlapping financial year (including 1-day endpoint overlap) | Rejected by `FY_OVERLAP` trigger *(verified)* |
| `BKP-001` | `Integration.Tests` | Workspace backup (`.abak` with registry + company DB + manifest) -> mutate -> restore | Registry & company DB restored cleanly; `PRAGMA integrity_check = ok` |
| `BKP-002` | `Integration.Tests` | Restore tampered/corrupt `.abak` archive | Rejected before modifying active workspace |
| `CMP-001` | `Integration.Tests` | Create and switch between Company A and Company B | Complete isolation; zero cross-company records or shared connection pools |
| `RPT-001` | `Integration.Tests` | Trial Balance across full posting cycle | `SUM(Debit) == SUM(Credit)` to exact `0` tick |
| `RPT-002` | `Integration.Tests` | Balance Sheet across full posting cycle (incl. cross-FY Retained Earnings) | `Assets == Liabilities + Equity` to exact `0` tick |

*(All 16 Phase 6 reference vectors `TC-01..TC-16` and Phase 7 edge-case matrices `RND-01..13`, `INC-01..16`, `MRP-01..05`, `GST-01..09`, `BS-01..03` remain preserved alongside these corrected authoritative fixtures.)*

