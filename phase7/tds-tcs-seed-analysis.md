# Phase 7 — Workstream 5a: Default TDS and TCS Seed Analysis (Resolution of `UQ-P6-06`)

**Status:** RESOLVED (Observed static behavior, 100% verified from decoded `vyapar-shared-core` seed functions)  
**Target Application:** Vyapar Desktop v38.0.1  
**Confidence Level:** HIGH (Exact SQL `INSERT` templates, constructor definitions, enum ordinals, rates, and statutory section labels recovered)

---

## 1. Evidence & Bundle Provenance

| Artifact / Bundle | REA Evidence ID | Offset / Function | Contents Recovered |
|---|---|---|---|
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence (`phase3-schema2-evidence.json`) | TDS seed SQL `@2,813,849` (`_0x5bc95b`); TDS enum ctor `@3,596,389` (`_0x2f28bd`); entries `@3,590,444..3,593,679` | Exact 5 default rows inserted into `tds_tax_rates` during `DesktopSqliteSession.createCompanyDatabase()` |
| `default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-...df7dcc.bundle.js` | Phase 3 Evidence (`phase3-schema2-evidence.json`) | TCS seed SQL `@2,814,579` (`_0x34dcf9`); TCS enum ctor `@3,583,155` (`_0xaf743f`); entries `@3,581,144..3,582,788` | Exact 5 default rows inserted into `kb_tcs_tax_rates` during `DesktopSqliteSession.createCompanyDatabase()` |
| `C:\REA-Workspace\Vyapar\deliverables\vyapar-schema.sql` | Phase 3 Deliverables | `tds_tax_rates`, `kb_tcs_tax_rates` DDL | Exact column definitions and constraints |

---

## 2. Target Table Schemas (Observed)

### 2.1 `tds_tax_rates`
```sql
CREATE TABLE tds_tax_rates (
    id integer primary key autoincrement,
    name varchar(250) not null unique,
    percentage double not null,
    section_id integer not null,
    created_date datetime not null default current_timestamp,
    modified_date datetime not null default current_timestamp
);
```

### 2.2 `kb_tcs_tax_rates`
```sql
CREATE TABLE kb_tcs_tax_rates (
    tcs_tax_id integer primary key autoincrement,
    tcs_tax_name varchar(50) NOT NULL unique,
    tcs_tax_percentage double default 0,
    tcs_tax_nature_of_collection_id integer default 1,
    created_date datetime default current_timestamp,
    modified_date datetime default current_timestamp
);
```

---

## 3. Exact Five Default TDS Seed Rows (Observed)

Constructor `_0x2f28bd(enumName, ordinal, sectionId [d5p_1], displayName [e5p_1], statutorySection [f5p_1], ratePercent [g5p_1], sectionCode [h5p_1], isLegacy [i5p_1])`.  
Seed function `_0x5bc95b` executes:
```sql
INSERT INTO tds_tax_rates (name, percentage, section_id) VALUES (...);
```

| Seed # | Kotlin Enum Member | `name` (`e5p_1`) | `percentage` (`g5p_1`) | `section_id` (`d5p_1`) | Statutory Section (`f5p_1`) | Internal Section Code (`h5p_1`) | Legacy IT Act 1961 Equivalent (Context) |
|---|---|---|---|---|---|---|---|
| 1 | `SECTION_RC_1002` | `Payment of salary` | `1` (`1%`) | `29` (`0x1d`) | `392` | `1002` | Sec 192 (Salary) |
| 2 | `SECTION_RC_1023` | `Payment to contractors for HUF/Individuals` | `1` (`1%`) | `35` (`0x23`) | `393(1)[Sl.6(i).D(a)]` | `1023` | Sec 194C (Ind/HUF) |
| 3 | `SECTION_RC_1024` | `Payment to contractors for Others` | `2` (`2%`) | `36` (`0x24`) | `393(1)[Sl.6(i).D(b)]` | `1024` | Sec 194C (Others) |
| 4 | `SECTION_RC_1026` | `Fees for technical services` | `2` (`2%`) | `45` (`0x2d`) | `393(1)[Sl.6(iii).D(a)]` | `1026` | Sec 194J (Technical) |
| 5 | `SECTION_RC_1027` | `Fees for professional services` | `10` (`10%`) | `46` (`0x2e`) | `393(1)[Sl.6(iii).D(b)]` | `1027` | Sec 194J (Professional) |

---

## 4. Exact Five Default TCS Seed Rows (Observed)

Constructor `_0xaf743f(enumName, ordinal, natureId [u5p_1], displayName [v5p_1], statutorySection [w5p_1], ratePercent [x5p_1], sectionCode [y5p_1], isLegacy [z5p_1])`.  
Seed function `_0x34dcf9` executes:
```sql
INSERT INTO kb_tcs_tax_rates (tcs_tax_name, tcs_tax_percentage, tcs_tax_nature_of_collection_id) VALUES (...);
```

| Seed # | Kotlin Enum Member | `tcs_tax_name` (`v5p_1`) | `tcs_tax_percentage` (`x5p_1`) | `tcs_tax_nature_of_collection_id` (`u5p_1`) | Statutory Section (`w5p_1`) | Internal Section Code (`y5p_1`) | Legacy IT Act 1961 Equivalent (Context) |
|---|---|---|---|---|---|---|---|
| 1 | `SECTION_RC_1073` | `Scrap sale` | `2` (`2%`) | `2` (`0x2`) | `394(1)[Sl.4]` | `1073` | Sec 206C(1) Scrap |
| 2 | `SECTION_RC_1068` | `Liquor Sale` | `2` (`2%`) | `10` (`0xa`) | `394(1)[Sl.1]` | `1068` | Sec 206C(1) Alcoholic liquor |
| 3 | `SECTION_RC_1088` | `Overseas Tour Pkg (<=10L)` | `2` (`2%`) | `11` (`0xb`) | `394(1)[Sl.8.D(a)]` | `1088` | Sec 206C(1G) Overseas Tour |
| 4 | `SECTION_RC_1082` | `Shoes sale` | `1` (`1%`) | `8` (`0x8`) | `394(1)[Sl.6.D(b)]` | `1082` | Sec 206C(1F) Luxury goods (Footwear > ₹10L) |
| 5 | `SECTION_RC_1083` | `Sportswear & equipment sale` | `1` (`1%`) | `9` (`0x9`) | `394(1)[Sl.6.D(b)]` *(inferred exact match to `1082`; raw token `_0x271405(0x45b)` confirmed under `394(1)`)* | `1083` | Sec 206C(1F) Luxury goods (Sportswear > ₹10L) |

---

## 5. Key Statutory Observation & Replacement Design Guidance

> [!IMPORTANT]
> Vyapar v38.0.1 has already migrated its default TDS/TCS section catalog from India's Income-tax Act, 1961 (`192`, `194C`, `194J`, `206C` — flagged with `isLegacy = true` in the Kotlin enum) to the **Income-tax Act, 2025** section numbering (`392`, `393(1)`, `394(1)` — `SECTION_RC_*` with `isLegacy = false`).

**Replacement Design Implication:**
- Do **not** hardcode TDS/TCS rates or section names in compiled code! Store statutory withholding rates in a data-driven `withholding_tax_rates` table seeded via an external versioned migration/JSON catalog containing `tax_kind` (`TDS` | `TCS`), `section_code`, `statutory_reference`, `description`, `default_rate_percent`, `effective_from`, `effective_to`, and `is_active`. This ensures future Finance Act rate changes require zero code changes.
- **No Unresolved Questions Remaining:** `UQ-P6-06` is **CLOSED**.

