# Phase 6 — Workstream 2: Tax and Invoice Calculation Engine

## 1. Evidence & Source Provenance

| Bundle | SHA-256 | REA Evidence ID | Decoded Inspection Scope |
|---|---|---|---|
| `businessLogic-...7f5a55.bundle.js` (`bizLogic.js`) | Phase 5 verified | `ev_a1bd0903...` / Phase 5 `phase5-evidence.json` | `TransactionLogicValidation` (`1,145,000..1,156,500`) |
| `salePurchaseContainer-...8fc74e.bundle.js` (`salePurchase.js`) | `1109d024...ca53e` | `ev_a1bd09031bf7a352edc833a9d7e5e55693f4718b4bc29d1c41f243a62016c48e` | `SalePurchaseHelpers` (`621,500..627,500`, `694,296`, `710,000..716,000`), UI handlers (`69,213..95,973`, `1,263,900..1,302,438`) |
| `caches-...d9b725.bundle.js` (`caches.js`) | `be129036...782d2b9` | `ev_bafaaa1c70e0dfb82c49dda44831087fb75ee562726993a96c8800c64cf057a8` | `TaxCodeCache` (`157,500..167,000`) |
| `constants-Constants_CompositeSchemeTaxRate_js-...bundle.js` | `8288ac2d...579d52` | `ev_bafaaa1c70e0dfb82c49dda44831087fb75ee562726993a96c8800c64cf057a8` | `Mod 0x40c78` & `Mod 0xcfcab` |
| `constants-Constants_...` (`constantsAccounting.js`) | Phase 5 verified | `phase5-evidence.json` | `TaxCodeConstants` (`593,376`), `ItemType` (`446,065`) |

---

## 2. Core Tax & Type Enumerations (Observed)

| Constant Group | Exact Values | Source & Offset |
|---|---|---|
| Tax Inclusivity (`ItemType`) | `ITEM_TXN_TAX_INCLUSIVE = 1`, `ITEM_TXN_TAX_EXCLUSIVE = 2` | `constantsAccounting.js` @ `446,065` |
| Tax Code Type (`TaxCodeConstants`) | `taxRate = 0` (atomic rate), `taxGroup = 1` (composite group via `kb_tax_mapping`) | `constantsAccounting.js` @ `593,376` |
| Tax Rate Type (`TaxCodeConstants`) | `SGST = 1`, `CGST = 2`, `IGST = 3`, `OTHER = 4`, `CESS = 5`, `Exempted = 6`, `STATE_SPECIFIC_CESS = 7`, `TCS = 8`, `TDS = 9`, `GST = null` | `constantsAccounting.js` @ `593,376` |
| GST Classification (`TaxCodeConstants`) | `NON_GST_IGST = 0`, `PURE_IGST = 1`, `IMPURE_IGST = 2`, `PURE_GST = 3`, `IMPURE_GST = 4` | `constantsAccounting.js` @ `593,462` |
| Composite User Type (`Mod 0xcfcab`) | `MANUFACTURER = 0`, `TRADER = 1`, `RESTAURANT = 2`, `SERVICE_PROVIDER = 3` | `compositeConst.js` @ `Mod 0xcfcab` |
| Composite Tax Rates (`Mod 0x40c78`) | `TAXRATE_TRADER = 1` (1%), `TAXRATE_MANUFACTURER = 1` (1%), `TAXRATE_RESTAURANT = 5` (5%), `TAXRATE_SERVICE_PROVIDER = 6` (6%) | `compositeConst.js` @ `Mod 0x40c78` |

---

## 3. Complete Formula Specification

