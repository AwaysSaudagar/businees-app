# Phase 6 — Workstream 4: Financial and GST Reporting SQL

All read-only report queries below were recovered verbatim from `dbManager-...d32572.bundle.js` (`Mod 0x4897 SqliteDBReadHelper`, `Mod 0x737a1 TxnQueryGen`) and `dbManager-...52c9b3.bundle.js` (`file2_decoded.js`). No report SQL has been inferred from table names alone; where higher-level UI report containers perform secondary JS aggregation on top of these SQL datasets, that boundary is explicitly noted.

---

## Shared Core Transaction Query: `getTransactionsByTxnTypesAndDate` (`dbManager_main.js` @ `1,428,721`)

Used as the primary SQL engine for **Party Statement**, **Day Book**, **Cash Flow**, **GSTR-1**, **GSTR-2**, and **GSTR-3B**:

```sql
SELECT * FROM (
  SELECT TT.*, KP.*, KN.full_name,
    CUR.id AS currencyId, CUR.symbol AS currencySymbol, CUR.currency_uid AS currencyUid,
    ta.einvoice_id AS einvoiceId, ta.einvoice_status AS einvoiceStatus, ta.einvoice_metadata AS einvoiceMetadata,
    [TPM.amount, TPM.edc_payment_status, TPM.edc_payment_txnId, TPM.edc_payment_mode, TPM.payment_id,]
    [KPT.paymentType_name, KPT.paymentType_id,]
    CASE WHEN TT.txn_current_balance <= 0 OR TT.txn_type = 65 THEN '' ELSE TT.txn_due_date END AS computed_due_date,
    CASE WHEN TT.txn_type = 65 THEN <CANCELLED>
         WHEN (<billToBill && paymentTerm> AND TT.txn_balance_amount > 0
               AND TT.txn_due_date < CURRENT_DATE AND TT.txn_payment_status != <PAID>) THEN <OVERDUE>
         ELSE TT.txn_payment_status END AS computed_payment_status,
    ROUND_TRAILING(TT.txn_balance_amount + TT.txn_cash_amount + TT.loyalty_amount) AS computed_total_amount,
    ROUND_TRAILING(TT.loyalty_amount) AS rounded_loyalty_amount,
    ROUND_TRAILING(TT.txn_current_balance) AS rounded_txn_current_balance,
    (IFNULL(KP.prefix_value, '') || IFNULL(TT.txn_ref_number_char, '')) AS full_invoice_no
  FROM kb_transactions TT
  LEFT JOIN kb_prefix KP ON TT.txn_prefix_id = KP.prefix_id
  LEFT JOIN kb_names KN ON TT.txn_name_id = KN.name_id
  LEFT JOIN currencies CUR ON TT.currency_id = CUR.id
  LEFT JOIN kb_transaction_attr ta ON ta.txn_id = TT.txn_id
  [LEFT JOIN txn_payment_mapping TPM ON TT.txn_id = TPM.txn_id]
  [LEFT JOIN kb_paymentTypes KPT ON TPM.payment_id = KPT.paymentType_id]
  WHERE TT.txn_type IN (<txnTypeList>)
    [AND TT.txn_date >= '<fromDate> 00:00:00']
    [AND TT.txn_date <= '<toDate> 23:59:59']
    [AND TT.txn_name_id = <nameId>]
    [AND TT.txn_firm_id = <firmId>]
    [AND KPT.paymentType_type = 'CASH']
)
```

---

## 1. Party Statement

