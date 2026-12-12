# Phase 7 — Workstream 3: GST Report Post-Processing Analysis (Resolution of `UQ-P6-04`)

**Status:** RESOLVED (Observed static behavior, 100% verified from decoded GSTR-1, GSTR-2, and GSTR-3B helpers & controllers)  
**Target Application:** Vyapar Desktop v38.0.1  
**Confidence Level:** HIGH (Complete classification, aggregation, threshold, Excel, and JSON serialization logic recovered)

---

## 1. Evidence & Bundle Provenance

| Bundle | REA Evidence ID | SHA-256 | Role |
|---|---|---|---|
| `uicontroller-UIControllers_GSTR1ReportHelper_js.bundle.js` | `ev_a188eeb8...` (JS view `ev_292f0ba0...`) | `8e808bb89929923b3bcd59a1203b796cc8b9c4c33bea7f713bd45000c3612d3f` | GSTR-1 row builder, B2B/B2CL/B2CS/CDNR/CDNUR/NIL/HSN/DOC_ISSUE classification, CBIC threshold constants (`Mod 0xd0088`, `0x46109`, `0xab9ab`), and GSTN JSON serializer (`version: "GST3.2.2"`) |
| `uicontroller-UIControllers_GSTR1ReportController_js.bundle.js` | `ev_a188eeb8...` | `160917d42a94ed36c0b8c0bea716d3c56b61d46f46764fe60233c88ee0572720` | GSTR-1 UI filtering, Excel export, e-Invoice exclusion toggle |
| `uicontroller-UIControllers_GSTR2ReportController_js.bundle.js` | `ev_a188eeb8...` | `77ad8c6b01937f860753c867363967083d39971eb409b89ae859797f66393ad9` | GSTR-2 inward-supply helper (`Mod 0x5929e`) and 13-sheet Excel generator |
| `uicontroller-UIControllers_GSTR3ReportHelper_js.bundle.js` | `ev_a188eeb8...` | `efbcc0c2eb52abe93b0e2e4a16ffd00b5c23a95d00c966f92c4e15c003a867d4` | GSTR-3B tax & ITC line-level flattener grouped by `taxId_itcApplicable` |
| `uicontroller-UIControllers_GSTR3ReportController_js.bundle.js` | `ev_a188eeb8...` | `3e847913f024d5a3ab8b40f1f0aa0cbb0dfb19b70a4b4e1f62928da9eb6edd0f` | GSTR-3B Table 3.1, 3.2, 4, 5, and Flood CESS assembly & Excel export |

---

## 2. Critical Finding: SQL Output Is NOT Equivalent to GST Return Output

Raw SQL queries (`loadTransactionsForGSTR1Report`, `loadTransactionsForGSTR2Report`, `loadTransactionsForGSTR3Report`) only fetch eligible transactions and line items. All statutory GST return logic happens in JavaScript post-processing:

1. **Invoice Value Reconstruction:** For every GSTR-1/2/3B row, Vyapar computes:
   $$\text{InvoiceValue} = \text{balanceAmount} + \text{cashAmount} + \text{reverseChargeAmount} + \text{tdsTaxAmount}$$
2. **Taxable Value Reconstruction:**
   - Line-level tax: $\text{TaxableValue} = \text{lineItemTotal} - \text{lineItemTaxAmount} - \text{lineItemAdditionalCESS}$
   - Transaction-level tax: $\text{TaxableValue} = \text{subTotalAmount} - \text{discountAmount}$
   - Additional charges (`AC1`, `AC2`, `AC3`): $\text{TaxableValue} = \text{acAmount} - \text{acTaxAmount}$ (grouped into the same invoice-rate buckets and mapped as `ITEM_TYPE_SERVICE` in HSN summary).
3. **Tax Component Split (`setTaxEntries`):** For tax groups (`taxGroup`), total tax is proportionally split across member codes (`CGST`, `SGST`, `IGST`, `CESS`, `STATE_SPECIFIC_CESS`, `OTHER`):
   $$\text{ComponentTax} = \text{TotalTax} \times \frac{\text{memberRate}}{\text{groupRate}}$$
   Effective GST rate reported to GSTN strips cess: $\text{rt} = \text{rate} - \text{cessRate} - \text{stateSpecificCessRate}$.
