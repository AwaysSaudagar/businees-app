# Phase 6 — Workstream 3: Exact Database Write Operations

## 1. Architectural Pattern & Transaction Boundaries

| Layer | Implementation Pattern | Source & Offset | Evidence ID |
|---|---|---|---|
| **Transaction Boundary Guard** | `DBOpsHelper.executeWriteQuery` rejects any write unless `_0x121a1a.getIsBeginInProgress() === true` (`"Not executed from TaskManager"`). Every business workflow runs inside `BEGIN TRANSACTION` ... `COMMIT` / `ROLLBACK` via `TaskManager`. | `dbManager_main.js` `Mod 0xade5f` @ `947,409` | Phase 5 `dbManager` / `ev_a1bd0903...` |
| **Legacy Write Helpers (`SqliteDBWriteHelper`)** | Uses string-interpolated SQL via `.concat(...)` with `escapeStringForDBInsertion(...)` and `numberToDbAmountLiteral(...)`, routed through `DBOpsHelper.insert / update / deleteRow`. | `dbManager_main.js` `Mod 0x50ec4` (`1,731,999..1,967,576`) + `file2_decoded.js` | `ev_a1bd0903...` / Phase 3 `phase3-schema2-evidence.json` |
| **Modern TypeScript DALs (`AuditTrailsDAL`, SQR/EDC Payment Mapping)** | Uses structured `ContentValues` + parameterized `?` `whereClause` + `whereArgs` array (`syncQuery: true`). | `dbManager_main.js` `Mod 0x742a6` (`3,738..16,145`), `@2,041,479`, `@2,043,705` | `ev_a1bd0903...` |

---

## 2. Core Write SQL Catalog

### 2.1 `TransactionModel` — Insert, Update, Delete & Status/Balance Mutations

#### A. Create Transaction (`SqliteDBWriteHelper.createTransactionRecord` @ `1,770,291` -> `TxnQueryGen.getInsertQueryForTransaction` @ `2,095,788`)
- **Affected Table:** `kb_transactions` (PK: `txn_id` AUTOINCREMENT; FKs: `txn_name_id -> kb_names`, `txn_firm_id -> kb_firms`, `txn_tax_id / ac1..3_tax_id -> kb_tax_code`, `txn_tcs_tax_id -> kb_tcs_tax_rates`, `txn_tds_tax_id -> tds_tax_rates`, `txn_prefix_id -> kb_prefix`, `store_id -> kb_stores`, `currency_id -> currencies`).
- **Exact SQL (86 columns populated):**
```sql
INSERT INTO kb_transactions (
  txn_date_created, txn_date_modified, txn_name_id, txn_category_id,
  txn_cash_amount, txn_balance_amount, txn_type, txn_date, txn_time, txn_due_date,
  txn_description, txn_image_id, txn_discount_percent, txn_tax_percent,
  txn_discount_amount, txn_tax_amount, txn_ref_number_char,
  txn_payment_type_id, txn_payment_reference, txn_status,
  txn_ac1_amount, txn_ac2_amount, txn_ac3_amount,
  txn_firm_id, txn_prefix_id, txn_sub_type, txn_tax_id,
  txn_custom_field, txn_display_name, txn_reverse_charge,
  txn_place_of_supply, txn_country, txn_round_off_amount, txn_itc_applicable,
  txn_po_date, txn_po_ref_number, txn_return_date, txn_return_ref_number,
  txn_eway_bill_number, txn_current_balance, txn_payment_status, txn_payment_term_id,
  txn_tax_inclusive, txn_billing_address, txn_shipping_address,
  txn_eway_bill_api_generated, txn_eway_bill_generated_date,
  created_by, updated_by, txn_online_order_id,
  txn_tcs_tax_id, txn_tcs_tax_amount, txn_tds_tax_id, txn_tds_tax_amount,
  txn_paymentgateway_paymenttype_id, txn_paymentgateway_payment_txn_id,
  txn_paymentgateway_link, txn_paymentgateway_qr, txn_einvoice_qr, txn_irn_number,
  ac1_name, ac2_name, ac3_name, ac1_sac_code, ac2_sac_code, ac3_sac_code,
  ac1_tax_id, ac2_tax_id, ac3_tax_id,
  ac1_tax_amount, ac2_tax_amount, ac3_tax_amount,
  ac1_itc_applicable, ac2_itc_applicable, ac3_itc_applicable,
  store_id, txn_discount_type, loyalty_amount, mobile_no, icf_names,
  cancelled_einvoice_date, latitude, longitude, additional_details_json,
  tnc_id, currency_id, exchange_rate
) VALUES ( /* 86 formatted values from TransactionModel getters */ );
```
- **Critical Default/Mapping Observations (`@2,095,788`):**
  - `txn_payment_type_id` is explicitly inserted as `NULL` and `txn_payment_reference` as `''` because payments moved to `txn_payment_mapping` in DB v82 (`@757,877`).
  - `txn_status` defaults to `TXN_OPEN (1)`; `txn_payment_status` defaults to `UNPAID (1)`; `txn_tax_inclusive` defaults to `ITEM_TXN_TAX_EXCLUSIVE (2)`; `txn_itc_applicable` defaults to `ITC_ELIGIBLE (0)`.
  - `txn_cash_amount`, `txn_balance_amount`, `txn_current_balance` are formatted with `numberToDbAmountLiteral(...)`.
  - **Confidence:** High (Observed).

