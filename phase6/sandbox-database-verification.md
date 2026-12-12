# Phase 6 — Workstream 1: Sandbox Database Verification

## 1. Provenance, Scope & Live-GUI Limitation Disclosure

| Item | Value |
|---|---|
| Target Application | Vyapar Desktop v38.0.1 (`C:\Users\ADDU\AppData\Local\Programs\Vyaparapp\resources\app.asar`) |
| Root ASAR SHA-256 | `ef7a8ede0c9ac1646301f2df7dde1f8ff1abf87026b27cc38a21dfac410f4266` |
| Retained Inventory Parent Evidence | `ev_b973e677b95be25e2e93014c5f73846a02da7b22c5b2c45d3340af60b566731e` |
| Phase 6 Bundle Extraction Evidence | `ev_a1bd09031bf7a352edc833a9d7e5e55693f4718b4bc29d1c41f243a62016c48e` |
| Phase 6 JS Analysis Evidence | `ev_bafaaa1c70e0dfb82c49dda44831087fb75ee562726993a96c8800c64cf057a8` (view: `ev_dc859cf8d91666a4542474ae571067859a324217901a112475360bd4b960bf3f`) |
| Isolated Sandbox Database | `C:\REA-Workspace\Vyapar\phase6\sandbox-static-test.db` |
| Original App / User Data Modified? | **No** (read-only inspection; original `app.asar` and `%APPDATA%\Vyaparapp` untouched) |

> **Important Distinction — Observed Static Seed vs. Live GUI `.vyp` Capture:**
> Inspection of `%APPDATA%\Vyaparapp` confirmed that **no live company `.vyp` database has been created via the Vyapar GUI on this host** (`BusinessNames\company_list.json` is `[]`, `currentDB.txt` does not exist; only `vy_common\vy_common.vyp` exists). Furthermore, REA's native UI automation (`observe_native_ui`) is `unsupported_host` on Windows (`win32`).
> Accordingly, this verification combines:
> 1. **Observed static database creation and seeding logic** recovered verbatim from KMP shared-core `DesktopSqliteSession.createCompanyDatabase()` / `_0x6e2d2e.prototype.q5r(session)` (`default-packages_kmp-shared-core_...df7dcc.bundle.js`) and `TaxSetup.setupIndiaTax()` (`companySetup-CompanySetup_TaxSetup_ts.bundle.js` + `SqliteDBWriteHelper.setupIndiaTax` in `dbManager-...d32572.bundle.js`).
> 2. **An isolated SQLite sandbox execution** (`sandbox-static-test.db`) built directly from `vyapar-schema.sql` (`PRAGMA foreign_keys = ON`, `PRAGMA user_version = 111`), seeded with the exact recovered seed rows, and exercised across all 11 anonymized operations using the exact recovered SQL writes and formulas.
> 3. **Live GUI verification** remains tracked as an open check in `phase6-unresolved-questions.md` (Section 1) with step-by-step instructions to create a clean offline company in the installed Vyapar GUI and diff it against `sandbox-static-test.db`.

---

## 2. Initial Company Database Schema & `user_version`

| Property | Observed Static Value | Source & Offset | Confidence |
|---|---|---|---|
| Tables Created | **84** company tables (`s5i_1` registry in `createCompanyDatabase`) | `vyapar-shared-core...df7dcc.bundle.js` @ raw offset `2,805,314` (`c5s`) | High (Observed) |
| Views Created | **1** (`app_txn_reconciliation_view`) | `vyapar-shared-core...df7dcc.bundle.js` (`u5i_1`) | High (Observed) |
| Initial `PRAGMA user_version` | **`111`** (`PRAGMA user_version = 111`) | `vyapar-shared-core...df7dcc.bundle.js` @ raw offset `3,216,300` (`d5s`) | High (Observed) |
| Pre-Creation Guard | Throws if inside an active transaction or if `user_version !== 0` | `vyapar-shared-core...df7dcc.bundle.js` (`d5s`) | High (Observed) |
| Sandbox Schema Verification | `84` tables, `1` view, `user_version = 111`, `PRAGMA foreign_keys = ON` | `sandbox-static-test.db` (verified via SQLite 3) | High (Verified) |

---

## 3. Exact Recovered Initial Seed Rows

### 3.1 KMP Core Seed Routine (`_0x6e2d2e.prototype.q5r`, `vyapar-shared-core...df7dcc.bundle.js` @ `2,806,671..3,215,900`)