4. **Rate-Level Merging (`mergeTransactionsBasedOnTypeRateAndInvoiceNo`, `Mod 0xab9ab`):** Before bucketing for JSON/summary, GSTR-1 merges rows sharing composite key `invoiceNo | txnType | firmId | effectiveRate`, summing `taxable`, `igst`, `cgst`, `sgst`, `cess`, `additionalCess`, `stateSpecificCess`, and `other`.
5. **Non-GST "Other" Tax Exclusion:** Any tax code where `isTaxOfTypeOthers(taxId)` is true is excluded from GST tables.
6. **Mixed-Tax Validation Flag (`setEntryIncorrect`):** If a single invoice mixes line-level tax AND transaction-level tax (`isTaxUsedInLineItem && isTaxUsedInTransaction`), the UI highlights the row in red (`#e87475`, `"Incorrect Transaction"`). Invalid GSTINs are highlighted in yellow (`#FAF197`).

---

## 3. GSTR-1 Post-Processing Rules (Observed)

### 3.1 Statutory Threshold Cutover (`Mod 0xd0088` & `Mod 0x46109`)

Vyapar implements CBIC's August 2024 GSTR-1 B2CL threshold reduction from ₹2,50,000 to ₹1,00,000:
- `GST_RULE_CUTOFF_DATE = new Date('2024-08-01')`
- `PER_TXN_MIN_LIMIT.INTRASTATE_MAX_LIMIT = 250000` (`0x3d090`) — used for invoices dated **before** `2024-08-01`
- `PER_TXN_MIN_LIMIT.INTERSTATE_MAX_LIMIT = 100000` (`0x186a0`) — used for invoices dated **on or after** `2024-08-01`
- `GSTR1_FILING_DUE_DAY_OF_MONTH = 11`
- `isIntraStateTxn(firmState, pos)`: true if either state is empty/blank OR `firmState.trim() === pos.trim()`.

### 3.2 Bucket Classification Decision Tree (`generateMeta`)

Eligible transaction types: `TXN_TYPE_SALE`, `TXN_TYPE_SALE_FA`, `TXN_TYPE_SALE_RETURN` (plus `TXN_TYPE_CANCELLED_SALE` in `doc_issue`).

1. **Nil-Rated, Exempt & Non-GST Check (Table 8 — `nil`):**
   - Condition: `taxObj.taxRateType == Exempted` OR (`considerNonTaxAsExempted && taxObj == null`) OR (`taxObj != null && taxObj.taxRate == 0`).
   - Supply-type key (`sply_ty`): `("INTR" if interState else "INTRA") + ("B2B" if hasGstin else "B2C")` -> one of `INTRB2B`, `INTRB2C`, `INTRAB2B`, `INTRAB2C`.
   - Sub-bucket mapping (`generateNil`):
     - `expt_amt`: `taxRateType == Exempted` OR (`considerNonTaxAsExempted && !taxObj`)
     - `ngsup_amt`: `!taxObj` (when `considerNonTaxAsExempted` is false)
     - `nil_amt`: `taxObj != null && taxRate == 0`
   - Sign rule: `TXN_TYPE_SALE_RETURN` subtracts (`* -1`). If at least one row exists, all 4 `sply_ty` rows are emitted (zero-filled if absent).
2. **Registered Counterparty (`gstin` non-empty):**
   - If `removeEInvoiceTxnCheck && hasLiveEInvoice` -> **skipped** (already auto-populated via IRP e-Invoice).
   - `SALE` / `SALE_FA` -> **`b2b`** (grouped by `ctin` -> `inum` -> tax rates).
   - `SALE_RETURN` -> **`cdnr`** (grouped by `ctin` -> `nt_num` -> tax rates; `ntty: "C"`, `rchrg: "N"`, `inv_typ: "R"`).
3. **Unregistered Counterparty (`gstin` empty):**
   - Let $L = 100000$ if `invoiceDate >= 2024-08-01`, else $250000$.
   - **`b2cs` (Table 7):** `isIntraStateTxn` OR `invoiceValue <= L` (applies to BOTH `SALE`/`SALE_FA` and `SALE_RETURN`, with returns subtracted via `-1`). Aggregated by `(placeOfSupply, effectiveRate)` with `typ: "OE"` and `sply_ty: "INTER" | "INTRA"`.
   - **`b2cl` (Table 5):** `!isIntraStateTxn` AND `invoiceValue > L` AND (`SALE` or `SALE_FA`). Grouped by `pos` -> `inum` -> tax rates. Notice `getGroupedInfoOnTaxRate` recomputes `iamt = taxable * effectiveRate / 100`.
   - **`cdnur` (Table 9B):** `!isIntraStateTxn` AND `invoiceValue > L` AND `SALE_RETURN`. Emitted with `typ: "B2CL"`, `ntty: "C"`.

