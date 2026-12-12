# Phase 7 — Workstream 4: Balance Sheet Assembly & Reconciliation Analysis (Resolution of `UQ-P6-05`)

**Status:** RESOLVED (Observed static behavior across both New COA engine and Legacy Balance Sheet engine)  
**Target Application:** Vyapar Desktop v38.0.1  
**Confidence Level:** HIGH (Both `BalanceSheetNew_tsx`/`COAccountManager` and `OldBalanceSheetController_js` completely decoded)

---

## 1. Evidence & Bundle Provenance

| Artifact / Bundle | REA Evidence ID | SHA-256 | Module & Offset | Role |
|---|---|---|---|---|
| `components-components_reports_balancesheet_BalanceSheetNew_tsx.bundle.js` | `ev_a188eeb8...` (`ev_292f0ba0...`) | `5041f48488487d03efba3b44124d2287fd153aeea6968b63952e0350469d32fc` | `BalanceSheetNew`, `BalanceSheetExcelHelper` | Modern COA-tree Balance Sheet UI, Excel/PDF export, ₹0.01 snap logic |
| `uicontroller-UIControllers_OldBalanceSheetController_js.bundle.js` | `ev_a188eeb8...` (`ev_292f0ba0...`) | `11bf69e8595a240f184d8bf56f299a77ae5df4bda7619be021823d1821ddc3b3` | `BalanceSheetController`, `Mod 0xd99b3` (`getBalanceSheetData`) | Legacy direct-aggregation Balance Sheet, ₹0.10 snap & mismatch telemetry |
| `bizLogic.js` | Phase 5 Evidence (`phase5-evidence.json`) | Verified in Phase 5 | `Mod 0xf221d` (`COAccountManager`, `@1,369,747..1,393,818`) | Master COA tree builder & balance aggregator |
| `bizLogic.js` | Phase 5 Evidence | Verified in Phase 5 | `Mod 0x42856` (`ProfitAndLossReportObject`, `@925,830..941,216`) | Cumulative P&L, Stock, Fixed Asset, and Journal Entry income/expense engine |
| `bizLogic.js` | Phase 5 Evidence | Verified in Phase 5 | `Mod 0x815c6` (`@1,292,476`), `Mod 0xf2fe4` (`@1,309,075`), `Mod 0xacdb7` (`@1,304,271`) | Fixed Asset depreciation/appreciation, Stock/Net Profit/Retained Earnings injection, Other Account opening balances |

---

## 2. Dual Balance Sheet Architecture (Observed)

Vyapar ships **two** Balance Sheet implementations:
1. **New COA-Driven Engine (`BalanceSheetNew_tsx` + `COAccountManager`):** Builds a full double-entry Chart of Accounts (COA) tree supporting custom ledgers, manual Journal Entries, hierarchical sub-accounts, and vertical/horizontal layouts.
2. **Legacy Direct-Sum Engine (`OldBalanceSheetController_js`):** Directly aggregates operational sub-ledgers (Cash, Bank, Loans, Cheques, Parties, Orders, Taxes, Inventory, Fixed Assets) into flat Balance Sheet lines.

---

## 3. New COA Engine (`COAccountManager`, `Mod 0xf221d`) — Exact Assembly Rules

### 3.1 Initialization Pipeline (`COAccountManager.init()` for `COAManagerType.BALANCE_SHEET`)