### 3.1 GST Inclusive Back-Calculation (Tax-Exclusive Unit Price)
- **Source Method:** `TransactionLogicValidation.getTaxExclusivePrice(price, taxId, taxType)` (`bizLogic.js` @ `1,146,684`) and `_0x1596fb` (`salePurchase.js` @ `712,200`).
- **Evidence ID:** `ev_a1bd0903...` / Phase 5 `bizLogic.js`. **Confidence:** High (Observed).
- **Formula:**
  $$\text{exclusivePPU} = \begin{cases} \dfrac{100 \times \text{unitPrice}}{\text{taxRate} + 100} & \text{if } \text{taxType} = 1\ (\text{ITEM\_TXN\_TAX\_INCLUSIVE}) \\ \text{unitPrice} & \text{if } \text{taxType} = 2\ (\text{ITEM\_TXN\_TAX\_EXCLUSIVE}) \end{cases}$$
- **Inputs:** `unitPrice` (entered price), `taxId` -> `TaxCodeCache.getRateForTaxId(taxId)` (`taxRate` in %), `taxType` (`1` or `2`).
- **Output:** `exclusivePPU` (IEEE-754 double; **not prematurely rounded** before multiplying by quantity).
- **Precision & Rounding:** Full floating-point precision during intermediate line math; DB persistence formats via `AMOUNT_DB_DECIMALS`.
- **Anonymized Example:** `unitPrice = ₹1,180.00` (Inclusive), `taxRate = 18%`, `qty = 2`, `discount = 10%`:
  - `exclusivePPU = (100 × 1180) / 118 = ₹1,000.00`
  - `gross = 1000 × 2 = ₹2,000.00`; `discount = ₹200.00`; `taxable = ₹1,800.00`
  - `GST@18% = 1800 × 0.18 = ₹324.00`; `lineTotal = 1800 + 324 = ₹2,124.00`.

### 3.2 GST Exclusive Line Calculation & Line Total
- **Source Methods:** `calculateDiscountPercentage` (`1,151,289`), `calculateDiscountAmount` (`1,151,729`), `calculateTaxAmount` (`1,151,914`), `calculateLineItemTotal` (`1,152,359`) in `bizLogic.js`; `_0x2a6e0b` (`711,100`) & `_0x12ec07` (`714,500`) in `salePurchase.js`.
- **Confidence:** High (Observed).
- **Formulas:**
  $$\text{gross} = \text{exclusivePPU} \times \text{qty}$$
  $$\text{lineDiscount} = \text{gross} \times \frac{\text{lineDiscountPercent}}{100} \quad\Longleftrightarrow\quad \text{lineDiscountPercent} = \frac{100 \times \text{lineDiscount}}{\text{gross}}$$
  $$\text{taxableValue} = \text{gross} - \text{lineDiscount}$$
  $$\text{lineTaxAmount} = \text{taxableValue} \times \frac{\text{taxRate}}{100}$$
  $$\text{lineTotal} = \text{taxableValue} + \text{lineTaxAmount} + \text{lineAdditionalCess}$$
- **MRP-Based Tax Variant:** `calculateTaxAmount` delegates to `calculateLineItem(lineItemTaxCalculationType).tax({ mrp, taxPercent, exclusivePricePerUnit, quantity, discountAmount })` (`bizLogic.js` @ `1,151,914`). Default is `ACTUAL_TAX`; MRP-based deemed tax definition resides in the `utilities` bundle (noted in `phase6-unresolved-questions.md`).
- **Validation Tolerance (`isDifferenceValid`):** `|computedDiscPct - enteredDiscPct| < 1` (`bizLogic.js` @ `1,151,600`).
- **Anonymized Example:** `exclusivePPU = ₹150.00`, `qty = 15`, `lineDiscountPercent = 10%`, `taxRate = 18%`, `addCess = ₹2/unit`:
  - `gross = ₹2,250.00`, `lineDiscount = ₹225.00`, `taxableValue = ₹2,025.00`, `lineTaxAmount = ₹364.50`, `cess = ₹30.00`, `lineTotal = ₹2,419.50`.