- **Source Methods:** `getTransactionsForPartyStatement` (`@1,382,897`), `getPartyBeginningBalanceForStatement` (`@1,384,467`), `getPartyJETxns` (`@1,113,035`).
- **Source Tables & JOINs:** `kb_transactions TT` LEFT JOIN `kb_prefix`, `kb_names`, `currencies`, `kb_transaction_attr` + Journal Entries (`kb_journal_entry` / `kb_journal_entry_lineitems`).
- **Filters:**
  - `txn_name_id = <partyId>`, date range `[fromDate 00:00:00 .. toDate 23:59:59]`.
  - `txn_type IN (1 SALE, 2 PURCHASE, 5 EXPENSE, 3 CASHIN, 4 CASHOUT, 6 SALE_RETURN, 7 PURCHASE_RETURN, 12 POPENBALANCE, 13 ROPENBALANCE, [optional 14 SALE_ORDER, 15 PURCHASE_ORDER when viewMode=0], 35 P2P_RECEIVED, 34 P2P_PAID, 40 SALE_FA, 41 PURCHASE_FA, 65 CANCELLED_SALE, 69 JOB_WORK_OUT)`.
- **Opening Balance SQL (`getPartyBeginningBalanceForStatement` @ `1,384,467`):**
```sql
SELECT txn_type,
       SUM(txn_cash_amount)     AS txn_cash_amount,
       SUM(txn_balance_amount)  AS txn_balance_amount,
       SUM(txn_discount_amount) AS txn_discount_amount
FROM kb_transactions
WHERE txn_name_id = <nameId>
  AND txn_date < '<fromDate> '
GROUP BY txn_type;
```
- **Opening/Closing Balance Logic:** Accumulates running balance across `txn_type` groups (`+balance` for Sale/SaleFA/PurReturn/ROpenBal; `-balance` for Purchase/PurFA/JobWorkOut/SaleReturn/Expense/POpenBal; `-(cash+discount)` for CashIn; `+(cash+discount)` for CashOut; `-cash` for P2P/JE Received; `+cash` for P2P/JE Paid). Emits synthetic `txn_id = -1` row typed `TXN_TYPE_BEGINNING_BALANCE_RECEIVABLE` (if `>= 0`) or `TXN_TYPE_BEGINNING_BALANCE_PAYABLE` (if `< 0`).
- **Tax Treatment:** Invoice totals include tax (`cash + balance + loyalty`).
- **Output Columns:** `txn_id`, `txn_date`, `txn_type`, `full_invoice_no`, `computed_total_amount`, `txn_cash_amount`, `txn_balance_amount`, `txn_discount_amount`, running receivable/payable balance.
- **Confidence:** High (Observed & Verified in sandbox).

---

## 2. Day Book

- **Source Methods:** `getTransactionsForDayBook` (`@1,370,155`), `getBankAdjustmentTxnsForDayBook` (`@1,372,014`), `getCashAdjustmentTxnsForDayBook` (`@1,373,708`), `getChequeTransferForDayBook` (`@1,375,089`).
- **Date Range Handling:** Single-day window `[date 00:00:00 .. date 23:59:59]`.
- **4 Combined SQL Queries:**
  1. **Core Transactions:** `getTransactionsByTxnTypesAndDate(date, date, [1,2,4,3,6,7,14,15,5,8 OTHER_INCOME,18 DELIVERY_CHALLAN,35,34,40,41,65,69], firmId)`.
  2. **Bank Adjustments (`@1,372,014`):**
     ```sql
     SELECT * FROM kb_bank_adjustments
     WHERE bank_adj_type IN (24, 25, 26, 27, 28)
       AND bank_adj_date >= '<date> 00:00:00' AND bank_adj_date <= '<date> 23:59:59';
     ```
  3. **Cash Adjustments (`@1,373,708`):**
     ```sql
     SELECT * FROM kb_cash_adjustments
     WHERE cash_adj_type IN (29, 30)
       AND cash_adj_date >= '<date> 00:00:00' AND cash_adj_date <= '<date> 23:59:59';
     ```
  4. **Closed Cheque Transfers (`@1,375,089`):**
     ```sql
     SELECT CST.cheque_id, CST.cheque_txn_id, CST.cheque_transfer_date, CST.cheque_current_status,
            CST.cheque_transferred_to_account, CST.cheque_close_description,
            TT.txn_date, TPM.amount AS txn_cash_amount, TT.txn_type, TT.txn_name_id, TT.txn_category_id
     FROM kb_cheque_status CST
     INNER JOIN kb_transactions TT ON CST.cheque_txn_id = TT.txn_id
     INNER JOIN txn_payment_mapping TPM ON CST.cheque_id = TPM.cheque_id
     WHERE TT.txn_status != <TXN_ORDER_COMPLETE> AND TPM.amount > 0 AND CST.cheque_current_status = <CLOSE>
       AND CST.cheque_transfer_date >= '<date> 00:00:00' AND CST.cheque_transfer_date <= '<date> 23:59:59'
     UNION ALL
     SELECT cheque_id, cheque_closed_link_txn_ref_id, cheque_transfer_date, ..., closed_link_txn_amount, ...
     FROM kb_cheque_status INNER JOIN kb_closed_link_txn_table ON cheque_closed_link_txn_ref_id = closed_link_txn_id
     WHERE closed_link_txn_amount > 0 AND cheque_current_status = <CLOSE>
       AND cheque_transfer_date >= '<date> 00:00:00' AND cheque_transfer_date <= '<date> 23:59:59';
     ```
