# Phase 5 — Runtime Database Discovery & Schema Gap Report

## 1. Evidence & Artifact Provenance

| Artifact / Source | Path / Occurrence | Size / SHA-256 | REA Evidence ID | Confidence |
|---|---|---:|---|---|
| Live `vy_common.vyp` | `C:\Users\ADDU\AppData\Roaming\Vyaparapp\vy_common\vy_common.vyp` | `40,960` B / `e3fa9bd6e88e403f9428c0550c1bafd57ec3824f50cd244639d7a54367809c56` | `ev_49b8e7fb96518b0fca9b37e8425d0e72ed8429164f21a5fe955800d04e4b881b` | Observed / Exact |
| Phase 5 Extracted Bundles (7 files) | `C:\REA-Workspace\Vyapar\extracted-phase5\` | `7` verified ASAR entries | `ev_a5c43001c8c1dd1c926c0ccfe6befe25c33f0bcfdfa6f87f4997f516fde94dc8` | Observed / Exact |
| `manageCompany-manage-company_index_ts.bundle.js` | `occ_73d2d34a...` | `9,212` B / `84fc9979...6eebf3` | `ev_2f72050306cab35af6d746b5b2e6ab6bb3c713fad8611b1f4df7f87a52a4676e` | Observed / Exact |
| `connection.worker.task.bundle.js` | `occ_de948b6b...` | `12,768` B / `aef1d70e...425c5e` | `ev_2f72050306cab35af6d746b5b2e6ab6bb3c713fad8611b1f4df7f87a52a4676e` | Observed / Exact |
| `UIComponent/SwitchCompany.js` | `occ_94533d4c...` | `54,555` B / `fc435f84...9ad0cc` | `ev_2f72050306cab35af6d746b5b2e6ab6bb3c713fad8611b1f4df7f87a52a4676e` | Observed / Exact |
| `default-packages_global_dist_index_js-packages_worker_dist_index_js.bundle.js` | `occ_b7c3e032...` | `743,393` B / `024d0588...ca0658` | `ev_75bdf2f07ede10113a9d6da317aeaee0a3278045ed268fe5c50d3a538f45c175` | Observed / Exact |
| `constants-Constants_AnalyticsConstant_js-...bb5125.bundle.js` | `occ_e6adc0e4...` | `564,590` B / `dd609da2...51bf56` | `ev_75bdf2f07ede10113a9d6da317aeaee0a3278045ed268fe5c50d3a538f45c175` | Observed / Exact |
| `constants-Constants_Accounting_ChartOfAccount_...d137ef.bundle.js` | `occ_a63bf364...` | `2,275,755` B / `946464ae...2648cc` | `ev_a5c43001...` | Observed / Exact |
| `constants-Constants_db_index_ts.bundle.js` (Phase 2) | `occ_15f843c7...` | `4,170` B / `c73b2035...7559d` | `ev_afb8a25d...` | Observed / Exact |

---

## 2. Task 1 — Runtime Database Discovery

### 2.1 Path Resolution Hierarchy (Observed)
All runtime application data paths are rooted under Electron's `userData` directory (`app.getPath('userData')`), returned internally via `serviceManager.execute(ServiceName.ELECTRON_UTILITY, 'getAppUserDataPath')`:

- **Observed Windows `userData` root:** `C:\Users\<USER>\AppData\Roaming\Vyaparapp\` (verified on host: `C:\Users\ADDU\AppData\Roaming\Vyaparapp\`).
- **`STARTUP_FILES` constants** (`default-packages_global_dist_index_js-...bundle.js`, `Mod 0x1754e`, `@232,950`, `ev_75bdf2f0...`, **Observed / Exact**):
  - `BUSINESS_NAMES_DIR`: `'BusinessNames'` -> `<userData>\BusinessNames\`
  - `CURRENT_DB`: `'currentDB.txt'` -> `<userData>\BusinessNames\currentDB.txt` (stores the active company `.vyp` path, UTF-8)
  - `CURRENT_DB_BACKUP`: `'currentDB.backup.txt'` -> `<userData>\BusinessNames\currentDB.backup.txt`
  - `COMPANY_LIST`: `'CompanyList.json'` (migrated to `company_list.json` by `CompanyListMigration`)
  - `LEGACY_COMPANY_LIST`: `'FileNames.json'` / `LEGACY_COMPANY_LIST_TEMP`: `'FileNamesTemp.json'`
- **`DB` constants** (`constants-Constants_db_index_ts.bundle.js` `Mod 0xa64` & `constants-Constants_AnalyticsConstant_js-...bb5125.bundle.js` `Mod 0xa64`, `@157,562`, `ev_afb8a25d...` / `ev_75bdf2f0...`, **Observed / Exact**):
  - `CURRENT_DB_PATH`: `path.join(STARTUP_FILES.BUSINESS_NAMES_DIR, STARTUP_FILES.CURRENT_DB)` -> `BusinessNames\currentDB.txt`
  - `COMMON_DATABASE_FOLDER` / `COMMON_DATABASE_PATH`: `'vy_common'` / `'vy_common.vyp'` -> `<userData>\vy_common\vy_common.vyp` *(observed live on disk!)*
  - `SMART_CONNECT_DB_FOLDER` / `SMART_CONNECT_DB_NAME`: `'SmartConnect'` / `'smart_connect.vyp'` -> `<userData>\SmartConnect\smart_connect.vyp` *(not yet created on host; SmartConnect not initialized)*
  - `CONFIG_DATA_FOLDER`: `'.config'`
  - `ENCRYPTION_KEY_FOLDER`: `'.vp-config'` *(folder constant name only; no key material inspected)*

### 2.2 Company Registry & Switching Mechanism
- **Registry migration (`CompanyListMigration` in FILE 1 `vyapar-shared-core`, `~4,031,180`, `ev_61e58215...`, Observed / Exact):**
  - Resolves `<userData>\BusinessNames\company_list.json` (new format), falling back to migrating `CompanyList.json` and legacy `FileNames.json` (backing up old files first — observed on disk: `CompanyList_backup_1796812818778.json`).
  - If no prior company exists, atomically writes `[]` to `company_list.json` (observed on host: `company_list.json` = `[]`, `CompanyList.json` = `{}`).
- **Company validation & switching (`ManageCompany` in `manageCompany-manage-company_index_ts.bundle.js`, `Mod 0x8e58d`, `ev_2f720503...`, Observed / Exact):**
  - `ManageCompany.openCompany(company)`:
    1. Checks `isSavedCompany` against `CompanyStore.getInstance().getAll()` using normalized `companyFilePath`.
    2. Checks `fs.existsSync(companyFilePath)` (`isFileExists`).
    3. Runs `ManageCompany.ValidateDatabase(company)`: opens a temporary `@vyapar/better-sqlite3` handle on `companyFilePath`, executes `SELECT 1=1`, checks `PRAGMA user_version` (`{ simple: true }`) is non-zero, and closes the handle in `finally`.
    4. Returns action `{ task: 'OPEN', button: 'DELETE' }` if valid, `{ task: 'RENAME_DOWNLOAD' }` if sync-enabled and missing/invalid, or `{ task: 'DOWNLOAD', button: 'JOIN' }` if unsaved.
  - Screen constants (`constantsAccounting`, `Mod 0xe1480`, `@152,161`): `CHANGE_SCREEN_EVENT = 'changeURL'`, `SWITCH_COMPANY_HTML = STARTUP_PAGES.MANAGE_COMPANY`, `ENCODING_TYPE = 'utf-8'`.

### 2.3 Database Connection Initialization
- **Sync & Legacy Path:** `createDBConnection(dbPath)` (`dbManager-...d32572.bundle.js`, `Mod 0x64dc1`, `ev_dd69f390...`) and `DatabaseConnection.connect(options)` (`default-packages_database_dist_main_connections_async_worker_connection_worker_js.bundle.js`, `Mod 0x17a75`, `ev_9db12598...`) instantiate `new Database(dbPath, { readonly, fileMustExist })` via `@vyapar/better-sqlite3`, immediately execute `PRAGMA foreign_keys = ON`, inspect `PRAGMA journal_mode`, and force `PRAGMA journal_mode=DELETE` whenever WAL is active.
- **Async Worker Path (`connection.worker.task.bundle.js`, `ev_2f720503...`, Observed / Exact):**
  - Dedicated Webpack entry chunk executed in a Node `worker_threads` worker.
  - Loads `@vyapar/better-sqlite3` (`0x7efe`), `worker_threads` (`0x6e07`), `packages_global` / `packages_worker` (task ID `DB_CONNECTION = 'db-connection'`), `packages_logger`, `packages_database/common` (`ConnectionAsyncEvents`), and `packages_database/connection_worker`.
  - Serves `DATABASE.ASYNC.{INIT, CONNECT, CLOSE, GET, ALL, RUN, EXEC, PRAGMA, IN_TRANSACTION}` messages over `parentPort` for the 16 named connections (`VYAPAR*`, `GENERIC*`, `SMART_CONNECT*`, `DEVICE_DB*`).

---

## 3. Task 2 — Database Schema Gaps Resolved

### 3.1 `vy_common.vyp` & Complete `SmartQueue` Table Definitions (RESOLVED — Observed Live via REA)
Inspected read-only via REA `inspect_sqlite_database` (`ev_49b8e7fb96518b0fca9b37e8425d0e72ed8429164f21a5fe955800d04e4b881b`, SQLite `3.54.1`, UTF-8, `40,960` bytes):

1. **`smart_connect_queue`** (`9` columns, `4` explicit indexes — **resolves the Phase 4 SmartQueue column gap**):
   ```sql
   CREATE TABLE smart_connect_queue (
       id INTEGER PRIMARY KEY AUTOINCREMENT,
       item TEXT NOT NULL,
       context TEXT DEFAULT NULL,
       priority INTEGER DEFAULT NULL,
       retry_count INTEGER DEFAULT 0,
       status INTEGER DEFAULT 0,
       created_at INTEGER DEFAULT (CURRENT_TIMESTAMP),
       last_attempt_at INTEGER DEFAULT NULL,
       grp_id INTEGER DEFAULT NULL
   );
   CREATE INDEX sc_idx_priority ON smart_connect_queue(status, priority ASC, id ASC);
   CREATE INDEX sc_idx_fifo     ON smart_connect_queue(status, created_at ASC, id ASC);
   CREATE INDEX sc_idx_retry    ON smart_connect_queue(status, last_attempt_at);
   CREATE INDEX sc_idx_grp_id   ON smart_connect_queue(grp_id);
   ```
2. **`smart_queue_group`** (`6` columns):
   ```sql
   CREATE TABLE smart_queue_group (
       id INTEGER PRIMARY KEY AUTOINCREMENT,
       count INTEGER NOT NULL,
       media_path TEXT NOT NULL,
       success_count INTEGER DEFAULT 0,
       error_count INTEGER DEFAULT 0,
       created_at INTEGER DEFAULT (CURRENT_TIMESTAMP)
   );
   ```
3. **`configuration`** (`4` columns, `UNIQUE(key)` -> `sqlite_autoindex_configuration_1`):
   ```sql
   CREATE TABLE configuration (
       key TEXT NOT NULL UNIQUE,
       value TEXT,
       created_at INTEGER DEFAULT (CURRENT_TIMESTAMP),
       updated_at INTEGER
   );
   ```

### 3.2 Recovered Database Enum Tables (Observed / Exact)

| Enum | Source Bundle & Module | Evidence ID | Values |
|---|---|---|---|
| **`TxnStatus`** (`kb_transactions.txn_status`) | `constantsAccounting` `Mod 0xd8131` (`@621,244`) | `ev_a5c43001...` | `TXN_OPEN = 1`, `TXN_ORDER_OPEN = 2`, `TXN_ORDER_INPROGRESS = 3`, `TXN_ORDER_COMPLETE = 4`, `TXN_ORDER_PARTIAL_OPEN = 5` |
| **`TxnPaymentStatus`** (`kb_transactions.txn_payment_status`) | `constantsAccounting` `Mod 0x32200` (`@624,447`) | `ev_a5c43001...` | `OVERDUE = -1`, `UNPAID = 1`, `PARTIAL = 2`, `PAID = 3`, `CANCELLED = 4`, `OVERDUE_BY_30_DAYS = 5`, `OVERDUE_BY_60_DAYS = 6`, `OVERDUE_BY_90_DAYS = 7` |
| **`NameType`** (`kb_names.name_type`) | `constantsAccounting` `Mod 0xc2424` (`@486,715`) | `ev_a5c43001...` | `NAME_TYPE_PARTY = 1`, `NAME_TYPE_EXPENSE = 2`, `NAME_TYPE_INCOME = 3` (`DEFAULT_GROUPID = 1`, `SAMPLE_TRANSACTION_ID = -99999`) |
| **`NameSubType`** (`kb_names.name_sub_type`) | FILE 1 KMP `_0x6c43eb` (Phase 4) | `ev_61e58215...` | `GENERAL = 0`, `CREDITOR = 1`, `DEBTORS = 2` |
| **`NameCustomerType`** (`kb_names.name_customer_type`) | `constantsAccounting` `Mod 0x92130` (`@486,295`) | `ev_a5c43001...` | `UNREGISTERED = 0`, `REGISTERED_NORMAL = 1`, `REGISTERED_COMPOSITE = 2` |
| **`ItemType`** (`kb_items.item_type`) | `constantsAccounting` `Mod 0x9d688` (`@445,864`) | `ev_a5c43001...` | `ITEM_TYPE_INVENTORY = 1`, `ITEM_TYPE_EXPENSE = 2`, `ITEM_TYPE_SERVICE = 3`, `ITEM_TYPE_INCOME = 4`, `ITEM_TYPE_FIXED_ASSET = 5`; `ITEM_TXN_TAX_INCLUSIVE = 1`, `ITEM_TXN_TAX_EXCLUSIVE = 2` |
| **`CHEQUE_STATUS`** (`kb_cheque_status.cheque_current_status`) | `constantsAccounting` `Mod 0x58f74` (`@170,319`) | `ev_a5c43001...` | `REOPENED = 1`, `DEPOSITED = 2`, `WITHDRAWN = 3` |
| **`KB_ADDRESS_TYPES`** (`kb_address.address_type`) | FILE 1 KMP `Mod 0x81c20` (Phase 4) | `ev_61e58215...` | `SHIPPING = 1`, `BILLING = 2` |

### 3.3 Remaining Unresolved Schema Gap Items (Not Guessed)
- **`TxnSubType` numeric values (`kb_transactions.txn_sub_type`):** Named keys `TXN_SUB_TYPE_POS_SALE`, `TXN_SUB_TYPE_MPOS_SALE`, and `invoice` are observed in `bizLogic.js` `Mod 0xddd28` (`@140,529`, `@146,816`, `@167,793`), with default `0` (`this.txnSubType = 0` at `@105,464`). The exporting constant module (`_0x34cb82`) resides in an unextracted chunk outside these 7 bundles; exact numeric values for POS/MPOS subtypes are **not guessed** and remain recorded in `unresolved-questions.md`.
- **Legacy `Queries` (`0x2d03`) `DB_TABLE_*` aliases:** Module `0x2d03` was not located inside `dbManager-...d32572.bundle.js`, `constantsAccounting`, `constantsAnalytics`, or `packagesGlobal`. All 84 authoritative SQLite table names are already verified from KMP's `createCompanyDatabase()`, while legacy alias mapping for `DB_TABLE_URP_ROLES` / `DB_TABLE_URP_RESOURCES` / `DB_TABLE_URP_PERMISSIONS` (vs. `urp_users`, `urp_activity`, `urp_item_category_access`) remains open.
- **Legacy DB Migration Indexes:** Static inspection of `DBMigrations` (`DB_VERSION_17..111`) inside `dbManager-...d32572.bundle.js` confirmed `0` `CREATE INDEX` strings in that bundle; fresh databases created at `user_version = 111` create `0` explicit secondary indexes (`35` `UNIQUE` auto-indexes + PKs + 1 View).

