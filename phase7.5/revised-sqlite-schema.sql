-- ============================================================================
-- LedgerDesk — Phase 7.5 Revised SQLite Schema (Canonical Gate G3 Baseline)
-- Target Engine : SQLite 3.x (Microsoft.Data.Sqlite on .NET 10)
-- Conventions   :
--   MONEY_SCALE    = 10,000  (*_money_scaled INTEGER; Rs 1.0000 = 10000)
--   QUANTITY_SCALE = 10,000  (*_quantity_scaled INTEGER; 1.0000 unit = 10000)
--   RATE_SCALE     = 10,000  (*_percentage_scaled INTEGER; 18.00% = 180000)
--   Dates          = ISO-8601 TEXT ('YYYY-MM-DD' business, 'YYYY-MM-DDTHH:MM:SSZ' UTC)
-- Operational PRAGMAs (applied on EVERY connection open):
--   PRAGMA foreign_keys = ON;
--   PRAGMA busy_timeout = 5000;
--   PRAGMA temp_store = MEMORY;
--   PRAGMA journal_mode = WAL;     -- initialized once on DB creation
--   PRAGMA synchronous = FULL;     -- financial durability default (see G3 spec)
-- ============================================================================

-- ============================================================================
-- PART 1: REGISTRY DATABASE (registry.db)
-- ============================================================================
/*
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = FULL;

CREATE TABLE companies (
    company_id      TEXT    PRIMARY KEY,                 -- UUID v4
    company_name    TEXT    NOT NULL,
    database_path   TEXT    NOT NULL UNIQUE,             -- Relative path inside Companies/, validated against traversal
    created_at      TEXT    NOT NULL,
    updated_at      TEXT    NOT NULL,
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    last_opened_at  TEXT    NULL
);
*/

-- ============================================================================
-- PART 2: COMPANY DATABASE (Companies/<company_dir>/company.db)
-- Core: 26 Tables + Approved v1 Operational Tables: 3 (bank_transfers,
--       stock_adjustments, stock_adjustment_lines) + 1 (payment_events)
-- Note: voucher_attachments is NOT created until explicitly approved for v1.
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ----------------------------------------------------------------------------
-- A. CORE & CONFIGURATION (6 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE schema_migrations (
    version         INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL,
    sha256_checksum TEXT    NOT NULL,
    app_version     TEXT    NOT NULL,
    applied_at      TEXT    NOT NULL
);

CREATE TABLE company_profile (
    profile_id              INTEGER PRIMARY KEY CHECK (profile_id = 1),
    company_name            TEXT    NOT NULL,
    trade_name              TEXT    NULL,
    address_line1           TEXT    NOT NULL DEFAULT '',
    address_line2           TEXT    NOT NULL DEFAULT '',
    city                    TEXT    NOT NULL DEFAULT '',
    postal_code             TEXT    NOT NULL DEFAULT '',
    state_name              TEXT    NOT NULL DEFAULT '',
    state_code              TEXT    NOT NULL DEFAULT '',
    country_code            TEXT    NOT NULL DEFAULT 'IN',
    gst_registration_type   TEXT    NOT NULL DEFAULT 'Regular'
                            CHECK (gst_registration_type IN ('Regular', 'Composition', 'Unregistered')),
    gstin                   TEXT    NULL,
    pan                     TEXT    NULL,
    default_currency_code   TEXT    NOT NULL DEFAULT 'INR',
    currency_display_scale  INTEGER NOT NULL DEFAULT 2 CHECK (currency_display_scale BETWEEN 0 AND 4),
    fy_start_month          INTEGER NOT NULL DEFAULT 4 CHECK (fy_start_month BETWEEN 1 AND 12),
    invoice_display_json    TEXT    NOT NULL DEFAULT '{}',
    created_at              TEXT    NOT NULL,
    updated_at              TEXT    NOT NULL
);

CREATE TABLE company_settings (
    setting_key     TEXT PRIMARY KEY,
    setting_value   TEXT NOT NULL,
    value_type      TEXT NOT NULL DEFAULT 'String'
                    CHECK (value_type IN ('String', 'Integer', 'Boolean', 'Json')),
    updated_at      TEXT NOT NULL
);

CREATE TABLE financial_years (
    financial_year_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    label               TEXT    NOT NULL UNIQUE,             -- e.g. 'FY 2025-26'
    start_date          TEXT    NOT NULL,                    -- Inclusive YYYY-MM-DD
    end_date            TEXT    NOT NULL,                    -- Inclusive YYYY-MM-DD
    status              TEXT    NOT NULL DEFAULT 'Open'
                        CHECK (status IN ('Open', 'Locked')),
    lock_date           TEXT    NULL,                        -- UTC timestamp when locked
    is_default          INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    created_at          TEXT    NOT NULL,
    updated_at          TEXT    NOT NULL,
    CHECK (start_date < end_date)
);

-- Only one default financial year may exist at any time.
CREATE UNIQUE INDEX uq_financial_years_single_default
    ON financial_years (is_default)
    WHERE is_default = 1;

-- Prevent overlapping financial years (inclusive endpoints).
CREATE TRIGGER trg_financial_years_no_overlap_insert
BEFORE INSERT ON financial_years
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM financial_years
    WHERE NEW.start_date <= end_date AND NEW.end_date >= start_date
)
BEGIN
    SELECT RAISE(ABORT, 'FY_OVERLAP: Financial year date range overlaps an existing financial year.');
