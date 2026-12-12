# Phase 7 — Workstream 5b: CloseBook & Financial-Year Rollover Analysis (Resolution of `UQ-P6-07`)

**Status:** RESOLVED (Observed static behavior across CloseBook feature orchestrator, constants, and SQLite write helpers)  
**Target Application:** Vyapar Desktop v38.0.1  
**Confidence Level:** HIGH (Full 17-step condensation pipeline, table mechanics, guards, and historical archiving recovered)

---

## 1. Evidence & Bundle Provenance

| Artifact / Bundle | REA Evidence ID | SHA-256 | Symbols / Offsets |
|---|---|---|---|
| `constants-Constants_closebook_close-book_ts.bundle.js` | `ev_a188eeb8...` (`ev_292f0ba0...`) | `13c4e6d082c4ef2f3496ea49ed7efb4ead599338a8f06723330c3d880776ed88` | `CloseBookConstants` (`Mod 0xd4f15`) — success/error messages, guard messages |
| `features_closebook_index_ts.bundle.js` | `ev_a188eeb8...` (`ev_292f0ba0...`) | `1e344919e6a1dce3e400b7993506d310da7f0c86eb2fd40ab60c26a5cc4d1d4f` | `114` modules; `useCloseBookStartFresh` (`@127,571..130,500`), `RetainedEarningsCondensationService` (`@218,735`), `PartyCondensationService`, `PrefixCondensationService`, `TaxCondensationService`, `ExchangeRateCondensationService` |
| `dbManager_main.js` (Phase 6 extracted) | Phase 6 Evidence (`phase6-evidence.json`) | Verified in Phase 6 | `canCloseBook` (`@1,508,427`), `getOpeningBalancesAfterClosingDate` (`@1,510,466`), `setPrefixForCloseBook` (`@1,894,923`), `deleteALLBatchesCloseBook` (`@1,904,701`), `deleteLinkDataBeforeClosingDate` (`@1,909,690`), `migrateOpenCheques`, `condenseOpeningBalanceTxnLinks` (`@1,931,739`) |

---

## 2. Two CloseBook Modes (Observed)

Vyapar offers two distinct year-end workflows under **Utilities -> Close Financial Year**:

1. **Change Prefixes Flow (`condensePrefixFlow`):** Non-destructive. Leaves all historical transactions intact in the same database, marks old default prefixes inactive (`UPDATE kb_prefix SET prefix_is_default = 0 WHERE prefix_is_default = 1`), and inserts new FY invoice/return/order/estimate/challan/cash-in prefixes (`setPrefixForCloseBook`) for each firm in `kb_firms`.
2. **Start Fresh Flow (`useCloseBookStartFresh`):** Destructive condensation of the active company database up to `closingDate`, preceded by an automatic full backup clone of the pre-closed company.

---

## 3. Pre-Close Guards & Historical Company Preservation (Observed)

### 3.1 Pre-Execution Safety Guards
1. **Repeat-Close Date Guard (`canCloseBook(closingDate)`, `dbManager_main.js @1,508,427`):**
   ```sql
   SELECT txn_id FROM kb_transactions
   WHERE txn_type IN (TXN_TYPE_LINKED_CASHIN_OPENINGBALANCE, TXN_TYPE_LINKED_CASHOUT_OPENINGBALANCE)
     AND txn_date > '<closingDate> 23:59:59';
   ```
   If any row exists, CloseBook is **blocked** (`"You cannot 'close book' because you have already done close book on a date which is later than the current selected date."`).
2. **Open Van-Trip & In-Progress EDC Guard:** Blocks CloseBook if an active Vansale trip exists or if card/EDC payment transactions are in `IN_PROGRESS` / `UNKNOWN` state (`isAnyTxnInProgressOrUnknown`).
3. **Mandatory Backup Location Check:** Requires user to select a backup directory (`takeBackupBeforeBookClose`).

### 3.2 Historical Transaction Preservation (Company Cloning)
- Before mutating the active `.vyp` SQLite database, Vyapar copies the entire pre-closed `.vyp` database into `BusinessNames/` and registers it automatically in `My Companies` (`company_list.json`) as a read-only/historical archive company:
  > `"Books for previous financial year have been closed. A new company with details from closed financial year has been created automatically in My Companies with ..."`
