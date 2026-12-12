# Phase 7 — Workstream 1: Rounding and Precision Analysis (`MyDouble` & Resolution of `UQ-P6-02`)

**Status:** RESOLVED (Observed static behavior, 100% verified from decoded bundles)  
**Target Application:** Vyapar Desktop v38.0.1 (`app.asar` SHA-256 `ef7a8ede0c9ac1646301f2df7dde1f8ff1abf87026b27cc38a21dfac410f4266`)  
**Confidence Level:** HIGH (Direct static recovery of runtime JavaScript modules)

---

## 1. Evidence & Bundle Provenance

> [!NOTE]
> Initial Phase 6 planning expected `MyDouble` inside `utilities-...781ab0.bundle.js`. Static inspection confirmed that `utilities-...781ab0.bundle.js` does **not** contain `MyDouble`; the rounding and numeric precision implementation resides in the primary utilities bundle `utilities-...8eec98.bundle.js`, while the round-off enum constants reside in `constantsAccounting.js`.

| Artifact / Bundle | REA Evidence ID | SHA-256 | Module & Raw Offset | Contents Recovered |
|---|---|---|---|---|
| `utilities-Utilities_ApiUtility_...781ab0.bundle.js` | `ev_a188eeb889e1ec70c89dd137e69fa071ed678b53f6717277674b0b657e47e394` | `ff8157b84d951009af663360c326a9b2b394e78565fc9c60f843d8a41d74e46c` | Inspected in full (`165,431` B) | Confirmed absence of `MyDouble` |
| `utilities-Utilities_AgGridComponentRenderer_...8eec98.bundle.js` | `ev_6da1d4ed4fef25585c13089a58a882de7f917fe7caf7e8c1c4dcfc5d03b66f10` | `723353de1b84befbfb8c9b49bc457984ec283c25049a81144de0b0312c820952` | `Mod 0x8d713` (`@4,073,613..4,107,292`) | `MyDouble` (`getRoundedOffTransactionAmount`, `roundOffToNDecimalPlaces`, `safeCeil`, `getPaymentStatusEpsilon`, `compareIgnoringMinorDiff`, formatting & truncation helpers) |
| `utilities-Utilities_AgGridComponentRenderer_...8eec98.bundle.js` | `ev_6da1d4ed4fef25585c13089a58a882de7f917fe7caf7e8c1c4dcfc5d03b66f10` | `723353de1b84befbfb8c9b49bc457984ec283c25049a81144de0b0312c820952` | `Mod 0xaff43` (`@4,288,764..4,292,707`) | `AMOUNT_DB_DECIMALS`, `EXCHANGE_RATE_DB_DECIMALS`, `roundOffToDecimal`, `roundHalfAwayFromZero`, `formatAmountWithDecimalHalfAway`, `getPaymentStatusEpsilon`, `numberToDbAmountLiteral` |
| `constants-Constants_Accounting...` (`constantsAccounting.js`) | Phase 5 Evidence (`phase5-evidence.json`) | Verified in Phase 5 | `Mod 0x4b852` (`@503,612`) | `SETTING_ROUND_OFF_TYPE` (`ROUND_NEAR`, `ROUND_FLOOR`, `ROUND_CEIL`) & `SETTING_ROUND_OFF_UPTO` |

---

## 2. Constants & Configuration Enums (Observed)

### 2.1 Database Precision Constants (`Mod 0xaff43`)

| Constant | Observed Value | Purpose |
|---|---|---|
| `AMOUNT_DB_DECIMALS` | `10` (`0xa`) | Max fractional digits serialized to SQLite by `numberToDbAmountLiteral()` to prevent scientific notation (`1e-7`) |
| `EXCHANGE_RATE_DB_DECIMALS` | `10` (`0xa`) | Max fractional digits for `normalizeExchangeRateForDb()` / `roundExchangeRate()` |
| Percentage display precision | `3` (`0x3`) | `MyDouble.getPercentageWithDecimal(val)` rounds percentages to 3 decimal places |
| Unit conversion precision | `5` (`0x5`) | `MyDouble.unitConversionValueToString(val)` rounds conversion rates to 5 decimal places |
| GSTR report precision | `2` (`0x2`) | `MyDouble.getAmountDecimalForGSTRReport(val)` and `getQuantityDecimalForGSTRReport(val)` always round to 2 decimal places |
| Minor-diff tolerance | `1e-7` | `MyDouble.compareIgnoringMinorDiff(a, b)` treats `|a - b| <= 1e-7` as `0` |
| `safeCeil` tolerance | `1e-10` | `MyDouble.safeCeil(x, eps = 1e-10)` avoids ceiling IEEE-754 noise above exact integers |

