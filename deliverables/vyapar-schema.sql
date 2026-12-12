-- ============================================================================
-- Vyapar Desktop v38.0.1 — Verified SQLite Company Database Schema (DDL)
-- Source: default-packages_kmp-shared-core_runtime_vyapar-shared-core_js-license_util_ui-feature-access-df7dcc.bundle.js
-- Artifact SHA-256: a616d5a0747e8dfc6dcc063cbbb738d5a1fef6457520010999efad5b4fb9a862
-- REA Extraction Evidence ID: ev_61e58215362720f3c757d75b8d4ff92c1b646585748fb0e3a7ac4d8a30f5a232
-- REA Inventory Evidence ID:  ev_a3addfea639a4290079dd9f23f7caed2f1537baddb05e8edf8a0a178e4ef6730
-- Initial Schema Version:     PRAGMA user_version = 111
-- Validation:                 84/84 tables + 1 view verified in sqlite3(:memory:) with PRAGMA foreign_keys = ON
-- ============================================================================

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = DELETE;

BEGIN TRANSACTION;

-- [01/84] Table: kb_address (source offset ~2820025)
create table kb_address (
    address_id integer primary key autoincrement,
    name_id integer not null,
    address_type integer default 1,
    address varchar(2000) not null default '',
    date_created datetime default CURRENT_TIMESTAMP,
    date_modified datetime default CURRENT_TIMESTAMP,
    address_line_1 varchar default null,
    address_line_2 varchar default null,
    city varchar default null,
    pincode varchar default null,
    state_name varchar default null,
    country varchar default null,
    foreign key(name_id)
        references kb_names(name_id),
    unique(
        name_id,
        address_type,
        address
    )
);

-- [02/84] Table: kb_adjustment_ist_mapping (source offset ~2821340)
create table kb_adjustment_ist_mapping (
    adjustment_ist_mapping_id integer primary key autoincrement,
    adjustment_ist_mapping_ist_id integer default null
        references kb_item_stock_tracking(ist_id),
    adjustment_ist_mapping_adjustment_id integer default null
        references kb_item_adjustments(item_adj_id),
    adjustment_ist_mapping_qty double default 0
);

-- [03/84] Table: audit_trails (source offset ~2822537)
create table audit_trails (
    audit_trail_id integer primary key autoincrement,
    txn_id integer not null,
    audit_trail_group integer not null,
    user_id integer,
    device_id varchar(20) not null,
    device_info varchar(20) not null,
    version_number integer not null,
    view_changelog integer not null,
    change_logs varchar not null,
    created_at datetime not null default CURRENT_TIMESTAMP,
    foreign key (user_id) references urp_users(user_id)

);

-- [04/84] Table: kb_bank_accounts (source offset ~2823581)
create table kb_bank_accounts (
    bank_account_seq_id integer primary key autoincrement,
    bank_account_ref_id varchar(50) not null,
    bank_account_number varchar(30) not null,
    bank_account_type varchar(30) default '',
    paymentType_id integer not null,
    foreign key(paymentType_id)
        references kb_paymentTypes (paymentType_id)
        on delete cascade
);

-- [05/84] Table: kb_bank_adjustments (source offset ~2824631)
create table kb_bank_adjustments (
    bank_adj_id integer primary key autoincrement,
    bank_adj_bank_id integer,
    bank_adj_type integer,
    bank_adj_amount double default 0,
    bank_adj_date date,
    bank_adj_description varchar(1024) default '',
    bank_adj_to_bank_id integer
        references kb_paymentTypes(paymentType_id),
    bank_adj_image_id integer default null,
    bank_adj_pg_vyp_uti varchar(256) default null,
    bank_adj_pg_utr varchar(256) default null,
    foreign key(bank_adj_bank_id)
        references kb_paymentTypes(paymentType_id),
    foreign key(bank_adj_image_id)
        references kb_images(image_id)
);

-- [06/84] Table: bank_reconciliation (source offset ~2826252)
CREATE TABLE bank_reconciliation (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_id INTEGER NOT NULL,
    ocr_ref_id VARCHAR(36),
    start_date DATETIME,
    end_date DATETIME,
    status INTEGER NOT NULL DEFAULT 0,
    mode INTEGER,
    opening_balance DOUBLE,
    closing_balance DOUBLE,
    opening_balance_adjustment_je_id INTEGER,
    statement_file_name VARCHAR(255),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    modified_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    created_by INTEGER DEFAULT NULL,
    modified_by INTEGER DEFAULT NULL,
    FOREIGN KEY(bank_id) REFERENCES kb_paymentTypes(paymentType_id),
    FOREIGN KEY(opening_balance_adjustment_je_id) REFERENCES journal_entry(id) ON DELETE SET NULL,
    FOREIGN KEY(created_by) REFERENCES urp_users(user_id),
    FOREIGN KEY(modified_by) REFERENCES urp_users(user_id)
);

-- [07/84] Table: kb_cash_adjustments (source offset ~2827655)
create table kb_cash_adjustments (
    cash_adj_id integer primary key autoincrement,
    cash_adj_type integer,
    cash_adj_amount double default 0,
    cash_adj_date date,
    cash_adj_description varchar(1024) default ''
);

-- [08/84] Table: kb_catalogue_items (source offset ~2828468)
create table kb_catalogue_items(
    catalogue_item_id integer primary key autoincrement,
    item_id integer default 0,
    catalogue_item_name varchar(256),
    catalogue_item_code varchar(32) unique default null,
    catalogue_item_description varchar(256) default '',
    catalogue_item_sale_unit_price double,
    catalogue_item_category_name varchar(1024) default 'General'
);

-- [09/84] Table: chart_of_accounts_mapping (source offset ~2829308)
CREATE TABLE chart_of_accounts_mapping (
    id  INTEGER PRIMARY KEY AUTOINCREMENT,
    parent_id  INTEGER DEFAULT NULL,
    account_code  varchar(256) UNIQUE COLLATE NOCASE,
    foreign_account_id  INTEGER NOT NULL,
    foreign_account_type INTEGER NOT NULL,
    FOREIGN KEY(parent_id) REFERENCES chart_of_accounts_mapping(id)
);

-- [10/84] Table: kb_cheque_status (source offset ~2830258)
create table kb_cheque_status (
    cheque_id integer primary key autoincrement,
    cheque_txn_id integer,
    cheque_current_status integer default 0,
    cheque_transfer_date date default CURRENT_TIMESTAMP,
    cheque_close_desc varchar(1024) default '',
    transferred_To_Account integer default 2,
    check_creation_date date default CURRENT_TIMESTAMP,
    check_modification_date date default CURRENT_TIMESTAMP,
    cheque_closed_txn_ref_id integer default null
        references kb_closed_link_txn_table(closed_link_txn_id),
    cheque_issued_date date default null,
    foreign key(cheque_txn_id)
        references kb_transactions(txn_id)
);

-- [11/84] Table: kb_closed_link_txn_table (source offset ~2831592)
create table kb_closed_link_txn_table(
    closed_link_txn_id integer primary key autoincrement,
    closed_link_txn_amount double default 0,
    closed_link_txn_type integer,
    closed_link_txn_date date,
    closed_link_txn_ref_number varchar(50) default '',
    txn_links_closed_txn_name_id integer default null
        references kb_names(name_id),
    txn_links_closed_txn_category_id integer default null
        references kb_names(name_id)
);

-- [12/84] Table: kb_custom_fields (source offset ~2833166)
create table kb_custom_fields (
    custom_field_id integer primary key autoincrement,
    custom_field_display_name varchar(32) default '',
    custom_field_type integer default null,
    custom_field_visibility integer default 0
);

