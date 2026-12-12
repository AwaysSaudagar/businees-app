# LedgerDesk — Phase 7.5 Numeric, Scaling, Rounding & Settlement Specification (Gate `G2`)

**Status:** Canonical numeric contract — supersedes `_minor`, `_bps`, and sub-tick epsilon conventions from Phase 7.

---

## 1. Canonical Internal Scales & Naming Conventions

| Domain | Constant | Scale Factor | Example Representation | SQLite Type | Canonical Column Suffix |
|---|---|---|---|---|---|
| **Monetary values** | `MONEY_SCALE` | `10,000` ($10^4$) | `₹1.0000 = 10,000`; `₹100.00 = 1,000,000` | Signed 64-bit `INTEGER` | `*_money_scaled` |
| **Quantities** | `QUANTITY_SCALE` | `10,000` ($10^4$) | `1.0000 = 10,000`; `1.2500 kg = 12,500` | Signed 64-bit `INTEGER` | `*_quantity_scaled` |
| **Percentage rates** | `RATE_SCALE` | `10,000` ($10^4$) | `18.00% = 180,000`; `0.25% = 2,500` | Signed 64-bit `INTEGER` | `*_percentage_scaled` |
| **Basis points (only if explicitly needed)** | `BPS_SCALE` | `100` ($10^2$) | `18.00% = 1,800 bps` | Signed 64-bit `INTEGER` | `*_rate_bps` |
| **Exchange rates (v2+)** | `FX_SCALE` | `1,000,000` ($10^6$) | `83.452500 = 83,452,500` | Signed 64-bit `INTEGER` | `*_fx_scaled` |

### Prohibited Practices
- **NEVER** use `double` or `float` for monetary, tax, quantity, or accounting calculations.
- **NEVER** name `10,000`-scaled monetary columns `*_minor` (1 tick is `₹0.0001`, NOT 1 paisa `₹0.01`).
- **NEVER** name `10,000`-scaled percentage columns `*_bps`.
- **NEVER** scatter `* 10000` / `/ 10000` magic literals across services or repositories — ALL conversions pass through the centralized value objects and Dapper type handlers.

---

## 2. Exact Multiplication, Division & Overflow Safeguards

### 2.1 Rate Multiplication Rule (`RATE_SCALE = 10,000`)
When applying a `PercentageRate` (`rate_percentage_scaled`, where $18\% = 180{,}000$) to a `Money` value (`amount_money_scaled`):
$$\text{Result}_{\text{decimal}} = \frac{\text{amount\_money\_scaled} \times \text{rate\_percentage\_scaled}}{10{,}000 \times 100 \times 10{,}000} \quad\Longrightarrow\quad \text{Result}_{\text{money\_scaled}} = \text{Round}\!\left(\frac{(\text{decimal})\,\text{amount\_money\_scaled} \times (\text{decimal})\,\text{rate\_percentage\_scaled}}{1{,}000{,}000\text{m}}\right)$$
*Verification:* `₹2,090.00` (`20,900,000`) × `18%` (`180,000`) ÷ `1,000,000` = `3,762,000` = `₹376.2000`.

### 2.2 Quantity × Unit Price Rule
$$\text{Gross}_{\text{money\_scaled}} = \text{Round}\!\left(\frac{(\text{decimal})\,\text{quantity\_scaled} \times (\text{decimal})\,\text{unit\_price\_money\_scaled}}{10{,}000\text{m}}\right)$$
*Verification:* `20.0000` (`200,000`) × `₹110.0000` (`1,100,000`) ÷ `10,000` = `22,000,000` = `₹2,200.0000`.