### 3.3 HSN/SAC Summary (`getItemWiseAndHsnWiseDataForGSTR1` & `generateHsn`)

- **Split by B2B vs B2C:** Transactions are partitioned into `b2bItemDataMap` (party has non-empty GSTIN, excluding live e-Invoices when toggle enabled) and `b2cItemDataMap` (no GSTIN) — matching GSTN's mandatory Table 12 B2B/B2C HSN split!
- **Aggregation Key:**
  - Services (`ITEM_TYPE_SERVICE` and additional charges `AC1..AC3`): `"{hsn}_SVC_{effectiveRate}"` with `uqc: "NA"` and `qty: 0`.
  - Goods: `"{hsn}_{uqcShortName}_{effectiveRate}"` (defaults to `"OTH"` if unmapped).
- **Returns:** `TXN_TYPE_SALE_RETURN` subtracts quantity, free quantity, taxable value, total value, and tax amounts.
- **Invalid/Blank HSN:** Rows with non-numeric or empty HSN are filtered out of JSON export (`isNaN(hsn) || !hsn`).

### 3.4 Documents Issued (`generateDocsIssues`, Table 13)

- Groups invoice prefix ranges into two `doc_num` buckets:
  - `doc_num: 1` (`"Invoices for outward supply"`): `TXN_TYPE_SALE`, `TXN_TYPE_SALE_FA`, `TXN_TYPE_CANCELLED_SALE` (cancelled rows fold into `cancel` count under `TXN_TYPE_SALE`).
  - `doc_num: 5` (`"Credit Note"`): `TXN_TYPE_SALE_RETURN`.
- Computes `from = prefix + min_ref`, `to = prefix + max_ref`, `totnum`, `cancel`, `net_issue = totnum - cancel`.

### 3.5 GSTR-1 Portal JSON Structure (`downloadJSON` & `getStringifiedJson`)

```json
{
  "gstin": "<firm_gstin>",
  "fp": "MMYYYY",
  "version": "GST3.2.2",
  "hash": "hash",
  "b2b":   [{ "ctin": "...", "inv": [{ "inum": "...", "idt": "DD-MM-YYYY", "val": 11800.00, "pos": "29", "rchrg": "N", "inv_typ": "R", "itms": [{ "num": 1, "itm_det": { "rt": 18.00, "txval": 10000.00, "iamt": 0.00, "camt": 900.00, "samt": 900.00, "csamt": 0.00 } }] }] }],
  "b2cl":  [{ "pos": "27", "inv": [{ "inum": "...", "idt": "DD-MM-YYYY", "val": 150000.00, "itms": [{ "num": 1, "itm_det": { "txval": 127118.64, "iamt": 22881.36, "csamt": 0.00, "rt": 18.00 } }] }] }],
  "b2cs":  [{ "sply_ty": "INTRA", "txval": 10000.00, "typ": "OE", "pos": "29", "rt": 18.00, "iamt": 0.00, "camt": 900.00, "samt": 900.00, "csamt": 0.00 }],
  "cdnr":  [{ "ctin": "...", "nt": [{ "nt_num": "...", "nt_dt": "DD-MM-YYYY", "val": 2360.00, "pos": "29", "rchrg": "N", "inv_typ": "R", "ntty": "C", "itms": [...] }] }],
  "cdnur": [{ "typ": "B2CL", "ntty": "C", "nt_num": "...", "nt_dt": "DD-MM-YYYY", "val": 150000.00, "pos": "27", "itms": [...] }],
  "nil":   { "inv": [{ "nil_amt": 5000.00, "expt_amt": 0.00, "ngsup_amt": 0.00, "sply_ty": "INTRAB2C" }, ...] },
  "hsn":   { "hsn_b2b": [{ "num": 1, "hsn_sc": "8471", "uqc": "NOS", "rt": 18.00, "qty": 10.00, "txval": 10000.00, "iamt": 0.00, "camt": 900.00, "samt": 900.00, "csamt": 0.00, "desc": "..." }], "hsn_b2c": [...] },
  "doc_issue": { "doc_det": [{ "doc_num": 1, "doc_typ": "Invoices for outward supply", "docs": [{ "num": 1, "from": "INV-1", "to": "INV-10", "totnum": 10, "cancel": 1, "net_issue": 9 }] }] }
}
```
> [!NOTE]
> `getStringifiedJson()` applies two regex passes to pad integer/1-decimal numeric fields to exact two decimals (`.00` / `0`) while skipping keys ending in `num`, `cel`, `issue`, or `hsn_sc`. Also, sections `exp` (Export Table 6), `adv11a` (Advance Received), and `adv11b` (Advance Adjusted) are currently emitted as zero placeholders in `generateSectionSummary` and omitted from JSON.