-- [13/84] Table: kb_extra_charges (source offset ~2833879)
create table kb_extra_charges (
    extra_charges_id integer primary key autoincrement,
    extra_charges_name varchar(1024),
    sac_code varchar(32) default null,
    tax_enabled integer default 0,
    enabled integer default 0,
    tax_id integer default null references kb_tax_code(tax_code_id)
);

-- [14/84] Table: kb_firms (source offset ~2835845)
create table kb_firms (
    firm_id integer primary key autoincrement,
    firm_name varchar(256) UNIQUE,
    firm_invoice_prefix varchar(10),
    firm_invoice_number integer default 0,
    firm_tax_invoice_prefix varchar(10),
    firm_tax_invoice_number integer default 0,
    firm_email varchar(256),
    firm_phone varchar(20),
    firm_address varchar(256),
    firm_tin_number varchar(20),
    firm_logo integer default null,
    firm_signature integer default null,
    firm_gstin_number varchar(32) default '',
    firm_state varchar(32) default '',
    firm_bank_name varchar(32) default '',
    firm_bank_account_number varchar(32) default '',
    firm_bank_ifsc_code varchar(32) default '',
    firm_estimate_prefix varchar(10) default '',
    firm_estimate_number integer default 0,
    firm_cash_in_prefix varchar(10) default '',
    firm_delivery_challan_prefix varchar(32) default '',
    firm_upi_bank_account_number varchar(32) default '',
    firm_upi_bank_ifsc_code varchar(32) default '',
    firm_business_type integer default 0,
    firm_business_category varchar(50) default '',
    firm_description varchar(256) default '',
    firm_visiting_card integer default null,
    firm_invoice_printing_bank_id integer default null,
    firm_collect_payment_bank_id integer default null,
    firm_pincode varchar(10) default '',
    firm_dispatch_address varchar(2000) default '',
    firm_dispatch_pincode varchar(10) default '',
    firm_phone_secondary varchar(20),
    firm_pg_linked_account_id integer default null,
    firm_business_identifier_json text default null,
    firm_additional_details_json text default null,
    firm_business_category_custom_details varchar(256) default null,
    foreign key (firm_logo)
        references kb_images(image_id),
    foreign key (firm_visiting_card)
        references kb_images(image_id),
    foreign key (firm_signature)
        references kb_images(image_id),
    foreign key (firm_invoice_printing_bank_id)
        references kb_paymentTypes(paymentType_id)
        on delete set default,
    foreign key (firm_collect_payment_bank_id)
        references kb_paymentTypes(paymentType_id)
        on delete set default,
    foreign key (firm_pg_linked_account_id)
        references kb_paymentTypes(paymentType_id)
);

-- [15/84] Table: kb_images (source offset ~2839431)
create table kb_images (
    image_id integer primary key autoincrement,
    image_bitmap BLOB
);

-- [16/84] Table: kb_item_adjustments (source offset ~2840421)
create table kb_item_adjustments(
    item_adj_id integer primary key autoincrement,
    item_adj_item_id integer,
    item_adj_type integer,
    item_adj_quantity double default 0,
    item_adj_date date,
    item_adj_description varchar(1024),
    item_adj_date_created datetime default CURRENT_TIMESTAMP,
    item_adj_date_modified datetime default CURRENT_TIMESTAMP,
    item_adj_atprice double default -1,
    item_adj_ist_id integer default null,
    item_adj_is_serialized integer default 0,
    item_adj_unit_id integer default null
        references kb_item_units(unit_id),
    item_adj_unit_mapping_id integer default null
        references kb_item_units_mapping(unit_mapping_id),
    item_adj_ist_type integer default 0,
    item_adj_mfg_adj_id integer default null
        references kb_item_adjustments(item_adj_id),
    store_id  integer default null,
    item_adj_txn_id  integer default null,
    trip_id integer default null,
    foreign key(item_adj_item_id)
        references kb_items(item_id),
    foreign key(item_adj_ist_id)
        references kb_item_stock_tracking(ist_id),
    foreign key(store_id)
        references stores(id),
    foreign key(item_adj_txn_id)
        references kb_transactions(txn_id),
    foreign key(trip_id)
        references van_trips(id)
);

-- [17/84] Table: kb_item_categories_mapping (source offset ~2842859)
create table kb_item_categories_mapping (
    id integer primary key autoincrement,
    item_id integer not null,
    category_id integer not null,
    foreign key(item_id)
        references kb_items(item_id)
        on delete cascade,
    foreign key(category_id)
        references kb_item_categories(item_category_id)
        on delete cascade
);

-- [18/84] Table: kb_item_categories (source offset ~2843642)
create table kb_item_categories(
    item_category_id integer primary key autoincrement,
    item_category_name varchar(1024) unique
);

-- [19/84] Table: urp_item_category_access (source offset ~2844199)
CREATE TABLE urp_item_category_access (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      urp_user_id INTEGER NOT NULL UNIQUE REFERENCES urp_users(user_id) ON DELETE CASCADE,
      item_category_ids VARCHAR DEFAULT NULL,
      created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
modified_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
      );

-- [20/84] Table: item_def_assembly_additional_costs (source offset ~2845288)
create table item_def_assembly_additional_costs (
    id integer primary key autoincrement,
    assembled_item_id integer not null,
    def_assembly_payment_type integer not null default 1,
    def_assembly_ac_1 double default null,
    def_assembly_ac_2 double default null,
    def_assembly_ac_3 double default null,
    def_assembly_ac_4 double default null,
    def_assembly_ac_5 double default null,
    foreign key(assembled_item_id) references
        kb_items (item_id),
    foreign key(def_assembly_payment_type)
        references kb_paymentTypes (paymentType_id)
);

-- [21/84] Table: item_def_assembly (source offset ~2846754)
create table item_def_assembly (
    id integer primary key autoincrement,
    assembled_item_id integer not null,
    def_assembly_item_id integer not null,
    def_assembly_item_qty double default 0,
    def_assembly_item_unit_id integer default null,
    def_assembly_item_unit_mapping_id integer default null,
    def_assembly_created_at datetime not null default current_timestamp,
    def_assembly_updated_at datetime not null default current_timestamp,
    foreign key(assembled_item_id)
        references kb_items (item_id),
    foreign key(def_assembly_item_id)
        references kb_items (item_id),
    foreign key(def_assembly_item_unit_id)
        references kb_item_units (unit_id),
    foreign key(def_assembly_item_unit_mapping_id)
        references kb_item_units_mapping (unit_mapping_id)
);

-- [22/84] Table: kb_item_images (source offset ~2848215)
create table kb_item_images(
    item_image_id integer primary key autoincrement,
    item_id integer default null,
    item_image_bitmap BLOB,
    catalogue_item_id integer default null,
    item_image_catalogue_sync_status integer default 0,
    item_image_is_dirty integer default 0,
    foreign key(item_id)
        references kb_items(item_id),
    foreign key(catalogue_item_id)
        references kb_catalogue_items(catalogue_item_id)
);