END;

CREATE TRIGGER trg_financial_years_no_overlap_update
BEFORE UPDATE OF start_date, end_date ON financial_years
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM financial_years
    WHERE financial_year_id <> NEW.financial_year_id
      AND NEW.start_date <= end_date AND NEW.end_date >= start_date
)
BEGIN
    SELECT RAISE(ABORT, 'FY_OVERLAP: Financial year date range overlaps an existing financial year.');
END;

CREATE TABLE document_series (
    series_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id   INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    document_type       TEXT    NOT NULL
                        CHECK (document_type IN (
                            'Sale', 'Purchase', 'SalesReturn', 'PurchaseReturn',
                            'Expense', 'Receipt', 'Payment', 'ContraTransfer',
                            'StockAdjustment', 'ManualJournal'
                        )),
    prefix              TEXT    NOT NULL DEFAULT '',
    next_number         INTEGER NOT NULL DEFAULT 1 CHECK (next_number >= 1),
    padding_length      INTEGER NOT NULL DEFAULT 4 CHECK (padding_length BETWEEN 0 AND 12),
    reset_policy        TEXT    NOT NULL DEFAULT 'PerFinancialYear'
                        CHECK (reset_policy IN ('PerFinancialYear', 'Never')),
    is_default          INTEGER NOT NULL DEFAULT 1 CHECK (is_default IN (0, 1)),
    created_at          TEXT    NOT NULL,
    updated_at          TEXT    NOT NULL,
    UNIQUE (financial_year_id, document_type, prefix)
);

CREATE UNIQUE INDEX uq_document_series_default
    ON document_series (financial_year_id, document_type)
    WHERE is_default = 1;

CREATE TABLE audit_logs (
    audit_log_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type         TEXT    NOT NULL,
    entity_id           TEXT    NOT NULL,
    operation           TEXT    NOT NULL,                    -- Create, Update, Post, Reverse, Cancel, LockFy, ReopenFy, Backup, Restore
    occurred_at         TEXT    NOT NULL,                    -- UTC ISO-8601
    previous_state_json TEXT    NULL,
    new_state_json      TEXT    NULL,
    reason              TEXT    NULL,
    operator_id         TEXT    NULL                         -- Local profile / OS user alias (never credentials)
);