### 2.3 Checked Arithmetic & SQLite `SUM()` Overflow Guard
- Individual 64-bit signed integers hold up to `±922,337,203,685,477.5807` (₹922 trillion).
- **C# Layer:** All arithmetic inside `Money`, `Quantity`, and `PercentageRate` uses `checked` integer operations and `System.Decimal` (96-bit mantissa, 28–29 exact decimal digits) for all intermediate products/quotients, converting back to `long` only at defined persistence boundaries via checked rounding.
- **SQLite `SUM()` Guard:** SQLite's `SUM(col)` silently promotes to IEEE-754 `REAL` (losing precision!) if an integer sum overflows `Int64`, whereas `TOTAL(col)` ALWAYS returns `REAL`. Therefore:
  1. High-volume financial aggregations (Trial Balance, Balance Sheet, P&L, Party Ledger) MUST verify row counts/bounds OR aggregate grouped sub-totals into C# `decimal` in the DataAccess/Reporting layer rather than relying on unchecked SQLite floating-point `TOTAL()`.
  2. Never use `TOTAL()` for monetary sums; use `COALESCE(SUM(col), 0)` only where `Int64` safety holds (and verify `typeof(result) == 'integer'` in integration tests) or accumulate `long` rows into `decimal` in C#.

---

## 3. Centralized Value Objects (`LedgerDesk.Domain`)

| Value Object | Backing Type | Responsibilities |
|---|---|---|
| `Money` | `readonly record struct` wrapping `long ScaledValue` (`10^4`) | `FromDecimal(decimal, MidpointRounding)`, `ToDecimal()`, `FromScaled(long)`, checked `+`, `-`, unary `-`, comparisons, `Format(CurrencyDisplayScale)` |
| `Quantity` | `readonly record struct` wrapping `long ScaledValue` (`10^4`) | `FromDecimal(decimal, int unitDecimals)`, `ToDecimal()`, checked `+`, `-`, unit conversion scaling |
| `PercentageRate` | `readonly record struct` wrapping `long ScaledValue` (`10^4`) | `FromPercent(decimal)` (`18m -> 180_000`), `ToPercent()`, `ApplyTo(Money, RoundingRule)` (divides by `1,000,000m` in `decimal`) |
| `ExchangeRate` | `readonly record struct` wrapping `long ScaledValue` (`10^6`) | Reserved for multi-currency (`v2+`); checked conversion |
| `TaxAmount` | `readonly record struct` (`Cgst`, `Sgst`, `Igst`, `Cess`, `AdditionalCess`) | Immutable tax component tuple with `TotalTax` property (`Money`) |

---

## 4. Eight-Context Rounding Policy Matrix

Rounding is never ad-hoc. Each calculation stage has an explicit, configurable policy, and the active policy snapshot is persisted as JSON (`vouchers.rounding_policy_json`) on every posted voucher so historical documents reproduce identically even if company settings change later.

| # | Context | Default Policy (v1 INR) | Configurable? | Notes |
|---|---|---|---|---|
| 1 | **Line-level discount** | Exact `decimal` -> round to **currency display scale (2 decimals)** (`MidpointRounding.AwayFromZero`) | Yes (policy enum) | Preserved on `voucher_lines.discount_money_scaled` |
| 2 | **Line-level GST (CGST/SGST/IGST/Cess)** | Exact `decimal` -> round each tax component to **2 decimals** (`AwayFromZero`) | Yes | Intra-state splits `CGST = round(tax/2)`, `SGST = round(tax/2)` (symmetric when total rate is even, e.g., 5%/12%/18%/28%; for odd total rate `r`, split `cgst_rate = r/2`, `sgst_rate = r/2` explicitly) |
| 3 | **Voucher-level tax aggregation** | Sum of rounded line-level tax components (plus charge taxes) grouped by `voucher_tax_breakups` key | Fixed (matches line totals) | Guarantees printed line taxes sum identically to voucher tax summary & GSTR-1 `itms` |
| 4 | **Additional charges (`voucher_charges`)** | Charge taxable & charge tax rounded to **2 decimals** (`AwayFromZero`) | Yes | Tax components added to `voucher_tax_breakups` |
| 5 | **Multi-item landed cost / freight allocation** | Pro-rata by taxable value in `decimal`; **largest-remainder / last-line residual adjustment** ensures $\sum \text{allocated} = \text{total\_freight}$ to the exact storage tick! | Fixed (conservation invariant) | Prevents 1-tick rounding leak between voucher total and inventory valuation |
| 6 | **Final invoice round-off** | Optional (`Enabled/Disabled`); Modes: `Nearest`, `Floor`, `Ceiling`; Increments: `1, 5, 10, 50, 100, 1000` (in currency major units) | Yes (company setting + per-voucher snapshot) | Residual `round_off_money_scaled = final_grand_total - pre_round_total` posted explicitly to `Round Off` income/expense ledger account |
| 7 | **General Ledger posting** | **ZERO rounding during posting** — lines are posted at exact persisted `*_money_scaled` values | Fixed (hard invariant) | $\sum \text{debit\_money\_scaled} \equiv \sum \text{credit\_money\_scaled}$ to the exact `0` tick |
| 8 | **Report & UI display** | Formatted to `company_profile.currency_display_scale` (`0..4` decimals, default `2`) | Display-only | Report formatting NEVER feeds back into persisted ledger balances |