-- [23/84] Table: item_mfg_assembly_additional_costs (source offset ~2849594)
create table item_mfg_assembly_additional_costs (
    id integer primary key autoincrement,
    mfg_adj_id integer not null,
    mfg_assembly_payment_type integer not null default 1,
    mfg_assembly_payment_ref_no varchar(50) default null,
    mfg_assembly_ac_1 double default null,
    mfg_assembly_ac_2 double default null,
    mfg_assembly_ac_3 double default null,
    mfg_assembly_ac_4 double default null,
    mfg_assembly_ac_5 double default null,
    mfg_txn_id integer default null,
    foreign key(mfg_adj_id)
        references kb_item_adjustments (item_adj_id),
    foreign key(mfg_assembly_payment_type)
        references kb_paymentTypes (paymentType_id),
    foreign key(mfg_txn_id)
        references kb_transactions (txn_id)
);

-- [24/84] Table: kb_item_stock_tracking (source offset ~2851095)
create table kb_item_stock_tracking(
    ist_id integer primary key autoincrement,
    ist_batch_number varchar(30) default '',
    ist_serial_number varchar(30) default '',
    ist_mrp double default 0,
    ist_expiry_date datetime default null,
    ist_manufacturing_date datetime default null,
    ist_size varchar(100) default '',
    ist_item_id integer default null
        references kb_items(item_id),
    ist_current_quantity double default 0,
    ist_opening_quantity double default 0,
    ist_type integer default 0
);

-- [25/84] Table: kb_item_units_mapping (source offset ~2852140)
create table kb_item_units_mapping (
    unit_mapping_id integer primary key autoincrement,
    base_unit_id integer
        references kb_item_units(unit_id),
    secondary_unit_id integer
        references kb_item_units(unit_id),
    conversion_rate double
);

-- [26/84] Table: kb_item_units (source offset ~2852884)
create table kb_item_units(
    unit_id integer primary key autoincrement,
    unit_name varchar(50) unique,
    unit_short_name varchar(10) unique,
    unit_full_name_editable integer default 1,
    unit_deletable integer default 1
);

-- [27/84] Table: kb_items (source offset ~2854847)
create table kb_items(
    item_id integer primary key autoincrement,
    item_name varchar(256),
    item_sale_unit_price double,
    item_purchase_unit_price double,
    item_stock_quantity double default 0,
    item_min_stock_quantity double default 0,
    item_location varchar(256) default '',
    item_stock_value double default 0,
    item_date_created datetime default CURRENT_TIMESTAMP,
    item_date_modified datetime default CURRENT_TIMESTAMP,
    item_type integer default 1,
    category_id integer default null,
    item_code varchar(32) unique default null,
    base_unit_id integer
        references kb_item_units(unit_id),
    secondary_unit_id integer
        references kb_item_units(unit_id),
    unit_mapping_id integer
        references kb_item_units_mapping(unit_mapping_id),
    item_hsn_sac_code varchar(32) default '',
    item_tax_id integer default null
        references kb_tax_code(tax_code_id),
    item_tax_type integer default 2,
    item_additional_cess_per_unit double default null,
    item_description varchar(256) default '',
    item_is_active integer default 1,
    item_tax_type_purchase integer default 2,
    item_catalogue_status integer default 0,
    item_catalogue_sale_unit_price double default 0,
    item_catalogue_description varchar(256) default '',
    item_ist_type integer default null,
    item_discount_type integer default 1,
    item_discount double default 0,
    created_by integer default null
        references urp_users(user_id),
    updated_by integer default null
        references urp_users(user_id),
    item_mrp double default null,
    item_dis_on_mrp_for_sp double default null,
    item_dis_on_mrp_for_wp double default null,
    item_wholesale_price double default null,
    item_min_wholesale_qty double default null,
    item_tax_type_wholesale_price integer default 2,
    item_catalogue_stock_status integer not null default 1,
    service_reminder_status integer default null,
    service_period integer default null,
    icf_values varchar default null,
    tax_basis integer not null default 0,
    unique(
        item_name,
        item_type
    )
);

-- [28/84] Table: journal_entry_line_items (source offset ~2857937)
CREATE TABLE journal_entry_line_items (
    id  INTEGER PRIMARY KEY AUTOINCREMENT,
    journal_entry_id  INTEGER NOT NULL,
    account_id  INTEGER NOT NULL,
    amount  DOUBLE NOT NULL,
    amount_type INTEGER NOT NULL,
    reference_account_id INTEGER DEFAULT NULL,
    txn_link_id INTEGER DEFAULT NULL,
    FOREIGN KEY(journal_entry_id) REFERENCES journal_entry(id),
    FOREIGN KEY(account_id) REFERENCES chart_of_accounts_mapping(id),
    FOREIGN KEY(reference_account_id) REFERENCES chart_of_accounts_mapping(id),
    FOREIGN KEY(txn_link_id) REFERENCES kb_transactions(txn_id)
);

-- [29/84] Table: journal_entry (source offset ~2859048)
CREATE TABLE journal_entry (
    id  INTEGER PRIMARY KEY AUTOINCREMENT,
    journal_firm_id  INTEGER NOT NULL,
    reference_number  VARCHAR(256) NOT NULL,
    date  DATETIME NOT NULL,
    description TEXT DEFAULT '',
    created_by INTEGER DEFAULT NULL,
    modified_by INTEGER DEFAULT NULL,
    created_at DATETIME NOT NULL,
    modified_at DATETIME NOT NULL,
    FOREIGN KEY(journal_firm_id) REFERENCES kb_firms(firm_id),
    FOREIGN KEY(created_by) REFERENCES urp_users(user_id),
    FOREIGN KEY(modified_by) REFERENCES urp_users(user_id)
);

-- [30/84] Table: leads (source offset ~2860204)
create table leads (
id integer primary key autoincrement,
name varchar not null unique,
phone varchar default null,
address varchar default null,
latitude double default null,
longitude double default null,
created_at datetime not null default current_timestamp,
updated_at datetime not null default current_timestamp,
party_id integer default null unique references kb_names(name_id) on delete set default,
created_by integer default null references urp_users(user_id),
updated_by integer default null references urp_users(user_id)
);

-- [31/84] Table: kb_lineitems (source offset ~2862327)
create table kb_lineitems (
    lineitem_id integer primary key autoincrement,
    lineitem_txn_id integer,
    item_id integer,
    quantity double,
    priceperunit double,
    total_amount double,
    lineitem_tax_amount double default 0,
    lineitem_discount_amount double default 0,
    lineitem_unit_id integer
        references kb_item_units(unit_id),
    lineitem_unit_mapping_id integer
        references kb_item_units_mapping(unit_mapping_id),
    lineitem_tax_id integer default null
        references kb_tax_code(tax_code_id),
    lineitem_mrp double default null,
    lineitem_batch_number varchar(30) default '',
    lineitem_expiry_date datetime default null,
    lineitem_manufacturing_date datetime default null,
    lineitem_serial_number varchar(30) default '',
    lineitem_count double default null,
    lineitem_description varchar(1024) default '',
    lineitem_additional_cess double default null,
    lineitem_total_amount_edited integer default 0,
    lineitem_itc_applicable integer default 0,
    lineitem_size varchar(100) default '',
    lineitem_ist_id integer default null,
    lineitem_free_quantity double default 0,
    lineitem_discount_percent double default 0,
    lineitem_is_serialized double default 0,
    lineitem_fa_cost_price double default 0,
    lineitem_discount_type integer default 0,
    lineitem_ref_id varchar(10),
    lineitem_txn_po_ref_number varchar(50) default null,
    icf_values varchar default null,
    tax_basis integer not null default 0,
    foreign key(lineitem_txn_id)
        references kb_transactions(txn_id),
    foreign key(item_id)
        references kb_items(item_id),
    foreign key(lineitem_ist_id)
        references kb_item_stock_tracking(ist_id)
);

