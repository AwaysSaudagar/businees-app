# LedgerDesk — Phase 7.5 Accounting, FIFO Inventory & Tax Rules Specification (Gates `G4`, `G5`, `G6`)

**Status:** Canonical posting, inventory costing, and statutory ownership specification.

---

## 1. Document Lifecycle & Immutability Policy (`G4`)

Every financial and inventory document follows a strict state machine:

```text
Draft ──► Validated ──► Posted ──► Reversed / Cancelled (controlled operation only)
```

1. **Draft / Validated:** Editable and deletable; has **zero** ledger, party-balance, or stock impact.
2. **Posted:** **Immutable.** Cannot be edited in place and cannot be deleted. Enforced by both Application services and SQLite `BEFORE UPDATE` / `BEFORE DELETE` triggers on `journal_entries` and `journal_lines`.
3. **Reversed / Cancelled:** Created only through a controlled reversal operation that:
   - Requires a non-empty `reversal_reason`.
   - Posts an equal-and-opposite **Reversal Journal Entry** (linked via `reversed_entry_id`).
   - Reverses linked `payment_allocations` (`is_reversed = 1`) and recomputes affected voucher balances.
   - Reverses stock movements and restores/reverses `stock_lot_allocations`.
   - Appends an immutable `audit_logs` record with `previous_state_json`, `new_state_json`, `reason`, and `operator_id`.
   - Preserves original voucher numbers for statutory continuity (e.g., GSTR-1 Table 13 cancelled count).

---

## 2. Eleven-Step Atomic Journal Posting Protocol (`G4`)

Every posting operation (`Voucher`, `Payment`, `BankTransfer`, `StockAdjustment`, `ManualJournal`, `Reversal`) MUST execute inside a single SQLite `BEGIN IMMEDIATE` write transaction:

1. **Start Write Transaction:** Acquire exclusive write lock (`BEGIN IMMEDIATE`) via `IUnitOfWork`.
2. **Validate Document State:** Confirm source document exists and is in `Draft` or `Validated` state (or `Posted` if executing a Reversal).
3. **Validate Financial Year:** Resolve `financial_year_id`, assert `entry_date BETWEEN start_date AND end_date` (inclusive), and assert `financial_years.status = 'Open'`. Reject immediately if `Locked`.
4. **Enforce Idempotency / No Duplicate Posting:** Construct deterministic `posting_key` (e.g., `Voucher:{id}:POST`, `Voucher:{id}:REVERSE`, `Payment:{id}:POST`, `Payment:{id}:BOUNCE`, `BankTransfer:{id}:POST`, `StockAdjustment:{id}:POST`). Verify no `journal_entries` row exists with that `posting_key` (also enforced by `UNIQUE(posting_key)`).
5. **Allocate Document & Journal Numbers:** Allocate sequential `voucher_number` / `entry_number` from `document_series` inside the same write transaction (eliminating concurrent duplicates).
6. **Insert Journal Header (`Draft`):** Insert into `journal_entries` with `status = 'Draft'`.
7. **Insert Journal Lines:** Insert all Debit and Credit legs into `journal_lines` (`debit > 0 XOR credit > 0`).
8. **Verify Exact Balance:** Compute $\sum \text{debit\_money\_scaled}$ and $\sum \text{credit\_money\_scaled}$ in C# (`checked`) — reject if line count $< 2$ or $\sum \text{Dr} \neq \sum \text{Cr}$.
9. **Transition to `Posted`:** `UPDATE journal_entries SET status = 'Posted', posted_at = @utc WHERE journal_entry_id = @id` (SQLite trigger `trg_journal_entries_post_balance_check` independently re-verifies `FY Open`, `>= 2 lines`, and `SUM(Dr) == SUM(Cr)`!).
10. **Update Source & Derived Caches:** Mark source document `Posted`, persist `stock_movements`/`stock_lots`/`stock_lot_allocations`, update controlled caches (`items.cached_stock_quantity_scaled`, `vouchers.cached_paid_money_scaled`, `cached_balance_money_scaled`, `cached_payment_status`, `payments.cached_unallocated_money_scaled`), and append `audit_logs`.
11. **Commit:** `COMMIT`. Any exception at steps 2–10 executes a complete `ROLLBACK`.