#### B. Update Transaction (`SqliteDBWriteHelper.UpdateTransactionRecord` @ `1,772,943`)
```sql
UPDATE kb_transactions
SET txn_name_id = <nameId>, txn_cash_amount = <cash>, txn_category_id = <catId>,
    txn_balance_amount = <bal>, txn_type = <type>, txn_date = '<dt>', txn_time = '<tm>',
    txn_due_date = '<due>', txn_description = '<desc>', txn_date_modified = '<now>',
    txn_discount_amount = <discAmt>, txn_tax_percent = <taxPct>, txn_discount_percent = <discPct>,
    txn_tax_amount = <taxAmt>, txn_ref_number_char = '<ref>',
    txn_ac1_amount = <ac1>, txn_ac2_amount = <ac2>, txn_ac3_amount = <ac3>,
    ..., txn_current_balance = <curBal>, txn_payment_status = <payStatus>,
    txn_tcs_tax_id = <tcsId>, txn_tcs_tax_amount = <tcsAmt>,
    txn_tds_tax_id = <tdsId>, txn_tds_tax_amount = <tdsAmt>, ...
WHERE txn_id = <txnId>;
```

#### C. Delete Transaction & Cascade Dependencies (`deleteTransactionRecord` @ `1,857,485`, `deleteDependenciesOfTransaction` @ `1,916,273`)
```sql
DELETE FROM kb_transactions WHERE txn_id = <txnId>;
```
- **Side Effects:** Preceded by `deleteLineItemsByTxnId`, `queryToDeletePayments` (`txn_payment_mapping`), `deleteChequeForTxn`, `deleteLinkedTransactions`, stock/batch/serial reversal, party balance reversal, and `AuditTrailsDAL` recording/deletion.

#### D. Update Current Balance & Payment Status (`TxnQueryGen.getQueryToUpdateTransactionCurrentbalance` @ `2,141,972`)
```sql
UPDATE kb_transactions
SET txn_current_balance = <numberToDbAmountLiteral(newBalance)>,
    txn_payment_status  = <newPaymentStatus>
WHERE txn_id = <txnId>;
```

#### E. Update Order/Document Status (`TxnQueryGen.getUpdateQueryForUpdateStatusByTxnIds` @ `2,094,464`)
```sql
UPDATE kb_transactions SET txn_status = <status> WHERE txn_id IN (<txnIds...>);
```