-- ----------------------------------------------------------------------------
-- B. MASTER DATA (8 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE parties (
    party_id                    INTEGER PRIMARY KEY AUTOINCREMENT,
    party_code                  TEXT    NULL UNIQUE,
    party_name                  TEXT    NOT NULL,
    party_role                  TEXT    NOT NULL CHECK (party_role IN ('Customer', 'Supplier', 'Both')),
    gst_registration_type       TEXT    NOT NULL DEFAULT 'Unregistered'
                                CHECK (gst_registration_type IN ('Regular', 'Composition', 'Unregistered', 'UIN')),
    gstin                       TEXT    NULL,
    pan                         TEXT    NULL,
    state_name                  TEXT    NOT NULL DEFAULT '',
    state_code                  TEXT    NOT NULL DEFAULT '',
    phone                       TEXT    NULL,
    email                       TEXT    NULL,
    billing_address             TEXT    NOT NULL DEFAULT '',
    shipping_address            TEXT    NOT NULL DEFAULT '',
    credit_limit_money_scaled   INTEGER NOT NULL DEFAULT 0 CHECK (credit_limit_money_scaled >= 0),
    credit_days                 INTEGER NOT NULL DEFAULT 0 CHECK (credit_days >= 0),
    opening_balance_money_scaled INTEGER NOT NULL DEFAULT 0, -- +Debit (Receivable), -Credit (Payable)
    opening_balance_date        TEXT    NULL,
    is_active                   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                  TEXT    NOT NULL,
    updated_at                  TEXT    NOT NULL
);

CREATE TABLE units (
    unit_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    unit_code       TEXT    NOT NULL UNIQUE,                 -- PCS, KG, BOX, HRS
    unit_name       TEXT    NOT NULL,
    gst_uqc         TEXT    NOT NULL DEFAULT 'OTH',          -- NOS, KGS, BOX, NA, OTH
    decimal_places  INTEGER NOT NULL DEFAULT 2 CHECK (decimal_places BETWEEN 0 AND 4),
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

CREATE TABLE item_categories (
    category_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    category_name       TEXT    NOT NULL UNIQUE,
    parent_category_id  INTEGER NULL REFERENCES item_categories(category_id),
    is_active           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

-- Effective-dated GST / Indirect Tax Rate Master (historical rates never overwritten)
CREATE TABLE tax_rates (
    tax_rate_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    tax_name                TEXT    NOT NULL,
    tax_type                TEXT    NOT NULL
                            CHECK (tax_type IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    tax_percentage_scaled   INTEGER NOT NULL DEFAULT 0 CHECK (tax_percentage_scaled >= 0), -- 18% = 180000
    cgst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (cgst_percentage_scaled >= 0),
    sgst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (sgst_percentage_scaled >= 0),
    igst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (igst_percentage_scaled >= 0),
    cess_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (cess_percentage_scaled >= 0),
    hsn_sac_code            TEXT    NULL,
    effective_from          TEXT    NOT NULL,                -- YYYY-MM-DD inclusive
    effective_to            TEXT    NULL,                    -- YYYY-MM-DD inclusive, NULL = open-ended
    is_active               INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    source_reference        TEXT    NOT NULL DEFAULT 'CBIC',
    created_at              TEXT    NOT NULL,
    CHECK (effective_to IS NULL OR effective_from <= effective_to),
    UNIQUE (tax_name, tax_type, tax_percentage_scaled, effective_from)
);

-- Effective-dated TDS / TCS Withholding Tax Rules
CREATE TABLE withholding_tax_rates (
    withholding_rate_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    applicable_act                      TEXT    NOT NULL,    -- e.g. 'Income-tax Act, 2025' or 'Income-tax Act, 1961'
    tax_kind                            TEXT    NOT NULL CHECK (tax_kind IN ('TDS', 'TCS')),
    section_code                        TEXT    NOT NULL,    -- e.g. 'SECTION_RC_1024'
    statutory_reference                 TEXT    NOT NULL,    -- e.g. '393(1)[Sl.6(i).D(b)]'
    nature_classification               TEXT    NOT NULL,
    effective_from                      TEXT    NOT NULL,
    effective_to                        TEXT    NULL,
    single_threshold_money_scaled       INTEGER NOT NULL DEFAULT 0 CHECK (single_threshold_money_scaled >= 0),
    aggregate_threshold_money_scaled    INTEGER NOT NULL DEFAULT 0 CHECK (aggregate_threshold_money_scaled >= 0),
    rate_percentage_scaled              INTEGER NOT NULL CHECK (rate_percentage_scaled >= 0), -- 2% = 20000
    calculation_base                    TEXT    NOT NULL
                                        CHECK (calculation_base IN ('PreTaxTaxableValue', 'PostTaxInvoiceTotal')),
    eligibility_conditions_json         TEXT    NOT NULL DEFAULT '{}',
    source_reference                    TEXT    NOT NULL,
    rule_version                        INTEGER NOT NULL DEFAULT 1,
    is_active                           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                          TEXT    NOT NULL,
    CHECK (effective_to IS NULL OR effective_from <= effective_to),
    UNIQUE (applicable_act, tax_kind, section_code, effective_from, rule_version)
);

CREATE TABLE items (
    item_id                             INTEGER PRIMARY KEY AUTOINCREMENT,
    sku                                 TEXT    NULL UNIQUE,
    item_name                           TEXT    NOT NULL,
    item_type                           TEXT    NOT NULL CHECK (item_type IN ('Goods', 'Service')),
    category_id                         INTEGER NULL REFERENCES item_categories(category_id),
    hsn_sac_code                        TEXT    NULL,
    base_unit_id                        INTEGER NOT NULL REFERENCES units(unit_id),
    sale_price_money_scaled             INTEGER NOT NULL DEFAULT 0 CHECK (sale_price_money_scaled >= 0),
    sale_tax_inclusive                  INTEGER NOT NULL DEFAULT 0 CHECK (sale_tax_inclusive IN (0, 1)),
    purchase_price_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_money_scaled >= 0),
    purchase_tax_inclusive              INTEGER NOT NULL DEFAULT 0 CHECK (purchase_tax_inclusive IN (0, 1)),
    mrp_money_scaled                    INTEGER NOT NULL DEFAULT 0 CHECK (mrp_money_scaled >= 0),
    tax_calculation_mode                TEXT    NOT NULL DEFAULT 'ActualTax'
                                        CHECK (tax_calculation_mode IN ('ActualTax', 'MrpDeemedTax')),
    default_tax_rate_id                 INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    opening_quantity_scaled             INTEGER NOT NULL DEFAULT 0 CHECK (opening_quantity_scaled >= 0),
    opening_unit_cost_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (opening_unit_cost_money_scaled >= 0),
    min_stock_quantity_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_quantity_scaled >= 0),
    -- Controlled derived cache (source of truth: stock_movements & stock_lots)
    cached_stock_quantity_scaled        INTEGER NOT NULL DEFAULT 0,
    is_active                           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                          TEXT    NOT NULL,
    updated_at                          TEXT    NOT NULL
);

CREATE TABLE item_unit_conversions (
    conversion_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    secondary_unit_id           INTEGER NOT NULL REFERENCES units(unit_id),
    conversion_rate_scaled      INTEGER NOT NULL CHECK (conversion_rate_scaled > 0), -- 1 Base = N Secondary (scaled 10^4)
    UNIQUE (item_id, secondary_unit_id)
);

-- ----------------------------------------------------------------------------
-- C. ACCOUNTING MASTER DATA (1 Table + expense_categories link)
-- ----------------------------------------------------------------------------

CREATE TABLE accounts (
    account_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    account_code        TEXT    NOT NULL UNIQUE,
    account_name        TEXT    NOT NULL,
    parent_account_id   INTEGER NULL REFERENCES accounts(account_id),
    account_class       TEXT    NOT NULL
                        CHECK (account_class IN ('Asset', 'Liability', 'Equity', 'Income', 'Expense')),
    account_sub_type    TEXT    NOT NULL,                    -- Cash, Bank, AccountsReceivable, AccountsPayable, Inventory, InputGst, OutputGst, Sales, Cogs, DirectExpense, IndirectExpense, FreightIn, RoundOff, OpeningBalanceEquity, RetainedEarnings, etc.
    normal_side         TEXT    NOT NULL CHECK (normal_side IN ('Debit', 'Credit')),
    is_system           INTEGER NOT NULL DEFAULT 0 CHECK (is_system IN (0, 1)),
    is_active           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at          TEXT    NOT NULL,
    updated_at          TEXT    NOT NULL
);

CREATE TABLE expense_categories (
    expense_category_id INTEGER PRIMARY KEY AUTOINCREMENT,
    category_name       TEXT    NOT NULL UNIQUE,
    account_id          INTEGER NOT NULL REFERENCES accounts(account_id),
    is_direct_expense   INTEGER NOT NULL DEFAULT 0 CHECK (is_direct_expense IN (0, 1)),
    is_active           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

-- ----------------------------------------------------------------------------
-- D. TRANSACTIONS (6 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE vouchers (
    voucher_id                      INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id               INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    voucher_type                    TEXT    NOT NULL
                                    CHECK (voucher_type IN ('Sale', 'Purchase', 'SalesReturn', 'PurchaseReturn', 'Expense')),
    voucher_number                  TEXT    NOT NULL,
    voucher_date                    TEXT    NOT NULL,        -- YYYY-MM-DD
    due_date                        TEXT    NULL,
    party_id                        INTEGER NULL REFERENCES parties(party_id),
    expense_category_id             INTEGER NULL REFERENCES expense_categories(expense_category_id),
    original_voucher_id             INTEGER NULL REFERENCES vouchers(voucher_id),
    original_voucher_number         TEXT    NULL,
    original_voucher_date           TEXT    NULL,
    -- Party & tax snapshots preserved for historical immutability
    party_name_snapshot             TEXT    NOT NULL DEFAULT '',
    party_gstin_snapshot            TEXT    NULL,
    place_of_supply_code            TEXT    NOT NULL DEFAULT '',
    is_inter_state                  INTEGER NOT NULL DEFAULT 0 CHECK (is_inter_state IN (0, 1)),
    is_reverse_charge               INTEGER NOT NULL DEFAULT 0 CHECK (is_reverse_charge IN (0, 1)),
    is_tax_inclusive                INTEGER NOT NULL DEFAULT 0 CHECK (is_tax_inclusive IN (0, 1)),
    rounding_policy_json            TEXT    NOT NULL DEFAULT '{}', -- Persisted snapshot for historical reproduction
    -- Monetary totals (MONEY_SCALE = 10,000)
    subtotal_money_scaled           INTEGER NOT NULL DEFAULT 0,
    discount_total_money_scaled     INTEGER NOT NULL DEFAULT 0,
    taxable_total_money_scaled      INTEGER NOT NULL DEFAULT 0,
    cgst_total_money_scaled         INTEGER NOT NULL DEFAULT 0,
    sgst_total_money_scaled         INTEGER NOT NULL DEFAULT 0,
    igst_total_money_scaled         INTEGER NOT NULL DEFAULT 0,
    cess_total_money_scaled         INTEGER NOT NULL DEFAULT 0,
    charges_total_money_scaled      INTEGER NOT NULL DEFAULT 0,
    round_off_money_scaled          INTEGER NOT NULL DEFAULT 0,
    tds_rate_id                     INTEGER NULL REFERENCES withholding_tax_rates(withholding_rate_id),
    tds_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0,
    tds_money_scaled                INTEGER NOT NULL DEFAULT 0,
    tcs_rate_id                     INTEGER NULL REFERENCES withholding_tax_rates(withholding_rate_id),
    tcs_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0,
    tcs_money_scaled                INTEGER NOT NULL DEFAULT 0,
    grand_total_money_scaled        INTEGER NOT NULL DEFAULT 0,
    -- Controlled derived settlement cache (source of truth: payment_allocations)
    cached_paid_money_scaled        INTEGER NOT NULL DEFAULT 0,
    cached_balance_money_scaled     INTEGER NOT NULL DEFAULT 0,
    cached_payment_status           TEXT    NOT NULL DEFAULT 'Unpaid'
                                    CHECK (cached_payment_status IN ('Unpaid', 'Partial', 'Paid', 'ZeroValue', 'Reversed')),
    -- Lifecycle state
    status                          TEXT    NOT NULL DEFAULT 'Draft'
                                    CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at                       TEXT    NULL,
    reversed_at                     TEXT    NULL,
    reversal_reason                 TEXT    NULL,
    notes                           TEXT    NOT NULL DEFAULT '',
    created_at                      TEXT    NOT NULL,
    updated_at                      TEXT    NOT NULL,
    UNIQUE (financial_year_id, voucher_type, voucher_number)
);

CREATE TABLE voucher_lines (
    voucher_line_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    line_no                         INTEGER NOT NULL CHECK (line_no >= 1),
    item_id                         INTEGER NULL REFERENCES items(item_id), -- Nullable for permitted service/free-text lines
    original_voucher_line_id        INTEGER NULL REFERENCES voucher_lines(voucher_line_id),
    -- Historical snapshots
    description_snapshot            TEXT    NOT NULL,
    hsn_sac_snapshot                TEXT    NULL,
    unit_id                         INTEGER NULL REFERENCES units(unit_id),
    unit_code_snapshot              TEXT    NOT NULL DEFAULT '',
    unit_conversion_scaled          INTEGER NOT NULL DEFAULT 10000 CHECK (unit_conversion_scaled > 0),
    quantity_scaled                 INTEGER NOT NULL CHECK (quantity_scaled > 0),
    free_quantity_scaled            INTEGER NOT NULL DEFAULT 0 CHECK (free_quantity_scaled >= 0),
    unit_price_money_scaled         INTEGER NOT NULL CHECK (unit_price_money_scaled >= 0),
    mrp_money_scaled                INTEGER NOT NULL DEFAULT 0 CHECK (mrp_money_scaled >= 0),
    tax_calculation_mode            TEXT    NOT NULL DEFAULT 'ActualTax'
                                    CHECK (tax_calculation_mode IN ('ActualTax', 'MrpDeemedTax')),
    discount_percentage_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (discount_percentage_scaled >= 0),
    discount_money_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0,
    -- Applied tax snapshot
    tax_rate_id                     INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    tax_type_snapshot               TEXT    NOT NULL DEFAULT 'GST'
                                    CHECK (tax_type_snapshot IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    gst_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0,
    cess_percentage_snapshot_scaled INTEGER NOT NULL DEFAULT 0,
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0,
    additional_cess_money_scaled    INTEGER NOT NULL DEFAULT 0,
    itc_eligibility                 TEXT    NOT NULL DEFAULT 'EligibleInputs'
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    line_total_money_scaled         INTEGER NOT NULL DEFAULT 0,
    UNIQUE (voucher_id, line_no)
);

CREATE TABLE voucher_charges (
    voucher_charge_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    charge_name                     TEXT    NOT NULL,
    sac_code_snapshot               TEXT    NULL,
    cost_treatment                  TEXT    NOT NULL DEFAULT 'Expense'
                                    CHECK (cost_treatment IN ('CapitalizeToInventory', 'Expense', 'Revenue')),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0,
    tax_rate_id                     INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    gst_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0,
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0,
    itc_eligibility                 TEXT    NOT NULL DEFAULT 'EligibleServices'
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    total_money_scaled              INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE voucher_tax_breakups (
    tax_breakup_id                  INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    tax_type                        TEXT    NOT NULL
                                    CHECK (tax_type IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    gst_percentage_scaled           INTEGER NOT NULL DEFAULT 0,
    cess_percentage_scaled          INTEGER NOT NULL DEFAULT 0,
    supply_classification           TEXT    NOT NULL
                                    CHECK (supply_classification IN ('IntraState', 'InterState')),
    itc_eligibility                 TEXT    NOT NULL
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0,
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0,
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0,
    -- Strict grouping key prevents accidental duplicate tax breakup rows
    UNIQUE (voucher_id, tax_type, gst_percentage_scaled, cess_percentage_scaled, supply_classification, itc_eligibility)
);

CREATE TABLE payments (
    payment_id                      INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id               INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    payment_type                    TEXT    NOT NULL CHECK (payment_type IN ('Receipt', 'Payment')),
    payment_number                  TEXT    NOT NULL,
    payment_date                    TEXT    NOT NULL,
    party_id                        INTEGER NOT NULL REFERENCES parties(party_id),
    account_id                      INTEGER NOT NULL REFERENCES accounts(account_id), -- Cash / Bank account
    payment_mode                    TEXT    NOT NULL CHECK (payment_mode IN ('Cash', 'BankTransfer', 'UPI', 'Card', 'Cheque')),
    reference_number                TEXT    NULL,
    cheque_status                   TEXT    NOT NULL DEFAULT 'None'
                                    CHECK (cheque_status IN ('None', 'Open', 'Cleared', 'Bounced')),
    amount_money_scaled             INTEGER NOT NULL CHECK (amount_money_scaled > 0),
    discount_money_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    write_off_money_scaled          INTEGER NOT NULL DEFAULT 0 CHECK (write_off_money_scaled >= 0),
    -- Controlled derived cache (source of truth: payment_allocations)
    cached_unallocated_money_scaled INTEGER NOT NULL DEFAULT 0 CHECK (cached_unallocated_money_scaled >= 0),
    status                          TEXT    NOT NULL DEFAULT 'Draft'
                                    CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at                       TEXT    NULL,
    notes                           TEXT    NOT NULL DEFAULT '',
    created_at                      TEXT    NOT NULL,
    updated_at                      TEXT    NOT NULL,
    UNIQUE (financial_year_id, payment_type, payment_number)
);

CREATE TABLE payment_allocations (
    allocation_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    payment_id                  INTEGER NOT NULL REFERENCES payments(payment_id),
    voucher_id                  INTEGER NOT NULL REFERENCES vouchers(voucher_id),
    allocated_money_scaled      INTEGER NOT NULL CHECK (allocated_money_scaled > 0),
    discount_money_scaled       INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    write_off_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (write_off_money_scaled >= 0),
    allocation_date             TEXT    NOT NULL,
    is_reversed                 INTEGER NOT NULL DEFAULT 0 CHECK (is_reversed IN (0, 1)),
    reversed_at                 TEXT    NULL,
    created_at                  TEXT    NOT NULL
);

-- ----------------------------------------------------------------------------
-- E. INVENTORY & FIFO LAYERS (3 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE stock_movements (
    movement_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id           INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    movement_date               TEXT    NOT NULL,
    movement_type               TEXT    NOT NULL
                                CHECK (movement_type IN (
                                    'Opening', 'Purchase', 'Sale', 'SalesReturn',
                                    'PurchaseReturn', 'AdjustmentAdd', 'AdjustmentReduce', 'Reversal'
                                )),
    source_type                 TEXT    NOT NULL
                                CHECK (source_type IN ('ItemOpening', 'Voucher', 'StockAdjustment', 'Reversal')),
    source_id                   INTEGER NOT NULL,
    source_line_id              INTEGER NULL,
    quantity_delta_scaled       INTEGER NOT NULL CHECK (quantity_delta_scaled <> 0), -- +Inbound, -Outbound
    unit_cost_money_scaled      INTEGER NOT NULL CHECK (unit_cost_money_scaled >= 0),
    total_cost_money_scaled     INTEGER NOT NULL,                                    -- Signed cost delta
    is_reversed                 INTEGER NOT NULL DEFAULT 0 CHECK (is_reversed IN (0, 1)),
    notes                       TEXT    NOT NULL DEFAULT '',
    created_at                  TEXT    NOT NULL
);

CREATE TABLE stock_lots (
    stock_lot_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    source_movement_id          INTEGER NOT NULL UNIQUE REFERENCES stock_movements(movement_id),
    original_quantity_scaled    INTEGER NOT NULL CHECK (original_quantity_scaled > 0),
    remaining_quantity_scaled   INTEGER NOT NULL CHECK (remaining_quantity_scaled >= 0),
    unit_cost_money_scaled      INTEGER NOT NULL CHECK (unit_cost_money_scaled >= 0),
    received_at                 TEXT    NOT NULL,            -- YYYY-MM-DD (FIFO ordering key with stock_lot_id)
    created_at                  TEXT    NOT NULL,
    CHECK (remaining_quantity_scaled <= original_quantity_scaled)
);

-- Exact layer-by-layer consumption & restoration ledger (required for FIFO COGS & return cost restoration)
CREATE TABLE stock_lot_allocations (
    lot_allocation_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    stock_lot_id                INTEGER NOT NULL REFERENCES stock_lots(stock_lot_id),
    movement_id                 INTEGER NOT NULL REFERENCES stock_movements(movement_id),
    allocation_kind             TEXT    NOT NULL
                                CHECK (allocation_kind IN ('Consumption', 'SalesReturnRestore', 'PurchaseReturnReverse', 'AdjustmentReduce', 'ReversalRestore')),
    quantity_scaled             INTEGER NOT NULL CHECK (quantity_scaled > 0),
    unit_cost_money_scaled      INTEGER NOT NULL CHECK (unit_cost_money_scaled >= 0),
    total_cost_money_scaled     INTEGER NOT NULL CHECK (total_cost_money_scaled >= 0),
    reference_allocation_id     INTEGER NULL REFERENCES stock_lot_allocations(lot_allocation_id),
    created_at                  TEXT    NOT NULL
);

-- ----------------------------------------------------------------------------
-- F. FINANCIAL GENERAL LEDGER (2 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE journal_entries (
    journal_entry_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    entry_number                TEXT    NOT NULL,
    financial_year_id           INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    entry_date                  TEXT    NOT NULL,
    -- Polymorphic source link (enforced by posting service + unique active posting index below)
    source_type                 TEXT    NOT NULL
                                CHECK (source_type IN (
                                    'OpeningBalance', 'Voucher', 'Payment', 'BankTransfer',
                                    'StockAdjustment', 'ManualJournal', 'Reversal'
                                )),
    source_id                   INTEGER NULL,                -- NULL only for standalone ManualJournal
    posting_key                 TEXT    NOT NULL UNIQUE,     -- Deterministic idempotency key e.g. 'Voucher:42:POST', 'Payment:15:BOUNCE'
    reversed_entry_id           INTEGER NULL REFERENCES journal_entries(journal_entry_id),
    status                      TEXT    NOT NULL DEFAULT 'Draft'
                                CHECK (status IN ('Draft', 'Posted', 'Reversed')),
    narration                   TEXT    NOT NULL DEFAULT '',
    created_at                  TEXT    NOT NULL,
    posted_at                   TEXT    NULL,
    UNIQUE (financial_year_id, entry_number)
);

CREATE TABLE journal_lines (
    journal_line_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    journal_entry_id            INTEGER NOT NULL REFERENCES journal_entries(journal_entry_id),
    account_id                  INTEGER NOT NULL REFERENCES accounts(account_id),
    party_id                    INTEGER NULL REFERENCES parties(party_id),
    debit_money_scaled          INTEGER NOT NULL DEFAULT 0 CHECK (debit_money_scaled >= 0),
    credit_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (credit_money_scaled >= 0),
    narration                   TEXT    NOT NULL DEFAULT '',
    CHECK (
        (debit_money_scaled > 0 AND credit_money_scaled = 0)
        OR
        (credit_money_scaled > 0 AND debit_money_scaled = 0)
    )
);

-- Immutability & Balanced-Posting Triggers for General Ledger
CREATE TRIGGER trg_journal_entries_locked_fy_insert
BEFORE INSERT ON journal_entries
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM financial_years
    WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
)
BEGIN
    SELECT RAISE(ABORT, 'FY_LOCKED: Cannot create journal entry in a locked financial year.');
END;

CREATE TRIGGER trg_journal_entries_date_in_fy_insert
BEFORE INSERT ON journal_entries
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM financial_years
    WHERE financial_year_id = NEW.financial_year_id
      AND (NEW.entry_date < start_date OR NEW.entry_date > end_date)
)
BEGIN
    SELECT RAISE(ABORT, 'FY_DATE_RANGE: Journal entry_date must fall within the inclusive financial year start_date and end_date.');
END;

CREATE TRIGGER trg_journal_entries_post_balance_check
BEFORE UPDATE OF status ON journal_entries
FOR EACH ROW
WHEN OLD.status = 'Draft' AND NEW.status = 'Posted'
BEGIN
    -- Block posting into locked FY
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years
        WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot post journal entry in a locked financial year.') END;

    -- Require at least 2 lines and exact Dr == Cr balance
    SELECT CASE WHEN (
        SELECT COUNT(*) FROM journal_lines WHERE journal_entry_id = NEW.journal_entry_id
    ) < 2 THEN RAISE(ABORT, 'JRN_MIN_LINES: Posted journal entry must have at least 2 lines.') END;

    SELECT CASE WHEN (
        SELECT COALESCE(SUM(debit_money_scaled), 0) - COALESCE(SUM(credit_money_scaled), 0)
        FROM journal_lines WHERE journal_entry_id = NEW.journal_entry_id
    ) <> 0 THEN RAISE(ABORT, 'JRN_UNBALANCED: Total debits must equal total credits before posting.') END;
END;

CREATE TRIGGER trg_journal_entries_immutable_update
BEFORE UPDATE ON journal_entries
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed')
 AND NOT (OLD.status = 'Posted' AND NEW.status = 'Reversed'
          AND OLD.entry_number = NEW.entry_number
          AND OLD.entry_date = NEW.entry_date
          AND OLD.financial_year_id = NEW.financial_year_id
          AND OLD.posting_key = NEW.posting_key)
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Posted journal entries cannot be edited; create a reversal entry instead.');
END;

CREATE TRIGGER trg_journal_entries_no_delete
BEFORE DELETE ON journal_entries
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed')
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Posted journal entries cannot be deleted.');
END;

CREATE TRIGGER trg_journal_lines_no_mutate_posted_insert
BEFORE INSERT ON journal_lines
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM journal_entries
    WHERE journal_entry_id = NEW.journal_entry_id AND status IN ('Posted', 'Reversed')
)
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot add lines to a posted journal entry.');
END;

CREATE TRIGGER trg_journal_lines_no_mutate_posted_update
BEFORE UPDATE ON journal_lines
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM journal_entries
    WHERE journal_entry_id = OLD.journal_entry_id AND status IN ('Posted', 'Reversed')
)
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot update lines of a posted journal entry.');
END;

CREATE TRIGGER trg_journal_lines_no_mutate_posted_delete
BEFORE DELETE ON journal_lines
FOR EACH ROW
WHEN EXISTS (
    SELECT 1 FROM journal_entries
    WHERE journal_entry_id = OLD.journal_entry_id AND status IN ('Posted', 'Reversed')
)
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot delete lines of a posted journal entry.');
END;

-- ----------------------------------------------------------------------------
-- G. APPROVED v1 OPERATIONAL EXTENSION TABLES (4 Tables)
-- ----------------------------------------------------------------------------

-- Approved v1: Contra transfers between two Cash/Bank accounts
CREATE TABLE bank_transfers (
    transfer_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id       INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    transfer_number         TEXT    NOT NULL,
    transfer_date           TEXT    NOT NULL,
    from_account_id         INTEGER NOT NULL REFERENCES accounts(account_id),
    to_account_id           INTEGER NOT NULL REFERENCES accounts(account_id),
    amount_money_scaled     INTEGER NOT NULL CHECK (amount_money_scaled > 0),
    reference_number        TEXT    NULL,
    status                  TEXT    NOT NULL DEFAULT 'Draft'
                            CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at               TEXT    NULL,
    notes                   TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL,
    updated_at              TEXT    NOT NULL,
    CHECK (from_account_id <> to_account_id),
    UNIQUE (financial_year_id, transfer_number)
);

-- Approved v1: Stock Adjustment Document Header & Detail Lines
CREATE TABLE stock_adjustments (
    adjustment_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id       INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    adjustment_number       TEXT    NOT NULL,
    adjustment_date         TEXT    NOT NULL,
    reason                  TEXT    NOT NULL,
    status                  TEXT    NOT NULL DEFAULT 'Draft'
                            CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at               TEXT    NULL,
    operator_id             TEXT    NULL,
    notes                   TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL,
    updated_at              TEXT    NOT NULL,
    UNIQUE (financial_year_id, adjustment_number)
);

CREATE TABLE stock_adjustment_lines (
    adjustment_line_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    adjustment_id           INTEGER NOT NULL REFERENCES stock_adjustments(adjustment_id) ON DELETE CASCADE,
    line_no                 INTEGER NOT NULL CHECK (line_no >= 1),
    item_id                 INTEGER NOT NULL REFERENCES items(item_id),
    quantity_delta_scaled   INTEGER NOT NULL CHECK (quantity_delta_scaled <> 0),
    costing_method          TEXT    NOT NULL DEFAULT 'FIFO' CHECK (costing_method IN ('FIFO', 'ExplicitUnitCost')),
    unit_cost_money_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (unit_cost_money_scaled >= 0),
    target_stock_lot_id     INTEGER NULL REFERENCES stock_lots(stock_lot_id),
    notes                   TEXT    NOT NULL DEFAULT '',
    UNIQUE (adjustment_id, line_no)
);

-- Approved when cheque workflow is enabled in v1 client scope:
CREATE TABLE payment_events (
    payment_event_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    payment_id              INTEGER NOT NULL REFERENCES payments(payment_id),
    event_type              TEXT    NOT NULL CHECK (event_type IN ('Issued', 'Deposited', 'Cleared', 'Bounced', 'Cancelled')),
    event_date              TEXT    NOT NULL,
    reference_number        TEXT    NULL,
    remarks                 TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL
);

-- ----------------------------------------------------------------------------
-- H. HIGH-IMPACT INDEXES
-- ----------------------------------------------------------------------------

CREATE INDEX idx_vouchers_fy_type_date       ON vouchers(financial_year_id, voucher_type, voucher_date);
CREATE INDEX idx_vouchers_party_status       ON vouchers(party_id, cached_payment_status, status);
CREATE INDEX idx_voucher_lines_voucher       ON voucher_lines(voucher_id);
CREATE INDEX idx_voucher_lines_item          ON voucher_lines(item_id);
CREATE INDEX idx_payments_party_date         ON payments(party_id, payment_date);
CREATE INDEX idx_allocations_voucher         ON payment_allocations(voucher_id) WHERE is_reversed = 0;
CREATE INDEX idx_allocations_payment         ON payment_allocations(payment_id) WHERE is_reversed = 0;
CREATE INDEX idx_stock_movements_item_dt     ON stock_movements(item_id, movement_date, movement_id);
CREATE INDEX idx_stock_lots_fifo             ON stock_lots(item_id, received_at, stock_lot_id) WHERE remaining_quantity_scaled > 0;
CREATE INDEX idx_stock_lot_alloc_movement    ON stock_lot_allocations(movement_id);
CREATE INDEX idx_stock_lot_alloc_lot         ON stock_lot_allocations(stock_lot_id);
CREATE INDEX idx_journal_entries_date        ON journal_entries(entry_date, financial_year_id);
CREATE INDEX idx_journal_lines_account       ON journal_lines(account_id, journal_entry_id);
CREATE INDEX idx_journal_lines_party         ON journal_lines(party_id) WHERE party_id IS NOT NULL;
CREATE INDEX idx_tax_rates_effective         ON tax_rates(tax_type, effective_from, effective_to);
CREATE INDEX idx_wht_rates_effective         ON withholding_tax_rates(tax_kind, section_code, effective_from, effective_to);
CREATE INDEX idx_audit_logs_entity           ON audit_logs(entity_type, entity_id, occurred_at);
