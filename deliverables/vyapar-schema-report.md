# Vyapar Desktop v38.0.1 — Complete SQLite Schema & QueryGenerator Architecture Deliverables

## 1. Provenance, File Verification & Evidence Index

| Artifact | Value |
|---|---|
| **Prior Evidence Preserved** | `C:\REA-Workspace\Vyapar\phase2-db4-evidence.json` (`7,839,822` bytes, `10` records) |
| **ASAR Inventory Evidence ID** | `ev_a3addfea639a4290079dd9f23f7caed2f1537baddb05e8edf8a0a178e4ef6730` (parent `ev_b973e677b95be25e2e93014c5f73846a02da7b22c5b2c45d3340af60b566731e`) |
| **REA Extraction Evidence ID** | `ev_61e58215362720f3c757d75b8d4ff92c1b646585748fb0e3a7ac4d8a30f5a232` (`C:\REA-Workspace\Vyapar\extracted-schema-2`) |
| **FILE 1 (KMP Shared-Core)** | `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-license_util_ui-feature-access-df7dcc.bundle.js` |
| **FILE 1 Occurrence / Size / SHA-256** | `occ_f21578c59c492a3928ad6a463705620e9a16dfcc0b3a3aaa28fb318917229748` / `6,729,305` bytes / `a616d5a0747e8dfc6dcc063cbbb738d5a1fef6457520010999efad5b4fb9a862` |
| **FILE 1 REA Analysis ID** | `ev_eaa22c2135990a2cdc7a2edb28b4c52d9991804191d80c3215da496ba6f81507` (partial parent `ev_06cb1e6fc59a180b5141a632367b046297d6708feec1fdd59b9c4d29ccff1f44` — timed out at 45s AST budget; supplemented via pure-Python static string-table constant-folding on DB schema slices only) |
| **FILE 2 (QueryGenerator)** | `dbManager-DBManager_SQLite3_DBOpsHelperForDataImport_ts-DBManager_SQLite3_QueryGenerator_ts-D-52c9b3.bundle.js` |
| **FILE 2 Occurrence / Size / SHA-256** | `occ_bc2520f903887f43745068e0ab283def7cf7c0461b86aeec3532624ade8c2c58` / `188,627` bytes / `1216c9339873176452819614228e8279d6b383a442ff8f4316a502274050d5e7` |
| **FILE 2 REA Analysis ID** | `ev_feb40ecabc3cb9a0176940a2716845fc3ef8f363141824f26a53c715d8ccbbe9` (parent `ev_2e49493cc1b9a47bdf498b7a1d8e6ceeaebb026fd8cd95b9619a8baf5e1a7d2d`, `15,416` AST nodes, `0` parse failures) |
| **In-Memory SQLite Verification** | **84/84 Company DB tables + 1 View (`app_txn_reconciliation_view`) executed with 0 errors** in `sqlite3(':memory:')` with `PRAGMA foreign_keys = ON` |

## 2. `DesktopSqliteSession.createCompanyDatabase()` Execution Flow

- **Source:** FILE 1 (`~3,217,374`–`3,217,900` & `~3,423,132`) | **Evidence:** `ev_61e58215...` | **Confidence:** Observed / Exact

1. **Guard — No active transaction:** Throws `'Company database creation cannot run inside an existing transaction'` if `inTransaction` is true.

2. **Guard — Fresh DB check:** Reads `PRAGMA user_version`; throws `'Company database is not fresh: user_version is <N>, expected 0'` if `user_version !== 0`.

3. **Begin Transaction:** Opens explicit SQLite transaction (`BEGIN`).

4. **DDL Creation (`c5s`):**

   - Iterates `s5i_1` (**84 company tables**) and executes each table's `CREATE TABLE` DDL.

   - Iterates `u5i_1` (**1 SQLite View**: `app_txn_reconciliation_view`) and executes `CREATE VIEW`.

5. **Seed Initial Data (`q5r`):** Inserts default expense categories (`Petrol`, `Transport`, `Salary`, `Rent`, ...), default settings, tax/currency defaults.

6. **Stamp Initial Schema Version:** Executes **`PRAGMA user_version = 111`**.

7. **Commit / Rollback:** Commits transaction on success; rolls back in `finally` on any failure.

## 3. Complete Table Inventory (84 Company Tables + 1 View + 2 SmartQueue Templates)

**Verified Totals (Company DB):** `84` tables | `827` columns | `164` foreign keys | `35` `UNIQUE` auto-indexes | `0` `CHECK` constraints | `1` SQLite View | Initial `user_version = 111`

| # | Table Name | Columns | PK Column(s) | AutoInc | FKs | Unique Constraints | FILE 1 Raw Offset | Confidence |
|---:|---|---:|---|---:|---:|---:|---:|---|
| 1 | `attachments` | 3 | `id` | Yes | 0 | 0 | `~3219044` | Observed / Exact |
| 2 | `audit_trails` | 10 | `audit_trail_id` | Yes | 1 | 0 | `~2822537` | Observed / Exact |
| 3 | `bank_reconciliation` | 15 | `id` | Yes | 4 | 0 | `~2826252` | Observed / Exact |
| 4 | `chart_of_accounts_mapping` | 5 | `id` | Yes | 1 | 1 | `~2829308` | Observed / Exact |
| 5 | `currencies` | 5 | `id` | Yes | 0 | 1 | `~3222156` | Observed / Exact |
| 6 | `currency_exchange_rate` | 5 | `id` | Yes | 1 | 0 | `~3221499` | Observed / Exact |
| 7 | `item_adj_attachment_mappings` | 3 | `id` | Yes | 2 | 0 | `~3224019` | Observed / Exact |
| 8 | `item_adj_image_mappings` | 3 | `id` | Yes | 2 | 0 | `~3224685` | Observed / Exact |
| 9 | `item_def_assembly` | 8 | `id` | Yes | 4 | 0 | `~2846754` | Observed / Exact |
| 10 | `item_def_assembly_additional_costs` | 8 | `id` | Yes | 2 | 0 | `~2845288` | Observed / Exact |
| 11 | `item_mfg_assembly_additional_costs` | 10 | `id` | Yes | 3 | 0 | `~2849594` | Observed / Exact |
| 12 | `journal_entry` | 9 | `id` | Yes | 3 | 0 | `~2859048` | Observed / Exact |
| 13 | `journal_entry_line_items` | 7 | `id` | Yes | 4 | 0 | `~2857937` | Observed / Exact |
| 14 | `kb_address` | 12 | `address_id` | Yes | 1 | 1 | `~2820025` | Observed / Exact |
| 15 | `kb_adjustment_ist_mapping` | 4 | `adjustment_ist_mapping_id` | Yes | 2 | 0 | `~2821340` | Observed / Exact |
| 16 | `kb_bank_accounts` | 5 | `bank_account_seq_id` | Yes | 1 | 0 | `~2823581` | Observed / Exact |
| 17 | `kb_bank_adjustments` | 10 | `bank_adj_id` | Yes | 3 | 0 | `~2824631` | Observed / Exact |
| 18 | `kb_cash_adjustments` | 5 | `cash_adj_id` | Yes | 0 | 0 | `~2827655` | Observed / Exact |
| 19 | `kb_catalogue_items` | 7 | `catalogue_item_id` | Yes | 0 | 1 | `~2828468` | Observed / Exact |
| 20 | `kb_cheque_status` | 10 | `cheque_id` | Yes | 2 | 0 | `~2830258` | Observed / Exact |
| 21 | `kb_closed_link_txn_table` | 7 | `closed_link_txn_id` | Yes | 2 | 0 | `~2831592` | Observed / Exact |
| 22 | `kb_custom_fields` | 4 | `custom_field_id` | Yes | 0 | 0 | `~2833166` | Observed / Exact |
| 23 | `kb_extra_charges` | 6 | `extra_charges_id` | Yes | 1 | 0 | `~2833879` | Observed / Exact |
| 24 | `kb_firms` | 37 | `firm_id` | Yes | 6 | 1 | `~2835845` | Observed / Exact |
| 25 | `kb_images` | 2 | `image_id` | Yes | 0 | 0 | `~2839431` | Observed / Exact |
| 26 | `kb_item_adjustments` | 18 | `item_adj_id` | Yes | 8 | 0 | `~2840421` | Observed / Exact |
| 27 | `kb_item_categories` | 2 | `item_category_id` | Yes | 0 | 1 | `~2843642` | Observed / Exact |
| 28 | `kb_item_categories_mapping` | 3 | `id` | Yes | 2 | 0 | `~2842859` | Observed / Exact |
| 29 | `kb_item_images` | 6 | `item_image_id` | Yes | 2 | 0 | `~2848215` | Observed / Exact |
| 30 | `kb_item_stock_tracking` | 11 | `ist_id` | Yes | 1 | 0 | `~2851095` | Observed / Exact |
| 31 | `kb_item_units` | 5 | `unit_id` | Yes | 0 | 2 | `~2852884` | Observed / Exact |
| 32 | `kb_item_units_mapping` | 4 | `unit_mapping_id` | Yes | 2 | 0 | `~2852140` | Observed / Exact |
| 33 | `kb_items` | 42 | `item_id` | Yes | 6 | 2 | `~2854847` | Observed / Exact |
| 34 | `kb_lineitems` | 32 | `lineitem_id` | Yes | 6 | 0 | `~2862327` | Observed / Exact |
| 35 | `kb_linked_transactions` | 4 | `linked_id` | Yes | 2 | 0 | `~2864858` | Observed / Exact |
| 36 | `kb_log` | 3 | `log_id` | Yes | 0 | 0 | `~2869494` | Observed / Exact |
| 37 | `kb_names` | 34 | `name_id` | Yes | 3 | 1 | `~2872936` | Observed / Exact |
| 38 | `kb_party_groups` | 2 | `party_group_id` | Yes | 0 | 1 | `~2878944` | Observed / Exact |
| 39 | `kb_party_item_rate` | 5 | `party_item_rate_id` | Yes | 2 | 1 | `~2879571` | Observed / Exact |
| 40 | `kb_paymentTypes` | 20 | `paymentType_id` | Yes | 1 | 1 | `~2887061` | Observed / Exact |
| 41 | `kb_payment_gateway` | 27 | `paymentgateway_id` | Yes | 1 | 0 | `~2883845` | Observed / Exact |
| 42 | `kb_payment_terms` | 4 | `payment_term_id` | Yes | 0 | 2 | `~2885895` | Observed / Exact |
| 43 | `kb_prefix` | 5 | `prefix_id` | Yes | 1 | 1 | `~2889311` | Observed / Exact |
| 44 | `kb_serial_details` | 4 | `serial_id` | Yes | 1 | 0 | `~2894660` | Observed / Exact |
| 45 | `kb_serial_mapping` | 4 | `serial_mapping_id` | Yes | 3 | 0 | `~2895400` | Observed / Exact |
| 46 | `kb_settings` | 3 | `setting_id` | Yes | 0 | 1 | `~2896221` | Observed / Exact |
| 47 | `kb_tax_code` | 7 | `tax_code_id` | Yes | 0 | 1 | `~2901885` | Observed / Exact |
| 48 | `kb_tax_mapping` | 5 | `tax_mapping_id` | Yes | 2 | 0 | `~2902785` | Observed / Exact |
| 49 | `kb_tcs_tax_rates` | 6 | `tcs_tax_id` | Yes | 0 | 1 | `~2903707` | Observed / Exact |
| 50 | `kb_transactions` | 91 | `txn_id` | Yes | 17 | 0 | `~2914911` | Observed / Exact |
| 51 | `kb_txn_links` | 7 | `txn_links_id` | Yes | 3 | 0 | `~2908803` | Observed / Exact |
| 52 | `kb_txn_message_config` | 4 | `txn_type, txn_field_id` | No | 0 | 1 | `~2909875` | Observed / Exact |
| 53 | `kb_udf_fields` | 11 | `udf_field_id` | Yes | 0 | 1 | `~2921442` | Observed / Exact |
| 54 | `kb_udf_values` | 5 | `udf_value_id` | Yes | 1 | 1 | `~2922623` | Observed / Exact |
| 55 | `leads` | 11 | `id` | Yes | 3 | 2 | `~2860204` | Observed / Exact |
| 56 | `loan_accounts` | 16 | `loan_account_id` | Yes | 3 | 1 | `~2866314` | Observed / Exact |
| 57 | `loan_transactions` | 13 | `loan_txn_id` | Yes | 5 | 0 | `~2868000` | Observed / Exact |
| 58 | `loyalty_txn` | 14 | `id` | Yes | 4 | 1 | `~2870527` | Observed / Exact |
| 59 | `ops_logs` | 10 | `id` | Yes | 0 | 0 | `~2875495` | Observed / Exact |
| 60 | `other_accounts` | 10 | `id` | Yes | 2 | 0 | `~2876510` | Observed / Exact |
| 61 | `party_item_service_reminder` | 7 | `id` | Yes | 2 | 1 | `~2880873` | Observed / Exact |
| 62 | `party_notes` | 7 | `id` | Yes | 3 | 0 | `~2882026` | Observed / Exact |
| 63 | `party_to_party_transfer` | 10 | `p_txn_id` | Yes | 4 | 0 | `~2877695` | Observed / Exact |
| 64 | `pg_txn_uti_mapping` | 4 | `id` | Yes | 1 | 0 | `~2888575` | Observed / Exact |
| 65 | `reconciliation_match_groups` | 4 | `id` | Yes | 2 | 0 | `~2890181` | Observed / Exact |
| 66 | `reconciliation_matched_bank_txns` | 6 | `id` | Yes | 1 | 1 | `~2891017` | Observed / Exact |
| 67 | `reconciliation_matched_vyapar_txns` | 4 | `id` | Yes | 1 | 1 | `~2891935` | Observed / Exact |
| 68 | `recycle_bin` | 7 | `id` | Yes | 0 | 0 | `~2892716` | Observed / Exact |
| 69 | `repeat_invoice_template` | 12 | `id` | Yes | 0 | 0 | `~2893648` | Observed / Exact |
| 70 | `store_line_items` | 4 | `id` | Yes | 2 | 0 | `~2896784` | Observed / Exact |
| 71 | `store_transactions` | 7 | `id` | Yes | 3 | 0 | `~2898772` | Observed / Exact |
| 72 | `stores` | 11 | `id` | Yes | 0 | 1 | `~2897704` | Observed / Exact |
| 73 | `task_attachments` | 3 | `id` | Yes | 1 | 0 | `~2899727` | Observed / Exact |
| 74 | `tasks` | 15 | `id` | Yes | 4 | 0 | `~2900556` | Observed / Exact |
| 75 | `tds_tax_rates` | 6 | `id` | Yes | 0 | 1 | `~2904496` | Observed / Exact |
| 76 | `terms_and_conditions` | 6 | `tnc_id` | Yes | 0 | 0 | `~2905278` | Observed / Exact |
| 77 | `tnc_txn_type_mapping` | 6 | `id` | Yes | 1 | 0 | `~2906006` | Observed / Exact |
| 78 | `transaction_attachments` | 4 | `id` | Yes | 1 | 1 | `~2907944` | Observed / Exact |
| 79 | `transaction_attributes` | 8 | `id` | Yes | 2 | 1 | `~2906936` | Observed / Exact |
| 80 | `txn_payment_mapping` | 12 | `id` | Yes | 3 | 0 | `~2910781` | Observed / Exact |
| 81 | `urp_activity` | 8 | `activity_id` | Yes | 1 | 0 | `~2923648` | Observed / Exact |
| 82 | `urp_item_category_access` | 5 | `id` | Yes | 1 | 1 | `~2844199` | Observed / Exact |
| 83 | `urp_users` | 12 | `user_id` | Yes | 0 | 0 | `~2924837` | Observed / Exact |
| 84 | `van_trips` | 11 | `id` | Yes | 5 | 0 | `~2926006` | Observed / Exact |
| V1 | `app_txn_reconciliation_view` *(VIEW)* | 11 | — | — | — | — | `~2927530` | Observed / Exact |
| Q1 | `<queue_table>` *(SmartQueue template)* | — | `id` | Yes | 0 | 0 (+4 explicit indexes) | `~4686393` | Observed / High |
| Q2 | `<smart_queue_group>` *(SmartQueueGroup)* | 6 | `id` | Yes | 0 | 0 | `~4688647` | Observed / Exact |