Executed atomically inside the `createCompanyDatabase()` transaction right before setting `PRAGMA user_version = 111`:

| Seed Order | Target Table | Exact Seeded Rows / Source Function | Confidence |
|---|---|---|---|
| 1 | `kb_item_categories` | `(1, 'General')` via `_0x3d74fc` | High (Observed) |
| 2 | `kb_payment_terms` | 5 rows via `_0x3bb70e`: `(1,'Due On Receipt',0,1)`, `(2,'Net 15',15,0)`, `(3,'Net 30',30,0)`, `(4,'Net 45',45,0)`, `(5,'Net 60',60,0)` | High (Observed) |
| 3 | `kb_txn_message_config` | Default SMS/WhatsApp transaction message templates via `_0x4eee53` and `_0x3d5a5f` (`txn_type = -405`, `txn_field_id = 17`, `WhatsappBody`) | High (Observed) |
| 4 | `kb_extra_charges` | 3 rows via `_0x2dafb8`: `(1,'Shipping')`, `(2,'Packaging')`, `(3,'Adjustment')` | High (Observed) |
| 5 | `kb_settings` | Initial timestamp keys via `_0x262758`/`_0x862553` + full default settings map via `_0x4e8b7e` (`_0x5da1d2().o5n()`, e.g., `is_repeat_invoice_enabled`, `is_txn_terms_and_conditions_enabled`, `VYAPAR.SHOW_GSTR1_ERRORS`, `VYAPAR.GSTR1_TURNOVER_RANGE`, `VYAPAR.BARCODEGENCOUNT`, etc.) | High (Observed) |
| 6 | `kb_item_units` | **29** non-deletable system units (`unit_id` `1..29`, `unit_full_name_editable=0`, `unit_deletable=0`) via `_0x294e74` (`_0x8f0a5c`) — see Section 3.3 | High (Observed) |
| 7 | `kb_item_units_mapping` | **8** default unit conversion rows via `_0x294e74` (`_0x5b3ab5`) — see Section 3.3 | High (Observed) |
| 8 | `kb_custom_fields` | 6 transaction custom fields (`custom_field_type=1`, `custom_field_visibility=0`) via `_0x5b2f4f`: `'Transport Name'`, `'Vehicle Number'`, `'Delivery Date'`, `'Delivery location'`, `'Field 5'`, `'Field 6'` | High (Observed) |
| 9 | `kb_paymentTypes` | 2 system payment types via `_0x1c7512`: `(1,'CASH','Cash')`, `(2,'CHEQUE','Cheque')` (user bank accounts always receive `paymentType_id > 2`) | High (Observed) |
| 10 | `kb_names` | 5 default expense categories (`name_type=2`, `amount=0`) via `_0x3dbf4a`: `('Petrol', 2, 0, 1)` [Direct], `('Transport', 2, 0, 2)` [Indirect], `('Salary', 2, 0, 2)` [Indirect], `('Rent', 2, 0, 2)` [Indirect], `('Tea', 2, 0, 2)` [Indirect] | High (Observed) |
| 11 | `tds_tax_rates` | 5 default Indian TDS sections via `_0x5bc95b` (sourced from KMP TDS enum table starting at raw offset `~2,952,000`, e.g., `194C(a) 1%`, `194C(b) 2%`, `194D 5%`, `194H 5%`, `194-I(a) 2%`, `194-I(b) 10%`) | High (Observed) |
| 12 | `kb_tcs_tax_rates` | 5 default Indian TCS sections via `_0x34dcf9` | High (Observed) |
| 13 | `kb_other_accounts` & `kb_coa_mapping` | Pre-defined Chart of Accounts tree via `_0x5a9149` (`new _0x27ffc3().w5i_1`, raw offset `2,953,670`): Input GST (`Input CGST`, `Input SGST`, `Input IGST`), `TCS Receivable`, `TDS Receivable`, `Cess Receivable`, `Other Input Tax`, `Advances Paid for Purchase Orders`, `Undeposited Cheques`, `Owner's Equity` (`Opening Balance Equity`), `Reserves & Surplus` (`Net Income (Profit)`, `Revaluation Reserve`, `Retained Earnings`), `Loan Accounts`, Output GST (`Output CGST`, `Output SGST`, `Output IGST`), `TCS Payable`, `TDS Payable`, `Cess Payable`, `Other Output Tax`, `Advances Received for Sale Order`, `Unwithdrawn Cheques`, `Sale (Revenue) Account`, `Additional Charges on Sale`, `Payment-out Discount`, etc. | High (Observed) |

