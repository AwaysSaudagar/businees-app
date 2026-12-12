# Phase 7 — Workstream 2: MRP-Based Deemed Tax Analysis (Resolution of `UQ-P6-03`)

**Status:** RESOLVED (Observed static behavior, 100% verified from decoded `vyapar-shared-core` modules)  
**Target Application:** Vyapar Desktop v38.0.1  
**Confidence Level:** HIGH (Complete line-item tax and PPU derivation modules recovered)

---

## 1. Evidence & Bundle Provenance

| Artifact / Bundle | REA Evidence ID | Module & Raw Offset | Exported Symbols |
|---|---|---|---|
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence (`phase3-schema2-evidence.json`) | `Mod 0xe851f` (`@6,490,015..6,491,012`) | `LineItemTaxCalculationTypeEnum`, `TaxTypeEnum` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0x83aae` (`@6,491,013..6,496,687`) | `calculateLineItem`, `isTaxCalculationTypeDeemedTax`, `isTaxCalculationTypeActualTax`, `getIsTaxOnMRPEnabled`, `getMappedTaxCalculationType` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0x9e93b` (`@6,496,688..6,506,308`) | `calculatePricePerUnitAmount`, `calculatePricePerUnitFromLineTotal`, `calculatePricePerUnitFromMrp` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0x5a062` (`@6,506,309..6,508,646`) | `calculateTaxAmount`, `getTaxAmount` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0xcbaf9` (`@6,508,647..6,509,511`) | `scaleMrpForUnit` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0xdcb67` (`@6,509,978..6,511,949`) | `getExclusivePricePerUnit` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence | `Mod 0x7371e` (`@6,466,008..6,467,145`) | `computeTaxAmount` |
| `salePurchase.js` (Sale/Purchase UI controller) | Phase 6 Evidence (`phase6-evidence.json`) | `Mod 0x55adf`, `Mod 0xaca26` | Re-exports + UI validation (`TOTAL_LESS_THAN_TAX_MRP_THIS_ITEMS_MSG`, `TRANSACTION_LEVEL_NOT_ALLOWED_FOR_MRP_ITEMS`) |

---

## 2. Enums & Type Predicates (Observed)

### `LineItemTaxCalculationTypeEnum` (`Mod 0xe851f`)
| Member | Numeric Value | Meaning |
|---|---|---|
| `ACTUAL_TAX` | `0` | Standard GST calculation based on actual discounted selling price |
| `DEEMED_TAX` | `1` | Statutory MRP-based deemed valuation (e.g., tobacco/pan masala/regulated MRP goods where GST is levied on MRP irrespective of discounted selling price) |

### `TaxTypeEnum` (`Mod 0xe851f`)
| Member | Numeric Value | Meaning |
|---|---|---|
| `INCLUSIVE` | `1` | Price per unit includes tax |
| `EXCLUSIVE` | `2` | Price per unit excludes tax |

### Helper Predicates (`Mod 0x83aae`)
- `isTaxCalculationTypeDeemedTax(t = ACTUAL_TAX)` -> `t === 1`
- `isTaxCalculationTypeActualTax(t = ACTUAL_TAX)` -> `t === 0`
- `getIsTaxOnMRPEnabled(t = ACTUAL_TAX)` -> `t !== 0`
- `getMappedTaxCalculationType(isEnabled = false)` -> `isEnabled ? DEEMED_TAX (1) : ACTUAL_TAX (0)`

---

## 3. Exact Recovered Formulas (Observed)

Let:
- $r$ = `taxPercent` (e.g., `18` for 18%)
- $q$ = `quantity`
- $p_{\text{excl}}$ = `exclusivePricePerUnit`, $p_{\text{incl}}$ = `inclusivePricePerUnit`
- $d_{\%}$ = `discountPercent` (0–100 in `calculatePricePerUnitAmount`, or fraction $0..1$ in `calculatePricePerUnitFromLineTotal`), $D$ = `discountAmount`
- $M$ = effective MRP after unit scaling

### 3.1 Unit Scaling of MRP (`scaleMrpForUnit`, `Mod 0xcbaf9`)
$$M = \begin{cases} \dfrac{\text{mrp}}{\text{conversionRate}} & \text{if } \text{calcType} = \text{DEEMED\_TAX} \land \text{unit.type} \neq \text{"base"} \land \text{conversionRate} \neq 0 \\ \text{mrp} & \text{otherwise} \end{cases}$$
*(Example: if 1 Box = 10 Pcs and Box MRP = ₹1,180, selling in Pcs scales $M = 1180 / 10 = 118$.)*

### 3.2 Tax Amount Calculation (`calculateTaxAmount`, `Mod 0x5a062`)

1. **`ACTUAL_TAX` (`0`):**
   $$\text{Tax}_{\text{actual}} = \frac{r}{100} \times (p_{\text{excl}} \cdot q - D)$$
2. **`DEEMED_TAX` (`1`):**
   - When $M > 0$:
     $$M_{\text{excl}} = \frac{M}{1 + r/100}, \qquad \text{Tax}_{\text{deemed}} = \frac{r}{100} \times (M_{\text{excl}} \cdot q)$$
     > [!IMPORTANT]
     > Under `DEEMED_TAX` with $M > 0$, **tax depends exclusively on MRP, tax rate, and quantity**. Neither selling price ($p_{\text{excl}}$) nor line discount ($D$) reduces the GST liability!
   - Fallback when $M \le 0$: silently falls back to $\text{Tax}_{\text{actual}}$.

### 3.3 Inclusive <-> Exclusive Price Per Unit Conversion (`calculatePricePerUnitAmount`, `Mod 0x9e93b`)

- **`ACTUAL_TAX`:**
  - Inclusive $\to$ Exclusive (when $r \neq 0$):
    $$p_{\text{excl}} = \frac{100 \cdot p_{\text{incl}}}{(r + 100)\,(1 - d_{\%}/100)}$$
  - Exclusive $\to$ Inclusive (when $r \neq 0$):
    $$p_{\text{incl}} = p_{\text{excl}}(1 - d_{\%}/100)\left(1 + \frac{r}{100}\right)$$
- **`DEEMED_TAX`** (when $r \neq 0$ and $M > 0$):
  - Define $M_{\text{excl,adj}} = \dfrac{100 \cdot M}{(r + 100)(1 - d_{\%}/100)}$ and unit deemed tax $T_{\text{mrp}} = M_{\text{excl,adj}} \cdot \dfrac{r}{100}$.
  - Inclusive $\to$ Exclusive:
    $$p_{\text{excl}} = \frac{p_{\text{incl}} - T_{\text{mrp}}}{1 - d_{\%}/100}$$
    *(For $d_{\%} = 0$, this simplifies cleanly to $p_{\text{excl}} = p_{\text{incl}} - \dfrac{M \cdot r}{100 + r}$: the fixed MRP tax is subtracted outright from the tax-inclusive selling price!)*
  - Exclusive $\to$ Inclusive:
    $$p_{\text{incl}} = p_{\text{excl}}(1 - d_{\%}/100) + T_{\text{mrp}}$$
- Return shape: `{ exclusivePPU, inclusivePPU, finalPPU }` where `finalPPU = isTxnTaxInclusive ? inclusivePPU : exclusivePPU`.

### 3.4 Reverse Calculation from Line Total (`calculatePricePerUnitFromLineTotal`, `Mod 0x9e93b`)

Given line total $A$, additional cess $C$, quantity $q > 0$, discount fraction $f = 1 - d_{\text{frac}} > 0$, and $A_{\text{net}} = A - C$:
- **Tax-Inclusive Transaction:**
  - `ACTUAL_TAX`: $p = \dfrac{A_{\text{net}}}{q \cdot f}$
  - `DEEMED_TAX` ($M > 0$): let $T_{\text{tot}} = \dfrac{r}{100} \cdot \dfrac{M}{1 + r/100} \cdot q$; then:
    $$p = \frac{A_{\text{net}} - T_{\text{tot}}}{q \cdot f} + \frac{T_{\text{tot}}}{q}$$
- **Tax-Exclusive Transaction:**
  - `ACTUAL_TAX`: $p = \dfrac{A_{\text{net}}}{q \cdot f \cdot (1 + r/100)}$
  - `DEEMED_TAX` ($M > 0$):
    $$p = \frac{A_{\text{net}} - T_{\text{tot}}}{q \cdot f}$$

### 3.5 Price Per Unit Derived from MRP (`calculatePricePerUnitFromMrp`, `Mod 0x9e93b`)

Given MRP $M$, tax rate $r$, and `discountFactor` $k$ (default `1`):
- Exclusive price from MRP: $p_{\text{excl,mrp}} = \dfrac{M}{1 + r/100} \cdot k$
- If `taxType === EXCLUSIVE`: returns $p_{\text{excl,mrp}}$ for both `ACTUAL_TAX` and `DEEMED_TAX`.
- If `taxType === INCLUSIVE`:
  - `ACTUAL_TAX`: $p_{\text{excl,mrp}} \cdot (1 + r/100) = M \cdot k$
  - `DEEMED_TAX`: $p_{\text{excl,mrp}} + \dfrac{M}{1 + r/100} \cdot \dfrac{r}{100}$ *(discounted exclusive base + full un-discounted MRP tax!)*.

### 3.6 Validation Rules & Constraints (Observed in `salePurchase.js`)

1. **Negative Exclusive Price Guard (`TOTAL_LESS_THAN_TAX_MRP_THIS_ITEMS_MSG`):** Under `DEEMED_TAX` with tax-inclusive pricing, if the selling price is less than the deemed MRP tax per unit ($p_{\text{incl}} < \frac{M \cdot r}{100 + r}$), the derived exclusive selling price becomes negative ($p_{\text{excl}} < 0$). Vyapar blocks the line item and raises an error.
2. **No Transaction-Level Tax (`TRANSACTION_LEVEL_NOT_ALLOWED_FOR_MRP_ITEMS`):** Invoice-level tax cannot be combined with MRP deemed-tax line items; tax must be calculated strictly at the line-item level.
3. **Rounding:** `Mod 0x5a062` and `Mod 0x9e93b` perform full floating-point arithmetic without intermediate rounding; line totals and tax amounts are rounded at UI display / persistence boundaries via `MyDouble`.

---

## 4. Independent Calculation Test Cases (Verified via Python Execution)

| Case ID | Scenario | Inputs | `ACTUAL_TAX` Result | `DEEMED_TAX` Result | Key Difference |
|---|---|---|---|---|---|
| `MRP-01` | Tax-inclusive sale below MRP | MRP=₹118, Incl SP=₹100, GST=18%, Qty=10, Disc=0 | Excl PPU=₹84.745763, Taxable=₹847.46, Tax=₹152.54, Total=₹1,000.00 | Excl PPU=₹82.00, Taxable=₹820.00, Tax=₹180.00, Total=₹1,000.00 | Deemed tax is fixed at ₹18/unit (₹180), compressing seller's net revenue from ₹847.46 to ₹820.00 |
| `MRP-02` | Tax-exclusive sale with line discount | MRP=₹118, Excl SP=₹80, GST=18%, Qty=5, Disc=₹40 | Taxable=₹360.00, Tax=₹64.80, Total=₹424.80 | Taxable=₹360.00, Tax=₹90.00, Total=₹450.00 | Discount reduces selling value (₹400->₹360) but does NOT reduce deemed tax (5 × ₹18 = ₹90) |
| `MRP-03` | Secondary unit scaling | Box MRP=₹1,180 (1 Box = 10 Pcs), Qty=4 Pcs, Excl SP=₹90, GST=18% | Taxable=₹360.00, Tax=₹64.80, Total=₹424.80 | Scaled MRP=₹118.00, Tax=₹72.00, Total=₹432.00 | `scaleMrpForUnit` divides Box MRP by conversion factor 10 |
| `MRP-04` | Invalid inclusive price `< deemed tax` | MRP=₹118, Incl SP=₹15, GST=18%, Qty=1 | Excl PPU=₹12.71, Tax=₹2.29 (valid) | Excl PPU=₹-3.00 -> **REJECTED** (`TOTAL_LESS_THAN_TAX_MRP_THIS_ITEMS_MSG`) | Deemed tax (₹18) exceeds selling price (₹15) |
| `MRP-05` | Missing/Zero MRP fallback | MRP=₹0, Excl SP=₹100, GST=18%, Qty=2 | Tax=₹36.00, Total=₹236.00 | Tax=₹36.00, Total=₹236.00 | `mrp <= 0` safely degrades to `ACTUAL_TAX` |

---

## 5. Replacement Architecture Recommendation

- **Initial Release (v1) vs. Deferred:** Standard GST invoicing (`ACTUAL_TAX`) covers 99%+ of SMB trade. However, because `LineItemTaxCalculationType` (`Actual = 0`, `MrpDeemed = 1`) is a clean, self-contained 20-line strategy in the Calculation Engine with one optional column (`mrp`, `tax_calculation_type`) on `invoice_lines`, the replacement Calculation Engine should define the `TaxCalculationMode` enum from day one (`Actual` active in v1, `MrpDeemed` supported cleanly in the calculation engine and behind an optional item/feature toggle).
- **No Unresolved Questions Remaining:** `UQ-P6-03` is **CLOSED**.