## 4. Primary & Foreign Key Relationship Matrix

All **164 observed foreign keys** extracted from FILE 1 (`ev_61e58215...`, **Observed / Exact**, enforced via `PRAGMA foreign_keys = ON`):

| Child Table | Child Column | Referenced Parent Table | Parent Column | ON DELETE | ON UPDATE |
|---|---|---|---|---|---|
| `audit_trails` | `user_id` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `bank_reconciliation` | `modified_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `bank_reconciliation` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `bank_reconciliation` | `opening_balance_adjustment_je_id` | `journal_entry` | `id` | `SET NULL` | `NO ACTION` |
| `bank_reconciliation` | `bank_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `chart_of_accounts_mapping` | `parent_id` | `chart_of_accounts_mapping` | `id` | `NO ACTION` | `NO ACTION` |
| `currency_exchange_rate` | `currency_id` | `currencies` | `id` | `CASCADE` | `NO ACTION` |
| `item_adj_attachment_mappings` | `attachment_id` | `attachments` | `id` | `CASCADE` | `NO ACTION` |
| `item_adj_attachment_mappings` | `item_adj_id` | `kb_item_adjustments` | `item_adj_id` | `CASCADE` | `NO ACTION` |
| `item_adj_image_mappings` | `image_id` | `kb_images` | `image_id` | `CASCADE` | `NO ACTION` |
| `item_adj_image_mappings` | `item_adj_id` | `kb_item_adjustments` | `item_adj_id` | `CASCADE` | `NO ACTION` |
| `item_def_assembly` | `def_assembly_item_unit_mapping_id` | `kb_item_units_mapping` | `unit_mapping_id` | `NO ACTION` | `NO ACTION` |
| `item_def_assembly` | `def_assembly_item_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `item_def_assembly` | `def_assembly_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `item_def_assembly` | `assembled_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `item_def_assembly_additional_costs` | `def_assembly_payment_type` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `item_def_assembly_additional_costs` | `assembled_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `item_mfg_assembly_additional_costs` | `mfg_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `item_mfg_assembly_additional_costs` | `mfg_assembly_payment_type` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `item_mfg_assembly_additional_costs` | `mfg_adj_id` | `kb_item_adjustments` | `item_adj_id` | `NO ACTION` | `NO ACTION` |
| `journal_entry` | `modified_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `journal_entry` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `journal_entry` | `journal_firm_id` | `kb_firms` | `firm_id` | `NO ACTION` | `NO ACTION` |
| `journal_entry_line_items` | `txn_link_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `journal_entry_line_items` | `reference_account_id` | `chart_of_accounts_mapping` | `id` | `NO ACTION` | `NO ACTION` |
| `journal_entry_line_items` | `account_id` | `chart_of_accounts_mapping` | `id` | `NO ACTION` | `NO ACTION` |
| `journal_entry_line_items` | `journal_entry_id` | `journal_entry` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_address` | `name_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_adjustment_ist_mapping` | `adjustment_ist_mapping_adjustment_id` | `kb_item_adjustments` | `item_adj_id` | `NO ACTION` | `NO ACTION` |
| `kb_adjustment_ist_mapping` | `adjustment_ist_mapping_ist_id` | `kb_item_stock_tracking` | `ist_id` | `NO ACTION` | `NO ACTION` |
| `kb_bank_accounts` | `paymentType_id` | `kb_paymentTypes` | `paymentType_id` | `CASCADE` | `NO ACTION` |
| `kb_bank_adjustments` | `bank_adj_image_id` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `kb_bank_adjustments` | `bank_adj_bank_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `kb_bank_adjustments` | `bank_adj_to_bank_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `kb_cheque_status` | `cheque_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_cheque_status` | `cheque_closed_txn_ref_id` | `kb_closed_link_txn_table` | `closed_link_txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_closed_link_txn_table` | `txn_links_closed_txn_category_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_closed_link_txn_table` | `txn_links_closed_txn_name_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_extra_charges` | `tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_firms` | `firm_pg_linked_account_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `kb_firms` | `firm_collect_payment_bank_id` | `kb_paymentTypes` | `paymentType_id` | `SET DEFAULT` | `NO ACTION` |
| `kb_firms` | `firm_invoice_printing_bank_id` | `kb_paymentTypes` | `paymentType_id` | `SET DEFAULT` | `NO ACTION` |
| `kb_firms` | `firm_signature` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `kb_firms` | `firm_visiting_card` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `kb_firms` | `firm_logo` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `trip_id` | `van_trips` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `store_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_ist_id` | `kb_item_stock_tracking` | `ist_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_mfg_adj_id` | `kb_item_adjustments` | `item_adj_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_unit_mapping_id` | `kb_item_units_mapping` | `unit_mapping_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_adjustments` | `item_adj_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_categories_mapping` | `category_id` | `kb_item_categories` | `item_category_id` | `CASCADE` | `NO ACTION` |
| `kb_item_categories_mapping` | `item_id` | `kb_items` | `item_id` | `CASCADE` | `NO ACTION` |
| `kb_item_images` | `catalogue_item_id` | `kb_catalogue_items` | `catalogue_item_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_images` | `item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_stock_tracking` | `ist_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_units_mapping` | `secondary_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_item_units_mapping` | `base_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `item_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `unit_mapping_id` | `kb_item_units_mapping` | `unit_mapping_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `secondary_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_items` | `base_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `lineitem_ist_id` | `kb_item_stock_tracking` | `ist_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `lineitem_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `lineitem_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `lineitem_unit_mapping_id` | `kb_item_units_mapping` | `unit_mapping_id` | `NO ACTION` | `NO ACTION` |
| `kb_lineitems` | `lineitem_unit_id` | `kb_item_units` | `unit_id` | `NO ACTION` | `NO ACTION` |
| `kb_linked_transactions` | `txn_destination_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_linked_transactions` | `txn_source_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_names` | `name_group_id` | `kb_party_groups` | `party_group_id` | `NO ACTION` | `NO ACTION` |
| `kb_names` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_names` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_party_item_rate` | `party_item_rate_party_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_party_item_rate` | `party_item_rate_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_paymentTypes` | `pg_linked_account_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `kb_payment_gateway` | `paymentType_id` | `kb_paymentTypes` | `paymentType_id` | `CASCADE` | `NO ACTION` |
| `kb_prefix` | `prefix_firm_id` | `kb_firms` | `firm_id` | `NO ACTION` | `NO ACTION` |
| `kb_serial_details` | `serial_item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `kb_serial_mapping` | `serial_mapping_adj_id` | `kb_item_adjustments` | `item_adj_id` | `NO ACTION` | `NO ACTION` |
| `kb_serial_mapping` | `serial_mapping_lineitem_id` | `kb_lineitems` | `lineitem_id` | `NO ACTION` | `NO ACTION` |
| `kb_serial_mapping` | `serial_mapping_serial_id` | `kb_serial_details` | `serial_id` | `NO ACTION` | `NO ACTION` |
| `kb_tax_mapping` | `tax_mapping_code_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_tax_mapping` | `tax_mapping_group_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `currency_id` | `currencies` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `tnc_id` | `terms_and_conditions` | `tnc_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_tds_tax_id` | `tds_tax_rates` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `store_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_payment_term_id` | `kb_payment_terms` | `payment_term_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_paymentgateway_paymenttype_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_firm_id` | `kb_firms` | `firm_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_category_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_tcs_tax_id` | `kb_tcs_tax_rates` | `tcs_tax_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_name_id` | `kb_names` | `name_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `ac3_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `ac2_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `ac1_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_prefix_id` | `kb_prefix` | `prefix_id` | `NO ACTION` | `NO ACTION` |
| `kb_transactions` | `txn_tax_id` | `kb_tax_code` | `tax_code_id` | `NO ACTION` | `NO ACTION` |
| `kb_txn_links` | `txn_links_closed_txn_ref_id` | `kb_closed_link_txn_table` | `closed_link_txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_txn_links` | `txn_links_txn_2_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_txn_links` | `txn_links_txn_1_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `kb_udf_values` | `udf_value_field_id` | `kb_udf_fields` | `udf_field_id` | `NO ACTION` | `NO ACTION` |
| `leads` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `leads` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `leads` | `party_id` | `kb_names` | `name_id` | `SET DEFAULT` | `NO ACTION` |
| `loan_accounts` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loan_accounts` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loan_accounts` | `firm_id` | `kb_firms` | `firm_id` | `NO ACTION` | `NO ACTION` |
| `loan_transactions` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loan_transactions` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loan_transactions` | `txn_desc_image_id` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `loan_transactions` | `payment_acc_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `loan_transactions` | `loan_account_id` | `loan_accounts` | `loan_account_id` | `NO ACTION` | `NO ACTION` |
| `loyalty_txn` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loyalty_txn` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `loyalty_txn` | `party_id` | `kb_names` | `name_id` | `CASCADE` | `NO ACTION` |
| `loyalty_txn` | `txn_id` | `kb_transactions` | `txn_id` | `CASCADE` | `NO ACTION` |
| `other_accounts` | `modified_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `other_accounts` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `party_item_service_reminder` | `item_id` | `kb_items` | `item_id` | `CASCADE` | `NO ACTION` |
| `party_item_service_reminder` | `name_id` | `kb_names` | `name_id` | `CASCADE` | `NO ACTION` |
| `party_notes` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `party_notes` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `party_notes` | `party_id` | `kb_names` | `name_id` | `CASCADE` | `NO ACTION` |
| `party_to_party_transfer` | `p_txn_firm_id` | `kb_firms` | `firm_id` | `NO ACTION` | `NO ACTION` |
| `party_to_party_transfer` | `p_txn_image_id` | `kb_images` | `image_id` | `NO ACTION` | `NO ACTION` |
| `party_to_party_transfer` | `p_paid_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `party_to_party_transfer` | `p_received_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `pg_txn_uti_mapping` | `pg_txn_id` | `kb_transactions` | `txn_id` | `NO ACTION` | `NO ACTION` |
| `reconciliation_match_groups` | `adjustment_je_id` | `journal_entry` | `id` | `SET NULL` | `NO ACTION` |
| `reconciliation_match_groups` | `reconciliation_id` | `bank_reconciliation` | `id` | `CASCADE` | `NO ACTION` |
| `reconciliation_matched_bank_txns` | `match_group_id` | `reconciliation_match_groups` | `id` | `CASCADE` | `NO ACTION` |
| `reconciliation_matched_vyapar_txns` | `match_group_id` | `reconciliation_match_groups` | `id` | `CASCADE` | `NO ACTION` |
| `store_line_items` | `item_id` | `kb_items` | `item_id` | `NO ACTION` | `NO ACTION` |
| `store_line_items` | `store_txn_id` | `store_transactions` | `id` | `CASCADE` | `NO ACTION` |
| `store_transactions` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `store_transactions` | `to_store_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |
| `store_transactions` | `from_store_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |
| `task_attachments` | `task_id` | `tasks` | `id` | `CASCADE` | `NO ACTION` |
| `tasks` | `assigned_to` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `tasks` | `updated_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `tasks` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `tasks` | `lead_id` | `leads` | `id` | `NO ACTION` | `NO ACTION` |
| `tnc_txn_type_mapping` | `tnc_id` | `terms_and_conditions` | `tnc_id` | `CASCADE` | `NO ACTION` |
| `transaction_attachments` | `txn_id` | `kb_transactions` | `txn_id` | `CASCADE` | `NO ACTION` |
| `transaction_attributes` | `trip_id` | `van_trips` | `id` | `NO ACTION` | `NO ACTION` |
| `transaction_attributes` | `txn_id` | `kb_transactions` | `txn_id` | `CASCADE` | `NO ACTION` |
| `txn_payment_mapping` | `txn_id` | `kb_transactions` | `txn_id` | `CASCADE` | `NO ACTION` |
| `txn_payment_mapping` | `cheque_id` | `kb_cheque_status` | `cheque_id` | `CASCADE` | `NO ACTION` |
| `txn_payment_mapping` | `payment_id` | `kb_paymentTypes` | `paymentType_id` | `NO ACTION` | `NO ACTION` |
| `urp_activity` | `activity_actor` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `urp_item_category_access` | `urp_user_id` | `urp_users` | `user_id` | `CASCADE` | `NO ACTION` |
| `van_trips` | `closed_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `van_trips` | `created_by` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `van_trips` | `stock_return_store_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |
| `van_trips` | `salesman_id` | `urp_users` | `user_id` | `NO ACTION` | `NO ACTION` |
| `van_trips` | `van_id` | `stores` | `id` | `NO ACTION` | `NO ACTION` |

## 5. Index Inventory

### 5.1 Explicit `CREATE INDEX` Statements (SmartQueue / SmartConnect DB — FILE 1 `~4,687,000–4,687,500`, `ev_61e58215...`, Observed / Exact)

| Index Name | Target Table | Columns / Order | Unique | Scope |
|---|---|---|---|---|
| `sc_idx_priority` | `<queue_table>` | `(status, priority ASC, id ASC)` | No | SmartConnect Queue DB |
| `sc_idx_fifo` | `<queue_table>` | `(status, created_at ASC, id ASC)` | No | SmartConnect Queue DB |
| `sc_idx_retry` | `<queue_table>` | `(status, last_attempt_at)` | No | SmartConnect Queue DB |
| `sc_idx_grp_id` | `<queue_table>` | `(grp_id)` (`IF NOT EXISTS`) | No | SmartConnect Queue DB |

### 5.2 Company DB Constraints & SQLite Auto-Indexes (`34` `UNIQUE` constraints; `0` explicit `CREATE INDEX` in `createCompanyDatabase`)

| Table | SQLite Auto-Index | Origin | Indexed Column(s) |
|---|---|---|---|
| `chart_of_accounts_mapping` | `sqlite_autoindex_chart_of_accounts_mapping_1` | `UNIQUE` | `account_code` |
| `currencies` | `sqlite_autoindex_currencies_1` | `UNIQUE` | `currency_uid` |
| `kb_address` | `sqlite_autoindex_kb_address_1` | `UNIQUE` | `name_id, address_type, address` |
| `kb_catalogue_items` | `sqlite_autoindex_kb_catalogue_items_1` | `UNIQUE` | `catalogue_item_code` |
| `kb_firms` | `sqlite_autoindex_kb_firms_1` | `UNIQUE` | `firm_name` |
| `kb_item_categories` | `sqlite_autoindex_kb_item_categories_1` | `UNIQUE` | `item_category_name` |
| `kb_item_units` | `sqlite_autoindex_kb_item_units_2` | `UNIQUE` | `unit_short_name` |
| `kb_item_units` | `sqlite_autoindex_kb_item_units_1` | `UNIQUE` | `unit_name` |
| `kb_items` | `sqlite_autoindex_kb_items_2` | `UNIQUE` | `item_name, item_type` |
| `kb_items` | `sqlite_autoindex_kb_items_1` | `UNIQUE` | `item_code` |
| `kb_names` | `sqlite_autoindex_kb_names_1` | `UNIQUE` | `full_name, name_type` |
| `kb_party_groups` | `sqlite_autoindex_kb_party_groups_1` | `UNIQUE` | `party_group_name` |
| `kb_party_item_rate` | `sqlite_autoindex_kb_party_item_rate_1` | `UNIQUE` | `party_item_rate_item_id, party_item_rate_party_id` |
| `kb_paymentTypes` | `sqlite_autoindex_kb_paymentTypes_1` | `UNIQUE` | `paymentType_name` |
| `kb_payment_terms` | `sqlite_autoindex_kb_payment_terms_2` | `UNIQUE` | `term_days` |
| `kb_payment_terms` | `sqlite_autoindex_kb_payment_terms_1` | `UNIQUE` | `term_name` |
| `kb_prefix` | `sqlite_autoindex_kb_prefix_1` | `UNIQUE` | `prefix_firm_id, prefix_txn_type, prefix_value` |
| `kb_settings` | `sqlite_autoindex_kb_settings_1` | `UNIQUE` | `setting_key` |
| `kb_tax_code` | `sqlite_autoindex_kb_tax_code_1` | `UNIQUE` | `tax_code_name` |
| `kb_tcs_tax_rates` | `sqlite_autoindex_kb_tcs_tax_rates_1` | `UNIQUE` | `tcs_tax_name` |
| `kb_txn_message_config` | `sqlite_autoindex_kb_txn_message_config_1` | `pk` | `txn_type, txn_field_id` |
| `kb_udf_fields` | `sqlite_autoindex_kb_udf_fields_1` | `UNIQUE` | `udf_firm_id, udf_field_type, udf_txn_type, udf_field_no` |
| `kb_udf_values` | `sqlite_autoindex_kb_udf_values_1` | `UNIQUE` | `udf_value_field_id, udf_ref_id` |
| `leads` | `sqlite_autoindex_leads_2` | `UNIQUE` | `party_id` |
| `leads` | `sqlite_autoindex_leads_1` | `UNIQUE` | `name` |
| `loan_accounts` | `sqlite_autoindex_loan_accounts_1` | `UNIQUE` | `loan_account_name` |
| `loyalty_txn` | `sqlite_autoindex_loyalty_txn_1` | `UNIQUE` | `txn_id` |
| `party_item_service_reminder` | `sqlite_autoindex_party_item_service_reminder_1` | `UNIQUE` | `name_id, item_id` |
| `reconciliation_matched_bank_txns` | `sqlite_autoindex_reconciliation_matched_bank_txns_1` | `UNIQUE` | `match_group_id, bank_txn_uuid` |
| `reconciliation_matched_vyapar_txns` | `sqlite_autoindex_reconciliation_matched_vyapar_txns_1` | `UNIQUE` | `match_group_id, source_id, source_type` |
| `stores` | `sqlite_autoindex_stores_1` | `UNIQUE` | `name` |
| `tds_tax_rates` | `sqlite_autoindex_tds_tax_rates_1` | `UNIQUE` | `name` |
| `transaction_attachments` | `sqlite_autoindex_transaction_attachments_1` | `UNIQUE` | `uuid` |
| `transaction_attributes` | `sqlite_autoindex_transaction_attributes_1` | `UNIQUE` | `txn_id` |
| `urp_item_category_access` | `sqlite_autoindex_urp_item_category_access_1` | `UNIQUE` | `urp_user_id` |

## 6. Transaction Type Mapping (`TxnTypeConstant`)

- **Source:** FILE 1 (`~4,202,719`, `exports.TxnTypeConstant`) & cross-referenced in FILE 2 (`Mod 0x55172`, `Mod 0x42b47`, `ev_feb40eca...`) | **Confidence:** Observed / Exact

| Decimal | Hex | Constant Name | Semantic Description (Inferred from Name/Usage) |
|---:|---|---|---|
| `1` | `0x01` | `TXN_TYPE_SALE` | Sale Invoice |
| `2` | `0x02` | `TXN_TYPE_PURCHASE` | Purchase Bill |
| `3` | `0x03` | `TXN_TYPE_CASHIN` | Payment-In (Receipt) |
| `4` | `0x04` | `TXN_TYPE_CASHOUT` | Payment-Out (Disbursement) |
| `5` | `0x05` | `TXN_TYPE_ROPENBALANCE` | Receivable Opening Balance |
| `6` | `0x06` | `TXN_TYPE_POPENBALANCE` | Payable Opening Balance |
| `7` | `0x07` | `TXN_TYPE_EXPENSE` | Expense |
| `8` | `0x08` | `TXN_TYPE_BEGINNING_BALANCE_PAYABLE` | Beginning Balance Payable |
| `9` | `0x09` | `TXN_TYPE_BEGINNING_BALANCE_RECEIVABLE` | Beginning Balance Receivable |
| `10` | `0x0a` | `TXN_TYPE_ADJ_OPENING` | Item Opening Stock Adjustment |
| `11` | `0x0b` | `TXN_TYPE_ADJ_ADD` | Item Stock Add Adjustment |
| `12` | `0x0c` | `TXN_TYPE_ADJ_REDUCE` | Item Stock Reduce Adjustment |
| `13` | `0x0d` | `TXN_TYPE_BANK_OPENING` | Bank Opening Balance |
| `14` | `0x0e` | `TXN_TYPE_BANK_ADJ_ADD` | Bank Adjustment Add (with Cash) |
| `15` | `0x0f` | `TXN_TYPE_BANK_ADJ_REDUCE` | Bank Adjustment Reduce (with Cash) |
| `16` | `0x10` | `TXN_TYPE_BANK_BALANCE_FORWARD` | Bank Balance Forward |
| `17` | `0x11` | `TXN_TYPE_BANK_ADJ_ADD_WITHOUT_CASH` | Bank Adjustment Add (without Cash) |
| `18` | `0x12` | `TXN_TYPE_BANK_ADJ_REDUCE_WITHOUT_CASH` | Bank Adjustment Reduce (without Cash) |
| `19` | `0x13` | `TXN_TYPE_CASH_ADJ_ADD` | Cash Adjustment Add |
| `20` | `0x14` | `TXN_TYPE_CASH_ADJ_REDUCE` | Cash Adjustment Reduce |
| `21` | `0x15` | `TXN_TYPE_SALE_RETURN` | Sale Return / Credit Note |
| `22` | `0x16` | `TXN_TYPE_CHEQUE_TRANSFER` | Cheque Transfer |
| `23` | `0x17` | `TXN_TYPE_PURCHASE_RETURN` | Purchase Return / Debit Note |
| `24` | `0x18` | `TXN_TYPE_SALE_ORDER` | Sale Order |
| `25` | `0x19` | `TXN_TYPE_BANK_TO_BANK` | Bank-to-Bank Transfer |
| `26` | `0x1a` | `TXN_TYPE_CASH_OPENINGBALANCE` | Cash Opening Balance |
| `27` | `0x1b` | `TXN_TYPE_ESTIMATE` | Estimate / Quotation |
| `28` | `0x1c` | `TXN_TYPE_PURCHASE_ORDER` | Purchase Order |
| `29` | `0x1d` | `TXN_TYPE_OTHER_INCOME` | Other Income |
| `30` | `0x1e` | `TXN_TYPE_DELIVERY_CHALLAN` | Delivery Challan |
| `31` | `0x1f` | `TXN_TYPE_LINKED_CASHIN_OPENINGBALANCE` | Linked Payment-In Opening Balance |
| `32` | `0x20` | `TXN_TYPE_LINKED_CASHOUT_OPENINGBALANCE` | Linked Payment-Out Opening Balance |
| `40` | `0x28` | `TXN_TYPE_LOAN_STARTING_BALANCE` | Loan Starting Balance |
| `41` | `0x29` | `TXN_TYPE_LOAN_PROCESSING_FEE` | Loan Processing Fee |
| `42` | `0x2a` | `TXN_TYPE_LOAN_ADJUSTMENT` | Loan Adjustment |
| `43` | `0x2b` | `TXN_TYPE_LOAN_EMI_PAYMENT` | Loan EMI Payment |
| `44` | `0x2c` | `TXN_TYPE_LOAN_CLOSE_BOOK_ADJ` | Loan Close-Book Adjustment |
| `45` | `0x2d` | `TXN_TYPE_LOAN_CHARGES` | Loan Charges |
| `50` | `0x32` | `TXN_TYPE_PARTY_TO_PARTY_TRANSFER_RECEIVED` | Party-to-Party Transfer (Received) |
| `51` | `0x33` | `TXN_TYPE_PARTY_TO_PARTY_TRANSFER_PAID` | Party-to-Party Transfer (Paid) |
| `52` | `0x34` | `TXN_TYPE_ADJ_MANUFACTURE` | Manufacturing Stock Addition |
| `53` | `0x35` | `TXN_TYPE_ADJ_CONSUMPTION` | Manufacturing Raw Material Consumption |
| `60` | `0x3c` | `TXN_TYPE_SALE_FA` | Fixed Asset Sale |
| `61` | `0x3d` | `TXN_TYPE_PURCHASE_FA` | Fixed Asset Purchase |
| `62` | `0x3e` | `TXN_TYPE_ADJ_OPENING_FA` | Fixed Asset Opening Balance |
| `63` | `0x3f` | `TXN_TYPE_ADJ_APPRECIATE` | Fixed Asset Appreciation |
| `64` | `0x40` | `TXN_TYPE_ADJ_DEPRECIATE` | Fixed Asset Depreciation |
| `65` | `0x41` | `TXN_TYPE_CANCELLED_SALE` | Cancelled Sale Invoice |
| `66` | `0x42` | `TXN_TYPE_STOCK_TRANSFER` | Store-to-Store Stock Transfer |
| `67` | `0x43` | `TXN_TYPE_LOYALTY_ADD_POINTS / TXN_TYPE_PARTY_OPENING` | Loyalty Points Added / Party Opening (shared code 67) |
| `68` | `0x44` | `TXN_TYPE_LOYALTY_REDUCE_POINTS` | Loyalty Points Redeemed/Reduced |
| `69` | `0x45` | `TXN_TYPE_LOYALTY_OPENING_BALANCE` | Loyalty Points Opening Balance |
| `70` | `0x46` | `TXN_TYPE_JOB_WORK_OUT_CHALLAN` | Job Work Out Challan |
| `71` | `0x47` | `TXN_TYPE_JOB_WORK_OUT` | Job Work Out |
| `72` | `0x48` | `TXN_TYPE_ADJ_MANUFACTURE_CHALLAN` | Manufacturing Challan Addition |
| `73` | `0x49` | `TXN_TYPE_ADJ_CONSUMPTION_CHALLAN` | Consumption Challan Deduction |
| `74` | `0x4a` | `TXN_TYPE_OTHER_ACCOUNT_OPENING` | Other Account Opening Balance |
| `80` | `0x50` | `TXN_JOURNAL_ENTRY` | Journal Entry |
| `81` | `0x51` | `TXN_TYPE_JE_PARTY_RECEIVED` | Journal Entry Party Received |
| `82` | `0x52` | `TXN_TYPE_JE_PARTY_PAID` | Journal Entry Party Paid |
| `83` | `0x53` | `TXN_TYPE_PROFORMA` | Proforma Invoice |
| `-404` | `-0x194` | `TXN_TYPE_CLUMPED_PURCHASE` | Clumped Purchase (Virtual/UI) |
| `-405` | `-0x195` | `PAYMENT_REMINDER` | Payment Reminder (Virtual/UI) |

## 7. File 2 (`QueryGenerator` & `DBOpsHelperForDataImport`) SQL Template Catalog

- **Source:** `dbManager-DBManager_SQLite3_DBOpsHelperForDataImport_ts-DBManager_SQLite3_QueryGenerator_ts-D-52c9b3.bundle.js` | **REA Evidence:** `ev_feb40ecabc3cb9a0176940a2716845fc3ef8f363141824f26a53c715d8ccbbe9` (parent `ev_2e49493cc1b9a47bdf498b7a1d8e6ceeaebb026fd8cd95b9619a8baf5e1a7d2d`) | **Confidence:** Observed / Exact

- **Purpose:** Data import / Tally migration SQLite helper (`DBOpsHelperForDataImport`, `Mod 0x943b`) plus 19 entity-specific SQL query generator modules (`63` methods total).

- **Key Literal `DB_TABLE_*` -> SQLite Table Name Observations in FILE 2:** `kb_transactions` (`DB_TABLE_TRANSACTIONS`), `kb_lineitems` (`DB_TABLE_LINEITEMS`), `kb_item_adjustments` (`DB_TABLE_ITEM_ADJUSTMENT`), verified alongside FILE 1's 84 exact table names.

- **Key Multi-Table Joins & Unions in FILE 2 (`Mod 0x55172`):**

  - `getSelectQueryForItemExpectedDataLineItem` (`@6498`): `kb_lineitems LI INNER JOIN kb_transactions Txns ON LI.lineitem_txn_id = Txns.txn_id` (filters `TXN_TYPE_SALE`, `PURCHASE`, `PURCHASE_RETURN`, `SALE_RETURN`, optional store/date filter, `GROUP BY item_id, txn_type`).

  - `getSelectQueryForItemExpectedData` (`@8330`): `UNION ALL` combining `kb_lineitems INNER JOIN kb_transactions` (negating qty on `SALE` / `PURCHASE_RETURN`) with `kb_item_adjustments` (negating qty on `ADJ_REDUCE` / `ADJ_CONSUMPTION`).

  - `getSelectQueryForExpectedNameBalance` (`@11251`): `UNION ALL` combining `kb_transactions` with Journal Entry party balances (`getJETxnForExpectedNameBalance`) grouped by `txn_name_id, txn_type`.

  - `getQueryForPuchaseLineItemList` (`@17069`): 3-way `UNION ALL` of `kb_lineitems INNER JOIN kb_transactions` (`WHERE txn_type = 2`) + `kb_item_adjustments` (`ADJ_ADD`, `ADJ_MANUFACTURE`) + `kb_item_adjustments` (`ADJ_OPENING`), ordered by `txn_date DESC, txn_id DESC`.

- **Migration / Import Dependency (`Mod 0x943b` `DBOpsHelperForDataImport`):** Exposes `setCurrentDBVersion(v)` -> `pragma user_version = <v>`, `beginTransaction`/`commitTransaction`/`endTransaction` (ref-counted via `openTransactionCount`), `getLastInsertId`, and Tally import `INSERT`/`UPDATE` generators (`LoanAccountFromTally`, `LoanTransactionsFromTally`, `PaymentInfoFromTally`).

| Webpack Module | Decoded Offset | Target Table(s) | Methods & SQL Operations |
|---|---|---|---|
| `0x943b` | `1073..5796` | *(helper/connection)* | `createDBConnection` (helper); `setCurrentDBVersion` (PRAGMA); `logError` (helper); `writeData` (helper); `getData` (helper); `getFirstRowData` (helper); `beginTransaction` (BEGIN); `commitTransaction` (COMMIT); `endTransaction` (ROLLBACK); `closeConnection` (helper); `getLastInsertId` (helper) |
| `0x55172` | `5796..19060` | `DB_TABLE_ITEMS`, `DB_TABLE_ITEM_ADJUSTMENT`, `DB_TABLE_LINEITEMS`, `DB_TABLE_LINKED_TRANSACTION`, `DB_TABLE_NAMES`, `DB_TABLE_TAX_CODE`, `DB_TABLE_TRANSACTIONS`, `kb_item_adjustments`, `kb_lineitems`, `kb_transactions` | `getSelectQueryForItemExpectedDataLineItem` (SELECT); `getSelectQueryForItemExpectedData` (SELECT); `getSelectQueryForExpectedNameBalance` (SELECT); `getSelectQueryForItemExpectedDataAdjustment` (SELECT); `getSelectQueryTofindTaxCodeIdByTaxRate` (SELECT); `getQueryToCreateNewTaxRate` (INSERT); `getSelectQueryToFindNameIdFromName` (SELECT); `getInsertQueryForLinkedTransaction` (INSERT); `getUpdateQueryForItemStockValue` (UPDATE); `getQueryForPuchaseLineItemList` (SELECT) |
| `0xaa85` | `19060..25771` | *(helper/connection)* | `getInsertQueryForFirm` (INSERT) |
| `0x720de` | `25771..35805` | `DB_TABLE_ITEMS` | `getUpdateQueryForItemStockValue` (UPDATE); `getUpdateQueryForItemSalePrice` (UPDATE); `getUpdateQueryForItemPurchasePrice` (UPDATE); `getInsertQueryForItem` (INSERT); `getSelectQueryToFindItemIdByItemName` (SELECT); `getSelectQueryForFixedAssetList` (SELECT) |
| `0x3c4d` | `35805..39452` | `DB_TABLE_ITEM_ADJUSTMENT` | `getInsertQueryForItemAdjustment` (INSERT); `getInsertQueryForOpeningFixedAsset` (INSERT); `getSelectQueryForAdjustments` (helper) |
| `0x14c72` | `39452..40815` | `DB_TABLE_ITEM_CATEGORIES` | `getInsertQueryForItemCategory` (INSERT); `getItemCategoryIdQuery` (SELECT) |
| `0xce766` | `40815..41894` | `DB_TABLE_ITEM_CATEGORIES_MAPPING` | `getInsertQueryForItemCategoryMapping` (INSERT) |
| `0x7ee60` | `41894..44843` | `DB_TABLE_JOURNAL_ENTRY`, `DB_TABLE_JOURNAL_ENTRY_LINEITEMS` | `getInsertQueryForJournalEntry` (INSERT (QueryBuilder)); `getInsertQueryForJournalEntryLineitem` (INSERT (QueryBuilder)) |
| `0x29bf0` | `44843..51093` | `DB_TABLE_LINEITEMS` | `getInsertQueryForLineItem` (INSERT) |
| `0x4f654` | `51093..56270` | `DB_TABLE_LOAN_ACCOUNTS` | `getInsertQueryForLoanAccount` (INSERT); `getSelectQueryForLoanAccounts` (SELECT); `getInsertQueryForLoanAccountFromTally` (INSERT); `getUpdateQueryForLoanAccountFromTally` (UPDATE) |
| `0x42b47` | `56270..60522` | `DB_TABLE_LOAN_TRANSACTIONS` | `getInsertQueryForLoanTransactions` (INSERT); `getInsertQueryForLoanTransactionsFromTally` (INSERT) |
| `0x37316` | `60522..61488` | `DB_TABLE_PARTY_GROUPS` | `getInsertQueryForPartyGroup` (INSERT) |
| `0x3390f` | `61488..67580` | `DB_TABLE_PAYMENT_TYPE` | `getSelectQueryToFindBankIdFromBankName` (SELECT); `getBankDetailsIdQuery` (SELECT); `getUpdateQueryForPaymentInfoFromTally` (UPDATE); `getInsertQueryForPaymentInfo` (INSERT); `getSelectQueryForBankAndCashAccounts` (SELECT) |
| `0x9cc55` | `67580..68762` | `DB_TABLE_SETTINGS` | `getInsertQueryForSettings` (INSERT OR REPLACE) |
| `0xe9bfa` | `68762..70627` | `DB_TABLE_TCS_TAX_RATES` | `getInsertQueryForTCSTaxRate` (INSERT); `getSelectQueryForTcsTaxRate` (SELECT) |
| `0xdc287` | `70627..72281` | `DB_TABLE_TDS_TAX_RATES` | `getInsertQueryForTDSTaxRate` (INSERT); `getSelectQueryForTDSTaxRate` (SELECT) |
| `0xa24d5` | `72281..80872` | `DB_TABLE_TAX_CODE` | `trimToString` (helper); `getTaxRateIdQuery` (SELECT); `getInsertQueryForTaxRate` (INSERT); `getSelectQueryToCheckVat13` (SELECT); `getInsertQueryForVat13` (INSERT); `getInsertQueryForExempt` (INSERT); `getSelectQueryForVat0` (SELECT); `getSelectQueryForVat5` (SELECT); `getInsertQueryForVat0` (INSERT); `getInsertQueryForVat5` (INSERT); `getSelectQueryToCheckEmptyRate` (SELECT); `getInsertQueryForIGSTTaxRate` (INSERT); `getInsertQueryForSGSTTaxRate` (INSERT); `getInsertQueryForCGSTTaxRate` (INSERT); `getInsertQueryForGSTTaxRate` (INSERT); `getSelectQueryToFindTaxIdByTaxName` (SELECT); `getSelectQueryToFindTaxIdByTaxRateAndType` (SELECT) |
| `0x422fc` | `80872..81778` | `DB_TABLE_TAX_MAPPING` | `getInsertQueryForTaxMapping` (INSERT) |
| `0x3729f` | `81778..83399` | `DB_TABLE_ITEM_UNITS` | `getSelectQueryFindUnitIdByShortName` (SELECT); `getInsertQueryForItemUnit` (INSERT) |
| `0x2a729` | `83399..85375` | `DB_TABLE_ITEM_UNITS_MAPPING` | `getInsertQueryForItemUnitMapping` (INSERT); `getQueryToFindItemUnitMappingId` (SELECT) |

## 8. Mermaid Entity-Relationship Diagram (Core Accounting & Billing Ledger)

```mermaid
erDiagram
    kb_firms ||--o{ kb_transactions : firm_id
    kb_firms ||--o{ kb_prefix : prefix_firm_id
    kb_firms ||--o{ loan_accounts : firm_id
    kb_firms ||--o{ journal_entry : journal_firm_id
    kb_party_groups ||--o{ kb_names : name_group_id
    kb_names ||--o{ kb_address : name_id
    kb_names ||--o{ party_notes : party_id
    kb_names ||--o{ kb_transactions : txn_name_id
    kb_names ||--o{ kb_party_item_rate : party_id
    kb_items ||--o{ kb_lineitems : item_id
    kb_items ||--o{ kb_item_adjustments : item_adj_item_id
    kb_items ||--o{ kb_item_stock_tracking : ist_item_id
    kb_items ||--o{ kb_item_categories_mapping : item_id
    kb_item_categories ||--o{ kb_item_categories_mapping : category_id
    kb_item_units ||--o{ kb_items : base_and_secondary_unit
    kb_transactions ||--o{ kb_lineitems : lineitem_txn_id
    kb_transactions ||--o{ kb_txn_links : txn_1_and_txn_2
    kb_transactions ||--o{ txn_payment_mapping : txn_id
    kb_transactions ||--o{ kb_cheque_status : cheque_txn_id
    kb_transactions ||--o{ audit_trails : txn_id
    kb_transactions ||--o{ transaction_attachments : txn_id
    kb_transactions ||--o{ transaction_attributes : txn_id
    kb_paymentTypes ||--o{ txn_payment_mapping : payment_id
    kb_paymentTypes ||--o{ kb_bank_accounts : paymentType_id
    kb_paymentTypes ||--o{ kb_bank_adjustments : bank_adj_bank_id
    kb_paymentTypes ||--o{ bank_reconciliation : bank_id
    bank_reconciliation ||--o{ reconciliation_match_groups : reconciliation_id
    reconciliation_match_groups ||--o{ reconciliation_matched_bank_txns : match_group_id
    reconciliation_match_groups ||--o{ reconciliation_matched_vyapar_txns : match_group_id
    journal_entry ||--o{ journal_entry_line_items : journal_entry_id
    chart_of_accounts_mapping ||--o{ journal_entry_line_items : account_id
    loan_accounts ||--o{ loan_transactions : loan_account_id
    stores ||--o{ store_transactions : from_and_to_store
    store_transactions ||--o{ store_line_items : store_txn_id
    kb_tax_code ||--o{ kb_tax_mapping : group_and_code
    kb_udf_fields ||--o{ kb_udf_values : udf_value_field_id
    urp_users ||--o{ urp_activity : actor
```

## 9. Complete Column-Level Data Dictionary (All 84 Company Tables)

### `attachments` (3 columns | FILE 1 offset `~3219044` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `url` | `varchar(256)` | NO | — | — |
| 3 | `name` | `varchar(1024)` | NO | — | — |

### `audit_trails` (10 columns | FILE 1 offset `~2822537` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `audit_trail_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_id` | `INTEGER` | NO | — | — |
| 3 | `audit_trail_group` | `INTEGER` | NO | — | — |
| 4 | `user_id` | `INTEGER` | YES | — | FK -> `urp_users(user_id)` |
| 5 | `device_id` | `varchar(20)` | NO | — | — |
| 6 | `device_info` | `varchar(20)` | NO | — | — |
| 7 | `version_number` | `INTEGER` | NO | — | — |
| 8 | `view_changelog` | `INTEGER` | NO | — | — |
| 9 | `change_logs` | `varchar` | NO | — | — |
| 10 | `created_at` | `datetime` | NO | `CURRENT_TIMESTAMP` | — |

### `bank_reconciliation` (15 columns | FILE 1 offset `~2826252` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `bank_id` | `INTEGER` | NO | — | FK -> `kb_paymentTypes(paymentType_id)` |
| 3 | `ocr_ref_id` | `VARCHAR(36)` | YES | — | — |
| 4 | `start_date` | `DATETIME` | YES | — | — |
| 5 | `end_date` | `DATETIME` | YES | — | — |
| 6 | `status` | `INTEGER` | NO | `0` | — |
| 7 | `mode` | `INTEGER` | YES | — | — |
| 8 | `opening_balance` | `DOUBLE` | YES | — | — |
| 9 | `closing_balance` | `DOUBLE` | YES | — | — |
| 10 | `opening_balance_adjustment_je_id` | `INTEGER` | YES | — | FK -> `journal_entry(id)` [ON DELETE SET NULL] |
| 11 | `statement_file_name` | `VARCHAR(255)` | YES | — | — |
| 12 | `created_at` | `DATETIME` | YES | `CURRENT_TIMESTAMP` | — |
| 13 | `modified_at` | `DATETIME` | YES | `CURRENT_TIMESTAMP` | — |
| 14 | `created_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |
| 15 | `modified_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |

### `chart_of_accounts_mapping` (5 columns | FILE 1 offset `~2829308` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `parent_id` | `INTEGER` | YES | `NULL` | FK -> `chart_of_accounts_mapping(id)` |
| 3 | `account_code` | `varchar(256)` | YES | — | UNIQUE |
| 4 | `foreign_account_id` | `INTEGER` | NO | — | — |
| 5 | `foreign_account_type` | `INTEGER` | NO | — | — |

### `currencies` (5 columns | FILE 1 offset `~3222156` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `currency_uid` | `INTEGER` | NO | — | UNIQUE |
| 3 | `symbol` | `TEXT` | NO | — | — |
| 4 | `created_at` | `datetime` | YES | `current_timestamp` | — |
| 5 | `updated_at` | `datetime` | YES | `current_timestamp` | — |

### `currency_exchange_rate` (5 columns | FILE 1 offset `~3221499` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `currency_id` | `INTEGER` | NO | — | FK -> `currencies(id)` [ON DELETE CASCADE] |
| 3 | `exchange_rate` | `double` | NO | — | — |
| 4 | `update_type` | `INTEGER` | NO | — | — |
| 5 | `created_at` | `datetime` | YES | `current_timestamp` | — |

### `item_adj_attachment_mappings` (3 columns | FILE 1 offset `~3224019` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_adj_id` | `INTEGER` | NO | — | FK -> `kb_item_adjustments(item_adj_id)` [ON DELETE CASCADE] |
| 3 | `attachment_id` | `INTEGER` | NO | — | FK -> `attachments(id)` [ON DELETE CASCADE] |

### `item_adj_image_mappings` (3 columns | FILE 1 offset `~3224685` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_adj_id` | `INTEGER` | NO | — | FK -> `kb_item_adjustments(item_adj_id)` [ON DELETE CASCADE] |
| 3 | `image_id` | `INTEGER` | NO | — | FK -> `kb_images(image_id)` [ON DELETE CASCADE] |

### `item_def_assembly` (8 columns | FILE 1 offset `~2846754` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `assembled_item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` |
| 3 | `def_assembly_item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` |
| 4 | `def_assembly_item_qty` | `double` | YES | `0` | — |
| 5 | `def_assembly_item_unit_id` | `INTEGER` | YES | `null` | FK -> `kb_item_units(unit_id)` |
| 6 | `def_assembly_item_unit_mapping_id` | `INTEGER` | YES | `null` | FK -> `kb_item_units_mapping(unit_mapping_id)` |
| 7 | `def_assembly_created_at` | `datetime` | NO | `current_timestamp` | — |
| 8 | `def_assembly_updated_at` | `datetime` | NO | `current_timestamp` | — |

### `item_def_assembly_additional_costs` (8 columns | FILE 1 offset `~2845288` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `assembled_item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` |
| 3 | `def_assembly_payment_type` | `INTEGER` | NO | `1` | FK -> `kb_paymentTypes(paymentType_id)` |
| 4 | `def_assembly_ac_1` | `double` | YES | `null` | — |
| 5 | `def_assembly_ac_2` | `double` | YES | `null` | — |
| 6 | `def_assembly_ac_3` | `double` | YES | `null` | — |
| 7 | `def_assembly_ac_4` | `double` | YES | `null` | — |
| 8 | `def_assembly_ac_5` | `double` | YES | `null` | — |

### `item_mfg_assembly_additional_costs` (10 columns | FILE 1 offset `~2849594` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `mfg_adj_id` | `INTEGER` | NO | — | FK -> `kb_item_adjustments(item_adj_id)` |
| 3 | `mfg_assembly_payment_type` | `INTEGER` | NO | `1` | FK -> `kb_paymentTypes(paymentType_id)` |
| 4 | `mfg_assembly_payment_ref_no` | `varchar(50)` | YES | `null` | — |
| 5 | `mfg_assembly_ac_1` | `double` | YES | `null` | — |
| 6 | `mfg_assembly_ac_2` | `double` | YES | `null` | — |
| 7 | `mfg_assembly_ac_3` | `double` | YES | `null` | — |
| 8 | `mfg_assembly_ac_4` | `double` | YES | `null` | — |
| 9 | `mfg_assembly_ac_5` | `double` | YES | `null` | — |
| 10 | `mfg_txn_id` | `INTEGER` | YES | `null` | FK -> `kb_transactions(txn_id)` |

### `journal_entry` (9 columns | FILE 1 offset `~2859048` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `journal_firm_id` | `INTEGER` | NO | — | FK -> `kb_firms(firm_id)` |
| 3 | `reference_number` | `VARCHAR(256)` | NO | — | — |
| 4 | `date` | `DATETIME` | NO | — | — |
| 5 | `description` | `TEXT` | YES | `''` | — |
| 6 | `created_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |
| 7 | `modified_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |
| 8 | `created_at` | `DATETIME` | NO | — | — |
| 9 | `modified_at` | `DATETIME` | NO | — | — |

### `journal_entry_line_items` (7 columns | FILE 1 offset `~2857937` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `journal_entry_id` | `INTEGER` | NO | — | FK -> `journal_entry(id)` |
| 3 | `account_id` | `INTEGER` | NO | — | FK -> `chart_of_accounts_mapping(id)` |
| 4 | `amount` | `DOUBLE` | NO | — | — |
| 5 | `amount_type` | `INTEGER` | NO | — | — |
| 6 | `reference_account_id` | `INTEGER` | YES | `NULL` | FK -> `chart_of_accounts_mapping(id)` |
| 7 | `txn_link_id` | `INTEGER` | YES | `NULL` | FK -> `kb_transactions(txn_id)` |

### `kb_address` (12 columns | FILE 1 offset `~2820025` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `address_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `name_id` | `INTEGER` | NO | — | FK -> `kb_names(name_id)` |
| 3 | `address_type` | `INTEGER` | YES | `1` | — |
| 4 | `address` | `varchar(2000)` | NO | `''` | — |
| 5 | `date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 7 | `address_line_1` | `varchar` | YES | `null` | — |
| 8 | `address_line_2` | `varchar` | YES | `null` | — |
| 9 | `city` | `varchar` | YES | `null` | — |
| 10 | `pincode` | `varchar` | YES | `null` | — |
| 11 | `state_name` | `varchar` | YES | `null` | — |
| 12 | `country` | `varchar` | YES | `null` | — |

*Composite constraints:* `UNIQUE(name_id, address_type, address)`

### `kb_adjustment_ist_mapping` (4 columns | FILE 1 offset `~2821340` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `adjustment_ist_mapping_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `adjustment_ist_mapping_ist_id` | `INTEGER` | YES | `null` | FK -> `kb_item_stock_tracking(ist_id)` |
| 3 | `adjustment_ist_mapping_adjustment_id` | `INTEGER` | YES | `null` | FK -> `kb_item_adjustments(item_adj_id)` |
| 4 | `adjustment_ist_mapping_qty` | `double` | YES | `0` | — |

### `kb_bank_accounts` (5 columns | FILE 1 offset `~2823581` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `bank_account_seq_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `bank_account_ref_id` | `varchar(50)` | NO | — | — |
| 3 | `bank_account_number` | `varchar(30)` | NO | — | — |
| 4 | `bank_account_type` | `varchar(30)` | YES | `''` | — |
| 5 | `paymentType_id` | `INTEGER` | NO | — | FK -> `kb_paymentTypes(paymentType_id)` [ON DELETE CASCADE] |

### `kb_bank_adjustments` (10 columns | FILE 1 offset `~2824631` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `bank_adj_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `bank_adj_bank_id` | `INTEGER` | YES | — | FK -> `kb_paymentTypes(paymentType_id)` |
| 3 | `bank_adj_type` | `INTEGER` | YES | — | — |
| 4 | `bank_adj_amount` | `double` | YES | `0` | — |
| 5 | `bank_adj_date` | `date` | YES | — | — |
| 6 | `bank_adj_description` | `varchar(1024)` | YES | `''` | — |
| 7 | `bank_adj_to_bank_id` | `INTEGER` | YES | — | FK -> `kb_paymentTypes(paymentType_id)` |
| 8 | `bank_adj_image_id` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 9 | `bank_adj_pg_vyp_uti` | `varchar(256)` | YES | `null` | — |
| 10 | `bank_adj_pg_utr` | `varchar(256)` | YES | `null` | — |

### `kb_cash_adjustments` (5 columns | FILE 1 offset `~2827655` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `cash_adj_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `cash_adj_type` | `INTEGER` | YES | — | — |
| 3 | `cash_adj_amount` | `double` | YES | `0` | — |
| 4 | `cash_adj_date` | `date` | YES | — | — |
| 5 | `cash_adj_description` | `varchar(1024)` | YES | `''` | — |

### `kb_catalogue_items` (7 columns | FILE 1 offset `~2828468` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `catalogue_item_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_id` | `INTEGER` | YES | `0` | — |
| 3 | `catalogue_item_name` | `varchar(256)` | YES | — | — |
| 4 | `catalogue_item_code` | `varchar(32)` | YES | `null` | UNIQUE |
| 5 | `catalogue_item_description` | `varchar(256)` | YES | `''` | — |
| 6 | `catalogue_item_sale_unit_price` | `double` | YES | — | — |
| 7 | `catalogue_item_category_name` | `varchar(1024)` | YES | `'General'` | — |

### `kb_cheque_status` (10 columns | FILE 1 offset `~2830258` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `cheque_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `cheque_txn_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 3 | `cheque_current_status` | `INTEGER` | YES | `0` | — |
| 4 | `cheque_transfer_date` | `date` | YES | `CURRENT_TIMESTAMP` | — |
| 5 | `cheque_close_desc` | `varchar(1024)` | YES | `''` | — |
| 6 | `transferred_To_Account` | `INTEGER` | YES | `2` | — |
| 7 | `check_creation_date` | `date` | YES | `CURRENT_TIMESTAMP` | — |
| 8 | `check_modification_date` | `date` | YES | `CURRENT_TIMESTAMP` | — |
| 9 | `cheque_closed_txn_ref_id` | `INTEGER` | YES | `null` | FK -> `kb_closed_link_txn_table(closed_link_txn_id)` |
| 10 | `cheque_issued_date` | `date` | YES | `null` | — |

### `kb_closed_link_txn_table` (7 columns | FILE 1 offset `~2831592` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `closed_link_txn_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `closed_link_txn_amount` | `double` | YES | `0` | — |
| 3 | `closed_link_txn_type` | `INTEGER` | YES | — | — |
| 4 | `closed_link_txn_date` | `date` | YES | — | — |
| 5 | `closed_link_txn_ref_number` | `varchar(50)` | YES | `''` | — |
| 6 | `txn_links_closed_txn_name_id` | `INTEGER` | YES | `null` | FK -> `kb_names(name_id)` |
| 7 | `txn_links_closed_txn_category_id` | `INTEGER` | YES | `null` | FK -> `kb_names(name_id)` |

### `kb_custom_fields` (4 columns | FILE 1 offset `~2833166` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `custom_field_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `custom_field_display_name` | `varchar(32)` | YES | `''` | — |
| 3 | `custom_field_type` | `INTEGER` | YES | `null` | — |
| 4 | `custom_field_visibility` | `INTEGER` | YES | `0` | — |

### `kb_extra_charges` (6 columns | FILE 1 offset `~2833879` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `extra_charges_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `extra_charges_name` | `varchar(1024)` | YES | — | — |
| 3 | `sac_code` | `varchar(32)` | YES | `null` | — |
| 4 | `tax_enabled` | `INTEGER` | YES | `0` | — |
| 5 | `enabled` | `INTEGER` | YES | `0` | — |
| 6 | `tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |

### `kb_firms` (37 columns | FILE 1 offset `~2835845` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `firm_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `firm_name` | `varchar(256)` | YES | — | UNIQUE |
| 3 | `firm_invoice_prefix` | `varchar(10)` | YES | — | — |
| 4 | `firm_invoice_number` | `INTEGER` | YES | `0` | — |
| 5 | `firm_tax_invoice_prefix` | `varchar(10)` | YES | — | — |
| 6 | `firm_tax_invoice_number` | `INTEGER` | YES | `0` | — |
| 7 | `firm_email` | `varchar(256)` | YES | — | — |
| 8 | `firm_phone` | `varchar(20)` | YES | — | — |
| 9 | `firm_address` | `varchar(256)` | YES | — | — |
| 10 | `firm_tin_number` | `varchar(20)` | YES | — | — |
| 11 | `firm_logo` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 12 | `firm_signature` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 13 | `firm_gstin_number` | `varchar(32)` | YES | `''` | — |
| 14 | `firm_state` | `varchar(32)` | YES | `''` | — |
| 15 | `firm_bank_name` | `varchar(32)` | YES | `''` | — |
| 16 | `firm_bank_account_number` | `varchar(32)` | YES | `''` | — |
| 17 | `firm_bank_ifsc_code` | `varchar(32)` | YES | `''` | — |
| 18 | `firm_estimate_prefix` | `varchar(10)` | YES | `''` | — |
| 19 | `firm_estimate_number` | `INTEGER` | YES | `0` | — |
| 20 | `firm_cash_in_prefix` | `varchar(10)` | YES | `''` | — |
| 21 | `firm_delivery_challan_prefix` | `varchar(32)` | YES | `''` | — |
| 22 | `firm_upi_bank_account_number` | `varchar(32)` | YES | `''` | — |
| 23 | `firm_upi_bank_ifsc_code` | `varchar(32)` | YES | `''` | — |
| 24 | `firm_business_type` | `INTEGER` | YES | `0` | — |
| 25 | `firm_business_category` | `varchar(50)` | YES | `''` | — |
| 26 | `firm_description` | `varchar(256)` | YES | `''` | — |
| 27 | `firm_visiting_card` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 28 | `firm_invoice_printing_bank_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` [ON DELETE SET DEFAULT] |
| 29 | `firm_collect_payment_bank_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` [ON DELETE SET DEFAULT] |
| 30 | `firm_pincode` | `varchar(10)` | YES | `''` | — |
| 31 | `firm_dispatch_address` | `varchar(2000)` | YES | `''` | — |
| 32 | `firm_dispatch_pincode` | `varchar(10)` | YES | `''` | — |
| 33 | `firm_phone_secondary` | `varchar(20)` | YES | — | — |
| 34 | `firm_pg_linked_account_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` |
| 35 | `firm_business_identifier_json` | `TEXT` | YES | `null` | — |
| 36 | `firm_additional_details_json` | `TEXT` | YES | `null` | — |
| 37 | `firm_business_category_custom_details` | `varchar(256)` | YES | `null` | — |

### `kb_images` (2 columns | FILE 1 offset `~2839431` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `image_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `image_bitmap` | `BLOB` | YES | — | — |

### `kb_item_adjustments` (18 columns | FILE 1 offset `~2840421` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `item_adj_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_adj_item_id` | `INTEGER` | YES | — | FK -> `kb_items(item_id)` |
| 3 | `item_adj_type` | `INTEGER` | YES | — | — |
| 4 | `item_adj_quantity` | `double` | YES | `0` | — |
| 5 | `item_adj_date` | `date` | YES | — | — |
| 6 | `item_adj_description` | `varchar(1024)` | YES | — | — |
| 7 | `item_adj_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 8 | `item_adj_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 9 | `item_adj_atprice` | `double` | YES | `-1` | — |
| 10 | `item_adj_ist_id` | `INTEGER` | YES | `null` | FK -> `kb_item_stock_tracking(ist_id)` |
| 11 | `item_adj_is_serialized` | `INTEGER` | YES | `0` | — |
| 12 | `item_adj_unit_id` | `INTEGER` | YES | `null` | FK -> `kb_item_units(unit_id)` |
| 13 | `item_adj_unit_mapping_id` | `INTEGER` | YES | `null` | FK -> `kb_item_units_mapping(unit_mapping_id)` |
| 14 | `item_adj_ist_type` | `INTEGER` | YES | `0` | — |
| 15 | `item_adj_mfg_adj_id` | `INTEGER` | YES | `null` | FK -> `kb_item_adjustments(item_adj_id)` |
| 16 | `store_id` | `INTEGER` | YES | `null` | FK -> `stores(id)` |
| 17 | `item_adj_txn_id` | `INTEGER` | YES | `null` | FK -> `kb_transactions(txn_id)` |
| 18 | `trip_id` | `INTEGER` | YES | `null` | FK -> `van_trips(id)` |

### `kb_item_categories` (2 columns | FILE 1 offset `~2843642` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `item_category_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_category_name` | `varchar(1024)` | YES | — | UNIQUE |

### `kb_item_categories_mapping` (3 columns | FILE 1 offset `~2842859` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` [ON DELETE CASCADE] |
| 3 | `category_id` | `INTEGER` | NO | — | FK -> `kb_item_categories(item_category_id)` [ON DELETE CASCADE] |

### `kb_item_images` (6 columns | FILE 1 offset `~2848215` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `item_image_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_id` | `INTEGER` | YES | `null` | FK -> `kb_items(item_id)` |
| 3 | `item_image_bitmap` | `BLOB` | YES | — | — |
| 4 | `catalogue_item_id` | `INTEGER` | YES | `null` | FK -> `kb_catalogue_items(catalogue_item_id)` |
| 5 | `item_image_catalogue_sync_status` | `INTEGER` | YES | `0` | — |
| 6 | `item_image_is_dirty` | `INTEGER` | YES | `0` | — |

### `kb_item_stock_tracking` (11 columns | FILE 1 offset `~2851095` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `ist_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `ist_batch_number` | `varchar(30)` | YES | `''` | — |
| 3 | `ist_serial_number` | `varchar(30)` | YES | `''` | — |
| 4 | `ist_mrp` | `double` | YES | `0` | — |
| 5 | `ist_expiry_date` | `datetime` | YES | `null` | — |
| 6 | `ist_manufacturing_date` | `datetime` | YES | `null` | — |
| 7 | `ist_size` | `varchar(100)` | YES | `''` | — |
| 8 | `ist_item_id` | `INTEGER` | YES | `null` | FK -> `kb_items(item_id)` |
| 9 | `ist_current_quantity` | `double` | YES | `0` | — |
| 10 | `ist_opening_quantity` | `double` | YES | `0` | — |
| 11 | `ist_type` | `INTEGER` | YES | `0` | — |

### `kb_item_units` (5 columns | FILE 1 offset `~2852884` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `unit_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `unit_name` | `varchar(50)` | YES | — | UNIQUE |
| 3 | `unit_short_name` | `varchar(10)` | YES | — | UNIQUE |
| 4 | `unit_full_name_editable` | `INTEGER` | YES | `1` | — |
| 5 | `unit_deletable` | `INTEGER` | YES | `1` | — |

### `kb_item_units_mapping` (4 columns | FILE 1 offset `~2852140` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `unit_mapping_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `base_unit_id` | `INTEGER` | YES | — | FK -> `kb_item_units(unit_id)` |
| 3 | `secondary_unit_id` | `INTEGER` | YES | — | FK -> `kb_item_units(unit_id)` |
| 4 | `conversion_rate` | `double` | YES | — | — |

### `kb_items` (42 columns | FILE 1 offset `~2854847` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `item_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `item_name` | `varchar(256)` | YES | — | — |
| 3 | `item_sale_unit_price` | `double` | YES | — | — |
| 4 | `item_purchase_unit_price` | `double` | YES | — | — |
| 5 | `item_stock_quantity` | `double` | YES | `0` | — |
| 6 | `item_min_stock_quantity` | `double` | YES | `0` | — |
| 7 | `item_location` | `varchar(256)` | YES | `''` | — |
| 8 | `item_stock_value` | `double` | YES | `0` | — |
| 9 | `item_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 10 | `item_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 11 | `item_type` | `INTEGER` | YES | `1` | — |
| 12 | `category_id` | `INTEGER` | YES | `null` | — |
| 13 | `item_code` | `varchar(32)` | YES | `null` | UNIQUE |
| 14 | `base_unit_id` | `INTEGER` | YES | — | FK -> `kb_item_units(unit_id)` |
| 15 | `secondary_unit_id` | `INTEGER` | YES | — | FK -> `kb_item_units(unit_id)` |
| 16 | `unit_mapping_id` | `INTEGER` | YES | — | FK -> `kb_item_units_mapping(unit_mapping_id)` |
| 17 | `item_hsn_sac_code` | `varchar(32)` | YES | `''` | — |
| 18 | `item_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 19 | `item_tax_type` | `INTEGER` | YES | `2` | — |
| 20 | `item_additional_cess_per_unit` | `double` | YES | `null` | — |
| 21 | `item_description` | `varchar(256)` | YES | `''` | — |
| 22 | `item_is_active` | `INTEGER` | YES | `1` | — |
| 23 | `item_tax_type_purchase` | `INTEGER` | YES | `2` | — |
| 24 | `item_catalogue_status` | `INTEGER` | YES | `0` | — |
| 25 | `item_catalogue_sale_unit_price` | `double` | YES | `0` | — |
| 26 | `item_catalogue_description` | `varchar(256)` | YES | `''` | — |
| 27 | `item_ist_type` | `INTEGER` | YES | `null` | — |
| 28 | `item_discount_type` | `INTEGER` | YES | `1` | — |
| 29 | `item_discount` | `double` | YES | `0` | — |
| 30 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 31 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 32 | `item_mrp` | `double` | YES | `null` | — |
| 33 | `item_dis_on_mrp_for_sp` | `double` | YES | `null` | — |
| 34 | `item_dis_on_mrp_for_wp` | `double` | YES | `null` | — |
| 35 | `item_wholesale_price` | `double` | YES | `null` | — |
| 36 | `item_min_wholesale_qty` | `double` | YES | `null` | — |
| 37 | `item_tax_type_wholesale_price` | `INTEGER` | YES | `2` | — |
| 38 | `item_catalogue_stock_status` | `INTEGER` | NO | `1` | — |
| 39 | `service_reminder_status` | `INTEGER` | YES | `null` | — |
| 40 | `service_period` | `INTEGER` | YES | `null` | — |
| 41 | `icf_values` | `varchar` | YES | `null` | — |
| 42 | `tax_basis` | `INTEGER` | NO | `0` | — |

*Composite constraints:* `UNIQUE(item_name, item_type)`

### `kb_lineitems` (32 columns | FILE 1 offset `~2862327` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `lineitem_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `lineitem_txn_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 3 | `item_id` | `INTEGER` | YES | — | FK -> `kb_items(item_id)` |
| 4 | `quantity` | `double` | YES | — | — |
| 5 | `priceperunit` | `double` | YES | — | — |
| 6 | `total_amount` | `double` | YES | — | — |
| 7 | `lineitem_tax_amount` | `double` | YES | `0` | — |
| 8 | `lineitem_discount_amount` | `double` | YES | `0` | — |
| 9 | `lineitem_unit_id` | `INTEGER` | YES | — | FK -> `kb_item_units(unit_id)` |
| 10 | `lineitem_unit_mapping_id` | `INTEGER` | YES | — | FK -> `kb_item_units_mapping(unit_mapping_id)` |
| 11 | `lineitem_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 12 | `lineitem_mrp` | `double` | YES | `null` | — |
| 13 | `lineitem_batch_number` | `varchar(30)` | YES | `''` | — |
| 14 | `lineitem_expiry_date` | `datetime` | YES | `null` | — |
| 15 | `lineitem_manufacturing_date` | `datetime` | YES | `null` | — |
| 16 | `lineitem_serial_number` | `varchar(30)` | YES | `''` | — |
| 17 | `lineitem_count` | `double` | YES | `null` | — |
| 18 | `lineitem_description` | `varchar(1024)` | YES | `''` | — |
| 19 | `lineitem_additional_cess` | `double` | YES | `null` | — |
| 20 | `lineitem_total_amount_edited` | `INTEGER` | YES | `0` | — |
| 21 | `lineitem_itc_applicable` | `INTEGER` | YES | `0` | — |
| 22 | `lineitem_size` | `varchar(100)` | YES | `''` | — |
| 23 | `lineitem_ist_id` | `INTEGER` | YES | `null` | FK -> `kb_item_stock_tracking(ist_id)` |
| 24 | `lineitem_free_quantity` | `double` | YES | `0` | — |
| 25 | `lineitem_discount_percent` | `double` | YES | `0` | — |
| 26 | `lineitem_is_serialized` | `double` | YES | `0` | — |
| 27 | `lineitem_fa_cost_price` | `double` | YES | `0` | — |
| 28 | `lineitem_discount_type` | `INTEGER` | YES | `0` | — |
| 29 | `lineitem_ref_id` | `varchar(10)` | YES | — | — |
| 30 | `lineitem_txn_po_ref_number` | `varchar(50)` | YES | `null` | — |
| 31 | `icf_values` | `varchar` | YES | `null` | — |
| 32 | `tax_basis` | `INTEGER` | NO | `0` | — |

### `kb_linked_transactions` (4 columns | FILE 1 offset `~2864858` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `linked_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_source_id` | `INTEGER` | NO | — | FK -> `kb_transactions(txn_id)` |
| 3 | `txn_destination_id` | `INTEGER` | NO | — | FK -> `kb_transactions(txn_id)` |
| 4 | `txns_linked_date` | `date` | NO | `datetime('now')` | — |

### `kb_log` (3 columns | FILE 1 offset `~2869494` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `log_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `reason` | `varchar(1024)` | YES | `''` | — |
| 3 | `details` | `varchar(1024)` | YES | `''` | — |

### `kb_names` (34 columns | FILE 1 offset `~2872936` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `name_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 3 | `date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 4 | `full_name` | `varchar(50)` | YES | — | — |
| 5 | `phone_number` | `varchar(11)` | YES | — | — |
| 6 | `email` | `varchar(50)` | YES | — | — |
| 7 | `amount` | `double` | YES | — | — |
| 8 | `date_remindon` | `datetime` | YES | — | — |
| 9 | `date_sendsmson` | `datetime` | YES | — | — |
| 10 | `date_ignoretill` | `datetime` | YES | — | — |
| 11 | `address` | `varchar(2000)` | YES | — | — |
| 12 | `name_type` | `INTEGER` | YES | `1` | — |
| 13 | `name_group_id` | `INTEGER` | YES | `1` | FK -> `kb_party_groups(party_group_id)` |
| 14 | `name_tin_number` | `varchar(20)` | YES | `''` | — |
| 15 | `name_gstin_number` | `varchar(32)` | YES | `''` | — |
| 16 | `name_state` | `varchar(32)` | YES | `''` | — |
| 17 | `name_shipping_address` | `varchar(2000)` | YES | `''` | — |
| 18 | `name_customer_type` | `INTEGER` | YES | `0` | — |
| 19 | `is_party_details_sent` | `INTEGER` | YES | `0` | — |
| 20 | `name_last_txn_date` | `datetime` | YES | `null` | — |
| 21 | `name_expense_type` | `varchar(32)` | YES | `null` | — |
| 22 | `name_verified_gstin` | `INTEGER` | YES | `0` | — |
| 23 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 24 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 25 | `pincode` | `varchar(10)` | YES | `''` | — |
| 26 | `name_shipping_pincode` | `varchar(10)` | YES | `''` | — |
| 27 | `credit_limit` | `INTEGER` | YES | `null` | — |
| 28 | `credit_limit_enabled` | `INTEGER` | YES | `0` | — |
| 29 | `frequency_of_payment_reminder` | `INTEGER` | YES | `1` | — |
| 30 | `party_billing_name` | `varchar(50)` | YES | `null` | — |
| 31 | `name_is_active` | `INTEGER` | NO | `1` | — |
| 32 | `name_sub_type` | `INTEGER` | YES | `0` | — |
| 33 | `name_country` | `varchar(32)` | YES | `null` | — |
| 34 | `name_business_identifier_json` | `TEXT` | YES | `null` | — |

*Composite constraints:* `UNIQUE(full_name, name_type)`

### `kb_party_groups` (2 columns | FILE 1 offset `~2878944` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `party_group_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `party_group_name` | `varchar(1024)` | YES | — | UNIQUE |

### `kb_party_item_rate` (5 columns | FILE 1 offset `~2879571` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `party_item_rate_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `party_item_rate_item_id` | `INTEGER` | YES | — | FK -> `kb_items(item_id)` |
| 3 | `party_item_rate_party_id` | `INTEGER` | YES | — | FK -> `kb_names(name_id)` |
| 4 | `party_item_rate_sale_price` | `double` | YES | `0` | — |
| 5 | `party_item_rate_purchase_price` | `double` | YES | `0` | — |

*Composite constraints:* `UNIQUE(party_item_rate_item_id, party_item_rate_party_id)`

### `kb_paymentTypes` (20 columns | FILE 1 offset `~2887061` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `paymentType_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `paymentType_type` | `varchar(30)` | YES | `'BANK'` | — |
| 3 | `paymentType_name` | `varchar(30)` | YES | — | UNIQUE |
| 4 | `paymentType_bankName` | `varchar(30)` | YES | `''` | — |
| 5 | `paymentType_accountNumber` | `varchar(30)` | YES | `''` | — |
| 6 | `paymentType_opening_balance` | `double` | YES | `0` | — |
| 7 | `paymentType_opening_date` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 8 | `pt_bank_ifsc_code` | `varchar(30)` | YES | `''` | — |
| 9 | `pt_bank_account_holder_name` | `varchar(30)` | YES | `''` | — |
| 10 | `pt_bank_upi_id` | `varchar(30)` | YES | `''` | — |
| 11 | `pt_bank_ref_id` | `varchar(50)` | YES | `null` | — |
| 12 | `pt_bank_code` | `INTEGER` | YES | `null` | — |
| 13 | `edc_deviceId` | `varchar` | YES | `null` | — |
| 14 | `edc_vendor_type` | `INTEGER` | YES | `null` | — |
| 15 | `edc_device_type` | `INTEGER` | YES | `null` | — |
| 16 | `uuid` | `varchar` | YES | `null` | — |
| 17 | `pg_linked_account_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` |
| 18 | `pg_vendor_type` | `INTEGER` | YES | `null` | — |
| 19 | `pg_metadata` | `TEXT` | YES | `null` | — |
| 20 | `pt_extra_fields` | `TEXT` | YES | `null` | — |

### `kb_payment_gateway` (27 columns | FILE 1 offset `~2883845` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `paymentgateway_id` | `INTEGER` | NO | — | PK AUTOINCREMENT |
| 2 | `gstin` | `varchar(32)` | YES | `null` | — |
| 3 | `owner_pan_name` | `varchar(50)` | YES | `null` | — |
| 4 | `owner_pan_number` | `varchar(20)` | YES | `null` | — |
| 5 | `business_type` | `varchar(30)` | YES | `null` | — |
| 6 | `business_name` | `varchar(50)` | YES | `null` | — |
| 7 | `business_pan_number` | `varchar(20)` | YES | `null` | — |
| 8 | `business_pan_name` | `varchar(50)` | YES | `null` | — |
| 9 | `cin` | `varchar(30)` | YES | `null` | — |
| 10 | `owner_pan_doc` | `varchar(50)` | YES | `null` | — |
| 11 | `addr_proof_front_doc` | `varchar(50)` | YES | `null` | — |
| 12 | `addr_proof_back_doc` | `varchar(50)` | YES | `null` | — |
| 13 | `business_pan_doc` | `varchar(50)` | YES | `null` | — |
| 14 | `business_proof_doc` | `varchar(50)` | YES | `null` | — |
| 15 | `misc_doc` | `varchar(50)` | YES | `null` | — |
| 16 | `status` | `INTEGER` | YES | `1` | — |
| 17 | `revisit` | `INTEGER` | YES | `1` | — |
| 18 | `error_fields` | `TEXT` | YES | `null` | — |
| 19 | `created_at` | `datetime` | NO | `CURRENT_TIMESTAMP` | — |
| 20 | `updated_at` | `datetime` | NO | `CURRENT_TIMESTAMP` | — |
| 21 | `link_auth_token` | `TEXT` | YES | `null` | — |
| 22 | `paymentgateway_uuid` | `varchar(36)` | YES | `null` | — |
| 23 | `paymentgateway_account_id` | `varchar(36)` | YES | `null` | — |
| 24 | `paymentType_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` [ON DELETE CASCADE] |
| 25 | `addr_proof_type` | `varchar(80)` | YES | `null` | — |
| 26 | `business_proof_doc_type` | `varchar(80)` | YES | `null` | — |
| 27 | `misc_proof_type` | `varchar(80)` | YES | `null` | — |

### `kb_payment_terms` (4 columns | FILE 1 offset `~2885895` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `payment_term_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `term_name` | `varchar(50)` | YES | — | UNIQUE |
| 3 | `term_days` | `INTEGER` | YES | — | UNIQUE |
| 4 | `is_default` | `INTEGER` | YES | `0` | — |

### `kb_prefix` (5 columns | FILE 1 offset `~2889311` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `prefix_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `prefix_firm_id` | `INTEGER` | YES | — | FK -> `kb_firms(firm_id)` |
| 3 | `prefix_txn_type` | `INTEGER` | YES | `1` | — |
| 4 | `prefix_value` | `varchar(50)` | YES | `''` | — |
| 5 | `prefix_is_default` | `INTEGER` | YES | `0` | — |

*Composite constraints:* `UNIQUE(prefix_firm_id, prefix_txn_type, prefix_value)`

### `kb_serial_details` (4 columns | FILE 1 offset `~2894660` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `serial_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `serial_item_id` | `INTEGER` | YES | `null` | FK -> `kb_items(item_id)` |
| 3 | `serial_number` | `varchar(256)` | YES | `''` | — |
| 4 | `serial_current_quantity` | `double` | YES | `0` | — |

### `kb_serial_mapping` (4 columns | FILE 1 offset `~2895400` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `serial_mapping_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `serial_mapping_serial_id` | `INTEGER` | YES | `null` | FK -> `kb_serial_details(serial_id)` |
| 3 | `serial_mapping_lineitem_id` | `INTEGER` | YES | `null` | FK -> `kb_lineitems(lineitem_id)` |
| 4 | `serial_mapping_adj_id` | `INTEGER` | YES | `null` | FK -> `kb_item_adjustments(item_adj_id)` |

### `kb_settings` (3 columns | FILE 1 offset `~2896221` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `setting_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `setting_key` | `varchar(256)` | YES | — | UNIQUE |
| 3 | `setting_value` | `varchar(1024)` | YES | — | — |

### `kb_tax_code` (7 columns | FILE 1 offset `~2901885` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `tax_code_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `tax_code_name` | `varchar(32)` | YES | — | UNIQUE |
| 3 | `tax_rate` | `double` | YES | — | — |
| 4 | `tax_code_type` | `INTEGER` | YES | `0` | — |
| 5 | `tax_rate_type` | `INTEGER` | YES | `4` | — |
| 6 | `tax_code_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 7 | `tax_code_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |

### `kb_tax_mapping` (5 columns | FILE 1 offset `~2902785` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `tax_mapping_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `tax_mapping_group_id` | `INTEGER` | YES | — | FK -> `kb_tax_code(tax_code_id)` |
| 3 | `tax_mapping_code_id` | `INTEGER` | YES | — | FK -> `kb_tax_code(tax_code_id)` |
| 4 | `tax_mapping_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 5 | `tax_mapping_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |

### `kb_tcs_tax_rates` (6 columns | FILE 1 offset `~2903707` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `tcs_tax_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `tcs_tax_name` | `varchar(50)` | NO | — | UNIQUE |
| 3 | `tcs_tax_percentage` | `double` | YES | `0` | — |
| 4 | `tcs_tax_nature_of_collection_id` | `INTEGER` | YES | `1` | — |
| 5 | `created_date` | `datetime` | YES | `current_timestamp` | — |
| 6 | `modified_date` | `datetime` | YES | `current_timestamp` | — |

### `kb_transactions` (91 columns | FILE 1 offset `~2914911` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `txn_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 3 | `txn_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 4 | `txn_name_id` | `INTEGER` | YES | — | FK -> `kb_names(name_id)` |
| 5 | `txn_cash_amount` | `double` | YES | — | — |
| 6 | `txn_balance_amount` | `double` | YES | — | — |
| 7 | `txn_type` | `INTEGER` | YES | — | — |
| 8 | `txn_date` | `date` | YES | — | — |
| 9 | `txn_discount_percent` | `double` | YES | — | — |
| 10 | `txn_tax_percent` | `double` | YES | — | — |
| 11 | `txn_discount_amount` | `double` | YES | — | — |
| 12 | `txn_tax_amount` | `double` | YES | — | — |
| 13 | `txn_due_date` | `date` | YES | — | — |
| 14 | `txn_description` | `varchar(1024)` | YES | — | — |
| 15 | `txn_image_path` | `varchar(256)` | YES | — | — |
| 16 | `txn_payment_type_id` | `INTEGER` | YES | `1` | — |
| 17 | `txn_payment_reference` | `varchar(50)` | YES | `''` | — |
| 18 | `txn_ref_number_char` | `varchar(50)` | YES | `''` | — |
| 19 | `txn_status` | `INTEGER` | YES | `1` | — |
| 20 | `txn_ac1_amount` | `double` | YES | `0` | — |
| 21 | `txn_ac2_amount` | `double` | YES | `0` | — |
| 22 | `txn_ac3_amount` | `double` | YES | `0` | — |
| 23 | `txn_firm_id` | `INTEGER` | YES | `null` | FK -> `kb_firms(firm_id)` |
| 24 | `txn_sub_type` | `INTEGER` | YES | `0` | — |
| 25 | `txn_invoice_prefix` | `varchar(10)` | YES | `null` | — |
| 26 | `txn_image_id` | `INTEGER` | YES | `null` | — |
| 27 | `txn_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 28 | `txn_custom_field` | `TEXT` | YES | `''` | — |
| 29 | `txn_display_name` | `varchar(256)` | YES | `''` | — |
| 30 | `txn_reverse_charge` | `INTEGER` | YES | `0` | — |
| 31 | `txn_place_of_supply` | `varchar(256)` | YES | `''` | — |
| 32 | `txn_round_off_amount` | `double` | YES | `0` | — |
| 33 | `txn_itc_applicable` | `INTEGER` | YES | `0` | — |
| 34 | `txn_po_date` | `date` | YES | `null` | — |
| 35 | `txn_po_ref_number` | `varchar(50)` | YES | `''` | — |
| 36 | `txn_return_date` | `datetime` | YES | `null` | — |
| 37 | `txn_return_ref_number` | `varchar(50)` | YES | `''` | — |
| 38 | `txn_eway_bill_number` | `varchar(50)` | YES | `''` | — |
| 39 | `txn_current_balance` | `double` | YES | `0` | — |
| 40 | `txn_payment_status` | `INTEGER` | YES | `1` | — |
| 41 | `txn_payment_term_id` | `INTEGER` | YES | `null` | FK -> `kb_payment_terms(payment_term_id)` |
| 42 | `txn_prefix_id` | `INTEGER` | YES | `null` | FK -> `kb_prefix(prefix_id)` |
| 43 | `txn_tax_inclusive` | `INTEGER` | YES | `2` | — |
| 44 | `txn_billing_address` | `TEXT` | YES | `''` | — |
| 45 | `txn_shipping_address` | `TEXT` | YES | `''` | — |
| 46 | `txn_eway_bill_api_generated` | `INTEGER` | YES | `0` | — |
| 47 | `txn_eway_bill_generated_date` | `datetime` | YES | `null` | — |
| 48 | `txn_category_id` | `INTEGER` | YES | `null` | FK -> `kb_names(name_id)` |
| 49 | `txn_time` | `INTEGER` | NO | `0` | — |
| 50 | `txn_online_order_id` | `varchar(50)` | YES | `null` | — |
| 51 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 52 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 53 | `txn_paymentgateway_paymenttype_id` | `INTEGER` | YES | `null` | FK -> `kb_paymentTypes(paymentType_id)` |
| 54 | `txn_paymentgateway_payment_txn_id` | `TEXT` | YES | `null` | — |
| 55 | `txn_paymentgateway_link` | `TEXT` | YES | `null` | — |
| 56 | `txn_paymentgateway_qr` | `TEXT` | YES | `null` | — |
| 57 | `txn_tcs_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tcs_tax_rates(tcs_tax_id)` |
| 58 | `txn_tcs_tax_amount` | `double` | YES | `0` | — |
| 59 | `txn_irn_number` | `varchar(256)` | YES | `null` | — |
| 60 | `txn_einvoice_qr` | `varchar` | YES | `null` | — |
| 61 | `txn_discount_type` | `INTEGER` | YES | `0` | — |
| 62 | `store_id` | `INTEGER` | YES | `null` | FK -> `stores(id)` |
| 63 | `ac1_name` | `varchar(1024)` | YES | `null` | — |
| 64 | `ac2_name` | `varchar(1024)` | YES | `null` | — |
| 65 | `ac3_name` | `varchar(1024)` | YES | `null` | — |
| 66 | `ac1_sac_code` | `varchar(32)` | YES | `null` | — |
| 67 | `ac2_sac_code` | `varchar(32)` | YES | `null` | — |
| 68 | `ac3_sac_code` | `varchar(32)` | YES | `null` | — |
| 69 | `ac1_tax_amount` | `double` | YES | `0` | — |
| 70 | `ac2_tax_amount` | `double` | YES | `0` | — |
| 71 | `ac3_tax_amount` | `double` | YES | `0` | — |
| 72 | `ac1_itc_applicable` | `INTEGER` | YES | `0` | — |
| 73 | `ac2_itc_applicable` | `INTEGER` | YES | `0` | — |
| 74 | `ac3_itc_applicable` | `INTEGER` | YES | `0` | — |
| 75 | `ac1_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 76 | `ac2_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 77 | `ac3_tax_id` | `INTEGER` | YES | `null` | FK -> `kb_tax_code(tax_code_id)` |
| 78 | `mobile_no` | `varchar` | YES | `null` | — |
| 79 | `loyalty_amount` | `double` | NO | `0` | — |
| 80 | `cancelled_einvoice_date` | `datetime` | YES | `null` | — |
| 81 | `txn_tds_tax_id` | `INTEGER` | YES | `null` | FK -> `tds_tax_rates(id)` |
| 82 | `txn_tds_tax_amount` | `double` | YES | `0.0` | — |
| 83 | `payment_initiated_deviceId` | `varchar` | YES | `null` | — |
| 84 | `icf_names` | `varchar` | YES | `null` | — |
| 85 | `latitude` | `double` | YES | `null` | — |
| 86 | `longitude` | `double` | YES | `null` | — |
| 87 | `additional_details_json` | `TEXT` | YES | `null` | — |
| 88 | `tnc_id` | `INTEGER` | YES | `null` | FK -> `terms_and_conditions(tnc_id)` |
| 89 | `currency_id` | `INTEGER` | YES | `null` | FK -> `currencies(id)` |
| 90 | `exchange_rate` | `double` | YES | `null` | — |
| 91 | `txn_country` | `varchar(32)` | YES | `null` | — |

### `kb_txn_links` (7 columns | FILE 1 offset `~2908803` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `txn_links_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_links_txn_1_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 3 | `txn_links_txn_2_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 4 | `txn_links_amount` | `double` | YES | `0` | — |
| 5 | `txn_links_txn_1_type` | `INTEGER` | YES | — | — |
| 6 | `txn_links_txn_2_type` | `INTEGER` | YES | — | — |
| 7 | `txn_links_closed_txn_ref_id` | `INTEGER` | YES | `null` | FK -> `kb_closed_link_txn_table(closed_link_txn_id)` |

### `kb_txn_message_config` (4 columns | FILE 1 offset `~2909875` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `txn_type` | `INTEGER` | YES | — | PK |
| 2 | `txn_field_id` | `INTEGER` | YES | — | PK |
| 3 | `txn_field_name` | `varchar(50)` | YES | — | — |
| 4 | `txn_field_value` | `varchar(256)` | YES | — | — |

*Composite constraints:* `UNIQUE(txn_type, txn_field_id)`

### `kb_udf_fields` (11 columns | FILE 1 offset `~2921442` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `udf_field_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `udf_field_name` | `varchar(150)` | YES | `''` | — |
| 3 | `udf_field_type` | `INTEGER` | YES | `0` | — |
| 4 | `udf_field_data_type` | `INTEGER` | YES | `0` | — |
| 5 | `udf_field_data_format` | `INTEGER` | YES | `0` | — |
| 6 | `udf_print_on_invoice` | `INTEGER` | YES | `0` | — |
| 7 | `udf_txn_type` | `INTEGER` | YES | `0` | — |
| 8 | `udf_field_no` | `INTEGER` | YES | `0` | — |
| 9 | `udf_field_status` | `INTEGER` | YES | `0` | — |
| 10 | `udf_firm_id` | `INTEGER` | YES | `null` | — |
| 11 | `udf_field_dropdown_options` | `TEXT` | YES | `null` | — |

*Composite constraints:* `UNIQUE(udf_firm_id, udf_field_type, udf_txn_type, udf_field_no)`

### `kb_udf_values` (5 columns | FILE 1 offset `~2922623` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `udf_value_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `udf_value_field_id` | `INTEGER` | YES | — | FK -> `kb_udf_fields(udf_field_id)` |
| 3 | `udf_ref_id` | `INTEGER` | YES | `0` | — |
| 4 | `udf_value` | `varchar(150)` | YES | `''` | — |
| 5 | `udf_value_field_type` | `INTEGER` | YES | `0` | — |

*Composite constraints:* `UNIQUE(udf_value_field_id, udf_ref_id)`

### `leads` (11 columns | FILE 1 offset `~2860204` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `name` | `varchar` | NO | — | UNIQUE |
| 3 | `phone` | `varchar` | YES | `null` | — |
| 4 | `address` | `varchar` | YES | `null` | — |
| 5 | `latitude` | `double` | YES | `null` | — |
| 6 | `longitude` | `double` | YES | `null` | — |
| 7 | `created_at` | `datetime` | NO | `current_timestamp` | — |
| 8 | `updated_at` | `datetime` | NO | `current_timestamp` | — |
| 9 | `party_id` | `INTEGER` | YES | `null` | UNIQUE, FK -> `kb_names(name_id)` [ON DELETE SET DEFAULT] |
| 10 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 11 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |

### `loan_accounts` (16 columns | FILE 1 offset `~2866314` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `loan_account_id` | `INTEGER` | NO | — | PK AUTOINCREMENT |
| 2 | `loan_account_name` | `TEXT` | NO | — | UNIQUE |
| 3 | `lender` | `TEXT` | YES | — | — |
| 4 | `account_number` | `TEXT` | YES | — | — |
| 5 | `firm_id` | `INTEGER` | NO | — | FK -> `kb_firms(firm_id)` |
| 6 | `loan_desc` | `TEXT` | YES | — | — |
| 7 | `opening_bal` | `double` | NO | — | — |
| 8 | `opening_date` | `date` | NO | — | — |
| 9 | `loan_created_date` | `datetime` | NO | — | — |
| 10 | `loan_modified_date` | `datetime` | NO | — | — |
| 11 | `interest_rate` | `double` | YES | — | — |
| 12 | `term_duration` | `INTEGER` | YES | — | — |
| 13 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 14 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 15 | `loan_account_type` | `INTEGER` | YES | `0` | — |
| 16 | `loan_application_num` | `TEXT` | YES | `null` | — |

### `loan_transactions` (13 columns | FILE 1 offset `~2868000` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `loan_txn_id` | `INTEGER` | NO | — | PK AUTOINCREMENT |
| 2 | `loan_account_id` | `INTEGER` | NO | — | FK -> `loan_accounts(loan_account_id)` |
| 3 | `loan_txn_type` | `INTEGER` | NO | — | — |
| 4 | `principal_amount` | `double` | NO | — | — |
| 5 | `interest_amount` | `double` | NO | — | — |
| 6 | `payment_acc_id` | `INTEGER` | NO | — | FK -> `kb_paymentTypes(paymentType_id)` |
| 7 | `txn_date` | `datetime` | NO | — | — |
| 8 | `loan_txn_created_date` | `datetime` | NO | — | — |
| 9 | `loan_txn_modified_date` | `datetime` | NO | — | — |
| 10 | `txn_desc` | `TEXT` | YES | — | — |
| 11 | `txn_desc_image_id` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 12 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 13 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |

### `loyalty_txn` (14 columns | FILE 1 offset `~2870527` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_id` | `INTEGER` | YES | `null` | UNIQUE, FK -> `kb_transactions(txn_id)` [ON DELETE CASCADE] |
| 3 | `party_id` | `INTEGER` | YES | `null` | FK -> `kb_names(name_id)` [ON DELETE CASCADE] |
| 4 | `mobile_no` | `varchar` | YES | `null` | — |
| 5 | `point_rewarded` | `double` | NO | `0` | — |
| 6 | `point_redeemed` | `double` | NO | `0` | — |
| 7 | `amount` | `double` | NO | `0` | — |
| 8 | `txn_type` | `INTEGER` | NO | — | — |
| 9 | `redeemed_date` | `datetime` | NO | — | — |
| 10 | `rewarded_date` | `datetime` | NO | — | — |
| 11 | `created_at` | `datetime` | NO | — | — |
| 12 | `updated_at` | `datetime` | NO | — | — |
| 13 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 14 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |

### `ops_logs` (10 columns | FILE 1 offset `~2875495` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `ops_date_time` | `datetime` | NO | `CURRENT_TIMESTAMP` | — |
| 3 | `device_id` | `TEXT` | NO | — | — |
| 4 | `operation` | `INTEGER` | NO | — | — |
| 5 | `current_company_id_prev` | `TEXT` | YES | — | — |
| 6 | `current_company_id_current` | `TEXT` | YES | — | — |
| 7 | `platform` | `INTEGER` | NO | — | — |
| 8 | `app_version` | `TEXT` | YES | — | — |
| 9 | `db_version` | `TEXT` | YES | — | — |
| 10 | `created_at` | `datetime` | NO | `CURRENT_TIMESTAMP` | — |

### `other_accounts` (10 columns | FILE 1 offset `~2876510` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `name` | `VARCHAR(256)` | NO | — | — |
| 3 | `opening_balance` | `DOUBLE` | NO | — | — |
| 4 | `opening_balance_date` | `DATETIME` | NO | — | — |
| 5 | `account_type` | `INTEGER` | NO | — | — |
| 6 | `account_identifier` | `INTEGER` | NO | `0` | — |
| 7 | `created_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |
| 8 | `modified_by` | `INTEGER` | YES | `NULL` | FK -> `urp_users(user_id)` |
| 9 | `created_at` | `DATETIME` | NO | — | — |
| 10 | `modified_at` | `DATETIME` | NO | — | — |

### `party_item_service_reminder` (7 columns | FILE 1 offset `~2880873` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `name_id` | `INTEGER` | NO | — | FK -> `kb_names(name_id)` [ON DELETE CASCADE] |
| 3 | `item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` [ON DELETE CASCADE] |
| 4 | `reminder_status` | `INTEGER` | NO | — | — |
| 5 | `service_period` | `INTEGER` | NO | — | — |
| 6 | `last_service_date` | `datetime` | NO | — | — |
| 7 | `last_reminder_sent_date` | `datetime` | YES | `null` | — |

*Composite constraints:* `UNIQUE(name_id, item_id)`

### `party_notes` (7 columns | FILE 1 offset `~2882026` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `party_id` | `INTEGER` | NO | — | FK -> `kb_names(name_id)` [ON DELETE CASCADE] |
| 3 | `description` | `TEXT` | NO | — | — |
| 4 | `created_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 5 | `updated_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 7 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |

### `party_to_party_transfer` (10 columns | FILE 1 offset `~2877695` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `p_txn_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `p_amount` | `double` | YES | — | — |
| 3 | `p_received_txn_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 4 | `p_paid_txn_id` | `INTEGER` | YES | — | FK -> `kb_transactions(txn_id)` |
| 5 | `p_txn_date_created` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `p_txn_date_modified` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 7 | `p_txn_description` | `varchar(1024)` | YES | — | — |
| 8 | `p_txn_date` | `date` | YES | — | — |
| 9 | `p_txn_image_id` | `INTEGER` | YES | `null` | FK -> `kb_images(image_id)` |
| 10 | `p_txn_firm_id` | `INTEGER` | YES | `null` | FK -> `kb_firms(firm_id)` |

### `pg_txn_uti_mapping` (4 columns | FILE 1 offset `~2888575` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `pg_txn_id` | `INTEGER` | NO | — | FK -> `kb_transactions(txn_id)` |
| 3 | `pg_txn_vyp_uti` | `varchar(256)` | NO | — | — |
| 4 | `pg_txn_utr` | `varchar(256)` | YES | `null` | — |

### `reconciliation_match_groups` (4 columns | FILE 1 offset `~2890181` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `reconciliation_id` | `INTEGER` | NO | — | FK -> `bank_reconciliation(id)` [ON DELETE CASCADE] |
| 3 | `match_type` | `INTEGER` | NO | `1` | — |
| 4 | `adjustment_je_id` | `INTEGER` | YES | — | FK -> `journal_entry(id)` [ON DELETE SET NULL] |

### `reconciliation_matched_bank_txns` (6 columns | FILE 1 offset `~2891017` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `match_group_id` | `INTEGER` | NO | — | FK -> `reconciliation_match_groups(id)` [ON DELETE CASCADE] |
| 3 | `bank_txn_uuid` | `TEXT` | NO | — | — |
| 4 | `amount` | `DOUBLE` | NO | — | — |
| 5 | `flow_type` | `INTEGER` | NO | — | — |
| 6 | `txn_date` | `DATETIME` | NO | — | — |

*Composite constraints:* `UNIQUE(match_group_id, bank_txn_uuid)`

### `reconciliation_matched_vyapar_txns` (4 columns | FILE 1 offset `~2891935` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `match_group_id` | `INTEGER` | NO | — | FK -> `reconciliation_match_groups(id)` [ON DELETE CASCADE] |
| 3 | `source_id` | `INTEGER` | NO | — | — |
| 4 | `source_type` | `INTEGER` | NO | — | — |

*Composite constraints:* `UNIQUE(match_group_id, source_id, source_type)`

### `recycle_bin` (7 columns | FILE 1 offset `~2892716` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_deleted_date` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 3 | `txn_firm_id` | `INTEGER` | YES | `null` | — |
| 4 | `txn_data_json` | `varchar` | NO | — | — |
| 5 | `txn_type` | `INTEGER` | YES | — | — |
| 6 | `txn_date` | `datetime` | YES | — | — |
| 7 | `status` | `INTEGER` | YES | `0` | — |

### `repeat_invoice_template` (12 columns | FILE 1 offset `~2893648` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `next_due_date` | `datetime` | YES | `null` | — |
| 3 | `start_date` | `datetime` | NO | — | — |
| 4 | `end_date` | `datetime` | YES | `null` | — |
| 5 | `repeat_every` | `INTEGER` | NO | — | — |
| 6 | `repeating_type` | `TEXT` | NO | — | — |
| 7 | `week_days` | `INTEGER` | YES | `null` | — |
| 8 | `on_day` | `INTEGER` | YES | `null` | — |
| 9 | `paused_until` | `datetime` | YES | `null` | — |
| 10 | `created_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 11 | `updated_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 12 | `txn_json` | `TEXT` | NO | `'{}'` | — |

### `store_line_items` (4 columns | FILE 1 offset `~2896784` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `store_txn_id` | `INTEGER` | NO | — | FK -> `store_transactions(id)` [ON DELETE CASCADE] |
| 3 | `item_id` | `INTEGER` | NO | — | FK -> `kb_items(item_id)` |
| 4 | `quantity` | `double` | NO | — | — |

### `store_transactions` (7 columns | FILE 1 offset `~2898772` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `from_store_id` | `INTEGER` | NO | — | FK -> `stores(id)` |
| 3 | `to_store_id` | `INTEGER` | NO | — | FK -> `stores(id)` |
| 4 | `txn_date` | `datetime` | NO | — | — |
| 5 | `created_date` | `datetime` | NO | `current_timestamp` | — |
| 6 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 7 | `sub_type` | `INTEGER` | NO | `0` | — |

### `stores` (11 columns | FILE 1 offset `~2897704` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `type` | `INTEGER` | NO | — | — |
| 3 | `name` | `varchar(256)` | YES | — | UNIQUE |
| 4 | `phone_number` | `varchar(20)` | YES | `null` | — |
| 5 | `email` | `varchar(256)` | YES | `null` | — |
| 6 | `gstin` | `varchar(32)` | YES | `null` | — |
| 7 | `pincode` | `varchar(10)` | YES | `null` | — |
| 8 | `address` | `varchar(2000)` | YES | `null` | — |
| 9 | `created_date` | `datetime` | NO | `current_timestamp` | — |
| 10 | `modified_date` | `datetime` | NO | `current_timestamp` | — |
| 11 | `additional_details` | `TEXT` | YES | `null` | — |

### `task_attachments` (3 columns | FILE 1 offset `~2899727` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `task_id` | `INTEGER` | NO | — | FK -> `tasks(id)` [ON DELETE CASCADE] |
| 3 | `remote_path` | `varchar` | NO | — | — |

### `tasks` (15 columns | FILE 1 offset `~2900556` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `lead_id` | `INTEGER` | NO | — | FK -> `leads(id)` |
| 3 | `phone` | `varchar` | YES | `null` | — |
| 4 | `address` | `varchar` | YES | `null` | — |
| 5 | `task_type` | `INTEGER` | NO | — | — |
| 6 | `description` | `varchar` | YES | `null` | — |
| 7 | `latitude` | `double` | YES | `null` | — |
| 8 | `longitude` | `double` | YES | `null` | — |
| 9 | `created_at` | `datetime` | NO | `current_timestamp` | — |
| 10 | `updated_at` | `datetime` | NO | `current_timestamp` | — |
| 11 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 12 | `updated_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 13 | `status` | `INTEGER` | NO | `1` | — |
| 14 | `assigned_to` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 15 | `date` | `datetime` | YES | `null` | — |

### `tds_tax_rates` (6 columns | FILE 1 offset `~2904496` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `name` | `varchar(250)` | NO | — | UNIQUE |
| 3 | `percentage` | `double` | NO | — | — |
| 4 | `section_id` | `INTEGER` | NO | — | — |
| 5 | `created_date` | `datetime` | NO | `current_timestamp` | — |
| 6 | `modified_date` | `datetime` | NO | `current_timestamp` | — |

### `terms_and_conditions` (6 columns | FILE 1 offset `~2905278` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `tnc_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `header` | `varchar` | YES | — | — |
| 3 | `description` | `varchar` | NO | — | — |
| 4 | `is_active` | `INTEGER` | YES | `0` | — |
| 5 | `created_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `updated_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |

### `tnc_txn_type_mapping` (6 columns | FILE 1 offset `~2906006` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `tnc_id` | `INTEGER` | NO | — | FK -> `terms_and_conditions(tnc_id)` [ON DELETE CASCADE] |
| 3 | `txn_type` | `INTEGER` | NO | — | — |
| 4 | `is_default` | `INTEGER` | YES | `0` | — |
| 5 | `created_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `updated_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |

### `transaction_attachments` (4 columns | FILE 1 offset `~2907944` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_id` | `INTEGER` | NO | — | FK -> `kb_transactions(txn_id)` [ON DELETE CASCADE] |
| 3 | `uuid` | `varchar(50)` | NO | — | UNIQUE |
| 4 | `name` | `varchar(1024)` | NO | — | — |

### `transaction_attributes` (8 columns | FILE 1 offset `~2906936` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `txn_id` | `INTEGER` | NO | — | UNIQUE, FK -> `kb_transactions(txn_id)` [ON DELETE CASCADE] |
| 3 | `einvoice_id` | `varchar(256)` | YES | `null` | — |
| 4 | `einvoice_status` | `INTEGER` | NO | `0` | — |
| 5 | `einvoice_metadata` | `TEXT` | YES | `null` | — |
| 6 | `created_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 7 | `updated_at` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 8 | `trip_id` | `INTEGER` | YES | `null` | FK -> `van_trips(id)` |

### `txn_payment_mapping` (12 columns | FILE 1 offset `~2910781` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `payment_id` | `INTEGER` | NO | — | FK -> `kb_paymentTypes(paymentType_id)` |
| 3 | `cheque_id` | `INTEGER` | YES | `null` | FK -> `kb_cheque_status(cheque_id)` [ON DELETE CASCADE] |
| 4 | `txn_id` | `INTEGER` | NO | — | FK -> `kb_transactions(txn_id)` [ON DELETE CASCADE] |
| 5 | `amount` | `double` | YES | `0` | — |
| 6 | `payment_reference` | `varchar` | YES | `''` | — |
| 7 | `edc_payment_status` | `INTEGER` | YES | `null` | — |
| 8 | `edc_payment_txnId` | `varchar` | YES | `null` | — |
| 9 | `edc_payment_mode` | `varchar` | YES | `null` | — |
| 10 | `edc_payment_initiationId` | `varchar` | YES | `null` | — |
| 11 | `edc_card_last_digits` | `varchar` | YES | `null` | — |
| 12 | `sqr_txn_id` | `varchar` | YES | `null` | — |

### `urp_activity` (8 columns | FILE 1 offset `~2923648` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `activity_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `activity_actor` | `INTEGER` | NO | — | FK -> `urp_users(user_id)` |
| 3 | `activity_resource` | `INTEGER` | YES | `null` | — |
| 4 | `activity_operation` | `varchar(128)` | NO | — | — |
| 5 | `activity_time` | `datetime` | YES | `CURRENT_TIMESTAMP` | — |
| 6 | `activity_creation_time` | `bigint` | YES | `0` | — |
| 7 | `activity_resource_id` | `INTEGER` | YES | `null` | — |
| 8 | `activity_is_old` | `INTEGER` | YES | `0` | — |

### `urp_item_category_access` (5 columns | FILE 1 offset `~2844199` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `urp_user_id` | `INTEGER` | NO | — | UNIQUE, FK -> `urp_users(user_id)` [ON DELETE CASCADE] |
| 3 | `item_category_ids` | `VARCHAR` | YES | `NULL` | — |
| 4 | `created_at` | `DATETIME` | NO | `CURRENT_TIMESTAMP` | — |
| 5 | `modified_at` | `DATETIME` | NO | `CURRENT_TIMESTAMP` | — |

### `urp_users` (12 columns | FILE 1 offset `~2924837` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `user_id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `user_name` | `varchar(64)` | NO | — | — |
| 3 | `user_role_id` | `INTEGER` | YES | `null` | — |
| 4 | `user_passcode` | `varchar(64)` | YES | `null` | — |
| 5 | `user_phone_or_emaill` | `varchar(256)` | YES | `null` | — |
| 6 | `user_is_active` | `INTEGER` | YES | `1` | — |
| 7 | `user_is_deleted` | `INTEGER` | YES | `0` | — |
| 8 | `user_sync_enabled` | `INTEGER` | YES | `0` | — |
| 9 | `user_sync_started` | `INTEGER` | YES | `0` | — |
| 10 | `user_status` | `INTEGER` | YES | `null` | — |
| 11 | `user_server_id` | `INTEGER` | YES | `null` | — |
| 12 | `users_permission` | `TEXT` | YES | `null` | — |

### `van_trips` (11 columns | FILE 1 offset `~2926006` | `ev_61e58215...`)

| # | Column | SQLite Type | Nullable | Default | Constraints / FK |
|---:|---|---|---|---|---|
| 1 | `id` | `INTEGER` | YES | — | PK AUTOINCREMENT |
| 2 | `van_id` | `INTEGER` | NO | — | FK -> `stores(id)` |
| 3 | `salesman_id` | `INTEGER` | NO | — | FK -> `urp_users(user_id)` |
| 4 | `trip_sequence` | `INTEGER` | NO | — | — |
| 5 | `status` | `INTEGER` | NO | `1` | — |
| 6 | `stock_disposition` | `INTEGER` | YES | `null` | — |
| 7 | `stock_return_store_id` | `INTEGER` | YES | `null` | FK -> `stores(id)` |
| 8 | `created_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 9 | `closed_by` | `INTEGER` | YES | `null` | FK -> `urp_users(user_id)` |
| 10 | `started_at` | `datetime` | NO | `current_timestamp` | — |
| 11 | `closed_at` | `datetime` | YES | `null` | — |

## 10. Unresolved Schema Questions

1. **`vy_common.vyp` (Device DB) schema:** The `createCompanyDatabase()` DDL covers the per-company `.vyp` database (84 tables + 1 view). Tables inside `vy_common/vy_common.vyp` (`ConnectionNames.DEVICE_DB`) were not created by `createCompanyDatabase()` and remain unresolved.

2. **`txn_sub_type` and `txn_status` enum catalogs:** `app_txn_reconciliation_view` reveals `txn_status != 4` (likely cancelled/deleted) and `txn_type` codes `1..83` are fully observed, but the complete enum table for `txn_sub_type`, `txn_status`, `txn_payment_status`, and `name_type` (observed `2` = Expense category in seed data) lives in separate constants chunks.

3. **Legacy post-111 or pre-111 upgrade-only indexes:** `createCompanyDatabase()` creates 0 explicit `CREATE INDEX` statements (relying on PK + 34 `UNIQUE` auto-indexes); whether any older upgraded databases retain legacy indexes from earlier versions is not established by fresh-creation DDL alone.

4. **Exact `SmartQueue` base columns:** `getSmartQueueCreateQuery` uses Drizzle ORM dynamic table names (`<queue_table>`); while all 4 indexes (`sc_idx_priority`, `sc_idx_fifo`, `sc_idx_retry`, `sc_idx_grp_id`) and `SmartQueueGroup` (`6` columns) were fully recovered, the full column list of the primary SmartQueue table was outside the extracted slice.

5. **Full `DB_TABLE_*` legacy JS constant file (`0x2d03`):** FILE 2 imports `Queries` from webpack module `0x2d03` (defined in another bundle); while all 84 literal SQLite table names are now observed directly from FILE 1's `CREATE TABLE` DDL, a 1:1 audit mapping any legacy `DB_TABLE_*` aliases (e.g., `DB_TABLE_URP_ROLES`, `DB_TABLE_URP_RESOURCES`, `DB_TABLE_URP_PERMISSIONS` vs. KMP tables) would require checking `0x2d03`.
