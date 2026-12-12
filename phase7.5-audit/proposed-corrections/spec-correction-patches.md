# LedgerDesk — Proposed Specification Correction Patches (Phase 7.5 Audit)

**Note:** Original files under `C:\REA-Workspace\Vyapar\phase7.5\` are preserved untouched. Apply these exact patches upon product-owner approval before starting Phase 8.

---

## Patch 1 — `accounting-and-fifo-posting-spec.md` §3.1, §3.2, §3.4 (Accounting Leg Completeness)

### 1A. Payment-Out Write-Off Leg (Fixes `AUD-ACCT-02` — CRITICAL)
- **Original (`§3.4`):**
  > `Payment-Out (Cash/Bank/UPI)` | Debit: `Accounts Payable (party_id: amount + discount + write_off)` | Credit: `Cash/Bank (amount), Settlement Discount Received (discount)`
- **Problem:** Omits `Write-Off` on the Credit side — causes an immediate unbalanced journal whenever `write_off > 0`.
- **Corrected:**
  > `Payment-Out (Cash/Bank/UPI)` | Debit: `Accounts Payable (party_id: amount + discount + write_off)` | Credit: `Cash/Bank (amount), Settlement Discount Received (discount), Write-Off / Round-Off Gain (write_off)`

### 1B. Sales Invoice with TDS Receivable & TCS Payable Algebra (Fixes `AUD-ACCT-01` — HIGH)
- **Original (`§3.1`):** Leg 1 says `grand_total (incl. GST, cess, charges, round-off, TCS, less TDS if receivable)` while Leg 2 also debits `TDS Receivable`.
- **Corrected Exact Equations:**
  - Let `InvoiceGross = taxable_total + charges_taxable_total + output_gst + output_cess + tcs_money_scaled + round_off_money_scaled`.
  - `Accounts Receivable (Dr) = InvoiceGross - tds_money_scaled` (exact cash collectible from customer).
  - `TDS Receivable (Dr) = tds_money_scaled`.
  - Check: `Dr(AR + TDS Receivable) = InvoiceGross == Cr(Sales + Charges + Output GST/Cess + TCS Payable + Round-Off)`.

### 1C. Purchase Invoice under Reverse Charge (RCM) Algebra (Fixes `AUD-ACCT-04` — HIGH)
- **Original (`§3.2`):** Did not explicitly separate `grand_total_payable_to_supplier` from `rcm_tax_liability`.
- **Corrected Exact Equations (when `is_reverse_charge = 1`):**
  - `SupplierPayable = goods_taxable + freight_taxable + round_off - tds_money_scaled` (supplier is NOT paid GST under RCM).
  - **Eligible ITC:** `Dr Inventory + Dr Freight (if expensed) + Dr Input GST (RCM) == Cr AP (SupplierPayable) + Cr TDS Payable + Cr Output RCM GST Liability + Cr/Dr Round-Off`.
  - **Ineligible ITC (Sec 17(5)):** `Dr Inventory/Expense (goods + RCM GST capitalized) == Cr AP (SupplierPayable) + Cr TDS Payable + Cr Output RCM GST Liability + Cr/Dr Round-Off`.

---

## Patch 2 — `accounting-and-fifo-posting-spec.md` §4.4 & §4.5 (Deterministic FIFO Return Rules)

### 2A. Multi-Layer Sales Return Deterministic Rule (Fixes `AUD-FIFO-01` — HIGH)
- **Original (`§4.4`):** *"defaulting to LIFO within that sale's own allocation rows if partial return, or user-selected lot where multiple layers were consumed"*
- **Corrected v1 Policy (Single Deterministic Rule):**
  - When a linked Sales Return returns quantity `Q_ret` against a sale line that consumed multiple FIFO lots, v1 restores layers strictly in **reverse allocation order (LIFO within that sale line's own `stock_lot_allocations` ordered by `lot_allocation_id DESC`)**, capped at each allocation's un-returned quantity.
  - This guarantees deterministic, reproducible COGS reversal (`TST-STK-01` restores `3` units from `alloc#2 @ ₹104.50` automatically without UI ambiguity).