- **Confidence:** High (Observed & Verified).

---

## 3. Profit & Loss

- **Source Methods:** `getProfitAndLossReportDataForTransactions` (`@1,393,552`), `getProfitAndLossReportDataForStockValue` (`@1,401,649`), `getPaymentInDiscountBalance` (`@1,387,972`), `getSelectQueryForTaxAmountsForTransaction` (`@2,123,049`), `getSelectQueryForCOGSByTransactions` (`@2,130,488`).
- **Exact SQL Queries:**
  1. **Revenue, Purchase & Payment Discounts (`@1,393,552`):**
     ```sql
     SELECT txn_type,
            SUM(txn_cash_amount)     AS txn_cash_amount,
            SUM(txn_balance_amount)  AS txn_balance_amount,
            SUM(txn_discount_amount) AS txn_discount_amount,
            SUM(loyalty_amount)      AS loyalty_amount
     FROM kb_transactions
     WHERE txn_type IN (1, 6, 2, 7, 8, 3, 4, 40, 41, 69)
       AND txn_date >= '<fromDate> 00:00:00' AND txn_date <= '<toDate> 23:59:59'
     GROUP BY txn_type;
     ```
     - Sale = `cash + balance + loyalty`; Purchase merges `TXN_TYPE_PURCHASE (2)` + `TXN_TYPE_JOB_WORK_OUT (69)`; Payment-In/Out Discounts use `SUM(txn_discount_amount)` on `CASHIN`/`CASHOUT`.
  2. **Direct vs. Indirect Expenses (`@1,393,552`):**
     ```sql
     SELECT T.txn_type, SUM(T.txn_cash_amount) AS txn_cash_amount,
            SUM(T.txn_balance_amount) AS txn_balance_amount,
            SUM(T.txn_discount_amount) AS txn_discount_amount,
            N.name_expense_type
     FROM kb_transactions T
     LEFT JOIN kb_names N ON T.txn_category_id = N.name_id
     WHERE T.txn_type = 5
       AND T.txn_date >= '<fromDate> 00:00:00' AND T.txn_date <= '<toDate> 23:59:59'
     GROUP BY N.name_expense_type;
     ```
     - `name_expense_type = 1` -> Direct Expense; `name_expense_type = 2` -> Indirect/Other Expense.
  3. **Loan Interest, Processing Fees & Charges (`@1,393,552`):**
     ```sql
     SELECT
       TOTAL(CASE WHEN loan_txn_type = <EMI_PAYMENT>    THEN loan_txn_interest  END) AS INTEREST_EXPENSE,
       TOTAL(CASE WHEN loan_txn_type = <PROCESSING_FEE> THEN loan_txn_principal END) AS PROCESSING_FEE_EXPENSE,
       TOTAL(CASE WHEN loan_txn_type = <LOAN_CHARGES>   THEN loan_txn_principal END) AS CHARGES_ON_LOAN_EXPENSE
     FROM kb_loan_transactions
     WHERE loan_txn_date >= '<fromDate>' AND loan_txn_date <= '<toDate> 23:59:59';
     ```
  4. **Opening & Closing Stock Valuation (`getProfitAndLossReportDataForStockValue` @ `1,401,649`):**
     - **Opening Stock:** Computed as of `fromDate - 1 day` (`fromDate.getTime() - 86400000`) using `getItemOpeningQty()` + `getItemQtyWithOutOpeningStock(fromDate - 1d)` valued via FIFO `getPurchaseLineItemListForAllItems`.
     - **Closing Stock:** Computed as of `toDate` using the same FIFO engine (excludes ITC-eligible GST `lineitem_itc_applicable IN (0,3)` from purchase cost when `includeTaxCalculationInStockValue()` is active!).
  5. **Tax Carve-Out & Fixed-Asset COGS (`Mod 0x737a1` @ `2,123,049` & `2,130,488`):**
     - `getSelectQueryForTaxAmountsForTransaction` separates tax payable vs. ITC-ineligible tax (ineligible tax stays in purchase cost; eligible tax is stripped so P&L reflects tax-exclusive revenue/cost).
     - `getSelectQueryForCOGSByTransactions`: `SELECT txn_id, TOTAL(lineitem_fa_cost_price * quantity) AS amount FROM kb_transactions INNER JOIN kb_lineitems ON lineitem_txn_id = txn_id WHERE txn_type = 40 [date filter] GROUP BY txn_id`.
