import os, sqlite3

CORR_DIR = r"C:\REA-Workspace\Vyapar\phase7.5-audit\proposed-corrections"
OUT_DIR = r"C:\REA-Workspace\Vyapar\phase7.5-audit\test-results"

reg_db = os.path.join(OUT_DIR, "tmp_proposed_registry.db")
cmp_db = os.path.join(OUT_DIR, "tmp_proposed_company.db")
for p in (reg_db, cmp_db):
    for ext in ("", "-wal", "-shm"):
        if os.path.exists(p + ext):
            os.remove(p + ext)

def expect_fail(conn, sql, params=(), substr=""):
    try:
        conn.execute(sql, params)
        raise AssertionError(f"Expected error '{substr}' but succeeded: {sql}")
    except (sqlite3.IntegrityError, sqlite3.OperationalError) as ex:
        msg = str(ex)
        if substr and substr not in msg:
            raise AssertionError(f"Expected '{substr}' in error, got: {msg}")
        return msg

results = []
def ok(tid, msg):
    results.append((tid, "PASS", msg))
    print(f"[PASS] {tid:24s} | {msg}")

# 1. Test Proposed Registry Schema
rconn = sqlite3.connect(reg_db)
rconn.executescript(open(os.path.join(CORR_DIR, "registry-schema.sql"), encoding="utf-8").read())
rconn.execute("PRAGMA foreign_keys = ON;")
rtables = [r[0] for r in rconn.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
assert rtables == ["companies", "schema_migrations", "workspace_operations_log"]
assert rconn.execute("PRAGMA integrity_check;").fetchone()[0] == "ok"
now = "2026-12-12T09:00:00Z"
rconn.execute("INSERT INTO companies(company_id, company_name, database_path, created_at, updated_at) VALUES ('uuid-12345678', 'Acme Co', 'Companies/uuid-12345678/company.db', ?, ?)", (now, now))
for bad_path in ["../outside.db", "C:\\evil\\company.db", "/etc/passwd", "Companies/../../escape/company.db", "wrong/path.db"]:
    expect_fail(rconn, "INSERT INTO companies(company_id, company_name, database_path, created_at, updated_at) VALUES ('uuid-bad12345', 'Bad', ?, ?, ?)", (bad_path, now, now), "CHECK")
ok("FIX-AUD-DB-01-09", f"Registry standalone DDL created {rtables}; 5 unsafe paths rejected by CHECK")
rconn.close()

# 2. Test Proposed Company Schema
cconn = sqlite3.connect(cmp_db)
cconn.executescript(open(os.path.join(CORR_DIR, "company-schema.sql"), encoding="utf-8").read())
cconn.execute("PRAGMA foreign_keys = ON;")
ctables = [r[0] for r in cconn.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
ctriggers = [r[0] for r in cconn.execute("SELECT name FROM sqlite_master WHERE type='trigger' ORDER BY name")]
cindexes = [r[0] for r in cconn.execute("SELECT name FROM sqlite_master WHERE type='index' AND name NOT LIKE 'sqlite_autoindex_%' ORDER BY name")]
assert len(ctables) == 29
assert cconn.execute("PRAGMA integrity_check;").fetchone()[0] == "ok"
assert len(cconn.execute("PRAGMA foreign_key_check;").fetchall()) == 0
ok("FIX-SCHEMA-COUNTS", f"Company DDL: tables={len(ctables)}, triggers={len(ctriggers)}, explicit_indexes={len(cindexes)}, integrity=ok")

# Seed FYs, accounts, party, unit, item
cconn.execute("INSERT INTO financial_years(label, start_date, end_date, status, is_default, created_at, updated_at) VALUES ('FY 2025-26','2025-04-01','2026-03-31','Open',1,?,?)", (now, now))
cconn.execute("INSERT INTO financial_years(label, start_date, end_date, status, lock_date, is_default, created_at, updated_at) VALUES ('FY 2024-25','2024-04-01','2025-03-31','Locked',?,0,?,?)", (now, now, now))
fy_open = cconn.execute("SELECT financial_year_id FROM financial_years WHERE label='FY 2025-26'").fetchone()[0]
fy_locked = cconn.execute("SELECT financial_year_id FROM financial_years WHERE label='FY 2024-25'").fetchone()[0]
cconn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('1001','Cash','Asset','Cash','Debit',1,?,?)", (now, now))
cconn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('1002','Bank','Asset','Bank','Debit',1,?,?)", (now, now))
cconn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('4001','Sales','Income','Sales','Credit',1,?,?)", (now, now))
acc_cash = cconn.execute("SELECT account_id FROM accounts WHERE account_code='1001'").fetchone()[0]
acc_bank = cconn.execute("SELECT account_id FROM accounts WHERE account_code='1002'").fetchone()[0]
acc_sales = cconn.execute("SELECT account_id FROM accounts WHERE account_code='4001'").fetchone()[0]
cconn.execute("INSERT INTO parties(party_name, party_role, created_at, updated_at) VALUES ('Alpha','Customer',?,?)", (now, now))
party_id = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
cconn.execute("INSERT INTO units(unit_code, unit_name) VALUES ('PCS','Pieces')")
unit_id = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
cconn.execute("INSERT INTO items(item_name, item_type, base_unit_id, created_at, updated_at) VALUES ('Widget','Goods',?,?,?)", (unit_id, now, now))
item_id = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]

# Verify FIX-AUD-DB-02: Locked FY blocked on ALL 5 operational tables
expect_fail(cconn, "INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, status, created_at, updated_at) VALUES (?, 'Sale', 'LV1', '2024-06-01', 'Draft', ?, ?)", (fy_locked, now, now), "FY_LOCKED")
expect_fail(cconn, "INSERT INTO payments(financial_year_id, payment_type, payment_number, payment_date, party_id, account_id, payment_mode, amount_money_scaled, status, created_at, updated_at) VALUES (?, 'Receipt', 'LP1', '2024-06-01', ?, ?, 'Cash', 10000, 'Draft', ?, ?)", (fy_locked, party_id, acc_cash, now, now), "FY_LOCKED")
expect_fail(cconn, "INSERT INTO bank_transfers(financial_year_id, transfer_number, transfer_date, from_account_id, to_account_id, amount_money_scaled, status, created_at, updated_at) VALUES (?, 'LT1', '2024-06-01', ?, ?, 10000, 'Draft', ?, ?)", (fy_locked, acc_cash, acc_bank, now, now), "FY_LOCKED")
expect_fail(cconn, "INSERT INTO stock_adjustments(financial_year_id, adjustment_number, adjustment_date, reason, status, created_at, updated_at) VALUES (?, 'LA1', '2024-06-01', 'Test', 'Draft', ?, ?)", (fy_locked, now, now), "FY_LOCKED")
expect_fail(cconn, "INSERT INTO stock_movements(financial_year_id, item_id, movement_date, movement_type, source_type, source_id, quantity_delta_scaled, unit_cost_money_scaled, total_cost_money_scaled, created_at) VALUES (?, ?, '2024-06-01', 'Opening', 'ItemOpening', 1, 10000, 10000, 10000, ?)", (fy_locked, item_id, now), "FY_LOCKED")
ok("FIX-AUD-DB-02", "Locked FY inserts blocked on ALL 5 operational tables (vouchers, payments, bank_transfers, stock_adjustments, stock_movements)")

# Verify FIX-AUD-DB-03A: Direct INSERT with status='Posted' blocked
expect_fail(cconn, "INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, posting_key, status, created_at, posted_at) VALUES ('JE-DIR', ?, '2025-05-01', 'ManualJournal', 'Dir:1', 'Posted', ?, ?)", (fy_open, now, now), "JRN_INSERT_DRAFT_ONLY")
ok("FIX-AUD-DB-03A", "Direct INSERT as Posted blocked cleanly")

# Verify FIX-AUD-DB-03B: Posted->Reversed blocks ANY field tampering, allows pure status flip
cconn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, source_id, posting_action, posting_key, status, narration, created_at) VALUES ('JE-1', ?, '2025-05-02', 'Voucher', 101, 'Post', 'Voucher:101:Post', 'Draft', 'Sale 101', ?)", (fy_open, now))
je1 = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
cconn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 50000, 0)", (je1, acc_cash))
cconn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 0, 50000)", (je1, acc_sales))
cconn.execute("UPDATE journal_entries SET status='Posted', posted_at=? WHERE journal_entry_id=?", (now, je1))
expect_fail(cconn, "UPDATE journal_entries SET status='Reversed', narration='TAMPERED' WHERE journal_entry_id=?", (je1,), "JRN_IMMUTABLE")
cconn.execute("UPDATE journal_entries SET status='Reversed' WHERE journal_entry_id=?", (je1,))
ok("FIX-AUD-DB-03B", "Posted->Reversed rejected narration tamper; allowed clean status-only flip")