### 3.2 Country Tax Setup Seed (`TaxSetup.setupIndiaTax` -> `SqliteDBWriteHelper.setupIndiaTax`)

- **Sources:**
  - `companySetup-CompanySetup_TaxSetup_ts.bundle.js` (SHA-256 `84e43cd9...207fb07`, `ev_a1bd0903...`, `ev_bafaaa1c...`): `TaxSetup.setupTax(country)` dispatches `INDIA` -> `DataInserter.setupIndiaTax()`, Gulf countries -> `setupGulfTax()`, `NEPAL` -> `setupNepaliTax()`, then writes `SETTING_TAX_SETUP_COMPLETED = '1'` to `kb_settings`.
  - `dbManager-...d32572.bundle.js` `Mod 0x50ec4` (`SqliteDBWriteHelper.setupIndiaTax` @ decoded offset `1,892,665`) + `QueryGenerator` (`file2_decoded.js` @ `74,752..81,389`).
- **Exact Indian GST Slabs Seeded:** Half-rate array `[0, 0.125, 1.5, 2.5, 6, 9, 14, 20]` (representing **0%, 0.25%, 3%, 5%, 12%, 18%, 28%, and 40%** GST slabs!):
  - For each half-rate `r` (8 iterations), inserts **4 rows into `kb_tax_code`** and **2 rows into `kb_tax_mapping`**:
    1. `IGST@{2r}%` (`tax_rate = 2r`, `tax_code_type = 0 [taxRate]`, `tax_rate_type = 3 [IGST]`)
    2. `SGST@{r}%` (`tax_rate = r`, `tax_code_type = 0 [taxRate]`, `tax_rate_type = 1 [SGST]`) -> `sgstId`
    3. `CGST@{r}%` (`tax_rate = r`, `tax_code_type = 0 [taxRate]`, `tax_rate_type = 2 [CGST]`) -> `cgstId`
    4. `GST@{2r}%` (`tax_rate = 2r`, `tax_code_type = 1 [taxGroup]`, `tax_rate_type = NULL [GST]`) -> `gstId`
    5. `kb_tax_mapping(tax_mapping_group_id = gstId, tax_mapping_code_id = sgstId)`
    6. `kb_tax_mapping(tax_mapping_group_id = gstId, tax_mapping_code_id = cgstId)`
  - After the loop, inserts **1 row**: `Exempt` (`tax_rate = 0`, `tax_code_type = 0 [taxRate]`, `tax_rate_type = 6 [Exempted]`).
  - **Total seeded rows:** **33 rows in `kb_tax_code`**, **16 rows in `kb_tax_mapping`**.

### 3.3 Initial Item Units (`kb_item_units`) and Unit Conversions (`kb_item_units_mapping`)

- **29 System Units** (`vyapar-shared-core` @ raw offset `3,051,146`):
  `1:BAGS(Bag)`, `2:BOX(Box)`, `3:BOTTLES(Btl)`, `4:BUNDLES(Bdl)`, `5:CANS(Can)`, `6:CARTONS(Ctn)`, `7:DOZENS(Dzn)`, `8:GRAMMES(Gm)`, `9:KILOGRAMS(Kg)`, `10:LITRE(Ltr)`, `11:MILILITRE(Ml)`, `12:METERS(Mtr)`, `13:NUMBERS(Nos)`, `14:PACKS(Pac)`, `15:PIECES(Pcs)`, `16:PAIRS(Prs)`, `17:QUINTAL(Qtl)`, `18:ROLLS(Rol)`, `19:SQUARE FEET(Sqf)`, `20:SQUARE METERS(Sqm)`, `21:TABLETS(Tbs)`, `22:HOUR(Hur)`, `23:DAY(Day)`, `24:UNIT(Unit)`, `25:SET(Set)`, `26:TON / METRIC TON(Ton)`, `27:CUBIC METER(Mtq)`, `28:KILOMETER(Kmt)`, `29:SERVICE(Ser)`.
- **8 Default Unit Conversions** (`vyapar-shared-core` @ raw offset `3,054,836`):
  `Kg→Gm (1000)`, `Gm→Kg (0.001)`, `Ltr→Ml (1000)`, `Ml→Ltr (0.001)`, `Kg→Qtl (0.01)`, `Qtl→Kg (100)`, `Dzn→Pcs (12)`, `Dzn→Nos (12)`.

### 3.4 Company & Firm Relationship

