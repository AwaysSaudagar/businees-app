# Phase 5 — Business Logic & Domain Architecture Findings

All findings below are **Observed / High** directly from `bizLogic-...db3159.bundle.js` (`ev_a5c43001...`), `constantsAccounting-...d137ef.bundle.js` (`ev_a5c43001...`), `dbManager-...d32572.bundle.js` (`ev_dd69f390...`), and `QueryGenerator-...52c9b3.bundle.js` (`ev_feb40eca...`).

---

## 1. Unified Polymorphic Transaction Engine (`BaseTransaction` + `TransactionFactory`)
- **Pattern:** Vyapar implements all transactional documents (Sale, Purchase, Sale Return, Purchase Return, Payment-In, Payment-Out, Expense, Orders, Estimates, Proforma, Delivery Challan, Fixed Asset Sale/Purchase, Job Work Out) through one base class **`BaseTransaction` (`Mod 0xddd28`, `294` methods)** and lightweight per-type subclasses (`SaleTransaction 0xbfc86`, `PurchaseTransaction 0xe6676`, `SaleReturnTransaction 0x8668c`, `PurchaseReturnTransaction 0x24ebc`, `CashInTransaction 0x72bb6`, `CashOutTransaction 0xdf34f`, `ExpenseTransaction 0x1fb73`), resolved via **`TransactionFactory.getTransactionObject(txnType)` (`Mod 0xad543`)**.
- **Orchestration sequence in `BaseTransaction.handleAddTransaction` (`@146,816`):**
  1. Resolves Terms & Conditions (`terms_and_conditions` — POS sales bypass DB T&C lookup and inject `getPosTermsAndConditionsText()` with `tncId = null`).
  2. Optionally creates `repeat_invoice_template` (`createModelAndAddRepeatInvoiceTemplate`).
  3. Persists header row into `kb_transactions` (`createModelAndAddTransaction`).
  4. Persists split payment methods into `txn_payment_mapping` (`addPaymentTypeRowsToDB`).
  5. Persists invoice-to-payment / bill-to-bill links into `kb_txn_links` (`createTransactionLinks`).
  6. Loops over `this.lineItems` calling `BaseLineItem.addLineItems(...)`, which inserts into `kb_lineitems`, updates item unit defaults/prices/MRP/party-wise item rates (`kb_party_item_rate`), updates batch/serial tracking, and updates `kb_items` stock quantity & FIFO value.
  7. For `TXN_TYPE_SALE`, optionally registers `party_item_service_reminder` (`addPartyServiceReminder`) and enables service reminders on `kb_items`.
  8. Inserts custom fields (`kb_udf_values` via `addUdfValues`).
  9. Updates party denormalized balance (`NameLogic.updateNameBalance`).
  10. Logs URP activity (`urp_activity`) and writes versioned audit trail (`audit_trails` via `saveAuditTrails` -> `logTransactionChanges`).
  11. For `TXN_TYPE_PURCHASE` / `TXN_TYPE_PURCHASE_ORDER`, persists user preference `SETTING_INCLUSIVE_TAX_ON_INWARD_TXN` in `kb_settings`.

---

## 2. Transaction Boundaries & Dual Legacy/KMP Locking (`TransactionLifecycle`)
- **Source:** `bizLogic.js` `Mod 0x58384` (`@1,031,500–1,035,000`, `ev_a5c43001...`, **Observed / Exact**).
- **`TransactionLifecycle.begin()`** executes **4 explicit pre-flight guards** before invoking `SQLiteTransactionRunner.begin()`:
  1. `isKmpSharedTransactionActive()` -> rejects with `ERROR_KMP_TXN_IN_PROGRESS` (`"Legacy BeginTransaction blocked: a shared (KMP) transaction is in progress"`).
  2. `checkIfSqliteIsBusy()` -> rejects with `ERROR_DB_BEGIN_FAILED`.
  3. `isDBInTransaction()` -> rejects with `ERROR_DB_IN_TRANSACTION`.
  4. `TransactionState.getIsBeginInProgress()` -> rejects with `ERROR_DB_BEGIN_IN_TRANSACTION`.
- **`TransactionLifecycle.commit()`** calls `SQLiteTransactionRunner.commit()`, automatically calls `rollback()` if commit fails, and resets `TransactionState.setIsBeginInProgress(false)`.
- **Implication for Rebuilding:** Nested transactions are **explicitly forbidden** in Vyapar's legacy JS layer; all multi-table mutations must execute within a single outer transaction boundary (and coordinate with KMP if a shared core is used).

---

## 3. Exact Party Balance Sign Convention (`NameLogic.updateAmount` / `deleteAmount`)
- **Source:** `bizLogic.js` `Mod 0x1fefa` (`@844,558`, `ev_a5c43001...`, **Observed / Exact**).
- **`kb_names.amount` sign convention:**
  - **Positive (`> 0`) = Receivable** (Customer owes the business).
  - **Negative (`< 0`) = Payable** (Business owes the supplier).