-- [32/84] Table: kb_linked_transactions (source offset ~2864858)
create table kb_linked_transactions (
    linked_id integer primary key autoincrement,
    txn_source_id integer not null,
    txn_destination_id integer not null,
    txns_linked_date date not null default (datetime('now')),
    foreign key( txn_source_id )
        references kb_transactions(txn_id),
    foreign key( txn_destination_id)
        references kb_transactions(txn_id)
);

-- [33/84] Table: loan_accounts (source offset ~2866314)
create table loan_accounts (
    loan_account_id integer not null primary key autoincrement,
    loan_account_name text not null unique,
    lender text,
    account_number text,
    firm_id integer not null,
    loan_desc text,
    opening_bal double not null,
    opening_date date not null,
    loan_created_date datetime not null,
    loan_modified_date datetime not null,
    interest_rate double,
    term_duration integer,
    created_by integer default null,
    updated_by integer default null,
    loan_account_type integer default 0,
    loan_application_num text default null,
    foreign key(firm_id) references
        kb_firms (firm_id),
    foreign key(created_by)
        references urp_users(user_id),
    foreign key(updated_by)
        references urp_users (user_id)
);

-- [34/84] Table: loan_transactions (source offset ~2868000)
create table loan_transactions (
    loan_txn_id integer not null primary key autoincrement,
    loan_account_id integer not null,
    loan_txn_type integer not null,
    principal_amount double not null,
    interest_amount double not null,
    payment_acc_id integer not null,
    txn_date datetime not null,
    loan_txn_created_date datetime not null,
    loan_txn_modified_date datetime not null,
    txn_desc text,
    txn_desc_image_id integer default null,
    created_by integer default null,
    updated_by integer default null,
    foreign key(loan_account_id)
        references loan_accounts(loan_account_id),
    foreign key(payment_acc_id)
        references kb_paymentTypes(paymentType_id),
    foreign key(txn_desc_image_id)
        references kb_images(image_id),
    foreign key(created_by)
        references urp_users(user_id),
    foreign key(updated_by)
        references urp_users(user_id)
);

-- [35/84] Table: kb_log (source offset ~2869494)
create table kb_log (
    log_id integer primary key autoincrement,
    reason varchar(1024) default '',
    details varchar(1024) default '');

-- [36/84] Table: loyalty_txn (source offset ~2870527)
create table loyalty_txn (
    id integer primary key autoincrement,
    txn_id integer unique default null,
    party_id integer default null,
    mobile_no varchar default null,
    point_rewarded double not null default 0,
    point_redeemed double not null default 0,
    amount double not null default 0,
    txn_type integer not null,
    redeemed_date datetime not null,
    rewarded_date datetime not null,
    created_at datetime not null,
    updated_at datetime not null,
    created_by integer default null,
    updated_by integer default null,
    foreign key (txn_id) references kb_transactions(txn_id) on delete cascade,
    foreign key (party_id) references kb_names(name_id) on delete cascade,
    foreign key (created_by) references urp_users(user_id),
    foreign key (updated_by) references urp_users(user_id)
);

-- [37/84] Table: kb_names (source offset ~2872936)
create table kb_names(
    name_id integer primary key autoincrement,
    date_created datetime default CURRENT_TIMESTAMP,
    date_modified datetime default CURRENT_TIMESTAMP,
    full_name varchar(50),
    phone_number varchar(11),
    email varchar(50),
    amount double,
    date_remindon datetime,
    date_sendsmson datetime,
    date_ignoretill datetime,
    address varchar(2000),
    name_type integer default 1,
    name_group_id integer default 1,
    name_tin_number varchar(20) default '',
    name_gstin_number varchar(32) default '',
    name_state varchar(32) default '',
    name_shipping_address varchar(2000) default '',
    name_customer_type integer default 0,
    is_party_details_sent integer default 0,
    name_last_txn_date datetime default null,
    name_expense_type varchar(32) default null,
    name_verified_gstin integer default 0,
    created_by integer default null
        references urp_users(user_id),
    updated_by integer default null
        references urp_users(user_id),
    pincode varchar(10) default '',
    name_shipping_pincode varchar(10) default '',
    credit_limit integer default null,
    credit_limit_enabled integer default 0,
    frequency_of_payment_reminder integer default 1,
    party_billing_name varchar(50) default null,
    name_is_active integer not null default 1,
    name_sub_type integer default 0,
    name_country varchar(32) default null,
    name_business_identifier_json text default null,
    unique(
        full_name,
        name_type
    ),
    foreign key(name_group_id)
        references kb_party_groups(party_group_id)
);

-- [38/84] Table: ops_logs (source offset ~2875495)
create table ops_logs (
    id integer primary key autoincrement,
    ops_date_time datetime not null default CURRENT_TIMESTAMP,
    device_id text not null,
    operation integer not null,
    current_company_id_prev text,
    current_company_id_current text,
    platform integer not null,
    app_version text,
    db_version text,
    created_at datetime not null default CURRENT_TIMESTAMP
);

-- [39/84] Table: other_accounts (source offset ~2876510)
CREATE TABLE other_accounts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name VARCHAR(256) NOT NULL,
    opening_balance DOUBLE NOT NULL,
    opening_balance_date DATETIME NOT NULL,
    account_type INTEGER NOT NULL,
    account_identifier INTEGER NOT NULL DEFAULT 0,
    created_by INTEGER DEFAULT NULL,
    modified_by INTEGER DEFAULT NULL,
    created_at DATETIME NOT NULL,
    modified_at DATETIME NOT NULL,
    FOREIGN KEY(created_by) REFERENCES urp_users(user_id),
    FOREIGN KEY(modified_by) REFERENCES urp_users(user_id)
);

-- [40/84] Table: party_to_party_transfer (source offset ~2877695)
create table party_to_party_transfer (
    p_txn_id integer primary key autoincrement,
    p_amount double,
    p_received_txn_id integer,
    p_paid_txn_id integer,
    p_txn_date_created datetime default CURRENT_TIMESTAMP,
    p_txn_date_modified datetime default CURRENT_TIMESTAMP,
    p_txn_description varchar(1024),
    p_txn_date date,
    p_txn_image_id integer default null,
    p_txn_firm_id integer default null,
    foreign key(p_received_txn_id)
        references kb_transactions(txn_id),
    foreign key(p_paid_txn_id)
        references kb_transactions(txn_id),
    foreign key(p_txn_image_id)
        references kb_images(image_id),
    foreign key(p_txn_firm_id)
        references kb_firms (firm_id)
);

-- [41/84] Table: kb_party_groups (source offset ~2878944)
create table kb_party_groups(
    party_group_id integer primary key autoincrement,
    party_group_name varchar(1024) unique
);

-- [42/84] Table: kb_party_item_rate (source offset ~2879571)
create table kb_party_item_rate(
    party_item_rate_id integer primary key autoincrement,
    party_item_rate_item_id integer,
    party_item_rate_party_id integer,
    party_item_rate_sale_price double default 0,
    party_item_rate_purchase_price double default 0,
    foreign key(party_item_rate_item_id)
        references kb_items(item_id),
    foreign key(party_item_rate_party_id)
        references kb_names(name_id),
    unique(
        party_item_rate_item_id,
        party_item_rate_party_id
    )
    on conflict replace
);

-- [43/84] Table: party_item_service_reminder (source offset ~2880873)
create table party_item_service_reminder (
    id integer primary key autoincrement,
    name_id integer not null,
    item_id integer not null,
    reminder_status integer not null,
    service_period integer not null,
    last_service_date datetime not null,
    last_reminder_sent_date datetime default null,
    unique(
        name_id,
        item_id
    ),
    foreign key(name_id)
        references kb_names (name_id)
        on delete cascade,
    foreign key(item_id)
        references kb_items (item_id)
        on delete cascade
);