### 3.3 CGST / SGST Splitting vs. IGST Calculation
- **Source Methods:** `SqliteDBWriteHelper.setupIndiaTax` (`dbManager_main.js` @ `1,892,665`), `TaxCodeCache.getTaxCodeGSTType` (`caches.js` @ `163,600`), `TaxCodeCache.getTaxCodeBasedOnPlaceOfSupply` (`caches.js` @ `161,873`).
- **Confidence:** High (Observed).
- **Mechanism:**
  - `kb_lineitems.lineitem_tax_amount` stores the **combined** tax amount for the selected `lineitem_tax_id`.
  - When `lineitem_tax_id` points to a **GST Group** (`tax_code_type = 1`, e.g., `GST@18%`), `kb_tax_mapping` maps it to two child component rows in `kb_tax_code`: `CGST@9%` (`tax_rate_type = 2`, rate `r`) and `SGST@9%` (`tax_rate_type = 1`, rate `r`), where `totalRate = 2r`.
  - **Proportional Split Formula (used by Tax Reports & GSTR):**
    $$\text{CGST} = \text{lineTaxAmount} \times \frac{r_{\text{CGST}}}{r_{\text{total}}} = \frac{\text{lineTaxAmount}}{2}, \qquad \text{SGST} = \text{lineTaxAmount} \times \frac{r_{\text{SGST}}}{r_{\text{total}}} = \frac{\text{lineTaxAmount}}{2}$$
  - When `lineitem_tax_id` points to an **IGST** rate (`tax_code_type = 0`, `tax_rate_type = 3`, e.g., `IGST@18%`):
    $$\text{IGST} = \text{taxableValue} \times \frac{2r}{100}, \qquad \text{CGST} = 0, \qquad \text{SGST} = 0$$
- **Anonymized Example:** On `taxableValue = ₹2,025.00` @ `GST@18%`: total tax `₹364.50` -> `CGST = ₹182.25`, `SGST = ₹182.25`. On inter-state `taxableValue = ₹2,090.00` @ `IGST@18%`: `IGST = ₹376.20`, `CGST = 0`, `SGST = 0`.

### 3.4 CESS & Additional Per-Unit CESS
- **Source Methods:** `salePurchase.js` @ `621,500`, `bizLogic.js` @ `1,152,359`, `caches.js` @ `160,900`.
- **Confidence:** High (Observed).
- **Two CESS Mechanisms:**
  1. **Percentage CESS (`tax_rate_type = 5 [CESS]` or `7 [STATE_SPECIFIC_CESS]`):** Included inside a composite `taxGroup` (`IMPURE_GST` or `IMPURE_IGST`), computed proportionally as `taxableValue × cessRate / 100` inside `lineitem_tax_amount`.
  2. **Per-Unit Additional CESS (`kb_items.item_additional_cess_per_unit` -> `kb_lineitems.lineitem_additional_cess`):**
     $$\text{additionalCess} = \text{roundOffToNDecimalPlaces}\!\left(\frac{\text{itemAdditionalCESS} \times \text{qty}}{\text{unitConversionFactor}},\ \text{decimals}\right)$$
     where `decimals = AMOUNT_DB_DECIMALS` for foreign currency (`exchangeRate ≠ 1`), else user `amountDecimals` (default `2`).
- **Anonymized Example:** `itemAdditionalCESS = ₹2.00/Pcs`, `qty = 15 Pcs`, `unitConversionFactor = 1` -> `additionalCess = ₹30.00`.

### 3.5 Transaction-Level (Invoice) Discount & Transaction-Level Tax
- **Source Methods:** `calculateTransactionDiscountPercentage` (`1,152,642`), `calculateTransactionDiscountAmount` (`1,152,922`), `calculateTransactionTaxAmount` (`1,153,067`) in `bizLogic.js`.
- **Confidence:** High (Observed).
- **Formulas:**
  $$\text{subTotal} = \sum_{i} \text{lineTotal}_i$$
  $$\text{txnDiscountAmount} = \text{subTotal} \times \frac{\text{txnDiscountPercent}}{100}$$
  $$\text{txnTaxAmount} = (\text{subTotal} - \text{txnDiscountAmount}) \times \frac{\text{txnTaxPercent}}{100}$$