---

### 2.2 `LineItemModel` — Insert & Delete (`kb_lineitems`)

- **Create (`SqliteDBWriteHelper.createLineItemRecord` @ `1,787,601` -> `LineItemQueryGenerator.getInsertQueryForLineItem`, `file2_decoded.js` @ `45,538`):**
```sql
INSERT INTO kb_lineitems (
  lineitem_txn_id, item_id, quantity, priceperunit, total_amount,
  lineitem_tax_amount, lineitem_discount_amount, lineitem_unit_id,
  lineitem_unit_mapping_id, lineitem_tax_id, lineitem_mrp, lineitem_batch_number,
  lineitem_expiry_date, lineitem_manufacturing_date, lineitem_serial_number,
  lineitem_count, lineitem_description, lineitem_additional_cess,
  lineitem_itc_applicable, lineitem_size, lineitem_ist_id,
  lineitem_free_quantity, lineitem_discount_percent, lineitem_discount_type,
  lineitem_fa_cost_price, lineitem_txn_po_ref_number, lineitem_ref_id,
  icf_values, tax_basis
) VALUES ( /* LineItemModel getters */ );
```
- **Delete Single / By Transaction (`deleteLineItem` @ `1,789,476`, `deleteLineItemsByTxnId` @ `1,793,750`):**
```sql
DELETE FROM kb_lineitems WHERE lineitem_id = <lineItemId> [AND lineitem_txn_id = <txnId>];
DELETE FROM kb_lineitems WHERE lineitem_txn_id = <txnId>;
```
- **Side Effects:** Inventory stock quantity (`kb_items.item_stock_quantity`), batch current qty (`changeBatchCurrentQuantity` @ `1,788,448`), and serial qty (`updateSerialNumberQuantity` @ `1,744,511`) are updated by `BaseLineItem` / `ItemLogic` inside the same `TaskManager` transaction.

---

### 2.3 `ItemModel` & Stock Adjustments (`kb_items`, `kb_item_adjustments`)

- **Create Item (`createItemRecord` @ `1,749,333` -> `ItemQueryGenerator.getInsertQueryForItem`, `file2_decoded.js` @ `27,956`):** Inserts into `kb_items` (35+ columns including `item_name`, `item_sale_unit_price`, `item_purchase_unit_price`, `item_stock_value`, `item_min_stock_quantity`, `item_type`, `category_id`, `base_unit_id`, `secondary_unit_id`, `unit_mapping_id`, `item_code`, `item_hsn_sac_code`, `item_tax_id`, `item_tax_type`, `item_tax_type_purchase`, `item_additional_cess_per_unit`, `item_mrp`, `item_wholesale_price`, `tax_basis`).
- **Update Item (`updateItemRecord` @ `1,761,174`):** Updates `kb_items` including `item_stock_quantity` and `item_stock_value` (forced to `0` for `ITEM_TYPE_EXPENSE` / `ITEM_TYPE_INCOME`).
- **Stock Quantity Reconciliation (`fixItemStockQuantity` @ `1,887,692`):**
```sql
UPDATE kb_items
SET item_stock_quantity = <expectedQty> [, item_catalogue_status = 1]
WHERE item_id = <itemId>;
```
- **Create Stock Adjustment (`createItemAdjRecord` @ `1,794,093` -> `file2_decoded.js` @ `36,484`):**
```sql
INSERT INTO kb_item_adjustments (
  item_adj_item_id, item_adj_type, item_adj_quantity, item_adj_date,
  item_adj_description, item_adj_atprice, item_adj_ist_id,
  item_adj_unit_id, item_adj_unit_mapping_id, item_adj_mfg_adj_id,
  item_adj_ist_type, item_adj_txn_id [, store_id]
) VALUES ( /* ItemAdjustmentModel getters */ );
```
  - `item_adj_type` codes: `21 = ADJ_ADD`, `22 = ADJ_REDUCE`, `23 = ADJ_OPENING`, `30 = ADJ_MANUFACTURE`, `31 = ADJ_CONSUMPTION`, `10 = ADJ_OPENING_FA`.