-- [44/84] Table: party_notes (source offset ~2882026)
create table party_notes (
    id integer primary key autoincrement,
    party_id integer not null,
    description text not null,
    created_at datetime default CURRENT_TIMESTAMP,
    updated_at datetime default CURRENT_TIMESTAMP,
    created_by integer default null,
    updated_by integer default null,
    foreign key (party_id)
        references kb_names(name_id)
        on delete cascade,
    foreign key (created_by)
        references urp_users(user_id),
    foreign key (updated_by)
        references urp_users(user_id)
);

-- [45/84] Table: kb_payment_gateway (source offset ~2883845)
create table kb_payment_gateway (
    paymentgateway_id integer not null primary key autoincrement,
    gstin varchar(32) default null,
    owner_pan_name varchar(50) default null,
    owner_pan_number varchar(20) default null,
    business_type varchar(30) default null,
    business_name varchar(50) default null,
    business_pan_number varchar(20) default null,
    business_pan_name varchar(50) default null,
    cin varchar(30) default null,
    owner_pan_doc varchar(50) default null,
    addr_proof_front_doc varchar(50) default null,
    addr_proof_back_doc varchar(50) default null,
    business_pan_doc varchar(50) default null,
    business_proof_doc varchar(50) default null,
    misc_doc varchar(50) default null,
    status integer default 1,
    revisit integer default 1,
    error_fields text default null,
    created_at datetime not null default CURRENT_TIMESTAMP,
    updated_at datetime not null default CURRENT_TIMESTAMP,
    link_auth_token text default null,
    paymentgateway_uuid varchar(36) default null,
    paymentgateway_account_id varchar(36) default null,
    paymentType_id integer default null,
    addr_proof_type varchar(80) default null,
    business_proof_doc_type varchar(80) default null,
    misc_proof_type varchar(80) default null,
    foreign key(paymentType_id)
        references kb_paymentTypes(paymentType_id)
        on delete cascade
);

-- [46/84] Table: kb_payment_terms (source offset ~2885895)
create table kb_payment_terms(
    payment_term_id integer primary key autoincrement,
    term_name varchar(50) unique,
    term_days integer unique,
    is_default integer default 0
);

-- [47/84] Table: kb_paymentTypes (source offset ~2887061)
create table kb_paymentTypes (
    paymentType_id integer primary key autoincrement,
    paymentType_type varchar(30) default 'BANK',
    paymentType_name varchar(30) unique,
    paymentType_bankName varchar(30) default '',
    paymentType_accountNumber varchar(30) default '',
    paymentType_opening_balance double default 0,
    paymentType_opening_date datetime default CURRENT_TIMESTAMP,
    pt_bank_ifsc_code varchar(30) default '',
    pt_bank_account_holder_name varchar(30) default '',
    pt_bank_upi_id varchar(30) default '',
    pt_bank_ref_id varchar(50) default null,
    pt_bank_code integer default null,
    edc_deviceId varchar default null,
    edc_vendor_type integer default null,
    edc_device_type integer default null,
    uuid varchar default null,
    pg_linked_account_id integer default null references kb_paymentTypes(paymentType_id),
    pg_vendor_type integer default null,
    pg_metadata text default null,
    pt_extra_fields text default null
);

-- [48/84] Table: pg_txn_uti_mapping (source offset ~2888575)
create table pg_txn_uti_mapping (
    id integer primary key autoincrement,
    pg_txn_id integer not null,
    pg_txn_vyp_uti varchar(256) not null,
    pg_txn_utr varchar(256) default null,
    foreign key(pg_txn_id)
        references kb_transactions(txn_id)
);

-- [49/84] Table: kb_prefix (source offset ~2889311)
create table kb_prefix (
        prefix_id integer primary key autoincrement,
        prefix_firm_id integer
            references kb_firms(firm_id),
        prefix_txn_type integer default 1,
        prefix_value varchar(50) default '',
        prefix_is_default integer default 0,
        unique(
            prefix_firm_id,
            prefix_txn_type,
            prefix_value
        )
);

-- [50/84] Table: reconciliation_match_groups (source offset ~2890181)
CREATE TABLE reconciliation_match_groups (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    reconciliation_id INTEGER NOT NULL,
    match_type INTEGER NOT NULL DEFAULT 1,
    adjustment_je_id INTEGER,
    FOREIGN KEY(reconciliation_id) REFERENCES bank_reconciliation(id) ON DELETE CASCADE,
    FOREIGN KEY(adjustment_je_id) REFERENCES journal_entry(id) ON DELETE SET NULL
);

-- [51/84] Table: reconciliation_matched_bank_txns (source offset ~2891017)
CREATE TABLE reconciliation_matched_bank_txns (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    match_group_id INTEGER NOT NULL,
    bank_txn_uuid TEXT NOT NULL,
    amount DOUBLE NOT NULL,
    flow_type INTEGER NOT NULL,
    txn_date DATETIME NOT NULL,
    FOREIGN KEY(match_group_id) REFERENCES reconciliation_match_groups(id) ON DELETE CASCADE,
    UNIQUE (match_group_id, bank_txn_uuid)
);

-- [52/84] Table: reconciliation_matched_vyapar_txns (source offset ~2891935)
CREATE TABLE reconciliation_matched_vyapar_txns (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    match_group_id INTEGER NOT NULL,
    source_id INTEGER NOT NULL,
    source_type INTEGER NOT NULL,
    FOREIGN KEY(match_group_id) REFERENCES reconciliation_match_groups(id) ON DELETE CASCADE,
    UNIQUE (match_group_id, source_id, source_type)
);

-- [53/84] Table: recycle_bin (source offset ~2892716)
create table  recycle_bin  (
    id integer primary key autoincrement,
    txn_deleted_date datetime default CURRENT_TIMESTAMP,
    txn_firm_id integer default null,
    txn_data_json varchar not null,
    txn_type integer,
    txn_date datetime,
    status integer default 0
);

-- [54/84] Table: repeat_invoice_template (source offset ~2893648)
create table repeat_invoice_template (
    id integer primary key autoincrement,
    next_due_date datetime default null,
    start_date datetime not null,
    end_date datetime default null,
    repeat_every integer not null,
    repeating_type text not null,
    week_days integer default null,
    on_day integer default null,
    paused_until datetime default null,
    created_at datetime default CURRENT_TIMESTAMP,
    updated_at datetime default CURRENT_TIMESTAMP,
    txn_json text default '{}' not null
);

-- [55/84] Table: kb_serial_details (source offset ~2894660)
create table kb_serial_details (
    serial_id integer primary key autoincrement,
    serial_item_id integer default null
        references kb_items(item_id),
    serial_number varchar(256) default '',
    serial_current_quantity double default 0
);

-- [56/84] Table: kb_serial_mapping (source offset ~2895400)
create table kb_serial_mapping (
    serial_mapping_id integer primary key autoincrement,
    serial_mapping_serial_id integer default null
        references kb_serial_details(serial_id),
    serial_mapping_lineitem_id integer default null
        references kb_lineitems(lineitem_id),
    serial_mapping_adj_id integer default null
        references kb_item_adjustments(item_adj_id)
);

-- [57/84] Table: kb_settings (source offset ~2896221)
create table kb_settings(
    setting_id integer primary key autoincrement,
    setting_key varchar(256),
    setting_value varchar(1024),
    unique(setting_key)
);