Given reporting period `[fromDate, toDate]`, `COAccountManager` executes 11 ordered steps:
1. **Build COA Tree (`COATreeBuilder.buildTree`):** Loads system & user-defined accounts (`OtherAccountsDAL`), bank/cash accounts, expense/income heads, loan accounts, and fixed-asset items under top-level roots `ASSETS` and `EQUITIES_LIABILITIES`.
2. **Operational Transactions (`setBalanceFromTransactions`):** Posts sales, purchases, returns, payments, expenses, and party balances into their mapped COA accounts.
3. **Loans (`setLoanData`):** Posts loan opening balances, disbursements, EMI principal repayments, interest, processing fees, and charges.
4. **Fixed Assets & Depreciation (`Mod 0x815c6`, `setFixedAssetBalance`):**
   - `TXN_TYPE_PURCHASE_FA`: Debits `FIXED_ASSET` (asset increases using `getPurchasePrice` adjusted for ITC eligibility, discount, and cess).
   - `TXN_TYPE_SALE_FA`: Credits `FIXED_ASSET` at `fa_cost_price * qty` (asset decreases).
   - `TXN_TYPE_ADJ_OPENING_FA`: Debits `FIXED_ASSET` (`unitValue * qty`) AND credits `FIXED_ASSET_OPENING_BALANCE` (under Equity/Opening Balance).
   - `TXN_TYPE_ADJ_DEPRECIATE`: **Credits `FIXED_ASSET`** (reduces asset carrying value) AND **Debits `DEPRECIATION_ACCOUNT`** (under Expenses, which flows into Net Profit!).
   - `TXN_TYPE_ADJ_APPRECIATE`: Debits `FIXED_ASSET` AND credits `PROFIT_APPRECIATION_ASSETS` (under Income).
5. **Manufacturing Expenses (`setManufactureExpenseBalance`):** Posts production/BOM additional costs.
6. **Stock, Net Profit & Retained Earnings (`Mod 0xf2fe4`, `setOtherBalance`):**
   - Uses epoch start date `1900-01-01` (`setFullYear(1900 / 0x76c)`)!
   - Calls `P1 = getProfitAndLossReportObject(1900-01-01, toDate)` and `P0 = getProfitAndLossReportObject(1900-01-01, fromDate - 1 day)`.
   - **`OPENING_STOCK_BALANCE`** (Equity contra): Credit = `P1.openingStockValue`.
   - **`STOCK_IN_HAND`** (Current Asset): Debit = `P1.closingStockValue`.
   - **`RETAINED_EARNINGS`** (Equity): Credit = `P0.netProfitAndLossAmount` (cumulative profit strictly before `fromDate`).
   - **`PROFIT__AND_LOSS`** (Current-Period Net Profit under Equity):
     $$\text{Period Net Profit} = P_1.\text{netProfitAndLossAmount} - P_0.\text{netProfitAndLossAmount}$$
7. **Other Account Opening Balances (`Mod 0xacdb7`, `setOtherAccountOpeningBalances`):**
   - For every COA account with `openingBalanceDate <= toDate`, posts the opening balance to the account itself AND posts the offsetting contra entry to the matching `*_OPENING_BALANCE` contra account (`FIXED_ASSET_OPENING_BALANCE`, `BANK_OPENING_BALANCE`, `CASH_ACCOUNT_OPENING_BALANCE`, `SUNDRY_DEBTOR_OPENING_BALANCE`, `SUNDRY_CREDITOR_OPENING_BALANCE`, `LONG_TERM_LIABILITIES_OPENING_BALANCE`, `CAPITAL_ACCOUNT_OPENING_BALANCE`, etc.).
8. **Banks, Taxes, Cheques & Cash (`setBankData`, `setTaxBalance`, `setChequesBalances`, `setCashBalance`):** Populates bank accounts, GST/TDS/TCS input/output ledgers, open undeposited/unwithdrawn cheques, and cash-in-hand.
9. **Party Sub-Ledgers (`addNodes`):** Adds individual Sundry Debtors (positive party balances -> Assets) and Sundry Creditors (negative party balances -> Liabilities).
10. **Manual Journal Entries (`loadJournalEntryData`):** Queries all journal entry lines through `toDate` (including opening JEs for Balance Sheet mode) and adds their Debit/Credit totals directly to the referenced system or user-defined COA accounts!
11. **Recursive Tree Rollup (`calculateAccountTotalBalance(ROOT)`):**
    - For every node:
      $$\text{closingDebit} = \text{openingDebit} + \text{inPeriodDebit}, \qquad \text{closingCredit} = \text{openingCredit} + \text{inPeriodCredit}$$
    - Parent nodes sum all child balances recursively (creating a synthetic `"[Default]"` `ACCOUNT_HEADER` child if a parent account itself holds direct postings).

### 3.2 Handling of `OPENINNG_BALANCE_EQUITY` and `DIFFERENCE_IN_OPENING_BALANCE`