- **Confidence:** High (Observed & Verified).

---

## 4. Balance Sheet

Balance Sheet aggregates **as-of `tillDate 23:59:59`** across dedicated asset, liability, tax, and equity SQL readers in `SqliteDBReadHelper` and `Mod 0x737a1`:

1. **Cash in Hand (`getCashInHandAmount` @ `1,251,136`):**
   - Aggregates `kb_transactions INNER JOIN txn_payment_mapping LEFT JOIN kb_paymentTypes WHERE paymentType_type = 'CASH' AND txn_status != 2 AND TPM.amount > 0 AND txn_date <= '<tillDate> 23:59:59' GROUP BY txn_type`.
   - Plus `kb_bank_adjustments` (`BANK_ADJ_ADD` decreases cash, `BANK_ADJ_REDUCE` increases cash).
   - Plus `kb_cash_adjustments` (`CASH_OPENINGBALANCE` + `CASH_ADJ_ADD` - `CASH_ADJ_REDUCE`).
   - Plus closed cheques transferred to `'CASH'` (`kb_cheque_status` + `kb_closed_link_txn_table`).
2. **Bank Accounts (`getBankBalanceForAllBanks` @ `1,160,451`):**
   - Opening balances from `kb_paymentTypes WHERE paymentType_id > 2 AND paymentType_opening_date <= '<tillDate> 23:59:59'`.
   - Plus `txn_payment_mapping` (`payment_id > 2`) grouped by `(txn_type, payment_id)`.
   - Plus `kb_bank_adjustments` (`bank_adj_bank_id > 2` and `bank_adj_to_bank_id > 2` for `BANK_TO_BANK`).
   - Plus closed cheques transferred to bank (`cheque_transferred_to_account > 2`).
3. **Loan Accounts (`getLoanAccountBalances` @ `1,193,982`):**
   - `UNION ALL` of `kb_loan_transactions` (`STARTING_BALANCE + ADJUSTMENT + CLOSE_BOOK_ADJ - EMI_PAYMENT`, excluding `PROCESSING_FEE` and `LOAN_CHARGES`) and `kb_journal_entry_lineitems` mapped via `kb_coa_mapping (foreign_account_type = LOAN_ACCOUNT)`, grouped by `loan_account_id`.
4. **Receivables & Payables (`getExpectedNameBalance` @ `1,502,034` -> `getSelectQueryForExpectedNameBalance` `file2 @11,258`):**
   - `UNION ALL` of `kb_transactions` (`<= tillDate`) and `getJETxnForExpectedNameBalance` grouped by `(txn_name_id, txn_type)`. Positive sums = Sundry Debtors (Receivables); negative sums = Sundry Creditors (Payables).
