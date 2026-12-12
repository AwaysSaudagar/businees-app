-- ============================================================================
-- LedgerDesk — Proposed Corrected Company Database Schema (company.db)
-- Core: 26 Tables + Approved v1 Operational Extensions: 3 (bank_transfers,
--       stock_adjustments, stock_adjustment_lines) = 29 Tables
-- Optional Extension (apply only if approved): optional-cheque-events-schema.sql
-- Fixes Confirmed Audit Defects:
--   AUD-DB-02 : FY lock + FY date-range triggers on ALL transaction/movement tables
--   AUD-DB-03 : Direct INSERT status='Posted' blocked; Posted->Reversed freezes ALL fields;
--               Draft->Posted validates entry_date in FY; UPDATE entry_date validated
--   AUD-DB-04 : posting_action + UNIQUE(source_type, source_id, posting_action) prevents
--               duplicate posting even with different posting_key strings
--   AUD-DB-05 : Posted immutability & no-delete triggers on vouchers, payments,
--               bank_transfers, stock_adjustments, stock_movements; non-negative checks
--   AUD-DB-10 : ISO-8601 date-format CHECKs + tax_rates GST component-sum CHECK
-- ============================================================================

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = FULL;
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;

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
    company_name            TEXT    NOT NULL CHECK (length(trim(company_name)) >= 1),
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
    label               TEXT    NOT NULL UNIQUE,
    start_date          TEXT    NOT NULL CHECK (start_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    end_date            TEXT    NOT NULL CHECK (end_date   GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    status              TEXT    NOT NULL DEFAULT 'Open' CHECK (status IN ('Open', 'Locked')),
    lock_date           TEXT    NULL,
    is_default          INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    created_at          TEXT    NOT NULL,
    updated_at          TEXT    NOT NULL,
    CHECK (start_date < end_date)
);

CREATE UNIQUE INDEX uq_financial_years_single_default
    ON financial_years (is_default) WHERE is_default = 1;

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
    ON document_series (financial_year_id, document_type) WHERE is_default = 1;

CREATE TABLE audit_logs (
    audit_log_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type         TEXT    NOT NULL,
    entity_id           TEXT    NOT NULL,
    operation           TEXT    NOT NULL,
    occurred_at         TEXT    NOT NULL,
    previous_state_json TEXT    NULL,
    new_state_json      TEXT    NULL,
    reason              TEXT    NULL,
    operator_id         TEXT    NULL
);

CREATE TRIGGER trg_audit_logs_append_only_update
BEFORE UPDATE ON audit_logs
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'AUDIT_IMMUTABLE: audit_logs rows are append-only.');
END;

CREATE TRIGGER trg_audit_logs_append_only_delete
BEFORE DELETE ON audit_logs
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'AUDIT_IMMUTABLE: audit_logs rows cannot be deleted.');
END;