# Verify FIX-AUD-DB-04: Duplicate (source_type, source_id, posting_action) rejected even with DIFFERENT posting_key
expect_fail(cconn, "INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, source_id, posting_action, posting_key, status, created_at) VALUES ('JE-DUP', ?, '2025-05-03', 'Voucher', 101, 'Post', 'Voucher:101:DIFFERENT_KEY', 'Draft', ?)", (fy_open, now), "UNIQUE")
ok("FIX-AUD-DB-04", "Duplicate source posting with different posting_key blocked by uq_journal_entries_source_action")

# Verify FIX-AUD-DB-05: Negative grand_total rejected; Posted voucher DELETE blocked; stock_movements immutable
expect_fail(cconn, "INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, grand_total_money_scaled, status, created_at, updated_at) VALUES (?, 'Sale', 'NEG-1', '2025-05-04', -10000, 'Draft', ?, ?)", (fy_open, now, now), "CHECK")
cconn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, grand_total_money_scaled, status, created_at, updated_at) VALUES (?, 'Sale', 'POST-1', '2025-05-04', 50000, 'Posted', ?, ?)", (fy_open, now, now))
vp = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
expect_fail(cconn, "DELETE FROM vouchers WHERE voucher_id=?", (vp,), "DOC_IMMUTABLE")
expect_fail(cconn, "INSERT INTO voucher_lines(voucher_id, line_no, description_snapshot, quantity_scaled, unit_price_money_scaled) VALUES (?, 1, 'Late line', 10000, 10000)", (vp,), "DOC_IMMUTABLE")
cconn.execute("INSERT INTO stock_movements(financial_year_id, item_id, movement_date, movement_type, source_type, source_id, quantity_delta_scaled, unit_cost_money_scaled, total_cost_money_scaled, created_at) VALUES (?, ?, '2025-05-04', 'Opening', 'ItemOpening', 1, 10000, 10000, 10000, ?)", (fy_open, item_id, now))
sm = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
expect_fail(cconn, "UPDATE stock_movements SET quantity_delta_scaled=20000 WHERE movement_id=?", (sm,), "STOCK_IMMUTABLE")
expect_fail(cconn, "DELETE FROM stock_movements WHERE movement_id=?", (sm,), "STOCK_IMMUTABLE")
ok("FIX-AUD-DB-05", "Negative totals, Posted voucher DELETE/line-add, and stock_movements edits/deletes all blocked")