5. **Inventory Valuation (`getItemStockSummaryReportData` @ `1,506,508` -> `getItemStockValue` @ `1,407,173`):**
   - FIFO closing inventory value as of `tillDate`.
6. **Tax Assets & Liabilities (`getTransactionsTaxDetailsQuery` @ `2,111,574`):**
   - Unpivots line-item tax + transaction tax + AC1/AC2/AC3 tax + TCS/TDS (`CROSS JOIN (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) slot`) `WHERE txnDate <= '<tillDate> 23:59:59'`, feeding Input/Output GST, Cess, TDS/TCS Payable & Receivable accounts.
7. **Opening Equity & Retained Earnings:** `getOpeningBalancesByDate` (`@1,509,040`) + Chart of Accounts tree (`kb_other_accounts` + `kb_coa_mapping`: `Owner's Equity`, `Opening Balance Equity`, `Reserves & Surplus`, `Net Income (Profit)`).
- **Note:** The exact JS assembly of Balance Sheet line presentation in `BalanceSheetNew_tsx` / `OldBalanceSheetController_js` is outside the extracted Phase 6 bundles and logged in `phase6-unresolved-questions.md`.
- **Confidence:** High for all underlying SQL readers (Observed & Verified); Medium for top-level Balance Sheet UI grouping.

---

## 5. Cash Flow

- **Source Methods:** `getTransactionsForCashFlowReport` (`@1,387,236`), `getBankAdjustmentTxnsForCashReport` (`@1,451,699`), `getCashAdjustmentTxnsForCashReport` (`@1,453,575`), `getClosedChequeToCash` (`@1,455,243`), `getOpeningCashInHandAmount` (`@1,328,058`).
- **Exact SQL Components:**
  1. **Opening Cash (`@1,328,058`):** `SELECT SUM(paymentType_opening_balance) AS opening_balance FROM kb_paymentTypes WHERE paymentType_type = 'CASH' [AND opening_date range]`, plus `getCashInHandAmount(fromDate - 1 day)`.
  2. **Cash Transactions (`@1,387,236`):** Calls `getTransactionsByTxnTypesAndDate(fromDate, toDate, [1,6,2,7,3,4,5,8,14,15,40,69,41], firmId, ..., paymentMode="CASH")` — joins `txn_payment_mapping` and `kb_paymentTypes` filtering `paymentType_type = 'CASH'`.
  3. **Bank <-> Cash Transfers (`@1,451,699`):** `SELECT * FROM kb_bank_adjustments WHERE bank_adj_type IN (BANK_ADJ_ADD, BANK_ADJ_REDUCE) AND bank_adj_date BETWEEN '<from> 00:00:00' AND '<to> 23:59:59'`.
  4. **Manual Cash Adjustments (`@1,453,575`):** `SELECT * FROM kb_cash_adjustments WHERE cash_adj_date BETWEEN '<from> 00:00:00' AND '<to> 23:59:59'`.
  5. **Closed Cheques Encashed to Cash (`@1,455,243`):** Joins `kb_cheque_status`, `kb_transactions`, `txn_payment_mapping`, `kb_paymentTypes` (`cheque_current_status = CLOSE AND paymentType_type = 'CASH'`), `UNION ALL` with `kb_closed_link_txn_table` (`cheque_transferred_to_account = 1`).
- **Inflow vs. Outflow:** Inflows = `SALE`, `CASHIN`, `OTHER_INCOME`, `PURCHASE_RETURN`, `SALE_FA`, `SALE_ORDER`, `BANK_ADJ_REDUCE` (withdraw from bank), `CASH_ADJ_ADD`. Outflows = `PURCHASE`, `CASHOUT`, `EXPENSE`, `SALE_RETURN`, `PURCHASE_FA`, `PURCHASE_ORDER`, `JOB_WORK_OUT`, `BANK_ADJ_ADD` (deposit to bank), `CASH_ADJ_REDUCE`.
- **Confidence:** High (Observed & Verified).