-- [58/84] Table: store_line_items (source offset ~2896784)
create table store_line_items (
id integer primary key autoincrement,
store_txn_id integer not null,
item_id integer not null,
quantity double not null,
foreign key(store_txn_id) references store_transactions (id) on delete cascade,
foreign key(item_id) references kb_items (item_id)
);

-- [59/84] Table: stores (source offset ~2897704)
create table stores (
id integer primary key autoincrement,
type integer not null,
name varchar(256),
phone_number varchar(20) default null,
email varchar(256) default null,
gstin varchar(32) default null,
pincode varchar(10) default null,
address varchar(2000) default null,
created_date datetime not null default current_timestamp,
modified_date datetime not null default current_timestamp,
additional_details text default null,
UNIQUE (name COLLATE NOCASE)
);

-- [60/84] Table: store_transactions (source offset ~2898772)
create table store_transactions (
id integer primary key autoincrement,
from_store_id integer not null,
to_store_id integer not null,
txn_date datetime not null,
created_date datetime not null default current_timestamp,
created_by integer default null,
sub_type integer not null default 0,
foreign key(from_store_id) references stores (id),
foreign key(to_store_id) references stores (id),
foreign key(created_by) references urp_users (user_id)
);

-- [61/84] Table: task_attachments (source offset ~2899727)
create table task_attachments (
id integer primary key autoincrement,
task_id integer not null references tasks(id) on delete cascade,
remote_path varchar not null
);

-- [62/84] Table: tasks (source offset ~2900556)
create table tasks (
    id integer primary key autoincrement,
    lead_id integer not null references leads(id),
    phone varchar default null,
    address varchar default null,
    task_type integer not null,
    description varchar default null,
    latitude double default null,
    longitude double default null,
    created_at datetime not null default current_timestamp,
    updated_at datetime not null default current_timestamp,
    created_by integer default null references urp_users(user_id),
    updated_by integer default null references urp_users(user_id),
    status integer not null default 1,
    assigned_to integer default null references urp_users(user_id),
    date datetime default null
);

-- [63/84] Table: kb_tax_code (source offset ~2901885)
create table kb_tax_code (
    tax_code_id integer primary key autoincrement,
    tax_code_name varchar(32) unique,
    tax_rate double,
    tax_code_type integer default 0,
    tax_rate_type integer default 4,
    tax_code_date_created datetime default CURRENT_TIMESTAMP,
    tax_code_date_modified datetime default CURRENT_TIMESTAMP
);

-- [64/84] Table: kb_tax_mapping (source offset ~2902785)
create table kb_tax_mapping (
    tax_mapping_id integer primary key autoincrement,
    tax_mapping_group_id integer
        references kb_tax_code(tax_code_id),
    tax_mapping_code_id integer
        references kb_tax_code(tax_code_id),
    tax_mapping_date_created datetime default CURRENT_TIMESTAMP,
    tax_mapping_date_modified datetime default CURRENT_TIMESTAMP
);

-- [65/84] Table: kb_tcs_tax_rates (source offset ~2903707)
create table kb_tcs_tax_rates (
    tcs_tax_id integer primary key autoincrement,
    tcs_tax_name varchar(50) NOT NULL unique,
    tcs_tax_percentage double default 0,
    tcs_tax_nature_of_collection_id integer default 1,
    created_date datetime default current_timestamp,
    modified_date datetime default current_timestamp
);

-- [66/84] Table: tds_tax_rates (source offset ~2904496)
create table tds_tax_rates (
    id integer primary key autoincrement,
    name varchar(250) not null unique,
    percentage double not null,
    section_id integer not null,
    created_date datetime not null default current_timestamp,
    modified_date datetime not null default current_timestamp
);

-- [67/84] Table: terms_and_conditions (source offset ~2905278)
create table terms_and_conditions (
    tnc_id integer primary key autoincrement,
    header varchar,
    description varchar not null,
    is_active integer default 0,
    created_at datetime default CURRENT_TIMESTAMP,
    updated_at datetime default CURRENT_TIMESTAMP
);

-- [68/84] Table: tnc_txn_type_mapping (source offset ~2906006)
create table tnc_txn_type_mapping (
    id integer primary key autoincrement,
    tnc_id integer not null,
    txn_type integer not null,
    is_default integer default 0,
    created_at datetime default CURRENT_TIMESTAMP,
    updated_at datetime default CURRENT_TIMESTAMP,
    foreign key (tnc_id)
        references terms_and_conditions(tnc_id)
        on delete cascade
);

-- [69/84] Table: transaction_attributes (source offset ~2906936)
create table transaction_attributes (
    id integer primary key autoincrement,
    txn_id integer not null unique,
    einvoice_id varchar(256) default null,
    einvoice_status integer not null default 0,
    einvoice_metadata text default null,
    created_at datetime default CURRENT_TIMESTAMP,
    updated_at datetime default CURRENT_TIMESTAMP,
    trip_id integer default null,
    foreign key( txn_id )
        references kb_transactions(txn_id) on delete cascade,
    foreign key( trip_id )
        references van_trips(id)
);

-- [70/84] Table: transaction_attachments (source offset ~2907944)
create table transaction_attachments (
    id integer primary key autoincrement,
    txn_id integer not null,
    uuid varchar(50) not null unique,
    name varchar(1024) not null,
    foreign key(txn_id)
        references kb_transactions (txn_id)
        on delete cascade
);

-- [71/84] Table: kb_txn_links (source offset ~2908803)
create table kb_txn_links(
    txn_links_id integer primary key autoincrement,
    txn_links_txn_1_id integer,
    txn_links_txn_2_id integer,
    txn_links_amount double default 0,
    txn_links_txn_1_type integer,
    txn_links_txn_2_type integer,
    txn_links_closed_txn_ref_id integer default null,
    foreign key (txn_links_txn_1_id)
        references kb_transactions(txn_id),
    foreign key (txn_links_txn_2_id)
        references kb_transactions(txn_id),
    foreign key (txn_links_closed_txn_ref_id)
    references kb_closed_link_txn_table(closed_link_txn_id)
);

-- [72/84] Table: kb_txn_message_config (source offset ~2909875)
create table kb_txn_message_config (
    txn_type integer,
    txn_field_id integer,
    txn_field_name varchar(50),
    txn_field_value varchar(256),
    primary key(
        txn_type,
        txn_field_id
    )
);

-- [73/84] Table: txn_payment_mapping (source offset ~2910781)
create table txn_payment_mapping (
    id integer primary key autoincrement,
    payment_id integer not null,
    cheque_id integer default null,
    txn_id integer not null,
    amount double default 0,
    payment_reference varchar default '',
    edc_payment_status integer default null,
    edc_payment_txnId varchar default null,
    edc_payment_mode varchar default null,
    edc_payment_initiationId varchar default null,
    edc_card_last_digits varchar default null,
    sqr_txn_id varchar default null,
    foreign key(payment_id) references kb_paymentTypes(paymentType_id),
    foreign key(cheque_id) references kb_cheque_status(cheque_id) on delete cascade,
    foreign key(txn_id) references kb_transactions(txn_id) on delete cascade
);