- **Exact Delta Formula per `txn_type`** (derived directly from reversing `deleteAmount` at `@844,558`):
  - **Increases `kb_names.amount` (more receivable / less payable):**
    - `TXN_TYPE_SALE (1)`, `TXN_TYPE_SALE_FA (60)`, `TXN_TYPE_ROPENBALANCE (5)`, `TXN_TYPE_PURCHASE_RETURN (23)`: **`+ balanceAmount`**
    - `TXN_TYPE_CASHOUT (4)`: **`+ (cashAmount + discountAmount)`**
    - `TXN_TYPE_PARTY_TO_PARTY_TRANSFER_PAID (51)`, `TXN_TYPE_JE_PARTY_PAID (82)`: **`+ cashAmount`**
  - **Decreases `kb_names.amount` (less receivable / more payable):**
    - `TXN_TYPE_PURCHASE (2)`, `TXN_TYPE_EXPENSE (7)`, `TXN_TYPE_PURCHASE_FA (61)`, `TXN_TYPE_JOB_WORK_OUT (71)`, `TXN_TYPE_POPENBALANCE (6)`, `TXN_TYPE_SALE_RETURN (21)`: **`- balanceAmount`**
    - `TXN_TYPE_CASHIN (3)`: **`- (cashAmount + discountAmount)`**
    - `TXN_TYPE_PARTY_TO_PARTY_TRANSFER_RECEIVED (50)`, `TXN_TYPE_JE_PARTY_RECEIVED (81)`: **`- cashAmount`**
- **Opening balance design:** Opening balances are **not** merely stored in `kb_names.amount`; `NameLogic.saveNewName` creates an actual `UNPAID` transaction (`TXN_TYPE_ROPENBALANCE = 5` or `TXN_TYPE_POPENBALANCE = 6`) in `kb_transactions` so opening balances participate in bill-to-bill payment linking (`kb_txn_links`) and party ledger statements.

---

## 4. Stock Quantity Updates & FIFO Inventory Valuation (`ItemLogic`)
- **Stock Quantity Delta (`ItemLogic.updateItemStockQuantity`, `@694,213`, Observed / Exact):**
  - Reads current DB stock via `getItemStockQuantityFromDbByItemId(itemId)` and rounds with `trimQuantityToMaxDecimalPlace`.
  - **Stock Decrement (`stock - qty`):** `TXN_TYPE_SALE (1)`, `TXN_TYPE_PURCHASE_RETURN (23)`, `TXN_TYPE_SALE_FA (60)`.
  - **Stock Increment (`stock + qty`):** `TXN_TYPE_PURCHASE (2)`, `TXN_TYPE_SALE_RETURN (21)`, `TXN_TYPE_PURCHASE_FA (61)`.
  - **Reserved Stock Only (`reservedQty += qty`):** `TXN_TYPE_DELIVERY_CHALLAN (30)`, `TXN_TYPE_SALE_ORDER (24)`.
  - **No Stock Change:** `TXN_TYPE_PURCHASE_ORDER (28)`, `TXN_TYPE_ESTIMATE (27)`, `TXN_TYPE_PROFORMA (83)`, `TXN_TYPE_CANCELLED_SALE (65)`.
- **FIFO Inventory Valuation Algorithm (`ItemLogic.updateItemStockValue`, `@695,899`, Observed / Exact):**
  1. If `itemStockQuantity <= 0.000004`, sets `itemStockValue = 0`.
  2. Fetches purchase/inward layers via `getPurchaseLineItemList(itemId, stockQty)` — the 3-way `UNION ALL` in `QueryGenerator` `Mod 0x55172` (`@17,069`: Purchases `txn_type = 2` + `ADJ_ADD`/`ADJ_MANUFACTURE` + `ADJ_OPENING`, ordered `txn_date DESC, txn_id DESC`).
  3. Walks from newest inward layer backwards, allocating remaining `stockQty` against each layer's `quantity + free_quantity` (`getTotalQuantityIncludingFreeQuantity`) and pricing proportionally from `itemPurchaseAmount` (or `atPrice` for adjustments; if an adjustment lacks a non-negative `atPrice`, falls back to the latest purchase price on or before the adjustment date).
  4. Any leftover quantity beyond all recorded inward layers is valued at the earliest purchase unit cost, or finally `itemPurchaseUnitPrice * remainingQty`.
  5. Writes the computed `itemStockValue` back to `kb_items`.

---

## 5. Audit Trails, Role Permissions (URP) & In-Memory Caches
- **Role-Based Access Control (URP):** Every major write entry point (`saveNewName`, `SaveNewItem`, `addItem`, `addLineItems`, `addItemAdjustment`) gates execution via `UrpRoleAccessHelper.canAdd(...)` / `hasModifyItemAccess(...)`, throwing `TaskStatusError(ERROR_URP_ACCESS_ERROR)` on denial.
- **Audit Trail Serialization (`audit_trails`):** Uses compact JSON field-key mappings per audit trail group (observed in `constantsAccounting` `Mod 0x58f74`, `Mod 0x6ccd`, `Mod 0x43252`, `Mod 0xf24e9` — e.g. `des` = description, `fm` = firm, `tdt` = txnDate, `tamt` = txnAmount, `cr` = currency), versioned per `txn_id` via `version_number` and restorable from `recycle_bin` (`restoreTxnAuditTrailsFromRecycleBin`).
- **Write-Through Caches:** Domain logic keeps `NameCache` and `ItemCache` synchronized after every mutation (`updateNameCache`, `updateItemCache`, `reloadItemCache`).