- If any condensation step fails, `onFailure` calls `deleteBackupFromBusinessNames()` and rolls back/resets condensation state cleanly.

---

## 4. Exact 17-Step Condensation Pipeline (`features_closebook_index_ts`, `@127,571`)

Executed sequentially inside `startCondensingProcess` for `(closingDate, newOpeningDate = closingDate + 1 day)`:

| Step | Method | Summary of Database Operations |
|---|---|---|
| 1 | `deleteAuditTrailsInDateRange()` | Purges `kb_audit_trails` rows on or before `closingDate` |
| 2 | `condenseRetainedEarnings()` | Computes cumulative Net Profit up to `closingDate` + `PROFIT__AND_LOSS` JE net balance (`inPeriodCreditBalance - inPeriodDebitBalance`), adds to existing `RETAINED_EARNINGS.openingBalance`, updates `kb_other_accounts` with `openingBalanceDate = newOpeningDate` |
| 3 | `condenseParties()` | Snapshots each party's closing receivable/payable balance at `closingDate` into `TXN_TYPE_ROPENBALANCE` / `TXN_TYPE_POPENBALANCE` dated `newOpeningDate`, reconciling any post-close opening balances via `getOpeningBalancesAfterClosingDate` |
| 4 | `condenseStockTransactions()` | Collapses pre-closing `kb_item_adjustments`, batch mappings (`deleteALLBatchesCloseBook`), serial mappings (`deleteALLSerialNumbersCloseBook`), and manufacturing additional costs (`deleteManufacturingAdditionalCosts`) while preserving open Job Work Out challans (`txn_status != TXN_ORDER_OPEN`) |
| 5 | `condenseItems()` | Replaces item stock history `<= closingDate` with closing stock quantity & valuation as new opening stock dated `newOpeningDate` |
| 6 | `condenseFixedAssets()` | Snapshots fixed-asset closing carrying value into `TXN_TYPE_ADJ_OPENING_FA` and deletes pre-closing FA adjustments (`deleteFixedAssetAdjustments`) |
| 7 | `condenseBanks()` | Snapshots bank closing balances and deletes pre-closing `kb_bank_adjustments` (`deleteAllBankAdjs`) |
| 8 | `condenseCashInHand()` | Snapshots cash-in-hand closing balance and deletes pre-closing `kb_cash_adjustments` (`deleteAllCashAdjs`) |
| 9 | `condenseLoans()` | Snapshots outstanding loan principal balances into post-close opening loan entries (`getOpeningLoanBalanceAfterCloseBook`) |
| 10 | `condenseCheques()` | Calls `migrateOpenCheques(closingDate)` (see §5.1) so uncleared cheques survive deletion of their parent transactions |
| 11 | `condenseTaxes()` | Rolls net GST/TDS/TCS input & output balances into COA opening balances |
| 12 | `condenseJournalEntries()` | Rolls pre-closing manual Journal Entry account balances into COA opening balances and deletes pre-closing JE rows |
| 13 | `condenseTransactions()` | Calls `condenseOpeningBalanceTxnLinks(closingDate)` (see §5.2), calls `deleteLinkDataBeforeClosingDate`, deletes condensed transactions `<= closingDate`, and preserves open orders/challans |
| 14 | `condenseVanTrips()` | Cleans up completed van trip records `<= closingDate` |
| 15 | `resetCurrentCompanyId()` | Resets `SETTING_CURRENT_COMPANY_ID` so the condensed DB has a distinct sync identity from the archived FY clone |
| 16 | `condenseExchangeRates()` | Preserves latest FX rate per currency at `closingDate` (`getLatestExchangeRatesForAllCurrenciesAtDate`) and removes older history |
| 17 | `updateBooksBeginningDate()` | Updates books-beginning date setting to `newOpeningDate` and appends `closingDate` to past close-book dates (`updatePastCloseBookDatesSetting`), then prompts app restart |

---