### 2.2 Round-Off Mode & Increment Settings (`Mod 0x4b852` & `SettingCache`)

| Setting Key / Enum | Member | Numeric Value | Behavior |
|---|---|---|---|
| `SETTING_ROUND_OFF_TYPE` (`getRoundOffToValue()`) | `ROUND_NEAR` | `1` | Nearest increment via JS `Math.round(x)` (half toward $+\infty$) |
| `SETTING_ROUND_OFF_TYPE` (`getRoundOffToValue()`) | `ROUND_FLOOR` | `2` | Downward to increment via `Math.floor(x)` (toward $-\infty$) |
| `SETTING_ROUND_OFF_TYPE` (`getRoundOffToValue()`) | `ROUND_CEIL` | `3` | Upward to increment via `safeCeil(x, 1e-10)` (toward $+\infty$ with $10^{-10}$ integer snap) |
| `SETTING_ROUND_OFF_UPTO` (`getRoundOffToPlace()`) | `ONES` | `1` | Round to nearest `1` |
| `SETTING_ROUND_OFF_UPTO` (`getRoundOffToPlace()`) | `TENS` | `10` | Round to nearest `10` |
| `SETTING_ROUND_OFF_UPTO` (`getRoundOffToPlace()`) | `FIFTYS` | `50` | Round to nearest `50` |
| `SETTING_ROUND_OFF_UPTO` (`getRoundOffToPlace()`) | `HUNDREDS` | `100` | Round to nearest `100` |
| `SETTING_ROUND_OFF_UPTO` (`getRoundOffToPlace()`) | `THOUSANDS` | `1000` | Round to nearest `1000` |

> [!NOTE]
> `SETTING_ROUND_OFF_UPTO` defines standard UI presets `1, 10, 50, 100, 1000`. However, `getRoundedOffTransactionAmount()` divides and multiplies dynamically by whatever positive numeric value `getRoundOffToPlace()` returns, so arbitrary increments such as `5` work identically through the same formula.

---

## 3. Exact Recovered Algorithms (Observed)

### 3.1 `MyDouble.getRoundedOffTransactionAmount(val)` (`Mod 0x8d713`)

1. Parse input via `v = convertStringToDouble(val, true)` (falsy/NaN becomes `0`).
2. Read `upto = SettingCache.getRoundOffToPlace()` and `mode = Number(SettingCache.getRoundOffToValue())`.
3. Compute scaled value $x = v / \text{upto}$.
4. Apply rounding mode:
   - `ROUND_NEAR (1)`: $r = \text{Math.round}(x) = \lfloor x + 0.5 \rfloor$
   - `ROUND_FLOOR (2)`: $r = \text{Math.floor}(x) = \lfloor x \rfloor$
   - `ROUND_CEIL (3)`: $r = \text{safeCeil}(x, 10^{-10})$ where:
     $$\text{safeCeil}(x, \varepsilon) = \begin{cases} \lfloor x \rfloor & \text{if } |x - \lfloor x \rfloor| < 10^{-10} \\ \lceil x \rceil & \text{otherwise} \end{cases}$$
5. Return $r \times \text{upto}$.

### 3.2 `MyDouble.roundOffToNDecimalPlaces(val, n)` & `roundOffToDecimal(val, n)` (`Mod 0x8d713`, `Mod 0xaff43`)

- Formula:
  $$\text{roundOffToNDecimalPlaces}(v, n) = \begin{cases} 0 & \text{if } v = 0 \text{ or NaN} \\ \dfrac{\text{Math.round}(v \cdot 10^n)}{10^n} & \text{otherwise} \end{cases}$$
- **Critical Tie-Breaking Behavior:** JavaScript `Math.round(y)` rounds half-integers **toward $+\infty$**, NOT away from zero and NOT banker's rounding (half-to-even). Consequently:
  - `+2.5` -> `3`
  - `-2.5` -> `-2` (NOT `-3`!)
  - `-0.5` -> `-0` / `0` (NOT `-1`!)