> [!NOTE]
> `MidpointRounding.AwayFromZero` is the default v1 policy for Indian commercial invoicing, NOT an unchangeable assumption of statutory law. All rounding calls accept an explicit `RoundingPolicy` so banker's rounding (`ToEven`), `Floor`, or `Ceiling` can be selected cleanly if required by a client's tax advisor.

---

## 5. Tick-Based Settlement Tolerance & Payment Classification

With `MONEY_SCALE = 10,000`, the smallest persisted monetary unit is **1 storage tick (`1` = ₹0.0001)**. Settlement comparisons NEVER use floating-point epsilons smaller than 1 tick.

### 5.1 Settlement Tolerance Configuration
- **Default Tolerance (`SETTLEMENT_TOLERANCE_TICKS`):** `0` ticks (exact integer match to the persisted tick, since all persisted display-scale vouchers are exact multiples of `100` ticks = ₹0.01!).
- **Configurable Dust Tolerance (optional setting):** `0` to `10` ticks (`₹0.0000` to `₹0.0010`), always expressed as a non-negative integer tick count `tolerance_ticks >= 0`. Any residual within tolerance on explicit close-out MUST be booked to `write_off_money_scaled` (posted to Round-Off / Write-Off ledger) rather than silently discarded!

### 5.2 Complete 7-State Settlement Classification Rules

Let $G = \text{grand\_total\_money\_scaled}$, $A = \sum(\text{allocated} + \text{discount} + \text{write\_off})$ across non-reversed `payment_allocations`, and $B = G - A$:

| # | Settlement State | Exact Condition | Persisted / Ledger Behavior |
|---|---|---|---|
| 1 | **Zero-Value Invoice** | $G = 0$ and `status = 'Posted'` | `cached_payment_status = 'ZeroValue'`, `cached_balance_money_scaled = 0`; cannot receive payment allocations |
| 2 | **No Settlement (`Unpaid`)** | $G > 0$ and $A = 0$ | `cached_payment_status = 'Unpaid'`, `cached_balance_money_scaled = G` |
| 3 | **Partial Settlement (`Partial`)** | $G > 0$ and $0 < A < G$ | `cached_payment_status = 'Partial'`, `cached_balance_money_scaled = B` |
| 4 | **Fully Settled (`Paid`)** | $G > 0$ and $A = G$ (i.e., $B = 0$) | `cached_payment_status = 'Paid'`, `cached_balance_money_scaled = 0` |
| 5 | **Overpayment (Receipt > Invoice Balance)** | Payment amount $P > \sum \text{allocated}$ | Allocation to a single invoice is capped at its remaining balance $B$; the excess $P - \sum \text{allocated} > 0$ is **explicitly preserved** in `payments.cached_unallocated_money_scaled` as a Party Advance (Credit balance on AR / Debit balance on AP) — **NEVER silently dropped** |
| 6 | **Credit Balance (Returns / Advances)** | Party ledger sum $< 0$ (Customer) or $> 0$ (Supplier) | Surfaced explicitly as Credit Advance / Debit Advance on Party Statement & Balance Sheet; available for future settlement or refund |
| 7 | **Reversal / Cancellation** | Voucher `status IN ('Reversed', 'Cancelled')` or Payment reversed/bounced | All linked `payment_allocations` marked `is_reversed = 1`, voucher balances recomputed from remaining active allocations, `cached_payment_status = 'Reversed'` (for cancelled/reversed vouchers) |