### 2.1 Polymorphic `(source_type, source_id)` Integrity Note
SQLite does not support conditional foreign keys across multiple parent tables for a polymorphic `(source_type, source_id)` pair. LedgerDesk enforces referential integrity explicitly through three layers:
1. All journal writes pass exclusively through `JournalPostingService` (no raw external inserts).
2. `journal_entries.posting_key` (`UNIQUE`) encodes `{source_type}:{source_id}:{action}` so a source event can never be double-posted.
3. Periodic reconciliation & integration tests assert that every non-manual `journal_entries(source_type, source_id)` resolves to an existing parent row in its corresponding table (`vouchers`, `payments`, `bank_transfers`, `stock_adjustments`).

---

## 3. Double-Entry Posting Matrices (`G4`)

### 3.1 Sales Invoice (`Voucher:Sale`)
| Leg | Account | Side | Amount |
|---|---|---|---|
| 1 | Accounts Receivable (`party_id`) | **Debit** | `grand_total` (incl. GST, cess, charges, round-off, TCS, less TDS if receivable) |
| 2 | TDS Receivable *(if applicable)* | **Debit** | `tds_money_scaled` |
| 3 | Sales Revenue | **Credit** | `taxable_total` (net of line discounts) |
| 4 | Charge Revenue *(if `voucher_charges`)* | **Credit** | `charges_taxable_total` |
| 5 | Output CGST / SGST / IGST / Cess | **Credit** | Each tax component |
| 6 | TCS Payable *(if applicable)* | **Credit** | `tcs_money_scaled` |
| 7 | Round-Off *(if `round_off > 0` Cr; `< 0` Dr)* | **Cr / Dr** | `|round_off|` |
| 8 | Cost of Goods Sold (COGS) *(for Goods lines)* | **Debit** | Sum of FIFO `stock_lot_allocations.total_cost_money_scaled` |
| 9 | Inventory Asset *(for Goods lines)* | **Credit** | Equal FIFO COGS total |

### 3.2 Purchase Invoice (`Voucher:Purchase`)
- **Case A — Freight Capitalized (`cost_treatment = 'CapitalizeToInventory'`):**
  - **Debit** Inventory Asset = Goods taxable value + Capitalized Freight *(+ non-recoverable GST if ITC is `Ineligible17_5` / `IneligibleOther`)*
  - **Debit** Input CGST / SGST / IGST / Cess = Recoverable GST only
  - **Credit** Accounts Payable (`party_id`) = `grand_total` *(net of TDS if deducted, and excluding GST if Reverse Charge!)*
  - **Credit** TDS Payable *(if TDS deducted)* = `tds_money_scaled`
  - **Credit** RCM GST Liability *(if `is_reverse_charge = 1`)* = RCM tax total
  - **Cr / Dr** Round-Off = `|round_off|` (`round_off < 0` is Credit income; `round_off > 0` is Debit expense)
- **Case B — Freight Expensed (`cost_treatment = 'Expense'`):**
  - **Debit** Inventory Asset = Goods taxable value only *(e.g., `₹2,090 / 20 = ₹104.50/unit`)*
  - **Debit** Freight-In Expense = Freight taxable value *(e.g., `₹100.00`)*
  - Remaining Input GST, AP, and Round-Off legs identical to Case A.

### 3.3 Sales Return (`Voucher:SalesReturn`) & Purchase Return (`Voucher:PurchaseReturn`)
- **Sales Return (Credit Note):** Reverses Sales revenue, Output GST/Cess, Round-Off, and Credits Accounts Receivable (`party_id`); simultaneously **Debits Inventory** and **Credits COGS** for the exact **original sale's restored FIFO cost** (`stock_lot_allocations`).
- **Purchase Return (Debit Note):** **Debits Accounts Payable (`party_id`)**, **Credits Inventory** (at the reversed purchase lot cost), **Credits Input GST** (or reverses ITC), and posts any cost-vs-return-price variance cleanly to Purchase Return Variance / Price Difference account.

