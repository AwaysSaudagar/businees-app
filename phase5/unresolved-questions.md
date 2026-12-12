# Phase 5 — Unresolved Questions & Recommended Phase 6 Investigation

## 1. Evidence Gaps Remaining After Phase 5

| # | Gap / Unresolved Question | Current Evidence State | What Is Missing (Not Guessed) | Priority for Rebuild |
|---|---|---|---|---|
| **1** | **Live runtime population of a company `.vyp` database** | `BusinessNames\company_list.json` is `[]` on host; only `vy_common\vy_common.vyp` (`0` rows across 3 tables) exists (`ev_49b8e7fb...`). | Actual row distributions, default seed rows inserted by `createCompanyDatabase()` (`q5r`), live values of `kb_settings`, `kb_tax_code`, `kb_firms`, `kb_transactions`, `kb_lineitems`, `kb_txn_links`, and `audit_trails` JSON payloads. | **High** |
| **2** | **`TxnSubType` numeric enum values (`kb_transactions.txn_sub_type`)** | Default `0` observed in `BaseTransaction` (`@105,464`); symbolic keys `TXN_SUB_TYPE_POS_SALE`, `TXN_SUB_TYPE_MPOS_SALE`, and `invoice` observed (`@146,816`, `@167,793`). | Exact integer values exported by the webpack module imported as `_0x34cb82` in `Mod 0xddd28` (outside the 7 Phase 5 bundles). | **Medium** |
| **3** | **Exact SQLite write statements in `TransactionModel` / `LineItemModel` / `ItemModel` / `NameModel` (`SqliteDBWriteHelper`)** | BizLogic orchestration (`BaseTransaction`, `BaseLineItem`, `NameLogic`, `ItemLogic`, `ItemAdjustmentLogic`) is fully mapped (`ev_a5c43001...`), and `QueryGenerator` import templates are mapped (`ev_feb40eca...`). | Exact parameterized SQL strings executed by `SqliteDBWriteHelper` and `TransactionModel` / `LineItemModel` / `NameModel` / `ItemModel` for live UI saves (especially `txn_payment_status` transitions and `kb_txn_links` settlement updates). | **High** |
| **4** | **Legacy `Queries` constant module (`0x2d03`) & `DB_TABLE_URP_*` table aliases** | All 84 authoritative SQLite table names are verified from KMP `createCompanyDatabase()` (`ev_61e58215...`). | Exact mapping of legacy `DB_TABLE_URP_ROLES`, `DB_TABLE_URP_RESOURCES`, and `DB_TABLE_URP_PERMISSIONS` (referenced in Phase 2 `dbManager` strings, absent from KMP's 84-table fresh schema — likely superseded by `urp_users.user_permissions` JSON or stored externally/in memory). | **Low** |
| **5** | **`smart_connect.vyp` runtime schema** | Path constant `SmartConnect\smart_connect.vyp` observed (`ev_afb8a25d...`), but file does not exist on host yet. | Whether `smart_connect.vyp` shares the exact same `smart_connect_queue` / `smart_queue_group` schema as `vy_common.vyp` or defines additional messaging/sync tables (`party-smart-connect-main.bundle.js`). | **Low** |
| **6** | **Tax calculation engine (GST CGST/SGST/IGST/CESS, Inclusive vs Exclusive, Round-Off, TDS/TCS)** | `BaseLineItem` fields, `ITEM_TXN_TAX_INCLUSIVE = 1`, `ITEM_TXN_TAX_EXCLUSIVE = 2`, and `kb_tax_code`/`kb_tax_mapping` tables are observed. | Exact rounding/precision formulas, intra-state vs inter-state GST split logic (`txn_place_of_supply` vs `firm_state`), and composite-scheme tax rules. | **High** |
| **7** | **UI / Renderer-to-Main IPC & Accounting Reports SQL** | `UIComponent/Index.js`, `Index1.js`, and `utilities-...main-ipc-handlers...bundle.js` were inventoried in Phase 1; `SqliteDBReadHelper` has `117` report methods in `dbManager-...d32572.bundle.js`. | Exact SQL aggregation logic for core financial & GST reports (P&L, Balance Sheet, Cash Flow, Day Book, Party Statement, GSTR-1/2/3B, Stock Summary). | **High** |

---

## 2. Recommended Next Investigation Phase (Phase 6)

Based on the strongest remaining evidence gaps for accurately rebuilding the application:

### **Phase 6 — Tax/Invoice Calculation Engine, Live Sandbox `.vyp` Verification & Financial Reporting SQL**

1. **Create & inspect a clean offline sandbox `.vyp` database** (following the steps in `database-population-report.md`):
   - Capture exact post-creation seed rows (`kb_settings`, `kb_tax_code`, `kb_tax_mapping`, `kb_names`, `kb_paymentTypes`, `kb_item_units`, `kb_firms`).
   - Verify live populated rows and FK linkages across `kb_transactions`, `kb_lineitems`, `txn_payment_mapping`, `kb_txn_links`, `kb_item_adjustments`, `kb_items`, `kb_names`, and `audit_trails` using REA `inspect_sqlite_database`.
2. **Map the Tax, Discount, Round-Off & TDS/TCS Calculation Engine:**
   - Extract and inspect the tax/invoice calculation helpers (`salePurchaseContainer-...bundle.js` and `TaxCodeCache` / `TaxCalculation` modules) so every invoice total, GST split (CGST/SGST/IGST/CESS), and inclusive/exclusive tax formula matches observed behavior.
3. **Document Financial & GST Report Queries:**
   - Extract the read-only reporting SQL from `SqliteDBReadHelper` (`dbManager-...d32572.bundle.js`) for Party Statement, Day Book, Profit & Loss, Balance Sheet, Stock Summary, and GSTR-1/GSTR-3B.