- **Tax-on-Tax Guard:** `salePurchase.checkTaxOnTaxConflict` (`1,301,040`) evaluates conflicts when both `txnTaxId > 0` and line-item `taxId > 0` are selected simultaneously in India.
- **Anonymized Example:** `subTotal = ₹10,000.00`, `txnDiscountPercent = 5%` (`₹500.00`), `txnTaxPercent = 18%` -> `txnTaxAmount = (10000 - 500) × 0.18 = ₹1,710.00`.

### 3.6 Additional Charges (`AC1`, `AC2`, `AC3`) & Charge-Level GST
- **Source Methods:** `salePurchase.changeAdditionalCharge` (`77,465`), `bizLogic.calculateAdditionalChargesTotalAmount` (`1,153,289`), `bizLogic.calculateAdditionalChargesTaxesTotalAmount` (`1,153,506`).
- **Confidence:** High (Observed).
- **Formulas:**
  $$\text{acTax}_k = \begin{cases} 0 & \text{if } \text{acBase}_k < 0 \text{ or } \text{acTaxId}_k \text{ is null} \\ \text{acBase}_k \times \dfrac{\text{rate}(\text{acTaxId}_k)}{100} & \text{otherwise} \end{cases}$$
  $$\text{txn\_ac}_k\text{\_amount} = \text{acBase}_k + \text{acTax}_k \quad (\text{stored \textbf{inclusive} of charge tax!})$$
  $$\text{acTotal} = \sum_{k=1}^{3} \text{txn\_ac}_k\text{\_amount}, \qquad \text{acTaxTotal} = \sum_{k=1}^{3} \text{ac}_k\text{\_tax\_amount}$$
- **Anonymized Example:** Shipping base `₹100.00`, `IGST@18%` -> `ac1_tax_amount = ₹18.00`, `txn_ac1_amount = ₹118.00`.

### 3.7 Reverse Charge Mechanism (RCM)
- **Source Methods:** `bizLogic.calculateReverseChargeTotal` (`1,153,737`), `salePurchase.purchaseReverseChargeTaxSum` (`694,296`), `salePurchase.calculateTotal` (`1,299,584`).
- **Confidence:** High (Observed).
- **Formula:**
  $$\text{reverseChargeAmount} = \begin{cases} \sum_i (\text{lineTax}_i + \text{lineCess}_i) + \text{txnTaxAmount} + \sum_{k=1}^{3} \text{acTax}_k & \text{if } \text{txn\_reverse\_charge} = 1 \\ 0 & \text{otherwise} \end{cases}$$
- **Effect on Invoice Payable Total:** Subtracted from payable total so the supplier is paid only the tax-exclusive value, while the buyer reports RCM tax liability in GSTR-3B!
- **Anonymized Example:** Taxable purchase `₹5,000.00`, GST@18% `₹900.00`, `isReverseCharge = true`: line sum `₹5,900.00`, `reverseChargeAmount = ₹900.00`, payable to supplier = `₹5,000.00`.

### 3.8 Round-Off Calculation
- **Source Methods:** `salePurchase.js` `_0x48feb0` (`713,200`), `changeTotalAndBalWithDiscountView` (`624,585`), `toggleRoundOff` (`86,683`), `changeRoundOffAmount` (`83,951`).
- **Confidence:** High (Observed; note `MyDouble.getRoundedOffTransactionAmount` exact mode switch is in the unextracted `utilities` bundle — tracked in `phase6-unresolved-questions.md`).
- **Formula:**
  $$\text{baseForRoundOff} = \begin{cases} \text{preRoundTotal} - \text{reverseChargeAmount} & \text{if } \text{isReverseCharge} \\ \text{preRoundTotal} & \text{otherwise} \end{cases}$$
  $$\text{roundOffAmount} = \text{roundOffToNDecimalPlaces}\!\Big(\text{getRoundedOffTransactionAmount}(\text{baseForRoundOff}) - \text{baseForRoundOff},\ \text{AMOUNT\_DB\_DECIMALS}\Big)$$