- One SQLite file (`.vyp`) = **one Company** (registered in `%APPDATA%\Vyaparapp\BusinessNames\company_list.json`).
- Within a company `.vyp`, `kb_firms` stores one or more legal/billing **Firms** (`firm_id` PK; default firm created post-DB-init during company onboarding, with `firm_state` and `firm_gstin_number`).
- `kb_transactions.txn_firm_id` FK references `kb_firms(firm_id)` and `kb_prefix.prefix_firm_id` scopes invoice series per firm. Place-of-supply GST vs. IGST routing reads `firm.getFirmState()` for sales-side documents (`TaxCodeCache.getTaxCodeBasedOnPlaceOfSupply`).

---

## 4. Before-and-After Sandbox Operation Verification (11 Anonymized Operations)

All 11 operations were executed sequentially against `C:\REA-Workspace\Vyapar\phase6\sandbox-static-test.db` (`PRAGMA foreign_keys = ON`) via `verify_phase6_sandbox.py`.

| Step | Anonymized Operation | Tables Mutated (Row Delta) | Party Balance (`kb_names.amount`) | Item Stock (`kb_items` qty / FIFO val) | Txn Payment Status & Current Balance |
|---|---|---|---|---|---|
| `00` | Initial KMP Seed + `setupIndiaTax` + Test Firm (Karnataka) | `kb_tax_code` +33, `kb_tax_mapping` +16, `kb_item_units` +29, `kb_item_units_mapping` +8, `kb_custom_fields` +6, `kb_names` +5 (expenses), `kb_payment_terms` +5, `kb_extra_charges` +3, `kb_paymentTypes` +2, `kb_firms` +1, `kb_item_categories` +1, `kb_party_groups` +1, `kb_settings` +7 | — | — | — |
| `01` | Create Customer (`Test Customer Alpha`, Karnataka, GSTIN `29AAACA0001A1Z1`) | `kb_names` +1 (`name_id=6`, `name_type=1`) | Alpha: `0.00` | — | — |
| `02` | Create Supplier (`Test Supplier Beta`, Maharashtra, GSTIN `27AAACB0002B1Z2`) | `kb_names` +1 (`name_id=7`, `name_type=1`) | Alpha: `0.00`, Beta: `0.00` | — | — |
| `03` | Create Item (`Test Widget A`, HSN `8471`, GST@18%, Opening Stock 10 @ ₹100) | `kb_items` +1 (`item_id=1`), `kb_item_adjustments` +1 (`item_adj_type=23`) | Alpha: `0.00`, Beta: `0.00` | `10.0` / `₹1,000.00` | — |
| `04` | Purchase Invoice `PUR-001` (Inter-state MH→KA, **IGST@18%**, qty 20 @ ₹110, 5% disc, Shipping ₹100 + ₹18 IGST, round-off `-0.20`, total `₹2,584.00`, cash paid `₹1,000.00`) | `kb_transactions` +1 (`txn_id=1`), `kb_lineitems` +1, `txn_payment_mapping` +1, `audit_trails` +1, `kb_names` upd, `kb_items` upd | Alpha: `0.00`, Beta: **`-1,584.00`** (Payable) | `30.0` / `₹3,090.00` (excl. ITC-eligible IGST) | `PUR-001`: `cur_bal=1584.00`, status=`3 (PARTIAL)` |
| `05` | Sales Invoice `INV-001` (Intra-state KA→KA, **GST@18% = CGST 9% + SGST 9%**, qty 15 @ ₹150, 10% disc, Add. CESS ₹2/u = ₹30, round-off `+0.50`, total `₹2,420.00`, cash `₹1,000.00`) | `kb_transactions` +1 (`txn_id=2`), `kb_lineitems` +1, `txn_payment_mapping` +1, `audit_trails` +1, `kb_names` upd, `kb_items` upd | Alpha: **`+1,420.00`** (Receivable), Beta: `-1,584.00` | `15.0` / `₹1,567.50` (`15 × ₹104.50` FIFO) | `INV-001`: `cur_bal=1420.00`, status=`3 (PARTIAL)` |
| `06` | Payment Received `RCP-001` (`CASHIN=3`, cash `₹1,000.00` + discount `₹20.00` = `₹1,020.00` linked to `INV-001`) | `kb_transactions` +1 (`txn_id=3`) & upd `txn_id=2`, `txn_payment_mapping` +1, `kb_txn_links` +1, `kb_names` upd | Alpha: **`+400.00`**, Beta: `-1,584.00` | `15.0` / `₹1,567.50` | `INV-001`: `cur_bal=400.00`, status=`3 (PARTIAL)`; `RCP-001`: `2 (PAID)` |
| `07` | Payment Made `PAY-001` (`CASHOUT=4`, cash `₹1,584.00` full settlement linked to `PUR-001`) | `kb_transactions` +1 (`txn_id=4`) & upd `txn_id=1`, `txn_payment_mapping` +1, `kb_txn_links` +1, `kb_names` upd | Alpha: `+400.00`, Beta: **`0.00`** | `15.0` / `₹1,567.50` | `PUR-001`: `cur_bal=0.00`, status=**`2 (PAID)`** |
| `08` | Sales Return `CN-001` (`SALE_RETURN=6`, qty 3 @ ₹150, 10% disc, GST@18%, CESS ₹6, round-off `+0.10`, total `₹484.00` credit) | `kb_transactions` +1 (`txn_id=5`), `kb_lineitems` +1, `kb_names` upd, `kb_items` upd | Alpha: **`-84.00`** (Advance/Credit), Beta: `0.00` | `18.0` / `₹1,881.00` | `CN-001`: `cur_bal=484.00`, status=`1 (UNPAID)` |
| `09` | Purchase Return `DN-001` (`PURCHASE_RETURN=7`, qty 2 @ ₹110, 5% disc, IGST@18%, round-off `+0.38`, total `₹247.00` debit) | `kb_transactions` +1 (`txn_id=6`), `kb_lineitems` +1, `kb_names` upd, `kb_items` upd | Alpha: `-84.00`, Beta: **`+247.00`** (Receivable) | `16.0` / `₹1,672.00` | `DN-001`: `cur_bal=247.00`, status=`1 (UNPAID)` |
| `10` | Expense `EXP-001` (`EXPENSE=5`, `Rent` Indirect Expense `name_id=4`, cash `₹500.00`) | `kb_transactions` +1 (`txn_id=7`), `txn_payment_mapping` +1 | Alpha: `-84.00`, Beta: `+247.00` | `16.0` / `₹1,672.00` | `EXP-001`: `cur_bal=0.00`, status=`2 (PAID)` |
| `11` | Stock Adjustment Reduce (`item_adj_type=22`, qty `1.0` damaged unit @ `₹104.50`) | `kb_item_adjustments` +1 (`item_adj_id=2`), `kb_items` upd | Alpha: `-84.00`, Beta: `+247.00` | **`15.0`** / **`₹1,567.50`** | — |