### 3.4 Receipts, Payments, Advances, Cheques & Contra Transfers
| Event | Debit Leg(s) | Credit Leg(s) |
|---|---|---|
| **Receipt (Cash/Bank/UPI)** | Cash/Bank (`amount`), Settlement Discount Allowed (`discount`), Write-Off (`write_off`) | Accounts Receivable (`party_id`: `amount + discount + write_off`) *(any excess above invoice balances stays as Party Credit Advance)* |
| **Payment-Out (Cash/Bank/UPI)** | Accounts Payable (`party_id`: `amount + discount + write_off`) | Cash/Bank (`amount`), Settlement Discount Received (`discount`) |
| **Receipt via Cheque (`Open`)** | Undeposited Cheques (`amount`) | Accounts Receivable (`party_id`: `amount`) |
| **Cheque Cleared** | Bank Account (`amount`) | Undeposited Cheques (`amount`) |
| **Cheque Bounced** | Accounts Receivable (`party_id`: `amount`) | Undeposited Cheques / Bank (`amount`) *(plus reverse `payment_allocations`!)* |
| **Contra Transfer (`bank_transfers`)** | Destination Account (`to_account_id`: `amount`) | Source Account (`from_account_id`: `amount`) |
| **Expense Voucher** | Expense Account (`expense_categories.account_id`), Input GST *(if eligible)* | Cash/Bank or Accounts Payable (`party_id`) |
| **Stock Adjustment (`Reduce`)** | Inventory Shrinkage / Adjustment Loss | Inventory Asset (FIFO allocated cost) |
| **Stock Adjustment (`Add`)** | Inventory Asset (`qty × unit_cost`) | Inventory Adjustment Gain / Opening Equity |

---

## 4. FIFO Inventory & Return-Cost Restoration Policy (`G5`)

### 4.1 Valuation Strategy Boundary
- **v1 Strategy:** **FIFO only**, implemented behind `IStockValuationStrategy`. Weighted Average is explicitly deferred to v2+.
- **Source of Truth:** `stock_movements` + `stock_lots` + `stock_lot_allocations`. `items.cached_stock_quantity_scaled` is strictly a transactional cache reconciled against `SUM(stock_movements.quantity_delta_scaled)` and `SUM(stock_lots.remaining_quantity_scaled)`.

### 4.2 Inbound Lot Creation
- `Opening`, `Purchase`, and `AdjustmentAdd` movements create one `stock_lots` row with `original_quantity_scaled = remaining_quantity_scaled = qty_delta` and `unit_cost_money_scaled` (landed unit cost after applying freight capitalization and ineligible-ITC rules; largest-remainder tick allocation guarantees $\sum \text{line\_cost} = \text{total\_inventory\_debit}$).

### 4.3 Outbound FIFO Consumption (`Sale`, `AdjustmentReduce`)
- Query open lots for `item_id` where `remaining_quantity_scaled > 0`, ordered strictly by `(received_at ASC, stock_lot_id ASC)`.
- Consume sequentially until required quantity is fulfilled; for each lot touched:
  1. Decrement `stock_lots.remaining_quantity_scaled`.
  2. Insert a `stock_lot_allocations` row (`allocation_kind = 'Consumption'` or `'AdjustmentReduce'`) storing `stock_lot_id`, `movement_id`, `quantity_scaled`, `unit_cost_money_scaled`, and `total_cost_money_scaled`.
- If total available stock `< required quantity`, reject with `InsufficientStockException` (v1 prohibits negative inventory to preserve FIFO integrity).