- **Multi-Currency Behavior:** Converts `baseForRoundOff` to display currency, computes rounding delta in display currency, converts delta back to base currency, and rounds to `AMOUNT_DB_DECIMALS`.
- **Manual Override:** Setting `roundOffChanged = true` (`changeRoundOffAmount`) preserves the user-entered `roundOffAmount` instead of recomputing automatically.
- **Anonymized Example:** `preRoundTotal = ₹2,584.20` -> nearest integer `₹2,584.00` -> `roundOffAmount = -0.20`. `preRoundTotal = ₹2,419.50` -> nearest integer `₹2,420.00` -> `roundOffAmount = +0.50`.

### 3.9 TCS (Tax Collected at Source) vs. TDS (Tax Deducted at Source)
- **Source Methods:**
  - `bizLogic.calculateTcsAmount` (`1,147,038`), `salePurchase.changeTcsTaxPercent` (`621,800`).
  - `bizLogic.calculateTdsAmount` (`1,147,256`), `salePurchase.changeTdsTaxPercent` (`622,700`).
  - `bizLogic.calculateTransactionTotal` (`1,153,958`).
- **Confidence:** High (Observed).
- **Mutually Exclusive in UI:** Selecting TCS clears `tdsTaxAmount = 0, tdsTaxPercent = null` (`salePurchase.js` @ `92,500`).
- **TCS Formula (computed INCLUSIVE of GST, Additional Charges, and Round-Off):**
  $$\text{tcsBase} = \text{subTotal} + \text{acTotal} - \text{txnDiscountAmount} + \text{txnTaxAmount} + \text{roundOffValue}$$
  $$\text{tcsAmount} = \text{tcsBase} \times \frac{\text{tcsRate}}{100}$$
- **TDS Formula (computed EXCLUSIVE of GST on GST-taxed lines & charges):**
  - For each line item `i`:
    $$\text{tdsBase}_i = \begin{cases} \text{lineTotal}_i \times \left(1 - \dfrac{\text{txnDiscountPercent}}{100}\right) & \text{if } \text{lineTaxId}_i \le 0 \text{ or } (\text{lineTax}_i = \text{OTHER} \land \text{txnTaxId} > 0) \text{ or } (\text{txnTaxId} > 0 \land \text{txnTax} \neq \text{OTHER}) \\ (\text{exclusivePPU}_i \times \text{qty}_i) \times \left(1 - \dfrac{\text{lineDiscPct}_i}{100}\right) & \text{otherwise (standard line-level GST — excludes GST!)} \end{cases}$$
  - For each additional charge `k ∈ {1,2,3}` where `acTaxId_k > 0`:
    $$\text{tdsBase}_{\text{AC}_k} = \text{txn\_ac}_k\text{\_amount} - \text{ac}_k\text{\_tax\_amount} \quad (\text{excludes AC GST})$$
  - Total TDS:
    $$\text{tdsAmount} = \frac{\text{tdsRate}}{100} \left(\sum_i \text{tdsBase}_i + \sum_{k:\,\text{acTaxId}_k > 0} \text{tdsBase}_{\text{AC}_k}\right)$$
- **Grand Invoice Total Formula (`calculateTransactionTotal`, `bizLogic.js` @ `1,153,958`):**
  $$\text{grandTotal} = \big(\text{subTotal} + \text{acTotal} - \text{txnDiscountAmount} + \text{txnTaxAmount} + \text{roundOffValue}\big) + \text{tcsAmount} - \text{tdsAmount} - \text{reverseChargeAmount}$$
- **Anonymized Example:** Taxable `₹10,000.00` + GST@18% `₹1,800.00` = `₹11,800.00`:
  - With **TCS @ 0.1%**: `tcs = 11800 × 0.001 = ₹11.80` -> `grandTotal = ₹11,811.80`.
  - With **TDS @ 2% (Sec 194C(b))**: `tds = 10000 × 0.02 = ₹200.00` -> `grandTotal = 11800 - 200 = ₹11,600.00`.