-- [74/84] Table: kb_transactions (source offset ~2914911)
create table kb_transactions (
    txn_id integer primary key autoincrement,
    txn_date_created datetime default CURRENT_TIMESTAMP,
    txn_date_modified datetime default CURRENT_TIMESTAMP,
    txn_name_id integer,
    txn_cash_amount double,
    txn_balance_amount double,
    txn_type integer,
    txn_date date,
    txn_discount_percent double,
    txn_tax_percent double,
    txn_discount_amount double,
    txn_tax_amount double,
    txn_due_date date,
    txn_description varchar(1024),
    txn_image_path varchar(256),
    txn_payment_type_id integer default 1,
    txn_payment_reference varchar(50) default '',
    txn_ref_number_char varchar(50) default '',
    txn_status integer default 1,
    txn_ac1_amount double default 0,
    txn_ac2_amount double default 0,
    txn_ac3_amount double default 0,
    txn_firm_id integer default null,
    txn_sub_type integer default 0,
    txn_invoice_prefix varchar(10) default null,
    txn_image_id integer default null,
    txn_tax_id integer default null
        references kb_tax_code(tax_code_id),
    txn_custom_field text default '',
    txn_display_name varchar(256) default '',
    txn_reverse_charge integer default 0,
    txn_place_of_supply varchar(256) default '',
    txn_round_off_amount double default 0,
    txn_itc_applicable integer default 0,
    txn_po_date date default null,
    txn_po_ref_number varchar(50) default '',
    txn_return_date datetime default null,
    txn_return_ref_number varchar(50) default '',
    txn_eway_bill_number varchar(50) default '',
    txn_current_balance double default 0,
    txn_payment_status integer default 1,
    txn_payment_term_id integer default null,
    txn_prefix_id integer default null
        references kb_prefix(prefix_id),
    txn_tax_inclusive integer default 2,
    txn_billing_address text default '',
    txn_shipping_address text default '',
    txn_eway_bill_api_generated integer default 0,
    txn_eway_bill_generated_date datetime default null,
    txn_category_id integer default null,
    txn_time integer not null default 0,
    txn_online_order_id varchar(50) default null,
    created_by integer default null
        references urp_users(user_id),
    updated_by integer default null
        references urp_users(user_id),
    txn_paymentgateway_paymenttype_id integer default null,
    txn_paymentgateway_payment_txn_id text default null,
    txn_paymentgateway_link text default null,
    txn_paymentgateway_qr text default null,
    txn_tcs_tax_id integer default null,
    txn_tcs_tax_amount double default 0,
    txn_irn_number varchar(256) default null,
    txn_einvoice_qr varchar default null,
    txn_discount_type integer default 0,
    store_id integer default null,
    ac1_name varchar(1024) default null,
    ac2_name varchar(1024) default null,
    ac3_name varchar(1024) default null,
    ac1_sac_code varchar(32) default null,
    ac2_sac_code varchar(32) default null,
    ac3_sac_code varchar(32) default null,
    ac1_tax_amount double default 0,
    ac2_tax_amount double default 0,
    ac3_tax_amount double default 0,
    ac1_itc_applicable integer default 0,
    ac2_itc_applicable integer default 0,
    ac3_itc_applicable integer default 0,
    ac1_tax_id integer default null references kb_tax_code(tax_code_id),
    ac2_tax_id integer default null references kb_tax_code(tax_code_id),
    ac3_tax_id integer default null references kb_tax_code(tax_code_id),
    mobile_no varchar default null,
    loyalty_amount double not null default 0,
    cancelled_einvoice_date datetime default null,
    txn_tds_tax_id integer default null,
    txn_tds_tax_amount double default 0.0,
    payment_initiated_deviceId varchar default null,
    icf_names varchar default null,
    latitude double default null,
    longitude double default null,
    additional_details_json text default null,
    tnc_id integer default null,
    currency_id integer default null,
    exchange_rate double default null,
    txn_country varchar(32) default null,
    foreign key(txn_name_id)
        references kb_names(name_id),
    foreign key(txn_tcs_tax_id)
        references kb_tcs_tax_rates(tcs_tax_id),
    foreign key(txn_category_id)
        references kb_names(name_id),
    foreign key(txn_firm_id)
        references kb_firms(firm_id),
    foreign key(txn_paymentgateway_paymenttype_id)
        references kb_paymentTypes(paymentType_id),
    foreign key(txn_payment_term_id)
        references kb_payment_terms(payment_term_id),
    foreign key(store_id)
        references stores(id),
    foreign key(txn_tds_tax_id)
        references tds_tax_rates(id),
    foreign key(tnc_id)
        references terms_and_conditions(tnc_id),
    foreign key(currency_id)
        references currencies(id)
);

-- [75/84] Table: kb_udf_fields (source offset ~2921442)
create table kb_udf_fields(
    udf_field_id integer primary key autoincrement,
    udf_field_name varchar(150) default '',
    udf_field_type integer default 0,
    udf_field_data_type integer default 0,
    udf_field_data_format integer default 0,
    udf_print_on_invoice integer default 0,
    udf_txn_type integer default 0,
    udf_field_no integer default 0,
    udf_field_status integer default 0,
    udf_firm_id integer default null,
    udf_field_dropdown_options text default null,
    unique(
        udf_firm_id,
        udf_field_type,
        udf_txn_type,
        udf_field_no
    )
);

-- [76/84] Table: kb_udf_values (source offset ~2922623)
create table kb_udf_values(
    udf_value_id integer primary key autoincrement,
    udf_value_field_id integer
        references kb_udf_fields(udf_field_id),
    udf_ref_id integer default 0,
    udf_value varchar(150) default '',
    udf_value_field_type integer default 0,
    unique(
        udf_value_field_id,
        udf_ref_id
    )
);

-- [77/84] Table: urp_activity (source offset ~2923648)
create table urp_activity (
    activity_id integer primary key autoincrement,
    activity_actor integer not null,
    activity_resource integer default null,
    activity_operation varchar(128) not null,
    activity_time datetime default CURRENT_TIMESTAMP,
    activity_creation_time bigint default 0,
    activity_resource_id integer default null,
    activity_is_old integer default 0,
    foreign key(activity_actor)
        references urp_users(user_id)
);

-- [78/84] Table: urp_users (source offset ~2924837)
create table urp_users (
        user_id integer primary key autoincrement,
        user_name varchar(64) not null,
        user_role_id integer default null,
        user_passcode varchar(64) default null,
        user_phone_or_emaill varchar(256) default null,
        user_is_active integer default 1,
        user_is_deleted integer default 0,
        user_sync_enabled integer default 0,
        user_sync_started integer default 0,
        user_status integer default null,
        user_server_id integer default null,
        users_permission text default null
);

-- [79/84] Table: van_trips (source offset ~2926006)
create table van_trips (
    id integer primary key autoincrement,
    van_id integer not null,
    salesman_id integer not null,
    trip_sequence integer not null,
    status integer not null default 1,
    stock_disposition integer default null,
    stock_return_store_id integer default null,
    created_by integer default null,
    closed_by integer default null,
    started_at datetime not null default current_timestamp,
    closed_at datetime default null,
    foreign key(van_id) references stores(id),
    foreign key(salesman_id) references urp_users(user_id),
    foreign key(stock_return_store_id) references stores(id),
    foreign key(created_by) references urp_users(user_id),
    foreign key(closed_by) references urp_users(user_id)
);

-- [80/84] Table: attachments (source offset ~3219044)
create table attachments (
    id integer primary key autoincrement,
    url varchar(256) not null,
    name varchar(1024) not null
);

-- [81/84] Table: currency_exchange_rate (source offset ~3221499)
create table currency_exchange_rate (
    id integer primary key autoincrement,
    currency_id integer not null,
    exchange_rate double not null,
    update_type integer not null,
    created_at datetime default current_timestamp,
    foreign key (currency_id) references currencies(id) on delete cascade
);

