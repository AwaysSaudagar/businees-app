# Phase 5 — Runtime Database Population Report

## 1. Host Runtime Data Inspection (Read-Only)

Scanned standard Vyapar user-data locations on this Windows host without modifying any file or database:

| Location | Status | Observed Contents |
|---|---|---|
| `C:\Users\ADDU\AppData\Roaming\Vyaparapp\` | **Exists** | Electron userData root (`BusinessNames/`, `vy_common/`, `electron-store/`, Chromium caches) |
| `C:\Users\ADDU\AppData\Roaming\Vyaparapp\BusinessNames\` | **Exists (Empty Registry)** | `company_list.json` (`2` B: `[]`), `CompanyList.json` (`2` B: `{}`), `CompanyList_backup_1796812818778.json` (`2` B: `{}`). **No `.vyp` company database files and no `currentDB.txt` exist.** |
| `C:\Users\ADDU\AppData\Roaming\Vyaparapp\vy_common\vy_common.vyp` | **Exists** | `40,960` bytes, SHA-256 `e3fa9bd6e88e403f9428c0550c1bafd57ec3824f50cd244639d7a54367809c56`, SQLite `3.54.1`, UTF-8 |
| `C:\Users\ADDU\AppData\Roaming\Vyaparapp\SmartConnect\smart_connect.vyp` | **Absent** | Not yet created |
| `C:\Users\ADDU\AppData\Roaming\Vyapar`, `Local\Vyaparapp`, `Documents\Vyapar` | **Absent** | Not present |

---

## 2. Live Inspection of `vy_common.vyp` via REA `inspect_sqlite_database`

All three user tables inside `vy_common.vyp` were inspected read-only (only non-sensitive structural/key columns queried; source DB untouched):

| Table Name | Columns | Explicit Indexes | Observed Row Count | REA Evidence ID | Confidence |
|---|---:|---:|---:|---|---|
| `smart_connect_queue` | `9` | `4` (`sc_idx_priority`, `sc_idx_fifo`, `sc_idx_retry`, `sc_idx_grp_id`) | `0` | `ev_5d2fb70630b2197205d762460a485ce32a3678688a4f4074aec4f66e9ca38aa0` | Observed / Exact |
| `smart_queue_group` | `6` | `0` | `0` | `ev_a86ad00fc8ae262baa5a56fa8828de5ba95ef33c7638027a667557b7d2cb3538` | Observed / Exact |
| `configuration` | `4` | `1` (`sqlite_autoindex_configuration_1` on `key`) | `0` | `ev_a6a433db8d22b033873fcae587374b6108028b6b6d41e63f19df703b8af8f212` | Observed / Exact |

*(Schema inventory Evidence ID: `ev_49b8e7fb96518b0fca9b37e8425d0e72ed8429164f21a5fe955800d04e4b881b`.)*

---

## 3. Limitation: No Test Company Database Present

Because no company has been created in Vyapar on this machine (`company_list.json` is `[]` and zero company `.vyp` files exist), **Task 3 runtime company-table population analysis, row counts across the 84 company tables, and live record relationship tracing could not be performed yet.**

- **Observed Fact:** `vy_common.vyp` is initialized on first launch with 3 empty tables (`0` rows each).
- **Static Finding on Stock & Outstanding Balance Representation** (verified from `bizLogic.js` `Mod 0x1fefa`, `Mod 0xcc938`, and Phase 4 `QueryGenerator` `Mod 0x55172` — pending runtime verification on a test `.vyp`):
  - **Outstanding Party Balances:** Cached denormalized in `kb_names.amount` (`DOUBLE`, positive = Receivable, negative = Payable) and updated on every transaction via `NameLogic.updateNameBalance` (`@846,234`). Expected/reconciled balances can also be recomputed from `kb_transactions` (`TOTAL(txn_cash_amount)`, `TOTAL(txn_balance_amount)`, `TOTAL(txn_discount_amount)`) + Journal Entries (`getSelectQueryForExpectedNameBalance`). Individual invoice remaining due is tracked in `kb_transactions.txn_current_balance` and linked via `kb_txn_links`.
  - **Item Stock & Valuation:** Cached denormalized in `kb_items.item_stock_quantity` and `kb_items.item_stock_value` (`DOUBLE`), updated incrementally via `ItemLogic.updateItemStockQuantity` (`@694,213`) and valued via FIFO purchase-layer walk in `ItemLogic.updateItemStockValue` (`@695,899`). Recomputable from `kb_lineitems INNER JOIN kb_transactions` `UNION ALL` `kb_item_adjustments` (`getSelectQueryForItemExpectedData`).

---

## 4. How to Create a Safe Anonymized Test Dataset (For Phase 6 Runtime Verification)

To enable safe read-only runtime verification without exposing any real business or customer data:

1. **Launch Vyapar normally** and create a dedicated offline test company (e.g., `"Test Sandbox Co"` — disable cloud sync/WhatsApp/SMS/e-invoicing).
2. **Enter synthetic test records covering all 9 core workflows:**
   - **2 Parties (`kb_names`):** 1 Customer (`"Test Customer Alpha"`, opening receivable `1000.00`) and 1 Supplier (`"Test Supplier Beta"`, opening payable `500.00`).
   - **2 Items (`kb_items`):** 1 Inventory item (`"Widget-A"`, unit `PCS`, opening stock `50` @ `100.00`, sale price `150.00`, GST `18%`) and 1 Service item (`"Install-Service"`, `500.00`).
   - **1 Purchase Invoice (`txn_type = 2`):** Buy `20` × `Widget-A` @ `110.00` from `Test Supplier Beta` (partial cash payment `1000.00`, balance credit).
   - **1 Sales Invoice (`txn_type = 1`):** Sell `10` × `Widget-A` @ `150.00` + `1` × `Install-Service` to `Test Customer Alpha` (partial payment `1500.00`, balance credit).
   - **1 Payment-In (`txn_type = 3`):** Receive `500.00` from `Test Customer Alpha` linked to the Sale Invoice (`kb_txn_links`).
   - **1 Payment-Out (`txn_type = 4`):** Pay `500.00` to `Test Supplier Beta` linked to the Purchase Invoice (`kb_txn_links`).
   - **1 Sale Return (`txn_type = 21`):** Return `2` × `Widget-A` from `Test Customer Alpha`.
   - **1 Purchase Return (`txn_type = 23`):** Return `1` × `Widget-A` to `Test Supplier Beta`.
   - **1 Expense (`txn_type = 7`):** Record `250.00` under category `Transport`.
   - **1 Stock Adjustment (`txn_type = 11` / `12`):** Add `5` or reduce `2` × `Widget-A`.
3. **Close Vyapar completely** so SQLite flushes and closes the `.vyp` file cleanly (`journal_mode=DELETE`).
4. **Copy the `.vyp` file** (located via `BusinessNames\currentDB.txt`) to `C:\REA-Workspace\Vyapar\test-db\sandbox.vyp` and run REA `inspect_sqlite_database` against the copy so the original file is never touched.