### 4.1 Post-Run Cross-Check Summary (All Assertions Passed)
- `getExpectedNameBalance` SQL vs. `kb_names.amount`: **EXACT MATCH** (`Alpha = -84.00`, `Beta = +247.00`).
- `getSelectQueryForItemExpectedData` SQL vs. `kb_items.item_stock_quantity`: **EXACT MATCH** (`15.0`).
- `getPurchaseLineItemList` + `getItemStockValue` FIFO valuation vs. `kb_items.item_stock_value`: **EXACT MATCH** (`₹1,567.50`).
- `getCashInHandAmount` SQL net cash movement: **EXACT MATCH** (`+1000 + 1000 - 1000 - 1584 - 500 = -₹1,084.00`).
- `getTransactionsTaxDetailsQuery` SQL unpivot: **EXACT MATCH** (Net Output GST `₹291.60` = CGST `₹145.80` + SGST `₹145.80`; Net Output CESS `₹24.00`; Net Input IGST `₹356.58`).

---

## 5. How to Create a Clean Live Offline Sandbox Company for Future Live Diffing

If you wish to capture a live Vyapar GUI-generated `.vyp` file for direct binary/SQLite diffing against `sandbox-static-test.db`:
1. Disconnect network / keep offline sync disabled so no test records leave the host.
2. Launch Vyapar Desktop (`VyaparApp.exe`), choose **Add Company** -> enter `Sandbox Offline Co`, Country `India`, State `Karnataka`, and complete initial GST setup.
3. Locate the generated `.vyp` file under `%APPDATA%\Vyaparapp\BusinessNames\` (path recorded in `%APPDATA%\Vyaparapp\BusinessNames\currentDB.txt`).
4. Copy the freshly created `.vyp` to `C:\REA-Workspace\Vyapar\phase6\live-initial.vyp` **before** entering transactions, then replay Operations 1–11 in the UI and copy snapshots after each step for automated SQLite diffing.