---

## 6. Stock Summary

- **Source Methods:** `getItemStockSummaryReportData` (`@1,506,508`), `getItemExpectedData` (`@1,504,903` -> `file2 @6,505`), `getStockDetailReportData` (`@1,053,114`), `getItemStockValue` (`@1,407,173`), `getPurchaseLineItemList` (`@1,137,019`).
- **Exact Stock Quantity SQL (`getSelectQueryForItemExpectedData`, `file2 @7,800`):**
```sql
SELECT item_id, SUM(qty) AS total_qty
FROM (
  SELECT LI.item_id AS item_id,
         CASE WHEN Txns.txn_type IN (1 /*SALE*/, 7 /*PURCHASE_RETURN*/)
              THEN -(LI.quantity + LI.lineitem_free_quantity)
              ELSE  (LI.quantity + LI.lineitem_free_quantity)
         END AS qty
  FROM kb_lineitems LI
  INNER JOIN kb_transactions Txns ON LI.lineitem_txn_id = Txns.txn_id
  WHERE Txns.txn_type IN (1, 2, 7, 6)
    [AND Txns.txn_date <= '<toDate> 23:59:59']
    [AND store filter]
  UNION ALL
  SELECT item_adj_item_id AS item_id,
         CASE WHEN item_adj_type IN (22 /*REDUCE*/, 31 /*CONSUMPTION*/)
              THEN -item_adj_quantity
              ELSE  item_adj_quantity
         END AS qty
  FROM kb_item_adjustments
  WHERE item_adj_type IN (23 /*OPENING*/, 21 /*ADD*/, 22 /*REDUCE*/, 30 /*MFG*/, 31 /*CONSUMPTION*/)
    [AND item_adj_date <= '<toDate> 23:59:59']
    [AND store filter]
) AS subquery
GROUP BY item_id;
```
- **Item Filter (`@1,506,508`):** `SELECT item_id FROM kb_items [INNER JOIN kb_item_categories_mapping] WHERE item_type = 1 [AND category_id = <cat>] [AND item_is_active = 1]`.
- **FIFO Valuation Layer SQL (`getPurchaseLineItemListForAllItems` @ `1,139,000`):**
```sql
SELECT li.item_id, txn.txn_id, txn.txn_type, txn.txn_date, li.quantity, li.lineitem_free_quantity,
       li.total_amount, txn.txn_tax_percent, txn.txn_discount_percent,
       li.lineitem_itc_applicable, txn.txn_itc_applicable,
       li.lineitem_tax_amount, li.lineitem_additional_cess
FROM kb_lineitems li INNER JOIN kb_transactions txn ON li.lineitem_txn_id = txn.txn_id
WHERE txn.txn_type = 2 [AND txn.txn_date <= '<toDate> 23:59:59']
UNION ALL
SELECT item_adj_item_id, item_adj_id, item_adj_type, item_adj_date, item_adj_quantity, 0,
       item_adj_atprice, 0, 0, 0, 0, 0, 0
FROM kb_item_adjustments
WHERE item_adj_type IN (21, 30) [AND item_adj_date <= '<toDate> 23:59:59']
UNION ALL
SELECT item_adj_item_id, item_adj_id, item_adj_type, item_adj_date, item_adj_quantity, 0,
       item_adj_atprice, 0, 0, 0, 0, 0, 0
FROM kb_item_adjustments
WHERE item_adj_type = 23
ORDER BY txn.txn_date DESC, txn.txn_id DESC;
```
- **FIFO Calculation:** Walks layers newest-first until `remainingQty` is covered. Purchase unit cost = `(total_amount * (1 - txn_discount_percent/100) + ineligible_txn_tax - eligible_line_tax_and_cess) / (quantity + free_quantity)`.
- **Confidence:** High (Observed & Verified in sandbox).

---

## 7. GSTR-1 (Outward Supplies)