---

### 2.4 `NameModel` — Party Creation, Update & Balance Mutation (`kb_names`)

- **Create Party (`createNameRecord` @ `1,738,095` -> `getInsertQueryForParty` @ `2,051,394`):** Inserts `full_name`, `phone_number`, `email`, `amount`, `credit_limit_enabled`, `credit_limit`, `address`, `pincode`, `name_shipping_pincode`, `name_type`, `name_sub_type`, `name_group_id`, `name_state`, `name_country`, `name_gstin_number`, `name_shipping_address`, `name_customer_type`, `name_expense_type`, `party_billing_name`, `name_business_identifier_json`.
- **Direct Party Balance Update (`updateNameBalanceByNameId` @ `1,767,794` & `fixNameBalances` @ `1,889,139`):**
```sql
UPDATE kb_names SET amount = <Number(newBalance)> WHERE name_id = <nameId>;
```
- **Sign Convention & Balance Delta Rules (verified in `getExpectedNameBalance` @ `1,502,034` and `getPartyBeginningBalanceForStatement` @ `1,384,467`):**
  - **`amount > 0` = Receivable** (Party owes the business); **`amount < 0` = Payable** (Business owes the party).

| Transaction Type | Code | Delta Applied to `kb_names.amount` |
|---|---|---|
| `SALE`, `SALE_FA`, `PURCHASE_RETURN`, `ROPENBALANCE` | `1, 40, 7, 13` | `+ txn_balance_amount` |
| `PURCHASE`, `PURCHASE_FA`, `JOB_WORK_OUT`, `EXPENSE`, `SALE_RETURN`, `POPENBALANCE` | `2, 41, 69, 5, 6, 12` | `- txn_balance_amount` |
| `CASHIN` (Payment In) | `3` | `- (txn_cash_amount + txn_discount_amount)` |
| `CASHOUT` (Payment Out) | `4` | `+ (txn_cash_amount + txn_discount_amount)` |
| `PARTY_TO_PARTY_TRANSFER_RECEIVED`, `JE_PARTY_RECEIVED` | `35, ...` | `- txn_cash_amount` |
| `PARTY_TO_PARTY_TRANSFER_PAID`, `JE_PARTY_PAID`, `JOURNAL_ENTRY` | `34, ...` | `+ txn_cash_amount` |

---

### 2.5 Payment Mapping (`txn_payment_mapping`)

- **Insert (`@2,145,434`):**
```sql
INSERT INTO txn_payment_mapping (
  payment_id, cheque_id, txn_id, amount, payment_reference,
  sqr_txn_id, edc_payment_status, edc_payment_txnId,
  edc_payment_mode, edc_payment_initiationId, edc_card_last_digits
) VALUES ( /* payment row values */ );
```
- **Update (Parameterized `?`, `@2,041,479` & `@2,043,705`):**
  - `UPDATE txn_payment_mapping SET ... WHERE id = ?` (args: `[mappingId]`)
  - `UPDATE txn_payment_mapping SET ... WHERE txn_id = ? AND payment_id = ?` (args: `[txnId, paymentId]`)
- **Delete on Edit/Delete (`queryToDeletePayments` @ `2,149,230`):**
```sql
DELETE FROM txn_payment_mapping WHERE txn_id = <txnId>;
```
- **Side Effects:** Supports split payments (e.g., partial Cash `payment_id=1` + Bank `payment_id>2` + Cheque `payment_id=2` linked via `cheque_id -> kb_cheque_status.cheque_id`). Cash-in-hand and Bank balance reports aggregate strictly from `txn_payment_mapping.amount`, NOT from legacy `kb_transactions.txn_payment_type_id`.

---

### 2.6 Transaction Linking & Settlement (`kb_txn_links`, `txn_current_balance`, `txn_payment_status`)