---

## 4. GSTR-2 Post-Processing Rules (`GSTR2ReportController`, Observed)

- Eligible types: `TXN_TYPE_PURCHASE`, `TXN_TYPE_EXPENSE`, `TXN_TYPE_PURCHASE_FA`, `TXN_TYPE_JOB_WORK_OUT` (positive) and `TXN_TYPE_PURCHASE_RETURN` (negative in UI totals, emitted as Debit Note `D` in CDNR/CDNUR).
- **Grouping Key:** `taxId_itcTypeForReport` (where `getITCTypeForGSTR2Report()` maps ITC flag + item type to `Inputs`, `Input services`, `Capital goods`, or `Ineligible`).
- **Ineligible ITC Rule:** If `itcType == INELIGIBLE`, paid tax columns show the invoice tax paid, while all four `Availed ITC` columns (`IGST`, `CGST`, `SGST`, `Cess`) are forced to `0.00`.
- **13-Sheet Excel Workbook:** `GSTR2 Report` (summary), `b2b` (registered purchases), `b2bur` (unregistered purchases), `imps` (header stub), `impg` (header stub), `cdnr` (registered purchase returns, `Document Type = 'D'`), `cdnur` (unregistered purchase returns, `Invoice Type = 'B2BUR'`), `at` (stub), `atadj` (stub), `exemp` (composition, nil-rated, exempted inward supplies split Inter/Intra-State), `itcr` (Rule 37/42/43 reversal template), `hsnsum` (HSN-grouped), `itemSummary` (item-grouped). *(GSTR-2 has no JSON portal export — Excel/PDF only.)*

---

## 5. GSTR-3B Post-Processing Rules (`GSTR3ReportHelper` & `GSTR3ReportController`, Observed)

`GSTR3ReportHelper.getTxnListBasedOnDate()` flattens both outward and inward transactions grouped by `taxId_itcApplicable`. `GSTR3ReportController` then aggregates 5 statutory tables (HTML + 4/5-sheet Excel, no JSON export):

### Table 3.1 — Outward Supplies & Inward Supplies Liable to Reverse Charge
| Row | Classification Rule | Sign Rule |
|---|---|---|
| **(a) Outward taxable supplies (other than zero/nil/exempt)** | Outward (`SALE`, `SALE_FA`, `SALE_RETURN`) where `taxRateId != 0 && taxRate != 0 && taxRateType != Exempted` | `SALE`/`SALE_FA` add; `SALE_RETURN` subtracts |
| **(b) Outward taxable supplies (zero rated)** | Hardcoded `0` across all columns | N/A |
| **(c) Other outward supplies (nil rated, exempted)** | Outward where `!taxRateId` OR `taxRate == 0` OR `taxRateType == Exempted` | `SALE`/`SALE_FA` add; `SALE_RETURN` subtracts |
| **(d) Inward supplies (liable to reverse charge)** | Inward (`PURCHASE`, `EXPENSE`, `PURCHASE_FA`, `JOB_WORK_OUT`, `PURCHASE_RETURN`) where `reverseCharge == 1` | Purchases/expenses add; `PURCHASE_RETURN` subtracts |
| **(e) Non-GST outward supplies** | Hardcoded `0` across all columns | N/A |

### Table 3.2 — Inter-State Supplies to Unregistered, Composition & UIN Holders
- Filter: `firmState != placeOfSupply` AND `taxRateType == IGST`.
- Buckets by `placeOfSupply`:
  - `unregistered`: `gstin` is null/blank.
  - `composite`: `customerType == REGISTERED_COMPOSITE`.
  - `UIN holders`: hardcoded `0`.
- `SALE`/`SALE_FA` add; `SALE_RETURN` subtracts.