- **Source Methods:** `getTransactionsForGSTR1Report` (`@1,350,962`), `getTransactionsForGSTR1HsnReport` (`@1,351,287`), `getLineItemsWithTransactionsForHSNOrSACReport` (`@1,538,870`), `getAdditionalChargesWithTransactionsForHSNorSACReport` (`@1,541,303`).
- **Transaction Query:** Calls `getTransactionsByTxnTypesAndDate(fromDate, toDate, [TXN_TYPE_SALE (1), TXN_TYPE_SALE_RETURN (6), TXN_TYPE_SALE_FA (40)], null, firmId, 0, null, false, true, false, true)` — fetches all outward sales, credit notes (`SALE_RETURN`), and fixed-asset sales within `[fromDate 00:00:00 .. toDate 23:59:59]` scoped by `firmId`.
- **HSN / SAC Summary SQL (`getLineItemsWithTransactionsForHSNOrSACReport` @ `1,538,870`):**
```sql
SELECT L.quantity, L.lineitem_free_quantity, L.total_amount, L.lineitem_tax_id,
       L.lineitem_tax_amount, L.lineitem_additional_cess,
       T.txn_tax_id, T.txn_discount_percent, T.txn_type, L.item_id
FROM kb_lineitems AS L
JOIN kb_transactions AS T ON L.lineitem_txn_id = T.txn_id
JOIN kb_items AS I ON L.item_id = I.item_id
WHERE T.txn_type IN (1, 6, 40)
  [AND I.item_type IN (<itemTypes>)]
  AND T.txn_date >= '<fromDate> 00:00:00' AND T.txn_date <= '<toDate> 23:59:59'
  [AND T.txn_firm_id = <firmId>];
```
- **Tax Treatment:** Line-level `lineitem_tax_id` resolves via `kb_tax_code` / `kb_tax_mapping` into IGST vs. CGST+SGST + CESS; `SALE_RETURN (6)` maps to GSTR-1 CDNR/CDNUR sections. (Exact B2B/B2CL/B2CS ₹2.5L threshold classification logic lives in `UIControllers_GSTR1ReportHelper_js` — noted in `phase6-unresolved-questions.md`).
- **Confidence:** High for SQL extraction (Observed & Verified).

---

## 8. GSTR-2 (Inward Supplies & ITC)

- **Source Methods:** `getTransactionsForGSTR2Report` (`@1,351,773`), `getTransactionsForGSTR2HsnReport` (`@1,351,542`), `getLineItemsWithTransactionsForHSNOrSACReport` (`@1,538,870`).
- **Transaction Query:** Calls `getTransactionsByTxnTypesAndDate(fromDate, toDate, [TXN_TYPE_PURCHASE (2), TXN_TYPE_EXPENSE (5), TXN_TYPE_PURCHASE_RETURN (7), TXN_TYPE_PURCHASE_FA (41), TXN_TYPE_JOB_WORK_OUT (69)], null, firmId, 0, null, false, true, false, true)`.
- **Tax & ITC Treatment:** Evaluates `txn_itc_applicable`, `lineitem_itc_applicable`, `ac1..3_itc_applicable` (`0 = ITC_ELIGIBLE`, `1/2 = ITC_INELIGIBLE_17_5 / OTHERS`, `3 = ITC_ELIGIBLE_GOODS`), and `txn_reverse_charge` (`0/1`). `PURCHASE_RETURN (7)` represents inward debit notes reducing ITC.
- **Confidence:** High for SQL extraction (Observed & Verified).

---

## 9. GSTR-3B (Monthly GST Summary Return)