- **Insert Link (`SqliteDBWriteHelper.createTransactionLinksRecord` @ `1,751,123`):**
```sql
INSERT INTO kb_txn_links (
  txn_links_txn_1_id, txn_links_txn_2_id, txn_links_amount,
  txn_links_txn_1_type, txn_links_txn_2_type, txn_links_closed_txn_ref_id
) VALUES (<txn1Id>, <txn2Id>, <linkedAmount>, <txn1Type>, <txn2Type>, <closedRefId>);
```
- **Delete Link (`deleteTransactionLinkByLinkId` @ `1,797,005`, `deleteLinkedTransactions` @ `1,796,342`):**
  - Deletes rows from `kb_txn_links` (bill-to-bill payment settlement) or `kb_linked_transactions` (document conversions like Order -> Invoice: `DELETE FROM kb_linked_transactions WHERE txn_source_id = '<id>' OR txn_destination_id = '<id>'`).
- **Exact `txn_payment_status` State Machine (`BaseTransaction.setPaymentStatusBasedOnAmount`, `bizLogic.js` @ `133,069`):**
  - Let `eps = getPaymentStatusEpsilon()` (`0.000001` in DB migration `@890,559`), `bal = getBalanceAmountWithDecimal(txn_current_balance)`, `tot = getBalanceAmountWithDecimal(totalAmount)`.
  - **`UNPAID (1)`:** `bal > eps` AND `|tot - bal| < eps` (nothing paid or linked yet).
  - **`PARTIAL (3)`:** `bal > eps` AND `|tot - bal| >= eps` (partial cash paid at invoice time or partial settlement linked via `kb_txn_links`).
  - **`PAID (2)`:** `bal <= eps` (fully paid or settled).
  - **Runtime Computed Status (`OVERDUE` / `CANCELLED`):** Computed on read in `getTransactionsByTxnTypesAndDate` (`@1,428,721`): if `txn_type = 65` -> `CANCELLED`; else if `billToBillEnabled && paymentTermEnabled && txn_balance_amount > 0 && txn_due_date < CURRENT_DATE && txn_payment_status != PAID` -> `OVERDUE`.
- **Settlement Side Effects:** When linking a `CASHIN` (`3`) or `CASHOUT` (`4`) of `linkedAmount` to an invoice:
  1. Insert row in `kb_txn_links` with `txn_links_amount = linkedAmount`.
  2. Decrement target invoice `txn_current_balance` by `linkedAmount` and recompute `txn_payment_status` (`UNPAID -> PARTIAL -> PAID`) via `getQueryToUpdateTransactionCurrentbalance`.
  3. Decrement source payment `txn_current_balance` (unused advance) by `linkedAmount` and update its `txn_payment_status`.

---

### 2.7 Audit Trail Persistence (`AuditTrailsDAL`, `Mod 0x742a6` @ `3,738..16,145`)

- **Save (`AuditTrailsDAL.saveAuditTrails`):** Uses parameterized `ContentValues` insert into `audit_trails`:
  - Columns: `txn_id` (Number), `audit_trail_group` (Number, groups `1..16` by entity family), `version_number` (Number, `maxVersion + 1`), `view_changelog` (Number), `change_logs` (JSON string of compact field keys e.g. `rval`, `tcsa`, `tdsa`, `taxi`, `tid`, `csh`, `tdt`), `device_id` (String, `NOT NULL`), `device_info` (String), `created_at` (String timestamp), optional `user_id` (Number).
- **Delete (Parameterized `?`):**
```sql
DELETE FROM audit_trails WHERE txn_id = ? AND audit_trail_group = ?;
-- Batch delete:
DELETE FROM audit_trails WHERE txn_id IN ? AND audit_trail_group = ?;
```
- **Confidence:** High (Observed; `audit_trails.device_id NOT NULL` constraint also verified directly during sandbox SQLite execution).

