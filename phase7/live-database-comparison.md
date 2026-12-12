# Phase 7 — Workstream 6: Live Database Verification & Comparison (Status of `UQ-P6-01`)

**Status:** OPEN / ENVIRONMENT-LIMITED (Retained explicitly — no live GUI-created Vyapar database exists on this host)  
**Target Environment Checked (Read-Only):** `C:\Users\ADDU\AppData\Roaming\Vyaparapp\` (`%APPDATA%\Vyaparapp\`)  
**Confidence Level:** HIGH on limitation verification; N/A on live GUI diff until user creates an offline test company

---

## 1. Read-Only Host Inspection Findings (Observed)

A non-invasive, read-only directory check of `%APPDATA%\Vyaparapp\` confirmed:

| Path Inspected | Observed State | Finding |
|---|---|---|
| `%APPDATA%\Vyaparapp\BusinessNames\company_list.json` | Exists (`2` bytes), content: `[]` | Zero companies have been created in the installed Vyapar GUI on this machine |
| `%APPDATA%\Vyaparapp\BusinessNames\*.vyp` | None present | No live `.vyp` company database exists to copy or diff |
| `C:\REA-Workspace\Vyapar\phase6\sandbox-static-test.db` | Exists (created in Phase 6 from recovered DDL + static seeds + 11 simulated workflows) | Remains the authoritative static verification baseline (`84` tables, `user_version = 111`) |

> [!WARNING]
> Per Phase 7 rules, this investigation **did not** launch Vyapar with synthetic automation, did **not** bypass login/onboarding prompts, and did **not** fabricate live GUI database diffs. `UQ-P6-01` is explicitly retained as an open verification item until the user creates a clean offline test company manually in the Vyapar GUI.

---

## 2. Guided Procedure to Create a Clean Offline Test Company (User Action)

If you wish to close `UQ-P6-01` at any time before or during replacement development, perform these safe offline steps:

1. **Disconnect or keep offline** (optional, ensures zero cloud sync) and launch Vyapar Desktop.
2. Create a brand-new company named **`Test Sandbox Co`** (State: `Karnataka`, GSTIN: `29TEST00000A1Z5` or unregistered, Financial Year: `2025-2026`). Do **not** open or touch any real business company.
3. **Snapshot 0 (Clean Seed Capture):** Close Vyapar (or wait 5 seconds for SQLite WAL flush), then copy the newly created `.vyp` file from `%APPDATA%\Vyaparapp\BusinessNames\` into `C:\REA-Workspace\Vyapar\phase7\live-snapshots\00-clean-seed.vyp` *(never edit the original `.vyp`)*.
4. Execute the exact 11 Phase 6 operations in the Vyapar GUI (using the exact anonymized values from `C:\REA-Workspace\Vyapar\phase6\calculation-test-cases.md`):
   1. Create Customer **`Test Customer A`** (Karnataka, GSTIN `29CUSTA1234F1Z5`, Opening Balance ₹0)
   2. Create Supplier **`Test Supplier B`** (Karnataka, GSTIN `29SUPPB5678G1Z9`, Opening Balance ₹0)
   3. Create Inventory Item **`Test Widget 1`** (HSN `8471`, Unit `PCS`, Sale Price ₹1,000 Excl, Purchase Price ₹600 Excl, GST `18%`, Opening Stock `10` @ ₹600)
   4. Create Purchase Invoice (`20` units @ ₹600 + 18% GST = ₹14,160, Credit)
   5. Create Sales Invoice (`5` units @ ₹1,000 + 18% GST = ₹5,900, Partial cash ₹2,000, Credit balance ₹3,900)
   6. Record Payment-In (`₹3,900` linked to Sales Invoice #1)
   7. Record Payment-Out (`₹14,160` linked to Purchase Invoice #1)
   8. Create Sales Return (`1` unit @ ₹1,000 + 18% GST = ₹1,180)
   9. Create Purchase Return (`2` units @ ₹600 + 18% GST = ₹1,416)
   10. Record Expense (`Office Rent`, ₹5,000, Cash)
   11. Record Stock Adjustment (`Reduce Stock`, `1` unit @ ₹600)
5. **Snapshot 1 (Post-11 Operations):** Copy the `.vyp` file to `C:\REA-Workspace\Vyapar\phase7\live-snapshots\01-post-11-ops.vyp`.

---

## 3. Automated Comparison Checklist (Live `.vyp` vs. `sandbox-static-test.db`)

Once `00-clean-seed.vyp` and `01-post-11-ops.vyp` are captured, run a read-only SQLite comparison verifying these 8 items:

| Check # | Verification Target | Static Baseline Expectation (`sandbox-static-test.db`) | Risk if Divergent |
|---|---|---|---|
| 1 | `PRAGMA user_version` & `sqlite_master` table/index count | `user_version = 111`, `84` tables, `1` view (`kb_txn_items_view`), `164` FKs | Runtime migrations might add post-DDL indexes or columns |
| 2 | `kb_settings` seed count & defaults | All company defaults (`amount_decimal = 2`, `round_off_type = 1`, `round_off_upto = 1`, FIFO valuation) | Default settings affect rounding and stock valuation |
| 3 | `kb_tax_code` & `kb_tax_mapping` seed rows | Exact GST slabs (`0%, 0.25%, 3%, 5%, 12%, 18%, 28%` + Exempt + IGST/CGST/SGST groups) | Confirms tax IDs used by GSTR post-processing |
| 4 | `tds_tax_rates` (5 rows) & `kb_tcs_tax_rates` (5 rows) | Exact 10 rows recovered in Workstream 5a (`tds-tcs-seed-analysis.md`) | Confirms Income-tax Act 2025 seed rows match runtime |
| 5 | `kb_paymentTypes` & `kb_firms` & `kb_item_units` | Default Cash (`id=1`), Cheque (`id=2`), Default Firm (`id=1`), base units | Confirms payment-type IDs in transactions & cheques |
| 6 | Operation #5 (`txn_payment_status` transitions) | Unpaid=`1`, Partial=`2`, Paid=`3` using epsilon `0.001` | Reconciles `kb_transactions.txn_payment_status` & `txn_current_balance` |
| 7 | Operations #6–#7 (`kb_txn_links` & `kb_names.amount`) | Exact link rows (`txn_links_amount`), `kb_names.amount` updated atomically | Validates settlement sign conventions |
| 8 | Operations #4, #5, #8, #9, #11 (`kb_items.item_stock_quantity`, `kb_item_stock_tracking`) | Final Qty = `10 + 20 - 5 + 1 - 2 - 1 = 23` units; FIFO layers match | Validates stock quantity & valuation |

---

## 4. Impact on Replacement Architecture

- **Blocking Impact:** **NONE.** The replacement application uses an **independent, normalized .NET 10 + SQLite architecture and schema** (Workstream 7) derived from verified accounting/GST requirements — it does not depend on reading or writing Vyapar's proprietary `.vyp` file format directly.
- **Retained Risk:** Minor UI default values (e.g., default `kb_settings` flags or runtime-only SQLite indexes) remain statically inferred rather than live-GUI confirmed until `UQ-P6-01` is executed.