- **Source Methods:** `getTransactionsForGSTR3Report` (`@1,348,749`), `getTransactionsTaxDetailsQuery` (`Mod 0x737a1` @ `2,111,574`), `getTaxData` (`@999,935`).
- **Transaction Query (`@1,348,749`):** Calls `getTransactionsByTxnTypesAndDate(fromDate, toDate, [1 SALE, 2 PURCHASE, 5 EXPENSE, 7 PURCHASE_RETURN, 6 SALE_RETURN, 40 SALE_FA, 41 PURCHASE_FA, 69 JOB_WORK_OUT], null, firmId, 0, null, false, true, false, true)`.
- **Unified Tax Unpivot SQL (`getTransactionsTaxDetailsQuery` @ `2,111,574`):**
```sql
SELECT txnId, txnType, txnSubType, reverseCharge, taxAmount, itcApplicable,
       taxId, cessAmount, txnDate, txnRefNumber, tcsAmount, tdsAmount
FROM (
  -- Branch 1: Line-item taxes & per-unit CESS
  SELECT txn_id AS txnId, txn_date AS txnDate, txn_type AS txnType, txn_sub_type AS txnSubType,
         txn_ref_number_char AS txnRefNumber, IFNULL(txn_reverse_charge, 0) AS reverseCharge,
         SUM(IFNULL(lineitem_tax_amount, 0)) AS taxAmount,
         SUM(IFNULL(lineitem_additional_cess, 0)) AS cessAmount,
         lineitem_itc_applicable AS itcApplicable,
         IFNULL(lineitem_tax_id, -1) AS taxId,
         0 AS tcsAmount, 0 AS tdsAmount
  FROM kb_transactions
  INNER JOIN kb_lineitems ON txn_id = lineitem_txn_id
  WHERE txn_type IN (1, 2, 69, 5, 7, 6, 40, 41)
  GROUP BY txnId, taxId, itcApplicable

  UNION ALL

  -- Branch 2: Unpivoted transaction-level tax (slot 0) + AC1/AC2/AC3 taxes (slots 1..3)
  SELECT txn_id AS txnId, txn_date AS txnDate, txn_type AS txnType, txn_sub_type AS txnSubType,
         txn_ref_number_char AS txnRefNumber, IFNULL(txn_reverse_charge, 0) AS reverseCharge,
         CASE slot.n WHEN 0 THEN IFNULL(txn_tax_amount,0) WHEN 1 THEN IFNULL(ac1_tax_amount,0)
                     WHEN 2 THEN IFNULL(ac2_tax_amount,0) WHEN 3 THEN IFNULL(ac3_tax_amount,0) END AS taxAmount,
         0 AS cessAmount,
         CASE slot.n WHEN 0 THEN txn_itc_applicable WHEN 1 THEN ac1_itc_applicable
                     WHEN 2 THEN ac2_itc_applicable WHEN 3 THEN ac3_itc_applicable END AS itcApplicable,
         CASE slot.n WHEN 0 THEN IFNULL(txn_tax_id,-1) WHEN 1 THEN IFNULL(ac1_tax_id,-1)
                     WHEN 2 THEN IFNULL(ac2_tax_id,-1) WHEN 3 THEN IFNULL(ac3_tax_id,-1) END AS taxId,
         CASE slot.n WHEN 0 THEN txn_tcs_tax_amount ELSE 0 END AS tcsAmount,
         CASE slot.n WHEN 0 THEN txn_tds_tax_amount ELSE 0 END AS tdsAmount
  FROM kb_transactions
  CROSS JOIN (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) slot
  WHERE txn_type IN (1, 2, 69, 5, 7, 6, 40, 41)
)
[WHERE txnDate <= '<toDate> 23:59:59'];
```
- **GSTR-3B Section Mapping:**
  - **Table 3.1(a)/(b)/(c)/(e):** Outward taxable/zero-rated/exempt/non-GST supplies from `SALE (1)` + `SALE_FA (40)` minus `SALE_RETURN (6)`.
  - **Table 3.1(d):** Inward supplies liable to Reverse Charge (`reverseCharge = 1` on Purchase/Expense/PurchaseFA/JobWorkOut).
  - **Table 4 (Eligible ITC):** Inward supplies (`PURCHASE`, `EXPENSE`, `PURCHASE_FA`, `JOB_WORK_OUT`) minus `PURCHASE_RETURN` filtered by `itcApplicable IN (0, 3)` vs. ineligible `IN (1, 2)`.
- **Confidence:** High for SQL extraction (Observed & Verified in sandbox).