-- [82/84] Table: currencies (source offset ~3222156)
create table currencies (
    id integer primary key autoincrement,
    currency_uid integer not null unique,
    symbol text not null,
    created_at datetime default current_timestamp,
    updated_at datetime default current_timestamp
);

-- [83/84] Table: item_adj_attachment_mappings (source offset ~3224019)
create table item_adj_attachment_mappings (
    id integer primary key autoincrement,
    item_adj_id integer not null,
    attachment_id integer not null,
    foreign key (item_adj_id) references kb_item_adjustments(item_adj_id) on delete cascade,
    foreign key (attachment_id) references attachments(id) on delete cascade
);

-- [84/84] Table: item_adj_image_mappings (source offset ~3224685)
create table item_adj_image_mappings (
    id integer primary key autoincrement,
    item_adj_id integer not null,
    image_id integer not null,
    foreign key (item_adj_id) references kb_item_adjustments(item_adj_id) on delete cascade,
    foreign key (image_id) references kb_images(image_id) on delete cascade
);

-- [VIEW 01/01] View: app_txn_reconciliation_view (source offset ~2927530)
CREATE VIEW app_txn_reconciliation_view AS
SELECT
    T.txn_id AS source_id,
    0 AS source_type,
    M.payment_id AS bank_id,
    T.txn_date AS txn_date,
    T.txn_type AS txn_type,
    T.txn_sub_type AS txn_sub_type,
    T.txn_name_id AS party_id,
    N.full_name AS party_name,
    C.full_name AS category_name,
    M.amount AS amount,
    CASE WHEN T.txn_type IN (1,3,23,24,29,50,60)
        THEN 1
        ELSE 0 END AS flow_type
FROM kb_transactions T
INNER JOIN txn_payment_mapping M
    ON M.txn_id = T.txn_id
INNER JOIN kb_paymentTypes P
    ON P.paymentType_id = M.payment_id
LEFT JOIN kb_names N
    ON N.name_id = T.txn_name_id
LEFT JOIN kb_names C
    ON C.name_id = T.txn_category_id
WHERE T.txn_status != 4
    AND T.txn_type != 65
    AND P.paymentType_type = 'BANK'
    AND M.amount > 0
UNION ALL
SELECT
    A.bank_adj_id AS source_id,
    1 AS source_type,
    A.bank_adj_bank_id AS bank_id,
    A.bank_adj_date AS txn_date,
    A.bank_adj_type AS txn_type,
    NULL AS txn_sub_type,
    NULL AS party_id,
    TB.paymentType_name AS party_name,
    NULL AS category_name,
    A.bank_adj_amount AS amount,
    CASE A.bank_adj_type
        WHEN 14 THEN 1
        WHEN 17 THEN 1
        WHEN 15 THEN 0
        WHEN 18 THEN 0
        WHEN 25 THEN 0
        ELSE 0
    END AS flow_type
FROM kb_bank_adjustments A
LEFT JOIN kb_paymentTypes TB
    ON TB.paymentType_id = A.bank_adj_to_bank_id
    AND A.bank_adj_type = 25
UNION ALL
SELECT
    A.bank_adj_id AS source_id,
    1 AS source_type,
    A.bank_adj_to_bank_id AS bank_id,
    A.bank_adj_date AS txn_date,
    A.bank_adj_type AS txn_type,
    NULL AS txn_sub_type,
    NULL AS party_id,
    FB.paymentType_name AS party_name,
    NULL AS category_name,
    A.bank_adj_amount AS amount,
    1 AS flow_type
FROM kb_bank_adjustments A
LEFT JOIN kb_paymentTypes FB
    ON FB.paymentType_id = A.bank_adj_bank_id
WHERE A.bank_adj_type = 25
    AND A.bank_adj_to_bank_id IS NOT NULL
UNION ALL
SELECT
    P.paymentType_id AS source_id,
    2 AS source_type,
    P.paymentType_id AS bank_id,
    P.paymentType_opening_date AS txn_date,
    13 AS txn_type,
    NULL AS txn_sub_type,
    NULL AS party_id,
    NULL AS party_name,
    NULL AS category_name,
    ABS(P.paymentType_opening_balance) AS amount,
    CASE WHEN P.paymentType_opening_balance >= 0
        THEN 1
        ELSE 0 END AS flow_type
FROM kb_paymentTypes P
WHERE P.paymentType_opening_balance IS NOT NULL
    AND P.paymentType_opening_balance != 0
    AND P.paymentType_type = 'BANK'
UNION ALL
SELECT
    CASE WHEN T.txn_type = 71
        THEN T.txn_id
        ELSE IA.item_adj_id
    END AS source_id,
    CASE WHEN T.txn_type = 71
        THEN 8
        ELSE 3
    END AS source_type,
    MFG.mfg_assembly_payment_type AS bank_id,
    IA.item_adj_date AS txn_date,
    CASE WHEN T.txn_type = 71
        THEN 71
        ELSE 52
    END AS txn_type,
    NULL AS txn_sub_type,
    NULL AS party_id,
    I.item_name AS party_name,
    NULL AS category_name,
    (COALESCE(MFG.mfg_assembly_ac_1, 0)
        + COALESCE(MFG.mfg_assembly_ac_2, 0)
        + COALESCE(MFG.mfg_assembly_ac_3, 0)
        + COALESCE(MFG.mfg_assembly_ac_4, 0)
        + COALESCE(MFG.mfg_assembly_ac_5, 0)) AS amount,
    0 AS flow_type
FROM item_mfg_assembly_additional_costs MFG
INNER JOIN kb_item_adjustments IA
    ON MFG.mfg_adj_id = IA.item_adj_id
INNER JOIN kb_items I
    ON I.item_id = IA.item_adj_item_id;

-- Set initial company database schema version (DesktopSqliteSession.createCompanyDatabase @ ~3217500)
PRAGMA user_version = 111;

COMMIT;

-- ============================================================================
-- Separate SmartQueue / SmartConnect Queue Schema (Parameterized Table Names)
-- Source offset: ~4686393..4688800 in FILE 1 (used with Drizzle ORM for queue DBs)
-- ============================================================================
-- SmartQueue table template (getSmartQueueCreateQuery, parameterized table name <queue_table>):
-- CREATE TABLE IF NOT EXISTS <queue_table> ( ... status, priority, created_at, last_attempt_at, grp_id ... );
-- ALTER TABLE <queue_table> ADD COLUMN grp_id INTEGER DEFAULT NULL;
-- CREATE INDEX sc_idx_priority ON <queue_table>(status, priority ASC, id ASC);
-- CREATE INDEX sc_idx_fifo ON <queue_table>(status, created_at ASC, id ASC);
-- CREATE INDEX sc_idx_retry ON <queue_table>(status, last_attempt_at);
-- CREATE INDEX IF NOT EXISTS sc_idx_grp_id ON <queue_table>(grp_id);

-- SmartQueueGroup table template (getSmartQueueGroupCreateQuery, QueueTables.SMART_QUEUE_GROUP):
-- CREATE TABLE IF NOT EXISTS <smart_queue_group> (
--   id INTEGER PRIMARY KEY AUTOINCREMENT,
--   count INTEGER NOT NULL,
--   media_path TEXT NOT NULL,
--   success_count INTEGER DEFAULT 0,
--   error_count INTEGER DEFAULT 0,
--   created_at INTEGER DEFAULT (CURRENT_TIMESTAMP)
-- );