### 4.4 Sales Return Cost Restoration Policy
1. **Linked Return (Original Sale Line Known — Primary Rule):**
   - Look up the original sale movement's `stock_lot_allocations` (`allocation_kind = 'Consumption'`).
   - Restore the returned quantity against the **exact original sale's consumed lot(s)** (defaulting to LIFO within that sale's own allocation rows if partial return, or user-selected lot where multiple layers were consumed — e.g., in `TST-STK-01`, restoring 3 units from the 5-unit purchase-layer allocation at ₹104.50).
   - Increment `stock_lots.remaining_quantity_scaled` on that lot and insert a `stock_lot_allocations` row (`allocation_kind = 'SalesReturnRestore'`, referencing `reference_allocation_id`).
2. **Unlinked Return (Original Sale Unavailable — Controlled Fallback):**
   - Create a new `stock_lots` layer valued at the **most recent known purchase unit cost** (or item opening/default purchase cost if none exists), AND write an explicit `audit_logs` record (`reason = 'UnlinkedSalesReturnFallbackCost'`) so auditors can inspect it.

### 4.5 Purchase Return Lot Reversal Policy
1. **Linked Return (Original Purchase Line Known — Primary Rule):**
   - Locate the `stock_lots` row created by the original purchase line.
   - If `remaining_quantity_scaled >= return_qty`, deduct directly from that purchase lot and record `stock_lot_allocations` (`allocation_kind = 'PurchaseReturnReverse'`).
   - If part of that lot was already sold (`remaining < return_qty`), reject in v1 OR (if policy permits) deduct available remainder from that lot and consume remaining quantity via FIFO while logging an audit variance warning.
2. **Unlinked Purchase Return:** Consume via standard FIFO and record an audit warning (`UnlinkedPurchaseReturnFallbackFifo`).

### 4.6 Backdated Stock Movement Policy (`STK-004`)
- **v1 Rule (Strict Integrity — Reject Unsafe Backdating):** A new stock movement dated `D` for `item_id` is **rejected** (`BackdatedStockConflictException`) if any posted `stock_lot_allocations` exist for `item_id` with `movement_date > D` (because inserting an earlier lot or consumption would silently invalidate already-posted COGS journal entries!).
- **Controlled Correction Path:** To fix a historical stock error, reverse the subsequent affected vouchers in reverse chronological order, post the corrected entry, and re-post — preserving an unbroken, auditable general ledger.

---

## 5. Tax & Statutory Rule Ownership (`G6`)

1. **Effective-Dated Rule Selection:**
   - Every voucher selects GST rates from `tax_rates` where `voucher_date >= effective_from AND (effective_to IS NULL OR voucher_date <= effective_to)` and snapshots the applied rates onto `voucher_lines`.
   - Every withholding calculation selects rules from `withholding_tax_rates` matching `(applicable_act, tax_kind, section_code)` active on `voucher_date` and snapshots `tds_percentage_snapshot_scaled` / `tcs_percentage_snapshot_scaled` on `vouchers`.
   - Updating a rate creates a **new** row with a new `effective_from` and closes `effective_to` on the previous row — historical invoices are never altered.
2. **MRP-Based Deemed Tax:** Supported via `tax_calculation_mode = 'MrpDeemedTax'` using the verified formulas from Phase 7 (`mrp / (1 + r/100) * qty` with secondary unit scaling and negative-exclusive-price rejection), behind an explicit item-level opt-in.
3. **Statutory Compliance & Professional Sign-Off Gate:**
   - Seeded GST slabs (`CBIC`) and TDS/TCS rules (Income-tax Act, 2025 sections `392`, `393(1)`, `394(1)` / IT Act 1961 legacy mapping) carry `source_reference` and `effective_from`.
   - **No Automatic Legal Compliance Claim:** Generating JSON (`GSTR-1`) or Excel (`Purchase Register / ITC Reconciliation`, `GSTR-3B working`) does **not** certify filing compliance. Before client release, all GSTN schema versions, threshold cutover dates (e.g., `2024-08-01` ₹1L B2CL limit), export/credit-note fields, and TDS/TCS schedules MUST be validated against official GSTN offline/schema validators and signed off by a qualified Chartered Accountant / tax professional.