## 5. Role of `kb_closed_link_txn_table` & Opening Balance Transaction Links (Observed)

When pre-closing transactions in `kb_transactions` are deleted during Step 13, two categories of cross-year records would lose their foreign-key parent unless preserved in a tombstone table (`kb_closed_link_txn_table`):

### 5.1 Open / Post-Closing Cheques (`migrateOpenCheques`, `dbManager_main.js @1,909,900`)
- Selects every cheque in `kb_cheque_status` joined to `kb_transactions` and `kb_txn_payment_mapping` where:
  - `cheque_current_status = OPEN`, **OR** (`cheque_current_status = CLOSE` AND `cheque_transfer_date > closingDate 23:59:59`),
  - AND parent `txn_date <= closingDate`, excluding orders/challans.
- Inserts a tombstone row into `kb_closed_link_txn_table(closed_link_txn_date, closed_link_txn_amount, closed_link_txn_type, closed_link_txn_name_id, closed_link_txn_category_id, closed_link_txn_ref_number)` and points `kb_cheque_status.closed_link_txn_ref_id` to it.
- During Balance Sheet computation, `getClosedCheques(toDate)` joins `kb_cheque_status` to `kb_closed_link_txn_table` so uncleared prior-year cheques still balance `Opening Balance Equity`.

### 5.2 Cross-Year Payment Settlement Links (`condenseOpeningBalanceTxnLinks`, `dbManager_main.js @1,931,739`)
- Finds every `TXN_TYPE_ROPENBALANCE` / `TXN_TYPE_POPENBALANCE` row linked via `kb_txn_links` to any transaction dated `< closingDate`.
- Copies its summary into `kb_closed_link_txn_table` and rewrites `kb_txn_links`:
  ```sql
  UPDATE kb_txn_links
  SET txn_links_txn_1_id = NULL, txn_links_closed_txn_ref_id = <new_closed_id>
  WHERE txn_links_txn_1_id = <opening_txn_id>;
  ```
  (and symmetrically for `txn_links_txn_2_id`).
- Then `deleteLinkDataBeforeClosingDate` deletes only links where **both** `txn_1_id` and `txn_2_id` are before `closingDate` (or both NULL). Links spanning across the closing boundary survive intact!

---

## 6. Replacement Product Scope Classification

> [!IMPORTANT]
> **Classification: CloseBook ("Start Fresh" Database Condensation) -> `Required for later release` (v2.0)**  
> **Non-Destructive Financial-Year Filtering & Prefix Rotation -> `Required for initial release` (v1.0)**

### Evidence-Backed Rationale
1. **Continuous Multi-FY Accounting Works Without Condensation:** As proven in Workstream 4 (`balance-sheet-reconciliation.md`), both P&L and Balance Sheet natively separate prior-FY cumulative `Retained Earnings` (`<= fyStart - 1`) from current-FY `Net Profit` (`fyStart .. asOfDate`) purely via date-range queries. Modern SQLite (`WAL` mode + proper B-tree indexes) handles 100,000+ invoices effortlessly on desktop hardware without needing destructive pruning.
2. **High Complexity & High Data-Corruption Risk:** Vyapar's destructive condensation touches 17 subsystems, spawns tombstone tables (`kb_closed_link_txn_table`), clones files, and resets company IDs — a major source of edge-case bugs if rushed into v1.
3. **v1.0 Financial-Year Readiness:** In v1.0, the replacement application will include:
   - First-class `financial_years` table (`FY 2025-26`, `start_date`, `end_date`, `is_locked` period lock flag!).
   - FY-scoped document numbering prefixes (`INV/25-26/0001`).
   - Full cross-FY reporting (Balance Sheet carrying forward prior-FY Retained Earnings automatically).
   - **Soft Period Lock** (preventing accidental edits to a closed FY without deleting history).
4. **v2.0 Deferred Feature:** Optional "Archive & Roll Forward to New Company File" (non-destructive export creating a clean new FY SQLite file with opening journal entries, leaving the prior FY file 100% untouched).

- **No Unresolved Questions Remaining:** `UQ-P6-07` is **CLOSED**.