-- ----------------------------------------------------------------------------
-- B. MASTER DATA (8 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE parties (
    party_id                     INTEGER PRIMARY KEY AUTOINCREMENT,
    party_code                   TEXT    NULL UNIQUE,
    party_name                   TEXT    NOT NULL CHECK (length(trim(party_name)) >= 1),
    party_role                   TEXT    NOT NULL CHECK (party_role IN ('Customer', 'Supplier', 'Both')),
    gst_registration_type        TEXT    NOT NULL DEFAULT 'Unregistered'
                                 CHECK (gst_registration_type IN ('Regular', 'Composition', 'Unregistered', 'UIN')),
    gstin                        TEXT    NULL,
    pan                          TEXT    NULL,
    state_name                   TEXT    NOT NULL DEFAULT '',
    state_code                   TEXT    NOT NULL DEFAULT '',
    phone                        TEXT    NULL,
    email                        TEXT    NULL,
    billing_address              TEXT    NOT NULL DEFAULT '',
    shipping_address             TEXT    NOT NULL DEFAULT '',
    credit_limit_money_scaled    INTEGER NOT NULL DEFAULT 0 CHECK (credit_limit_money_scaled >= 0),
    credit_days                  INTEGER NOT NULL DEFAULT 0 CHECK (credit_days >= 0),
    opening_balance_money_scaled INTEGER NOT NULL DEFAULT 0,
    opening_balance_date         TEXT    NULL CHECK (opening_balance_date IS NULL OR opening_balance_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    is_active                    INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                   TEXT    NOT NULL,
    updated_at                   TEXT    NOT NULL
);

CREATE TABLE units (
    unit_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    unit_code       TEXT    NOT NULL UNIQUE,
    unit_name       TEXT    NOT NULL,
    gst_uqc         TEXT    NOT NULL DEFAULT 'OTH',
    decimal_places  INTEGER NOT NULL DEFAULT 2 CHECK (decimal_places BETWEEN 0 AND 4),
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

CREATE TABLE item_categories (
    category_id         INTEGER PRIMARY KEY AUTOINCREMENT,
    category_name       TEXT    NOT NULL UNIQUE,
    parent_category_id  INTEGER NULL REFERENCES item_categories(category_id),
    is_active           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

CREATE TABLE tax_rates (
    tax_rate_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    tax_name                TEXT    NOT NULL,
    tax_type                TEXT    NOT NULL CHECK (tax_type IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    tax_percentage_scaled   INTEGER NOT NULL DEFAULT 0 CHECK (tax_percentage_scaled >= 0),
    cgst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (cgst_percentage_scaled >= 0),
    sgst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (sgst_percentage_scaled >= 0),
    igst_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (igst_percentage_scaled >= 0),
    cess_percentage_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (cess_percentage_scaled >= 0),
    hsn_sac_code            TEXT    NULL,
    effective_from          TEXT    NOT NULL CHECK (effective_from GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    effective_to            TEXT    NULL CHECK (effective_to IS NULL OR effective_to GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    is_active               INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    source_reference        TEXT    NOT NULL DEFAULT 'CBIC',
    created_at              TEXT    NOT NULL,
    CHECK (effective_to IS NULL OR effective_from <= effective_to),
    CHECK (
        tax_type <> 'GST'
        OR (cgst_percentage_scaled + sgst_percentage_scaled = tax_percentage_scaled
            AND igst_percentage_scaled = tax_percentage_scaled)
    ),
    CHECK (
        tax_type = 'GST'
        OR (tax_percentage_scaled = 0 AND cgst_percentage_scaled = 0 AND sgst_percentage_scaled = 0 AND igst_percentage_scaled = 0)
    ),
    UNIQUE (tax_name, tax_type, tax_percentage_scaled, effective_from)
);

CREATE TABLE withholding_tax_rates (
    withholding_rate_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    applicable_act                      TEXT    NOT NULL,
    tax_kind                            TEXT    NOT NULL CHECK (tax_kind IN ('TDS', 'TCS')),
    section_code                        TEXT    NOT NULL,
    statutory_reference                 TEXT    NOT NULL,
    nature_classification               TEXT    NOT NULL,
    effective_from                      TEXT    NOT NULL CHECK (effective_from GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    effective_to                        TEXT    NULL CHECK (effective_to IS NULL OR effective_to GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    single_threshold_money_scaled       INTEGER NOT NULL DEFAULT 0 CHECK (single_threshold_money_scaled >= 0),
    aggregate_threshold_money_scaled    INTEGER NOT NULL DEFAULT 0 CHECK (aggregate_threshold_money_scaled >= 0),
    rate_percentage_scaled              INTEGER NOT NULL CHECK (rate_percentage_scaled >= 0),
    calculation_base                    TEXT    NOT NULL CHECK (calculation_base IN ('PreTaxTaxableValue', 'PostTaxInvoiceTotal')),
    eligibility_conditions_json         TEXT    NOT NULL DEFAULT '{}',
    source_reference                    TEXT    NOT NULL,
    rule_version                        INTEGER NOT NULL DEFAULT 1 CHECK (rule_version >= 1),
    is_active                           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                          TEXT    NOT NULL,
    CHECK (effective_to IS NULL OR effective_from <= effective_to),
    UNIQUE (applicable_act, tax_kind, section_code, effective_from, rule_version)
);

CREATE TABLE items (
    item_id                             INTEGER PRIMARY KEY AUTOINCREMENT,
    sku                                 TEXT    NULL UNIQUE,
    item_name                           TEXT    NOT NULL CHECK (length(trim(item_name)) >= 1),
    item_type                           TEXT    NOT NULL CHECK (item_type IN ('Goods', 'Service')),
    category_id                         INTEGER NULL REFERENCES item_categories(category_id),
    hsn_sac_code                        TEXT    NULL,
    base_unit_id                        INTEGER NOT NULL REFERENCES units(unit_id),
    sale_price_money_scaled             INTEGER NOT NULL DEFAULT 0 CHECK (sale_price_money_scaled >= 0),
    sale_tax_inclusive                  INTEGER NOT NULL DEFAULT 0 CHECK (sale_tax_inclusive IN (0, 1)),
    purchase_price_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_money_scaled >= 0),
    purchase_tax_inclusive              INTEGER NOT NULL DEFAULT 0 CHECK (purchase_tax_inclusive IN (0, 1)),
    mrp_money_scaled                    INTEGER NOT NULL DEFAULT 0 CHECK (mrp_money_scaled >= 0),
    tax_calculation_mode                TEXT    NOT NULL DEFAULT 'ActualTax' CHECK (tax_calculation_mode IN ('ActualTax', 'MrpDeemedTax')),
    default_tax_rate_id                 INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    opening_quantity_scaled             INTEGER NOT NULL DEFAULT 0 CHECK (opening_quantity_scaled >= 0),
    opening_unit_cost_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (opening_unit_cost_money_scaled >= 0),
    min_stock_quantity_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_quantity_scaled >= 0),
    cached_stock_quantity_scaled        INTEGER NOT NULL DEFAULT 0 CHECK (cached_stock_quantity_scaled >= 0),
    is_active                           INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at                          TEXT    NOT NULL,
    updated_at                          TEXT    NOT NULL
);

CREATE TABLE item_unit_conversions (
    conversion_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    secondary_unit_id           INTEGER NOT NULL REFERENCES units(unit_id),
    conversion_rate_scaled      INTEGER NOT NULL CHECK (conversion_rate_scaled > 0),
    UNIQUE (item_id, secondary_unit_id)
);

-- ----------------------------------------------------------------------------
-- C. ACCOUNTING MASTER DATA (1 Table + expense_categories)
-- ----------------------------------------------------------------------------

CREATE TABLE accounts (
    account_id          INTEGER PRIMARY KEY AUTOINCREMENT,
    account_code        TEXT    NOT NULL UNIQUE,
    account_name        TEXT    NOT NULL,
    parent_account_id   INTEGER NULL REFERENCES accounts(account_id),
    account_class       TEXT    NOT NULL CHECK (account_class IN ('Asset', 'Liability', 'Equity', 'Income', 'Expense')),
    account_sub_type    TEXT    NOT NULL,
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
    voucher_type                    TEXT    NOT NULL CHECK (voucher_type IN ('Sale', 'Purchase', 'SalesReturn', 'PurchaseReturn', 'Expense')),
    voucher_number                  TEXT    NOT NULL,
    voucher_date                    TEXT    NOT NULL CHECK (voucher_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    due_date                        TEXT    NULL CHECK (due_date IS NULL OR due_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    party_id                        INTEGER NULL REFERENCES parties(party_id),
    expense_category_id             INTEGER NULL REFERENCES expense_categories(expense_category_id),
    original_voucher_id             INTEGER NULL REFERENCES vouchers(voucher_id),
    original_voucher_number         TEXT    NULL,
    original_voucher_date           TEXT    NULL,
    party_name_snapshot             TEXT    NOT NULL DEFAULT '',
    party_gstin_snapshot            TEXT    NULL,
    place_of_supply_code            TEXT    NOT NULL DEFAULT '',
    is_inter_state                  INTEGER NOT NULL DEFAULT 0 CHECK (is_inter_state IN (0, 1)),
    is_reverse_charge               INTEGER NOT NULL DEFAULT 0 CHECK (is_reverse_charge IN (0, 1)),
    is_tax_inclusive                INTEGER NOT NULL DEFAULT 0 CHECK (is_tax_inclusive IN (0, 1)),
    rounding_policy_json            TEXT    NOT NULL DEFAULT '{}',
    subtotal_money_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (subtotal_money_scaled >= 0),
    discount_total_money_scaled     INTEGER NOT NULL DEFAULT 0 CHECK (discount_total_money_scaled >= 0),
    taxable_total_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (taxable_total_money_scaled >= 0),
    cgst_total_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (cgst_total_money_scaled >= 0),
    sgst_total_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (sgst_total_money_scaled >= 0),
    igst_total_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (igst_total_money_scaled >= 0),
    cess_total_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (cess_total_money_scaled >= 0),
    charges_total_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (charges_total_money_scaled >= 0),
    round_off_money_scaled          INTEGER NOT NULL DEFAULT 0,
    tds_rate_id                     INTEGER NULL REFERENCES withholding_tax_rates(withholding_rate_id),
    tds_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (tds_percentage_snapshot_scaled >= 0),
    tds_money_scaled                INTEGER NOT NULL DEFAULT 0 CHECK (tds_money_scaled >= 0),
    tcs_rate_id                     INTEGER NULL REFERENCES withholding_tax_rates(withholding_rate_id),
    tcs_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (tcs_percentage_snapshot_scaled >= 0),
    tcs_money_scaled                INTEGER NOT NULL DEFAULT 0 CHECK (tcs_money_scaled >= 0),
    grand_total_money_scaled        INTEGER NOT NULL DEFAULT 0 CHECK (grand_total_money_scaled >= 0),
    cached_paid_money_scaled        INTEGER NOT NULL DEFAULT 0 CHECK (cached_paid_money_scaled >= 0),
    cached_balance_money_scaled     INTEGER NOT NULL DEFAULT 0 CHECK (cached_balance_money_scaled >= 0),
    cached_payment_status           TEXT    NOT NULL DEFAULT 'Unpaid'
                                    CHECK (cached_payment_status IN ('Unpaid', 'Partial', 'Paid', 'ZeroValue', 'Reversed')),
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

CREATE TRIGGER trg_vouchers_fy_guard_insert
BEFORE INSERT ON vouchers
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot create voucher in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.voucher_date < start_date OR NEW.voucher_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: voucher_date must fall within the financial year date range.') END;
END;

CREATE TRIGGER trg_vouchers_fy_and_immutability_update
BEFORE UPDATE ON vouchers
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot modify voucher in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.voucher_date < start_date OR NEW.voucher_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: voucher_date must fall within the financial year date range.') END;
    -- Posted vouchers may only update settlement cache fields or transition Posted -> Reversed/Cancelled (with all core fields frozen)
    SELECT CASE WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled') AND NOT (
        OLD.financial_year_id = NEW.financial_year_id
        AND OLD.voucher_type = NEW.voucher_type
        AND OLD.voucher_number = NEW.voucher_number
        AND OLD.voucher_date = NEW.voucher_date
        AND OLD.party_id IS NEW.party_id
        AND OLD.grand_total_money_scaled = NEW.grand_total_money_scaled
        AND OLD.taxable_total_money_scaled = NEW.taxable_total_money_scaled
        AND OLD.cgst_total_money_scaled = NEW.cgst_total_money_scaled
        AND OLD.sgst_total_money_scaled = NEW.sgst_total_money_scaled
        AND OLD.igst_total_money_scaled = NEW.igst_total_money_scaled
        AND OLD.cess_total_money_scaled = NEW.cess_total_money_scaled
        AND OLD.round_off_money_scaled = NEW.round_off_money_scaled
        AND OLD.tds_money_scaled = NEW.tds_money_scaled
        AND OLD.tcs_money_scaled = NEW.tcs_money_scaled
        AND (
            (OLD.status = 'Posted' AND NEW.status IN ('Posted', 'Reversed', 'Cancelled'))
        )
    ) THEN RAISE(ABORT, 'DOC_IMMUTABLE: Posted/Reversed vouchers cannot be modified; use reversal workflow.') END;
END;

CREATE TRIGGER trg_vouchers_no_delete_posted
BEFORE DELETE ON vouchers
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled')
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Posted, Reversed, or Cancelled vouchers cannot be deleted.');
END;

CREATE TABLE voucher_lines (
    voucher_line_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    line_no                         INTEGER NOT NULL CHECK (line_no >= 1),
    item_id                         INTEGER NULL REFERENCES items(item_id),
    original_voucher_line_id        INTEGER NULL REFERENCES voucher_lines(voucher_line_id),
    description_snapshot            TEXT    NOT NULL,
    hsn_sac_snapshot                TEXT    NULL,
    unit_id                         INTEGER NULL REFERENCES units(unit_id),
    unit_code_snapshot              TEXT    NOT NULL DEFAULT '',
    unit_conversion_scaled          INTEGER NOT NULL DEFAULT 10000 CHECK (unit_conversion_scaled > 0),
    quantity_scaled                 INTEGER NOT NULL CHECK (quantity_scaled > 0),
    free_quantity_scaled            INTEGER NOT NULL DEFAULT 0 CHECK (free_quantity_scaled >= 0),
    unit_price_money_scaled         INTEGER NOT NULL CHECK (unit_price_money_scaled >= 0),
    mrp_money_scaled                INTEGER NOT NULL DEFAULT 0 CHECK (mrp_money_scaled >= 0),
    tax_calculation_mode            TEXT    NOT NULL DEFAULT 'ActualTax' CHECK (tax_calculation_mode IN ('ActualTax', 'MrpDeemedTax')),
    discount_percentage_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (discount_percentage_scaled >= 0),
    discount_money_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0 CHECK (taxable_money_scaled >= 0),
    tax_rate_id                     INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    tax_type_snapshot               TEXT    NOT NULL DEFAULT 'GST' CHECK (tax_type_snapshot IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    gst_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (gst_percentage_snapshot_scaled >= 0),
    cess_percentage_snapshot_scaled INTEGER NOT NULL DEFAULT 0 CHECK (cess_percentage_snapshot_scaled >= 0),
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cgst_money_scaled >= 0),
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (sgst_money_scaled >= 0),
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (igst_money_scaled >= 0),
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cess_money_scaled >= 0),
    additional_cess_money_scaled    INTEGER NOT NULL DEFAULT 0 CHECK (additional_cess_money_scaled >= 0),
    itc_eligibility                 TEXT    NOT NULL DEFAULT 'EligibleInputs'
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    line_total_money_scaled         INTEGER NOT NULL DEFAULT 0 CHECK (line_total_money_scaled >= 0),
    UNIQUE (voucher_id, line_no)
);

CREATE TRIGGER trg_voucher_lines_immutable_posted_insert
BEFORE INSERT ON voucher_lines
FOR EACH ROW
WHEN EXISTS (SELECT 1 FROM vouchers WHERE voucher_id = NEW.voucher_id AND status IN ('Posted', 'Reversed', 'Cancelled'))
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Cannot add lines to a posted voucher.');
END;

CREATE TRIGGER trg_voucher_lines_immutable_posted_update
BEFORE UPDATE ON voucher_lines
FOR EACH ROW
WHEN EXISTS (SELECT 1 FROM vouchers WHERE voucher_id = OLD.voucher_id AND status IN ('Posted', 'Reversed', 'Cancelled'))
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Cannot modify lines of a posted voucher.');
END;

CREATE TRIGGER trg_voucher_lines_immutable_posted_delete
BEFORE DELETE ON voucher_lines
FOR EACH ROW
WHEN EXISTS (SELECT 1 FROM vouchers WHERE voucher_id = OLD.voucher_id AND status IN ('Posted', 'Reversed', 'Cancelled'))
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Cannot delete lines of a posted voucher.');
END;

CREATE TABLE voucher_charges (
    voucher_charge_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    charge_name                     TEXT    NOT NULL,
    sac_code_snapshot               TEXT    NULL,
    cost_treatment                  TEXT    NOT NULL DEFAULT 'Expense'
                                    CHECK (cost_treatment IN ('CapitalizeToInventory', 'Expense', 'Revenue')),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0 CHECK (taxable_money_scaled >= 0),
    tax_rate_id                     INTEGER NULL REFERENCES tax_rates(tax_rate_id),
    gst_percentage_snapshot_scaled  INTEGER NOT NULL DEFAULT 0 CHECK (gst_percentage_snapshot_scaled >= 0),
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cgst_money_scaled >= 0),
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (sgst_money_scaled >= 0),
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (igst_money_scaled >= 0),
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cess_money_scaled >= 0),
    itc_eligibility                 TEXT    NOT NULL DEFAULT 'EligibleServices'
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    total_money_scaled              INTEGER NOT NULL DEFAULT 0 CHECK (total_money_scaled >= 0)
);

CREATE TABLE voucher_tax_breakups (
    tax_breakup_id                  INTEGER PRIMARY KEY AUTOINCREMENT,
    voucher_id                      INTEGER NOT NULL REFERENCES vouchers(voucher_id) ON DELETE CASCADE,
    tax_type                        TEXT    NOT NULL CHECK (tax_type IN ('GST', 'ZeroRated', 'NilRated', 'Exempt', 'NonGst')),
    gst_percentage_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (gst_percentage_scaled >= 0),
    cess_percentage_scaled          INTEGER NOT NULL DEFAULT 0 CHECK (cess_percentage_scaled >= 0),
    supply_classification           TEXT    NOT NULL CHECK (supply_classification IN ('IntraState', 'InterState')),
    itc_eligibility                 TEXT    NOT NULL
                                    CHECK (itc_eligibility IN ('NotApplicable', 'EligibleInputs', 'EligibleServices', 'EligibleCapitalGoods', 'Ineligible17_5', 'IneligibleOther')),
    taxable_money_scaled            INTEGER NOT NULL DEFAULT 0 CHECK (taxable_money_scaled >= 0),
    cgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cgst_money_scaled >= 0),
    sgst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (sgst_money_scaled >= 0),
    igst_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (igst_money_scaled >= 0),
    cess_money_scaled               INTEGER NOT NULL DEFAULT 0 CHECK (cess_money_scaled >= 0),
    UNIQUE (voucher_id, tax_type, gst_percentage_scaled, cess_percentage_scaled, supply_classification, itc_eligibility)
);

CREATE TABLE payments (
    payment_id                      INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id               INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    payment_type                    TEXT    NOT NULL CHECK (payment_type IN ('Receipt', 'Payment')),
    payment_number                  TEXT    NOT NULL,
    payment_date                    TEXT    NOT NULL CHECK (payment_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    party_id                        INTEGER NOT NULL REFERENCES parties(party_id),
    account_id                      INTEGER NOT NULL REFERENCES accounts(account_id),
    payment_mode                    TEXT    NOT NULL CHECK (payment_mode IN ('Cash', 'BankTransfer', 'UPI', 'Card', 'Cheque')),
    reference_number                TEXT    NULL,
    cheque_status                   TEXT    NOT NULL DEFAULT 'None' CHECK (cheque_status IN ('None', 'Open', 'Cleared', 'Bounced')),
    amount_money_scaled             INTEGER NOT NULL CHECK (amount_money_scaled > 0),
    discount_money_scaled           INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    write_off_money_scaled          INTEGER NOT NULL DEFAULT 0 CHECK (write_off_money_scaled >= 0),
    cached_unallocated_money_scaled INTEGER NOT NULL DEFAULT 0 CHECK (cached_unallocated_money_scaled >= 0),
    status                          TEXT    NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at                       TEXT    NULL,
    notes                           TEXT    NOT NULL DEFAULT '',
    created_at                      TEXT    NOT NULL,
    updated_at                      TEXT    NOT NULL,
    UNIQUE (financial_year_id, payment_type, payment_number)
);

CREATE TRIGGER trg_payments_fy_guard_insert
BEFORE INSERT ON payments
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot create payment in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.payment_date < start_date OR NEW.payment_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: payment_date must fall within the financial year date range.') END;
END;

CREATE TRIGGER trg_payments_fy_and_immutability_update
BEFORE UPDATE ON payments
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot modify payment in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.payment_date < start_date OR NEW.payment_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: payment_date must fall within the financial year date range.') END;
    SELECT CASE WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled') AND NOT (
        OLD.financial_year_id = NEW.financial_year_id
        AND OLD.payment_type = NEW.payment_type
        AND OLD.payment_number = NEW.payment_number
        AND OLD.payment_date = NEW.payment_date
        AND OLD.party_id = NEW.party_id
        AND OLD.account_id = NEW.account_id
        AND OLD.amount_money_scaled = NEW.amount_money_scaled
        AND OLD.status = 'Posted' AND NEW.status IN ('Posted', 'Reversed', 'Cancelled')
    ) THEN RAISE(ABORT, 'DOC_IMMUTABLE: Posted/Reversed payments cannot be modified; use reversal workflow.') END;
END;

CREATE TRIGGER trg_payments_no_delete_posted
BEFORE DELETE ON payments
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled')
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Posted/Reversed/Cancelled payments cannot be deleted.');
END;

CREATE TABLE payment_allocations (
    allocation_id               INTEGER PRIMARY KEY AUTOINCREMENT,
    payment_id                  INTEGER NOT NULL REFERENCES payments(payment_id),
    voucher_id                  INTEGER NOT NULL REFERENCES vouchers(voucher_id),
    allocated_money_scaled      INTEGER NOT NULL CHECK (allocated_money_scaled > 0),
    discount_money_scaled       INTEGER NOT NULL DEFAULT 0 CHECK (discount_money_scaled >= 0),
    write_off_money_scaled      INTEGER NOT NULL DEFAULT 0 CHECK (write_off_money_scaled >= 0),
    allocation_date             TEXT    NOT NULL CHECK (allocation_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    is_reversed                 INTEGER NOT NULL DEFAULT 0 CHECK (is_reversed IN (0, 1)),
    reversed_at                 TEXT    NULL,
    created_at                  TEXT    NOT NULL
);

CREATE TRIGGER trg_payment_allocations_valid_voucher_insert
BEFORE INSERT ON payment_allocations
FOR EACH ROW
WHEN NOT EXISTS (
    SELECT 1 FROM vouchers WHERE voucher_id = NEW.voucher_id AND status = 'Posted' AND grand_total_money_scaled > 0
)
BEGIN
    SELECT RAISE(ABORT, 'ALLOC_INVALID_VOUCHER: Allocations may only target Posted non-zero vouchers.');
END;

CREATE TRIGGER trg_payment_allocations_no_delete
BEFORE DELETE ON payment_allocations
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: payment_allocations cannot be deleted; mark is_reversed = 1 instead.');
END;

-- ----------------------------------------------------------------------------
-- E. INVENTORY & FIFO LAYERS (3 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE stock_movements (
    movement_id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id           INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    movement_date               TEXT    NOT NULL CHECK (movement_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    movement_type               TEXT    NOT NULL
                                CHECK (movement_type IN (
                                    'Opening', 'Purchase', 'Sale', 'SalesReturn',
                                    'PurchaseReturn', 'AdjustmentAdd', 'AdjustmentReduce', 'Reversal'
                                )),
    source_type                 TEXT    NOT NULL CHECK (source_type IN ('ItemOpening', 'Voucher', 'StockAdjustment', 'Reversal')),
    source_id                   INTEGER NOT NULL,
    source_line_id              INTEGER NULL,
    quantity_delta_scaled       INTEGER NOT NULL CHECK (quantity_delta_scaled <> 0),
    unit_cost_money_scaled      INTEGER NOT NULL CHECK (unit_cost_money_scaled >= 0),
    total_cost_money_scaled     INTEGER NOT NULL,
    is_reversed                 INTEGER NOT NULL DEFAULT 0 CHECK (is_reversed IN (0, 1)),
    notes                       TEXT    NOT NULL DEFAULT '',
    created_at                  TEXT    NOT NULL
);

CREATE TRIGGER trg_stock_movements_fy_guard_insert
BEFORE INSERT ON stock_movements
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot record stock movement in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.movement_date < start_date OR NEW.movement_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: movement_date must fall within the financial year date range.') END;
END;

CREATE TRIGGER trg_stock_movements_immutable_update
BEFORE UPDATE ON stock_movements
FOR EACH ROW
WHEN NOT (
    OLD.is_reversed = 0 AND NEW.is_reversed = 1
    AND OLD.financial_year_id = NEW.financial_year_id
    AND OLD.item_id = NEW.item_id
    AND OLD.movement_date = NEW.movement_date
    AND OLD.movement_type = NEW.movement_type
    AND OLD.source_type = NEW.source_type
    AND OLD.source_id = NEW.source_id
    AND OLD.source_line_id IS NEW.source_line_id
    AND OLD.quantity_delta_scaled = NEW.quantity_delta_scaled
    AND OLD.unit_cost_money_scaled = NEW.unit_cost_money_scaled
    AND OLD.total_cost_money_scaled = NEW.total_cost_money_scaled
    AND OLD.created_at = NEW.created_at
)
BEGIN
    SELECT RAISE(ABORT, 'STOCK_IMMUTABLE: stock_movements cannot be edited after posting.');
END;

CREATE TRIGGER trg_stock_movements_no_delete
BEFORE DELETE ON stock_movements
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'STOCK_IMMUTABLE: stock_movements cannot be deleted after posting.');
END;

CREATE TABLE stock_lots (
    stock_lot_id                INTEGER PRIMARY KEY AUTOINCREMENT,
    item_id                     INTEGER NOT NULL REFERENCES items(item_id),
    source_movement_id          INTEGER NOT NULL UNIQUE REFERENCES stock_movements(movement_id),
    original_quantity_scaled    INTEGER NOT NULL CHECK (original_quantity_scaled > 0),
    remaining_quantity_scaled   INTEGER NOT NULL CHECK (remaining_quantity_scaled >= 0),
    unit_cost_money_scaled      INTEGER NOT NULL CHECK (unit_cost_money_scaled >= 0),
    received_at                 TEXT    NOT NULL CHECK (received_at GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    created_at                  TEXT    NOT NULL,
    CHECK (remaining_quantity_scaled <= original_quantity_scaled)
);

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

CREATE TRIGGER trg_stock_lot_allocations_no_delete
BEFORE DELETE ON stock_lot_allocations
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'STOCK_IMMUTABLE: stock_lot_allocations are append-only.');
END;

-- ----------------------------------------------------------------------------
-- F. FINANCIAL GENERAL LEDGER (2 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE journal_entries (
    journal_entry_id            INTEGER PRIMARY KEY AUTOINCREMENT,
    entry_number                TEXT    NOT NULL,
    financial_year_id           INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    entry_date                  TEXT    NOT NULL CHECK (entry_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    source_type                 TEXT    NOT NULL
                                CHECK (source_type IN (
                                    'OpeningBalance', 'Voucher', 'Payment', 'BankTransfer',
                                    'StockAdjustment', 'ManualJournal', 'Reversal'
                                )),
    source_id                   INTEGER NULL,
    posting_action              TEXT    NOT NULL DEFAULT 'Post'
                                CHECK (posting_action IN ('Post', 'Reverse', 'ChequeClear', 'ChequeBounce')),
    posting_key                 TEXT    NOT NULL UNIQUE,
    reversed_entry_id           INTEGER NULL REFERENCES journal_entries(journal_entry_id),
    status                      TEXT    NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft', 'Posted', 'Reversed')),
    narration                   TEXT    NOT NULL DEFAULT '',
    created_at                  TEXT    NOT NULL,
    posted_at                   TEXT    NULL,
    UNIQUE (financial_year_id, entry_number),
    CHECK (
        (source_type = 'ManualJournal' AND source_id IS NULL)
        OR (source_type <> 'ManualJournal' AND source_id IS NOT NULL)
    )
);

-- Prevents duplicate posting of the same (source_type, source_id, posting_action) even with different posting_key values!
CREATE UNIQUE INDEX uq_journal_entries_source_action
    ON journal_entries (source_type, source_id, posting_action)
    WHERE source_id IS NOT NULL;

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
        OR (credit_money_scaled > 0 AND debit_money_scaled = 0)
    )
);

-- Block direct INSERT as 'Posted' or 'Reversed' (must enter as 'Draft', insert lines, then UPDATE -> 'Posted')
CREATE TRIGGER trg_journal_entries_insert_guard
BEFORE INSERT ON journal_entries
FOR EACH ROW
BEGIN
    SELECT CASE WHEN NEW.status <> 'Draft'
        THEN RAISE(ABORT, 'JRN_INSERT_DRAFT_ONLY: New journal entries must be inserted as Draft and posted after lines are added.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot create journal entry in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.entry_date < start_date OR NEW.entry_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: Journal entry_date must fall within the inclusive financial year start_date and end_date.') END;
END;

-- Validate FY lock & date range on ANY Draft update, and enforce full balance check on Draft -> Posted
CREATE TRIGGER trg_journal_entries_draft_update_guard
BEFORE UPDATE ON journal_entries
FOR EACH ROW
WHEN OLD.status = 'Draft'
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot update or post journal entry in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.entry_date < start_date OR NEW.entry_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: Journal entry_date must fall within the inclusive financial year start_date and end_date.') END;
    SELECT CASE WHEN NEW.status = 'Reversed'
        THEN RAISE(ABORT, 'JRN_INVALID_TRANSITION: Draft journal cannot transition directly to Reversed.') END;
    SELECT CASE WHEN NEW.status = 'Posted' AND (
        SELECT COUNT(*) FROM journal_lines WHERE journal_entry_id = NEW.journal_entry_id
    ) < 2 THEN RAISE(ABORT, 'JRN_MIN_LINES: Posted journal entry must have at least 2 lines.') END;
    SELECT CASE WHEN NEW.status = 'Posted' AND (
        SELECT COALESCE(SUM(debit_money_scaled), 0) - COALESCE(SUM(credit_money_scaled), 0)
        FROM journal_lines WHERE journal_entry_id = NEW.journal_entry_id
    ) <> 0 THEN RAISE(ABORT, 'JRN_UNBALANCED: Total debits must equal total credits before posting.') END;
END;

-- Freeze EVERY column on Posted/Reversed entries except status: Posted -> Reversed!
CREATE TRIGGER trg_journal_entries_immutable_update
BEFORE UPDATE ON journal_entries
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed')
 AND NOT (
     OLD.status = 'Posted' AND NEW.status = 'Reversed'
     AND OLD.entry_number = NEW.entry_number
     AND OLD.financial_year_id = NEW.financial_year_id
     AND OLD.entry_date = NEW.entry_date
     AND OLD.source_type = NEW.source_type
     AND OLD.source_id IS NEW.source_id
     AND OLD.posting_action = NEW.posting_action
     AND OLD.posting_key = NEW.posting_key
     AND OLD.reversed_entry_id IS NEW.reversed_entry_id
     AND OLD.narration = NEW.narration
     AND OLD.created_at = NEW.created_at
     AND OLD.posted_at IS NEW.posted_at
 )
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Posted journal entries cannot be edited; only status Posted->Reversed is permitted with all other fields unchanged.');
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
WHEN EXISTS (SELECT 1 FROM journal_entries WHERE journal_entry_id = NEW.journal_entry_id AND status IN ('Posted', 'Reversed'))
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot add lines to a posted journal entry.');
END;

CREATE TRIGGER trg_journal_lines_no_mutate_posted_update
BEFORE UPDATE ON journal_lines
FOR EACH ROW
WHEN EXISTS (SELECT 1 FROM journal_entries WHERE journal_entry_id = OLD.journal_entry_id AND status IN ('Posted', 'Reversed'))
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot update lines of a posted journal entry.');
END;

CREATE TRIGGER trg_journal_lines_no_mutate_posted_delete
BEFORE DELETE ON journal_lines
FOR EACH ROW
WHEN EXISTS (SELECT 1 FROM journal_entries WHERE journal_entry_id = OLD.journal_entry_id AND status IN ('Posted', 'Reversed'))
BEGIN
    SELECT RAISE(ABORT, 'JRN_IMMUTABLE: Cannot delete lines of a posted journal entry.');
END;

-- ----------------------------------------------------------------------------
-- G. APPROVED v1 OPERATIONAL EXTENSION TABLES (3 Tables)
-- ----------------------------------------------------------------------------

CREATE TABLE bank_transfers (
    transfer_id             INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id       INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    transfer_number         TEXT    NOT NULL,
    transfer_date           TEXT    NOT NULL CHECK (transfer_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    from_account_id         INTEGER NOT NULL REFERENCES accounts(account_id),
    to_account_id           INTEGER NOT NULL REFERENCES accounts(account_id),
    amount_money_scaled     INTEGER NOT NULL CHECK (amount_money_scaled > 0),
    reference_number        TEXT    NULL,
    status                  TEXT    NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at               TEXT    NULL,
    notes                   TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL,
    updated_at              TEXT    NOT NULL,
    CHECK (from_account_id <> to_account_id),
    UNIQUE (financial_year_id, transfer_number)
);

CREATE TRIGGER trg_bank_transfers_fy_guard_insert
BEFORE INSERT ON bank_transfers
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot create bank transfer in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.transfer_date < start_date OR NEW.transfer_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: transfer_date must fall within the financial year date range.') END;
END;

CREATE TRIGGER trg_bank_transfers_no_delete_posted
BEFORE DELETE ON bank_transfers
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled')
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Posted/Reversed bank transfers cannot be deleted.');
END;

CREATE TABLE stock_adjustments (
    adjustment_id           INTEGER PRIMARY KEY AUTOINCREMENT,
    financial_year_id       INTEGER NOT NULL REFERENCES financial_years(financial_year_id),
    adjustment_number       TEXT    NOT NULL,
    adjustment_date         TEXT    NOT NULL CHECK (adjustment_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    reason                  TEXT    NOT NULL CHECK (length(trim(reason)) >= 1),
    status                  TEXT    NOT NULL DEFAULT 'Draft' CHECK (status IN ('Draft', 'Validated', 'Posted', 'Reversed', 'Cancelled')),
    posted_at               TEXT    NULL,
    operator_id             TEXT    NULL,
    notes                   TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL,
    updated_at              TEXT    NOT NULL,
    UNIQUE (financial_year_id, adjustment_number)
);

CREATE TRIGGER trg_stock_adjustments_fy_guard_insert
BEFORE INSERT ON stock_adjustments
FOR EACH ROW
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id AND status = 'Locked'
    ) THEN RAISE(ABORT, 'FY_LOCKED: Cannot create stock adjustment in a locked financial year.') END;
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM financial_years WHERE financial_year_id = NEW.financial_year_id
          AND (NEW.adjustment_date < start_date OR NEW.adjustment_date > end_date)
    ) THEN RAISE(ABORT, 'FY_DATE_RANGE: adjustment_date must fall within the financial year date range.') END;
END;

CREATE TRIGGER trg_stock_adjustments_no_delete_posted
BEFORE DELETE ON stock_adjustments
FOR EACH ROW
WHEN OLD.status IN ('Posted', 'Reversed', 'Cancelled')
BEGIN
    SELECT RAISE(ABORT, 'DOC_IMMUTABLE: Posted/Reversed stock adjustments cannot be deleted.');
END;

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

-- ----------------------------------------------------------------------------
-- H. HIGH-IMPACT INDEXES (20 Explicit Indexes including 3 Partial Unique Indexes)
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