### 2B. Purchase Return Partially-Consumed Lot Rule (Fixes `AUD-FIFO-02` — MEDIUM)
- **Original (`§4.5`):** *"reject in v1 OR (if policy permits) deduct available remainder from that lot and consume remaining quantity via FIFO"*
- **Corrected v1 Policy:**
  - In v1, a linked Purchase Return MUST be **rejected (`InsufficientOriginalLotException`)** if `return_qty > original_lot.remaining_quantity_scaled` (because returning goods already sold breaks physical lot traceability). Any exception requires an explicit unlinked stock-out/credit-note adjustment workflow approved by the product owner.

---

## Patch 3 — `v1-scope-and-readiness-gates.md` §1, §2.2, §4 (Scope, Crash-Safe Restore, 10 Safeguards)

### 3A. Complete 10 Client Delivery Safeguards (Fixes `AUD-DOC-01` — LOW)
Restore all 10 explicit items from Phase 7.5 Section 14 (expanding the compressed 7-item list so backup responsibility, data migration responsibility, support period, defect handling, statutory change handling, and non-parity disclaimer are each distinct sign-off items).

### 3B. Two-Database Crash-Safe Backup & Restore Protocol (Fixes `AUD-DB-07`, `AUD-DB-08` — HIGH)
- **Atomic Backup:** Acquire exclusive company lock (pause company writes) -> run SQLite Online Backup on `company.db` -> serialize matching `companies` row from `registry.db` -> write `.abak` ZIP with `manifest.json` containing SHA-256 of both `company.db` and `registry_entry.json`.
- **Crash-Recoverable Restore:**
  1. Write `workspace_operations_log(operation_type='RestoreStart', status='Pending')` in `registry.db`.
  2. Extract, verify SHA-256, run `PRAGMA integrity_check` and `PRAGMA foreign_key_check` on staged copy.
  3. Close active company pools, move live `company.db` (plus `-wal` and `-shm`!) to `.pre-restore.<ts>.bak` folder.
  4. Atomically move staged `company.db` into target path, then update `companies` row + `RestoreCommit` in `registry.db` inside a single transaction.
  5. **Startup Crash Recovery:** On next app launch, if any `RestoreStart` row remains `Pending`, automatically roll back from `.pre-restore.<ts>.bak` and mark `RestoreRollback` before opening the UI.

### 3C. Scope Ambiguity Resolution Table (Fixes `AUD-SCOPE-01` — HIGH)
Requires explicit Product Owner Yes/No sign-off before Milestone 1:
1. **TDS/TCS in v1?** (Recommended: **Yes, effective-dated IT Act 2025 + 1961 catalog**, with CA review gate before client release.)
2. **Cheque Status & Bounce Workflow in v1?** (If **Yes**, apply `optional-cheque-events-schema.sql`; if **No**, keep `payment_events` excluded from v1 migration.)
3. **Cash Flow Report in v1:** Clarify Milestone 6 means **Cash & Bank Book / Direct Cash Summary** (NOT full AS-3/Ind AS 7 Indirect Cash Flow Statement, which is deferred to v2).
4. **Client Data Import / Migration:** Explicitly **Out of v1 core app** (or separate Milestone 6b CSV import utility if required by client).

---

## Patch 4 — `phase7.5-master-specification.md` §3.2 (Architecture Enforcement & SDK Pinning)

1. Add `global.json` / `.NET 10` targeting verification note (host currently has `.NET SDK 11.0.100` with `Microsoft.WindowsDesktop.App 10.0.15` runtime installed — verify `net10.0-windows` build compatibility in Milestone 1).
2. Add an automated architecture test (`LedgerDesk.Desktop.Tests` reflection/dependency check) verifying `LedgerDesk.Domain`, `LedgerDesk.Calculations`, `LedgerDesk.Application`, and `LedgerDesk.Desktop.ViewModels` hold **zero** references to `Microsoft.Data.Sqlite`, `Dapper`, `LedgerDesk.Persistence`, or `LedgerDesk.DataAccess`.