- **IEEE-754 Binary64 Artifact:** Because scaling multiplies a binary64 `Number` by `10^n`, values like `1.005 * 100 = 100.49999999999999` round to `1.00` instead of `1.01`, and `1.255 * 100 = 125.49999999999999` rounds to `1.25`.

### 3.3 `roundHalfAwayFromZero(val, n)` / `formatAmountWithDecimalHalfAway(val, n)` (`Mod 0xaff43`)

- Used selectively during invoice and thermal print formatting when `useHalfAwayFromZero` is true (e.g., multi-currency conversion display):
  $$\text{roundHalfAwayFromZero}(v, n) = \begin{cases} 0 & \text{if } v = 0 \text{ or } \neg\text{isFinite}(v) \\ \dfrac{\text{Math.round}(v \cdot 10^n)}{10^n} & \text{if } v \cdot 10^n \ge 0 \\ -\dfrac{\text{Math.round}(|v \cdot 10^n|)}{10^n} & \text{if } v \cdot 10^n < 0 \end{cases}$$
- Resolves negative halfway asymmetry (`-2.5` -> `-3`, `-0.5` -> `-1`), though still subject to IEEE-754 `1.005 * 100` scaling noise.

### 3.4 `MyDouble.getPaymentStatusEpsilon()` (`Mod 0x8d713` -> `Mod 0xaff43`)

- Formula:
  $$\varepsilon_{\text{pay}}(d) = 10^{-(d + 1)}$$
  where $d = \text{SettingCache.getAmountDecimal()}$ (default `2`).