- In `COAManagerType.BALANCE_SHEET`, `isAccountBalanceToBeAdded` (`bizLogic.js @1,224,178`) explicitly **excludes** `OPENING_STOCK` and `OPENINNG_BALANCE_EQUITY` (preserving Vyapar's exact spelling with double `N`) from normal account rollup, while `BalanceSheetNew_tsx` hides `OPENINNG_BALANCE_EQUITY` from rendered account rows.
- Any net imbalance from opening balances is surfaced under the dedicated synthetic account `DIFFERENCE_IN_OPENING_BALANCE`.
- **Total Liabilities & Equity Formula (`BalanceSheetExcelHelper` & `BalanceSheetNew`):**
  $$\text{Total Liabilities \& Equity} = \text{closingBalance}(\text{EQUITIES\_LIABILITIES}) + \text{closingBalance}(\text{DIFFERENCE\_IN\_OPENING\_BALANCE})$$

---

## 4. Legacy Engine (`OldBalanceSheetController_js`, `Mod 0xd99b3`) — Exact Equations

### 4.1 Total Assets
$$\begin{aligned}
\text{Assets} &= \text{cashInHand} + \sum \text{bankBalances} + \text{undepositedCheques} + \text{receivableAmount} \\
&\quad + \text{inventoryClosingStock} + \text{taxReceivable} + \text{tcsReceivable} \\
&\quad + \text{advanceForPurchaseOrder} + \text{fixedAssetClosingStock}
\end{aligned}$$

### 4.2 Total Liabilities & Equity
$$\begin{aligned}
\text{Liabilities \& Equity} &= \text{payableAmount} + \sum \text{loanBalances} + \text{taxPayable} + \text{tcsPayable} \\
&\quad + \text{unwithdrawnCheques} + \text{advanceForSaleOrder} \\
&\quad + \text{openingBalanceEquity} + \text{ownersEquity} + \text{retainedEarnings} + \text{profitAmount}
\end{aligned}$$
where:
- $\text{openingBalanceEquity} = \text{openingCash} + \text{openingBank} + \text{openingParty} + \text{inventoryOpeningStock} + \text{closedCheques} - \text{openingLoanBalanceAfterCloseBook} + \text{fixedAssetOpeningStock}$
- $\text{ownersEquity} = \text{addCash} + \text{reduceCash} + \text{addBank} + \text{reduceBank}$ *(signed adjustments)*
- $\text{retainedEarnings} = \text{NetProfit}(1900\text{-}01\text{-}01 \dots \text{fromDate}-1)$
- $\text{profitAmount} = \text{NetProfit}(1900\text{-}01\text{-}01 \dots \text{toDate}) - \text{retainedEarnings}$

### 4.3 Cumulative Net Profit Formula (`ProfitAndLossReportObject`, `Mod 0x42856`)
$$\begin{aligned}
\text{GrossProfit} &= \text{Sale} - \text{SaleReturn} - \text{Purchase} + \text{PurchaseReturn} \\
&\quad + \text{ReceivableTax} - \text{PayableTax} - \text{OpeningStock} + \text{ClosingStock} \\
&\quad - \text{PayInDiscount} - \text{DirectExpenses} + \text{PayOutDiscount} \\
&\quad - \text{PayableTCS} + \text{ReceivableTCS} - \text{PayableTDS} + \text{ReceivableTDS} \\
&\quad + \text{SaleFA} - \text{PurchaseFA} - \text{OpeningFAStock} + \text{ClosingFAStock} \\[4pt]
\text{NetProfit} &= \text{GrossProfit} - \text{OtherExpense} + \text{OtherIncome} \\
&\quad - \text{LoanProcessingFee} - \text{LoanInterest} - \text{LoanCharges} - \text{LoyaltyExpense}
\end{aligned}$$
*(Notice that in Vyapar's operational P&L, `Sale` and `Purchase` are recorded gross of tax, which is why `+ ReceivableTax - PayableTax` and `± TCS/TDS` appear inside `GrossProfit` to back out tax liability/asset balances into the Balance Sheet! Also `loadJournalEntryData` folds JE entries on Sale, Purchase, Direct/Indirect Expense, Income, and Fixed Asset accounts directly into these properties.)*

---

## 5. Reconciliation Exceptions & Rounding Snaps (Observed)

| Engine | Tolerance Threshold | Observed Behavior | Risk / Defect Observed |
|---|---|---|---|
| **New COA (`BalanceSheetNew_tsx`)** | `<= 0.01` (1 paisa) | Snaps `Liabilities & Equity = Assets` to hide 1-paisa drift | In IEEE-754 binary64, `148000.01 - 148000.00 = 0.01000000000931 > 0.01`, causing the snap to fail intermittently on large balances! |
| **Legacy (`OldBalanceSheetController_js`)** | `<= 0.1` (10 paise) | Snaps `LiabilitiesTotal = AssetsTotal` | Silently masks up to 10 paise of rounding discrepancy |
| **Legacy Telemetry Alert** | `> 1.0` (₹1) | Emits `"Balance Sheet Mismatch"` event with `assetsTotal`, `liabilitiesTotal` | Does not block rendering; displays mismatched totals to the user |
| **Financial-Year Rollover (without CloseBook)** | `fromDate` boundary | Splits cumulative profit since `1900-01-01` into `Retained Earnings` (`<= fromDate - 1`) + `Current Period Net Profit` (`fromDate .. toDate`) | Guarantees continuous Balance Sheet continuity across financial years even without running CloseBook! |

---

## 6. Accounting Equation Verification Scenarios (Executed via Python)

| Scenario | Description | Assets | Liabilities + Equity | Imbalance | Expected Result |
|---|---|---|---|---|---|
| **`BS-01` (Balanced Trading + Depreciation)** | Opening Cash ₹1,00,000 + Opening FA ₹50,000 (OBE = ₹1,50,000); Cash Purchase 10 units @ ₹1,000 + 18% GST (₹11,800); Credit Sale 6 units @ ₹1,500 + 18% GST (₹10,620); Closing Stock 4 units = ₹4,000; FA Depreciation = ₹5,000 | Cash ₹88,200 + AR ₹10,620 + Stock ₹4,000 + GST Recv ₹180 + FA ₹45,000 = **₹1,48,000.00** | OBE ₹1,50,000 + Net Profit (₹9,000 − ₹10,000 + ₹4,000 − ₹5,000 = −₹2,000) = **₹1,48,000.00** | **₹0.00** | **Exact Balance** (`Assets == Liabilities + Equity`) |
| **`BS-02` (1-Paisa Rounding Drift)** | Artificial ₹0.01 rounding difference on ₹1,48,000.01 vs ₹1,48,000.00 | **₹1,48,000.01** | **₹1,48,000.00** | **+₹0.01** | Vyapar IEEE-754 check `abs(a - b) <= 0.01` evaluates to `0.01000000000931` (**fails snap!**); Replacement `.NET decimal` check succeeds deterministically or prevents drift at posting time via balanced journal legs |
| **`BS-03` (Deliberately Unbalanced Opening Entry)** | Opening Asset overstated by ₹2,500 without offsetting Capital/Equity entry | **₹1,50,500.00** | Base **₹1,48,000.00** | **+₹2,500.00** | Replacement flags explicit `Opening Balance Difference = ₹2,500.00` (and refuses to save an unbalanced manual Journal Entry where $\sum \text{Dr} \neq \sum \text{Cr}$) |

---

## 7. Architectural Takeaway for the Replacement Application

Instead of reconstructing Balance Sheet figures backwards from 11 disparate operational tables and patching rounding drift with `<= 0.01` / `<= 0.10` snaps, the independent .NET 10 replacement will use a **true atomic double-entry journal ledger** (`journal_entries` + `journal_lines`) posted inside the same SQLite transaction as every operational document (Sale, Purchase, Return, Payment, Expense, Stock Adjustment, Depreciation). Because every posted voucher enforces $\sum \text{Debit} = \sum \text{Credit}$ in exact `decimal` arithmetic, $\text{Assets} = \text{Liabilities} + \text{Equity}$ holds **by mathematical construction** with zero rounding snaps required!

- **No Unresolved Questions Remaining:** `UQ-P6-05` is **CLOSED**.