# Verify FIX-AUD-DB-10: Out-of-FY dates & malformed dates & bad tax_rates split blocked
expect_fail(cconn, "INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, status, created_at, updated_at) VALUES (?, 'Sale', 'BAD-DT', '2099-01-01', 'Draft', ?, ?)", (fy_open, now, now), "FY_DATE_RANGE")
expect_fail(cconn, "INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, status, created_at, updated_at) VALUES (?, 'Sale', 'BAD-FMT', '2025/05/01', 'Draft', ?, ?)", (fy_open, now, now), "CHECK")
cconn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, posting_key, status, created_at) VALUES ('JE-DT', ?, '2025-05-06', 'ManualJournal', 'Dt:1', 'Draft', ?)", (fy_open, now))
jedt = cconn.execute("SELECT last_insert_rowid()").fetchone()[0]
expect_fail(cconn, "UPDATE journal_entries SET entry_date='2099-01-01' WHERE journal_entry_id=?", (jedt,), "FY_DATE_RANGE")
expect_fail(cconn, "INSERT INTO tax_rates(tax_name, tax_type, tax_percentage_scaled, cgst_percentage_scaled, sgst_percentage_scaled, igst_percentage_scaled, effective_from, created_at) VALUES ('Bad GST', 'GST', 180000, 50000, 50000, 180000, '2025-04-01', ?)", (now,), "CHECK")
ok("FIX-AUD-DB-10", "Out-of-FY dates (incl. Draft JE UPDATE), bad date formats, and mismatched GST splits all blocked")

# Verify optional cheque events schema applies cleanly
cconn.executescript(open(os.path.join(CORR_DIR, "optional-cheque-events-schema.sql"), encoding="utf-8").read())
assert cconn.execute("PRAGMA integrity_check;").fetchone()[0] == "ok"
assert len(cconn.execute("PRAGMA foreign_key_check;").fetchall()) == 0
ok("FIX-OPTIONAL-DDL", "optional-cheque-events-schema.sql applied cleanly with integrity=ok & fk_violations=0")

cconn.close()

with open(os.path.join(OUT_DIR, "proposed-corrections-verification.txt"), "w", encoding="utf-8") as f:
    for tid, st, msg in results:
        f.write(f"[{st}] {tid:24s} | {msg}\n")
    f.write(f"\nSUMMARY: {len(results)}/{len(results)} proposed correction checks PASSED.\n")
print(f"\nALL {len(results)}/{len(results)} PROPOSED CORRECTION VERIFICATIONS PASSED.")