- Used to classify `txn_payment_status` (`UNPAID = 1`, `PAID = 2`, `PARTIAL = 3` in Vyapar's `PaymentStatusConstants`, verified in Phase 6 `TC-09`): when `|txn_current_balance| < epsilon`, remaining balance is treated as zero (`PAID = 2`).

| Currency Decimal Setting (`d`) | Representative Currencies | Exact Epsilon (`10^-(d+1)`) |
|---|---|---|
| `0` | JPY, KRW | `0.1` |
| `2` (default) | INR, USD, EUR, GBP | `0.001` |
| `3` | KWD, BHD, OMR | `0.0001` |
| `4` | High-precision unit pricing | `0.00001` (`1e-5`) |

### 3.5 Truncation Without Rounding (`truncateDecimalsWithoutRoundingOff(val, n)`)

- Formula: `Math.trunc((val * 10^n).toFixed(Math.max(n, 1))) / 10^n`.
- Used by `getTrimmedValueOnDecimalSetting()` to chop excess fractional digits without rounding.

---

## 4. Boundary Test Matrix (Verified via Python Execution)

### 4.1 Decimal Rounding Boundary Cases (`roundOffToNDecimalPlaces` vs. `roundHalfAwayFromZero`)

| Case ID | Description | Input `val` | `n` | Observed JS `roundOffToNDecimalPlaces` | Observed JS `roundHalfAwayFromZero` | Replacement `.NET decimal` (`AwayFromZero`) |
|---|---|---|---|---|---|---|
| `RND-01` | Positive halfway | `2.5` | `0` | `3.0` | `3.0` | `3` |
| `RND-02` | Negative halfway | `-2.5` | `0` | `-2.0` | `-3.0` | `-3` |
| `RND-03` | Negative half near zero | `-0.5` | `0` | `0.0` (`-0`) | `-1.0` | `-1` |
| `RND-04` | IEEE-754 positive trap | `1.005` | `2` | `1.00` (IEEE-754 drift) | `1.00` (IEEE-754 drift) | `1.01` (exact decimal) |
| `RND-05` | IEEE-754 negative trap | `-1.005` | `2` | `-1.00` (IEEE-754 drift) | `-1.00` (IEEE-754 drift) | `-1.01` (exact decimal) |
| `RND-06` | IEEE-754 `.255` trap | `1.255` | `2` | `1.25` | `1.25` | `1.26` |
| `RND-07` | Exact zero | `0.0` | `2` | `0.0` | `0.0` | `0.00` |
| `RND-08` | Sub-epsilon positive | `1e-12` | `2` | `0.0` | `0.0` | `0.00` |
| `RND-09` | Just below half-paisa | `0.0049` | `2` | `0.0` | `0.0` | `0.00` |
| `RND-10` | Exact half-paisa | `0.005` | `2` | `0.01` | `0.01` | `0.01` |
| `RND-11` | Large invoice amount | `999999999.995` | `2` | `1000000000.0` | `1000000000.0` | `1000000000.00` |
| `RND-12` | 3-decimal currency (KWD) | `12.3455` | `3` | `12.346` | `12.346` | `12.346` |
| `RND-13` | 0-decimal currency (JPY) | `125.5` | `0` | `126.0` | `126.0` | `126` |

### 4.2 Transaction Round-Off Increment Cases (`getRoundedOffTransactionAmount`)

| Case ID | Input `val` | Increment (`upto`) | `ROUND_NEAR (1)` | `ROUND_FLOOR (2)` | `ROUND_CEIL (3)` | Notes |
|---|---|---|---|---|---|---|
| `INC-01` | `123.50` | `1` | `124.00` | `123.00` | `124.00` | Standard INR ₹1 round-off |
| `INC-02` | `-123.50` | `1` | `-123.00` | `-124.00` | `-123.00` | Negative halfway toward $+\infty$ |
| `INC-03` | `122.50` | `5` | `125.00` | `120.00` | `125.00` | `122.5/5 = 24.5` -> `25 * 5` |
| `INC-04` | `127.50` | `5` | `130.00` | `125.00` | `130.00` | `127.5/5 = 25.5` -> `26 * 5` |
| `INC-05` | `-122.50` | `5` | `-120.00` | `-125.00` | `-120.00` | `-24.5` -> `-24 * 5` |
| `INC-06` | `125.00` | `10` | `130.00` | `120.00` | `130.00` | `12.5` -> `13 * 10` |
| `INC-07` | `124.99` | `10` | `120.00` | `120.00` | `130.00` | Strictly below midpoint |
| `INC-08` | `-125.00` | `10` | `-120.00` | `-130.00` | `-120.00` | Negative midpoint |
| `INC-09` | `125.00` | `50` | `150.00` | `100.00` | `150.00` | `2.5 * 50` |
| `INC-10` | `175.00` | `50` | `200.00` | `150.00` | `200.00` | `3.5 * 50` |
| `INC-11` | `150.00` | `100` | `200.00` | `100.00` | `200.00` | `1.5 * 100` |
| `INC-12` | `149.99` | `100` | `100.00` | `100.00` | `200.00` | Below ₹100 midpoint |
| `INC-13` | `10 + 1e-12` | `1` | `10.00` | `10.00` | `10.00` | `safeCeil` snaps `< 1e-10` noise to `10` |
| `INC-14` | `10 + 1e-9` | `1` | `10.00` | `10.00` | `11.00` | Exceeds `1e-10` tolerance -> ceilings to `11` |
| `INC-15` | `0.00` | `10` | `0.00` | `0.00` | `0.00` | Zero invariant |
| `INC-16` | `999999950.0` | `100` | `1000000000.00` | `999999900.00` | `1000000000.00` | Large boundary value |

---

## 5. Replacement Design Implications

1. **Eliminate IEEE-754 Floating-Point Drift:** The replacement .NET 10 calculation engine MUST use 128-bit `System.Decimal` for all monetary, tax, quantity, and exchange-rate math. This eliminates Vyapar's `1.005 -> 1.00` artifact and `148000.01 - 148000.00 = 0.01000000000931` balance-sheet snap bug.
2. **Explicit Rounding Policy:** Use `MidpointRounding.AwayFromZero` as the default standard accounting rounding policy (matching `formatAmountWithDecimalHalfAway`), while supporting configurable transaction round-off modes (`Nearest`, `Floor`, `Ceiling`) and increments (`1, 5, 10, 50, 100, 1000`).
3. **Payment Status Epsilon:** Retain the dynamic tolerance rule $\varepsilon = 10^{-(d+1)}$ (default `0.001m` for 2-decimal currencies) when determining `Paid` vs. `Partial` settlement status.
4. **No Unresolved Questions Remaining:** `UQ-P6-02` is **CLOSED**.