### Table 4 — Eligible & Ineligible Input Tax Credit (ITC)
Filter: Inward (`PURCHASE`, `EXPENSE`, `PURCHASE_FA`, `JOB_WORK_OUT` positive; `PURCHASE_RETURN` negative) where `taxRateId != 0 && taxRateType != Exempted`.
- **(A)(1) Import of goods** & **(A)(2) Import of services** & **(A)(4) Inward supplies from ISD:** Hardcoded `0`.
- **(A)(3) Inward supplies liable to reverse charge:** `itcApplicable in (ITC_ELIGIBLE, ITC_ELIGIBLE_GOODS)` AND `reverseCharge == 1`.
- **(A)(5) All other ITC:** `itcApplicable in (ITC_ELIGIBLE, ITC_ELIGIBLE_GOODS)` AND `reverseCharge != 1`.
- **(D)(1) Ineligible ITC as per Section 17(5):** `itcApplicable == ITC_INELIGIBLE_17_5`.
- **(D)(2) Ineligible ITC — Others:** `itcApplicable == ITC_INELIGIBLE_OTHERS`.

### Table 5 — Exempt, Nil-Rated & Non-GST Inward Supplies
- Splits inward supplies into **Inter-State** (`supplierContactState != placeOfSupply`) vs. **Intra-State**:
  - `REGISTERED_COMPOSITE` supplier -> adds `totalAmount` (subtracts on `PURCHASE_RETURN`).
  - `taxObj == null` OR `taxRateType == Exempted` OR `taxRate == 0` -> adds `invoiceTaxableValue`.
- Non-GST inward supplies row is hardcoded `0`.

### Optional Table — State-Specific / Kerala Flood CESS
- Rendered only when `stateSpecificCESSAmt > 0` on intra-State outward supplies, grouped by `(stateSpecificCessRate, sgstRate)` and split by Registered (`REGISTERED_NORMAL`/`REGISTERED_COMPOSITE`) vs. Unregistered taxable value.

---

## 6. Classification Boundary Test Examples (Verified via Python Execution)

| Test ID | Party GSTIN | Firm State -> POS | Invoice Value | Invoice Date | Txn Type | Tax Rate | Expected GSTR-1 Bucket |
|---|---|---|---|---|---|---|---|
| `GST-01` | `29ABCDE1234F1Z5` | Karnataka -> Karnataka | ₹11,800 | `2025-04-15` | `SALE` | `18%` | `B2B` |
| `GST-02` | `29ABCDE1234F1Z5` | Karnataka -> Karnataka | ₹2,360 | `2025-04-20` | `SALE_RETURN` | `18%` | `CDNR` (`ntty: "C"`) |
| `GST-03` | *(blank)* | Karnataka -> Maharashtra | ₹1,50,000 | `2024-07-31` | `SALE` | `18%` | `B2CS` *(pre-cutoff limit ₹2.5L)* |
| `GST-04` | *(blank)* | Karnataka -> Maharashtra | ₹1,50,000 | `2024-08-01` | `SALE` | `18%` | `B2CL` *(post-cutoff limit ₹1.0L)* |
| `GST-05` | *(blank)* | Karnataka -> Maharashtra | ₹1,00,000 | `2024-08-01` | `SALE` | `18%` | `B2CS` *(boundary `<= 100000`)* |
| `GST-06` | *(blank)* | Karnataka -> Maharashtra | ₹1,00,001 | `2024-08-01` | `SALE` | `18%` | `B2CL` *(boundary `> 100000`)* |
| `GST-07` | *(blank)* | Karnataka -> Maharashtra | ₹1,50,000 | `2025-04-22` | `SALE_RETURN` | `18%` | `CDNUR` (`typ: "B2CL"`, `ntty: "C"`) |
| `GST-08` | *(blank)* | Karnataka -> Karnataka | ₹5,00,000 | `2025-04-25` | `SALE` | `18%` | `B2CS` *(intra-state never B2CL)* |
| `GST-09` | *(blank)* | Karnataka -> Karnataka | ₹5,000 | `2025-04-10` | `SALE` | `0%` | `NIL` (`INTRAB2C`, `nil_amt: 5000.00`) |

---

## 7. Unresolved / Replacement Notes

- **No Static Gaps Remaining:** `UQ-P6-04` is **CLOSED**.
- **Replacement Improvement:** Unlike Vyapar (which hardcodes Table 3.1(b) Zero-Rated/Exports and 3.1(e) Non-GST outward supplies to `0`), the replacement reporting layer should cleanly support `supply_category` (`Taxable`, `ZeroRated`, `NilRated`, `Exempt`, `NonGst`) so GSTR-1 Export (Table 6) and GSTR-3B 3.1(b)/(e) can be populated cleanly without hardcoded zeros.