### 3.10 Place-of-Supply (POS) Routing Decision
- **Source Method:** `TaxCodeCache.getTaxCodeBasedOnPlaceOfSupply(taxId, txnType, partyLogic, firmLogic, placeOfSupply)` (`caches.js` @ `161,873`).
- **Confidence:** High (Observed).
- **Decision Table (India only, valid state code required via `getStateCode`):**

| Transaction Direction | State Compared Against `placeOfSupply` | Same State (or empty/invalid state) | Different State (both valid) |
|---|---|---|---|
| **Sales-side** (`SALE`, `SALE_RETURN`, `ESTIMATE`, `PROFORMA`, `DELIVERY_CHALLAN`, `SALE_ORDER`, `SALE_FA`) | `firm.getFirmState()` | **Intra-State -> GST (CGST + SGST)**; auto-swaps `PURE_IGST`/`IMPURE_IGST` -> `GST` group | **Inter-State -> IGST**; auto-swaps `PURE_GST`/`IMPURE_GST` -> `IGST` |
| **Purchase-side** (`PURCHASE`, `EXPENSE`, `PURCHASE_RETURN`, `PURCHASE_ORDER`, `PURCHASE_FA`, `JOB_WORK_OUT`) | `party.getContactState()` (`kb_names.name_state`) | **Intra-State -> GST (CGST + SGST)** | **Inter-State -> IGST** |

### 3.11 Composite Scheme Behavior
- **Source Methods:** `TaxCodeCache.getTaxListForTransaction` (`caches.js` @ `158,495`), `salePurchase.js` (`1,263,900`), `compositeConst.js` (`Mod 0x40c78` & `Mod 0xcfcab`).
- **Confidence:** High (Observed).
- **Rules:**
  1. **Company is Composition Dealer (`isCompositeSchemeEnabled() === true`):** On all Sales-side transactions, **all GST, IGST, CESS, State CESS, and Exempt tax codes are suppressed** from the dropdown; only `OTHER` (non-GST) taxes remain allowed. `applyCompositeRulesToAdditionalCharges` zeroes GST on additional charges. Composition tax is **not** collected on invoices; instead, flat turnover tax is calculated in GSTR-4 / GSTR-9A at `1%` (Trader/Manufacturer), `5%` (Restaurant), or `6%` (Service Provider).
  2. **Supplier is Composition Dealer (`party.getCustomerType() === REGISTERED_COMPOSITE`):** On all Purchase-side transactions, all GST/IGST/CESS/Exempt taxes are similarly suppressed (no ITC claimable).

### 3.12 Line-Level vs. Invoice-Level Rounding & Near-Zero Balance Snapping
- **Source Methods:** `salePurchase.js` (`_0x12ec07` @ `714,500`, `changeTotalAndBalWithDiscountView` @ `624,585`, `snapBalanceNearZero` @ `1,511,188`).
- **Confidence:** High (Observed).
- **Behavior:**
  - **Line-level:** `exclusivePPU`, `discountAmount`, `taxAmount`, and `lineItem.amount` remain **unrounded IEEE-754 doubles** during line-item calculation (except per-unit `cess`, which rounds to `amountDecimals`/`AMOUNT_DB_DECIMALS`).
  - **Invoice-level:** `changeTotalAndBalWithDiscountView` sums the unrounded line amounts, applies invoice discount/tax/TCS/TDS/AC/round-off, and rounds the final invoice total via `MyDouble.roundOffToNDecimalPlaces(total, AMOUNT_DB_DECIMALS)`.
  - **Near-Zero Balance Snap (`snapBalanceNearZero`):** For single-currency transactions, if `|balance| < 10^(-amountDecimals)`, balance snaps to `0` to prevent floating-point dust (`1e-13`) from keeping paid invoices in `PARTIAL` status.

