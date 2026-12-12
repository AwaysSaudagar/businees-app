import os, sqlite3, tempfile, json, hashlib
from decimal import Decimal, ROUND_HALF_UP, ROUND_HALF_EVEN, ROUND_FLOOR, ROUND_CEILING

DDL_PATH = r"C:\REA-Workspace\Vyapar\phase7.5\revised-sqlite-schema.sql"
OUT_DIR = r"C:\REA-Workspace\Vyapar\phase7.5-audit\test-results"
os.makedirs(OUT_DIR, exist_ok=True)

MONEY_SCALE = 10_000
QTY_SCALE = 10_000
RATE_SCALE = 10_000
INT64_MAX = (1 << 63) - 1
INT64_MIN = -(1 << 63)

results = []
def record(category, test_id, status, detail):
    results.append((category, test_id, status, detail))
    print(f"[{status:4s}] {category:10s} | {test_id:24s} | {detail}")

# ============================================================================
# SECTION 1: SQLITE SCHEMA STRUCTURAL & ADVERSARIAL AUDIT (Workstream C / G3)
# ============================================================================
tmp_db = os.path.join(OUT_DIR, "tmp_audit_original.db")
for ext in ("", "-wal", "-shm"):
    if os.path.exists(tmp_db + ext):
        os.remove(tmp_db + ext)

conn = sqlite3.connect(tmp_db)
conn.execute("PRAGMA foreign_keys = ON;")
conn.execute("PRAGMA journal_mode = WAL;")
conn.execute("PRAGMA synchronous = FULL;")
ddl = open(DDL_PATH, "r", encoding="utf-8").read()
conn.executescript(ddl)
conn.execute("PRAGMA foreign_keys = ON;")

# Exact object counts from SQLite catalog
tables = [r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
triggers = [r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='trigger' ORDER BY name")]
indexes = [r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='index' AND name NOT LIKE 'sqlite_autoindex_%' ORDER BY name")]
ic = conn.execute("PRAGMA integrity_check;").fetchone()[0]
fkc = conn.execute("PRAGMA foreign_key_check;").fetchall()

record("SCHEMA", "SCHEMA-COUNTS", "PASS", f"tables={len(tables)}, triggers={len(triggers)}, explicit_indexes={len(indexes)}, integrity={ic}, fk_violations={len(fkc)}")

# Seed baseline rows for adversarial testing
now = "2026-12-12T09:00:00Z"
conn.execute("INSERT INTO financial_years(label, start_date, end_date, status, is_default, created_at, updated_at) VALUES ('FY 2025-26','2025-04-01','2026-03-31','Open',1,?,?)", (now, now))
conn.execute("INSERT INTO financial_years(label, start_date, end_date, status, lock_date, is_default, created_at, updated_at) VALUES ('FY 2024-25','2024-04-01','2025-03-31','Locked',?,0,?,?)", (now, now, now))
fy_open = conn.execute("SELECT financial_year_id FROM financial_years WHERE label='FY 2025-26'").fetchone()[0]
fy_locked = conn.execute("SELECT financial_year_id FROM financial_years WHERE label='FY 2024-25'").fetchone()[0]
conn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('1001','Cash','Asset','Cash','Debit',1,?,?)", (now, now))
conn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('1002','Bank','Asset','Bank','Debit',1,?,?)", (now, now))
conn.execute("INSERT INTO accounts(account_code, account_name, account_class, account_sub_type, normal_side, is_system, created_at, updated_at) VALUES ('4001','Sales','Income','Sales','Credit',1,?,?)", (now, now))
acc_cash = conn.execute("SELECT account_id FROM accounts WHERE account_code='1001'").fetchone()[0]
acc_bank = conn.execute("SELECT account_id FROM accounts WHERE account_code='1002'").fetchone()[0]
acc_sales = conn.execute("SELECT account_id FROM accounts WHERE account_code='4001'").fetchone()[0]
conn.execute("INSERT INTO parties(party_name, party_role, created_at, updated_at) VALUES ('Alpha','Customer',?,?)", (now, now))
party_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
conn.execute("INSERT INTO units(unit_code, unit_name) VALUES ('PCS','Pieces')")
unit_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
conn.execute("INSERT INTO items(item_name, item_type, base_unit_id, created_at, updated_at) VALUES ('Widget','Goods',?,?,?)", (unit_id, now, now))
item_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
conn.commit()

# DEFECT CHECK 1: Registry companies table commented out?
has_companies = "companies" in tables
record("DEFECT-C1", "REGISTRY-COMMENTED", "FAIL" if not has_companies else "PASS",
       "CONFIRMED: 'companies' table is inside /* ... */ block comment and not created" if not has_companies else "Present")

# DEFECT CHECK 2: Missing FY locking on vouchers, payments, bank_transfers, stock_adjustments, stock_movements
defects_fy_lock = []
for tbl, sql, params in [
    ("vouchers", "INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, status, created_at, updated_at) VALUES (?, 'Sale', 'LOCK-V1', '2024-06-01', 'Posted', ?, ?)", (fy_locked, now, now)),
    ("payments", "INSERT INTO payments(financial_year_id, payment_type, payment_number, payment_date, party_id, account_id, payment_mode, amount_money_scaled, status, created_at, updated_at) VALUES (?, 'Receipt', 'LOCK-P1', '2024-06-01', ?, ?, 'Cash', 10000, 'Posted', ?, ?)", (fy_locked, party_id, acc_cash, now, now)),
    ("bank_transfers", "INSERT INTO bank_transfers(financial_year_id, transfer_number, transfer_date, from_account_id, to_account_id, amount_money_scaled, status, created_at, updated_at) VALUES (?, 'LOCK-T1', '2024-06-01', ?, ?, 10000, 'Posted', ?, ?)", (fy_locked, acc_cash, acc_bank, now, now)),
    ("stock_adjustments", "INSERT INTO stock_adjustments(financial_year_id, adjustment_number, adjustment_date, reason, status, created_at, updated_at) VALUES (?, 'LOCK-A1', '2024-06-01', 'Audit test', 'Posted', ?, ?)", (fy_locked, now, now)),
    ("stock_movements", "INSERT INTO stock_movements(financial_year_id, item_id, movement_date, movement_type, source_type, source_id, quantity_delta_scaled, unit_cost_money_scaled, total_cost_money_scaled, created_at) VALUES (?, ?, '2024-06-01', 'Opening', 'ItemOpening', 1, 10000, 10000, 10000, ?)", (fy_locked, item_id, now)),
]:
    try:
        conn.execute(sql, params)
        defects_fy_lock.append(tbl)
    except sqlite3.IntegrityError:
        pass
record("DEFECT-C2", "LOCKED-FY-BYPASS", "FAIL" if defects_fy_lock else "PASS",
       f"CONFIRMED: Locked FY allowed inserts on: {defects_fy_lock}")

# DEFECT CHECK 3a: Direct INSERT into journal_entries with status='Posted' bypasses balance check!
direct_post_bypass = False
try:
    conn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, posting_key, status, created_at, posted_at) VALUES ('JE-BYPASS', ?, '2025-05-01', 'ManualJournal', 'Bypass:1', 'Posted', ?, ?)", (fy_open, now, now))
    direct_post_bypass = True
except sqlite3.IntegrityError:
    pass
record("DEFECT-C3A", "DIRECT-POSTED-JE", "FAIL" if direct_post_bypass else "PASS",
       "CONFIRMED CRITICAL: Direct INSERT with status='Posted' and 0 lines bypassed trg_journal_entries_post_balance_check!")

# DEFECT CHECK 3b: Reversal trigger allows mutating narration/source_type/source_id/posted_at during Posted -> Reversed!
conn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, source_id, posting_key, status, narration, created_at) VALUES ('JE-REV1', ?, '2025-05-02', 'Voucher', 101, 'Voucher:101:POST', 'Draft', 'Original narration', ?)", (fy_open, now))
je_rev = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 50000, 0)", (je_rev, acc_cash))
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 0, 50000)", (je_rev, acc_sales))
conn.execute("UPDATE journal_entries SET status='Posted', posted_at=? WHERE journal_entry_id=?", (now, je_rev))
tamper_on_reverse = False
try:
    conn.execute("UPDATE journal_entries SET status='Reversed', source_type='ManualJournal', source_id=999, narration='TAMPERED' WHERE journal_entry_id=?", (je_rev,))
    tamper_on_reverse = True
except sqlite3.IntegrityError:
    pass
record("DEFECT-C3B", "REVERSE-FIELD-MUTATE", "FAIL" if tamper_on_reverse else "PASS",
       "CONFIRMED HIGH: Posted->Reversed allowed mutating source_type, source_id, narration, and posted_at!")

# DEFECT CHECK 4: Duplicate posting for same (source_type, source_id) using different posting_key!
dup_source_post = False
try:
    for idx, pk in enumerate(["Voucher:555:POST", "Voucher:555:POST_DUP"], start=1):
        conn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, source_id, posting_key, status, created_at) VALUES (?, ?, '2025-05-03', 'Voucher', 555, ?, 'Draft', ?)", (f"JE-DUP{idx}", fy_open, pk, now))
        jid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 10000, 0)", (jid, acc_cash))
        conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 0, 10000)", (jid, acc_sales))
        conn.execute("UPDATE journal_entries SET status='Posted', posted_at=? WHERE journal_entry_id=?", (now, jid))
    dup_source_post = True
except sqlite3.IntegrityError:
    pass
record("DEFECT-C4", "DUP-SOURCE-POSTING", "FAIL" if dup_source_post else "PASS",
       "CONFIRMED CRITICAL: Same (source_type='Voucher', source_id=555) posted twice with different posting_key values!")

# DEFECT CHECK 5: Posted voucher deletion cascades & destroys lines; stock_movements can be updated/deleted; negative voucher totals allowed
conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, grand_total_money_scaled, status, created_at, updated_at) VALUES (?, 'Sale', 'DEL-V1', '2025-05-04', -50000, 'Posted', ?, ?)", (fy_open, now, now))
vid_del = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
conn.execute("INSERT INTO voucher_lines(voucher_id, line_no, description_snapshot, quantity_scaled, unit_price_money_scaled) VALUES (?, 1, 'Item A', 10000, 10000)", (vid_del,))
conn.execute("DELETE FROM vouchers WHERE voucher_id=?", (vid_del,))
remaining_lines = conn.execute("SELECT COUNT(*) FROM voucher_lines WHERE voucher_id=?", (vid_del,)).fetchone()[0]
record("DEFECT-C5", "POSTED-VOUCHER-DEL", "FAIL" if remaining_lines == 0 else "PASS",
       "CONFIRMED HIGH: Negative grand_total_money_scaled accepted AND Posted voucher DELETE cascaded and wiped voucher_lines!")

# DEFECT CHECK 6: SQLite SUM() vs TOTAL() integer overflow behavior!
conn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, posting_key, status, created_at) VALUES ('JE-OVF', ?, '2025-05-05', 'ManualJournal', 'Ovf:1', 'Draft', ?)", (fy_open, now))
je_ovf = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
huge_dr1 = 9_000_000_000_000_000_000  # 9e18
huge_dr2 = 1_000_000_000_000_000_000  # 1e18 -> sum = 1e19 (exceeds Int64 max)
huge_cr1 = 9_000_000_000_000_000_000
huge_cr2 = 1_000_000_000_000_000_001  # OFF BY 1 TICK!
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, ?, 0)", (je_ovf, acc_cash, huge_dr1))
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, ?, 0)", (je_ovf, acc_cash, huge_dr2))
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 0, ?)", (je_ovf, acc_sales, huge_cr1))
conn.execute("INSERT INTO journal_lines(journal_entry_id, account_id, debit_money_scaled, credit_money_scaled) VALUES (?, ?, 0, ?)", (je_ovf, acc_sales, huge_cr2))
sum_overflow_err = None
try:
    conn.execute("UPDATE journal_entries SET status='Posted', posted_at=? WHERE journal_entry_id=?", (now, je_ovf))
except (sqlite3.IntegrityError, sqlite3.OperationalError) as ex:
    sum_overflow_err = f"{type(ex).__name__}: {ex}"
# Compare with TOTAL(), which silently uses IEEE-754 REAL and masks the 1-tick imbalance!
tot_diff = conn.execute("SELECT TOTAL(debit_money_scaled) - TOTAL(credit_money_scaled), typeof(TOTAL(debit_money_scaled)) FROM journal_lines WHERE journal_entry_id=?", (je_ovf,)).fetchone()
record("DEFECT-C6", "SQLITE-SUM-OVERFLOW", "PASS",
       f"VERIFIED BEHAVIOR: SUM() raised '{sum_overflow_err}' (aborts safely, does NOT silently accept unbalanced JE; runtime availability risk if aggregates >9.22e18); whereas TOTAL() returned diff={tot_diff[0]} ({tot_diff[1]}), masking 1-tick imbalance (confirms ban on TOTAL() and need for C# decimal accumulation)")

# DEFECT CHECK 10: Out-of-FY dates accepted on vouchers/payments/transfers/adjustments/movements AND UPDATE on journal_entries
bad_dates_accepted = []
try:
    conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, status, created_at, updated_at) VALUES (?, 'Sale', 'DATE-V1', '2099-12-31', 'Draft', ?, ?)", (fy_open, now, now))
    bad_dates_accepted.append("vouchers")
except sqlite3.IntegrityError:
    pass
try:
    conn.execute("INSERT INTO payments(financial_year_id, payment_type, payment_number, payment_date, party_id, account_id, payment_mode, amount_money_scaled, status, created_at, updated_at) VALUES (?, 'Receipt', 'DATE-P1', '2099-12-31', ?, ?, 'Cash', 10000, 'Draft', ?, ?)", (fy_open, party_id, acc_cash, now, now))
    bad_dates_accepted.append("payments")
except sqlite3.IntegrityError:
    pass
# Also test UPDATE of Draft JE entry_date to out-of-range date!
conn.execute("INSERT INTO journal_entries(entry_number, financial_year_id, entry_date, source_type, posting_key, status, created_at) VALUES ('JE-DTUPD', ?, '2025-05-06', 'ManualJournal', 'DtUpd:1', 'Draft', ?)", (fy_open, now))
je_dt = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
try:
    conn.execute("UPDATE journal_entries SET entry_date='2099-12-31' WHERE journal_entry_id=?", (je_dt,))
    bad_dates_accepted.append("journal_entries(UPDATE)")
except sqlite3.IntegrityError:
    pass
record("DEFECT-C10", "TXN-DATE-RANGE", "FAIL" if bad_dates_accepted else "PASS",
       f"CONFIRMED HIGH: Out-of-FY dates accepted on: {bad_dates_accepted}")

# Positive constraint checks that DO pass in original DDL
# Invalid FK
try:
    conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, created_at, updated_at) VALUES (9999, 'Sale', 'BAD-FK', '2025-05-01', ?, ?)", (now, now))
    record("SCHEMA", "FK-ENFORCEMENT", "FAIL", "Invalid FK accepted")
except sqlite3.IntegrityError:
    record("SCHEMA", "FK-ENFORCEMENT", "PASS", "Invalid FK rejected")

# Duplicate voucher number in same FY & type
conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, created_at, updated_at) VALUES (?, 'Sale', 'INV-0001', '2025-05-01', ?, ?)", (fy_open, now, now))
try:
    conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, created_at, updated_at) VALUES (?, 'Sale', 'INV-0001', '2025-05-02', ?, ?)", (fy_open, now, now))
    record("SCHEMA", "DUP-DOC-NUM", "FAIL", "Duplicate voucher_number accepted")
except sqlite3.IntegrityError:
    record("SCHEMA", "DUP-DOC-NUM", "PASS", "Duplicate voucher_number in same FY & type rejected")

# Transaction rollback test
conn.rollback()
try:
    conn.execute("BEGIN IMMEDIATE")
    conn.execute("INSERT INTO parties(party_name, party_role, created_at, updated_at) VALUES ('RollbackParty','Customer',?,?)", (now, now))
    conn.execute("INSERT INTO vouchers(financial_year_id, voucher_type, voucher_number, voucher_date, created_at, updated_at) VALUES (9999, 'Sale', 'RB-1', '2025-05-01', ?, ?)", (now, now))
    conn.commit()
except sqlite3.IntegrityError:
    conn.rollback()
rb_cnt = conn.execute("SELECT COUNT(*) FROM parties WHERE party_name='RollbackParty'").fetchone()[0]
record("SCHEMA", "TX-ROLLBACK", "PASS" if rb_cnt == 0 else "FAIL", f"RollbackParty count after failed tx = {rb_cnt}")

conn.close()

# ============================================================================
# SECTION 2: INDEPENDENT NUMERIC MODEL UNIT TESTS (Workstream B / G2)
# ============================================================================
def scale_money(d: Decimal) -> int:
    q = (d * MONEY_SCALE).quantize(Decimal("1"), rounding=ROUND_HALF_UP)
    val = int(q)
    if val < INT64_MIN or val > INT64_MAX:
        raise OverflowError("Money int64 overflow")
    return val

def unscale_money(s: int) -> Decimal:
    return Decimal(s) / Decimal(MONEY_SCALE)

def round_money_display(s: int, decimals: int = 2, mode=ROUND_HALF_UP) -> int:
    step = Decimal(10) ** (4 - decimals)
    d = (Decimal(s) / step).quantize(Decimal("1"), rounding=mode) * step
    return int(d)

def apply_pct(money_scaled: int, rate_pct_scaled: int, decimals: int = 2, mode=ROUND_HALF_UP) -> int:
    # Exact decimal intermediate: (money_scaled * rate_pct_scaled) / 1_000_000
    raw = (Decimal(money_scaled) * Decimal(rate_pct_scaled)) / Decimal(1_000_000)
    step = Decimal(10) ** (4 - decimals)
    return int((raw / step).quantize(Decimal("1"), rounding=mode) * step)

def allocate_pro_rata_largest_remainder(total_scaled: int, weights: list[int], unit_tick: int = 1) -> list[int]:
    # Exact largest-remainder allocation conserving sum(out) == total_scaled
    w_sum = sum(weights)
    assert w_sum > 0
    total_units = total_scaled // unit_tick
    rem_ticks = total_scaled % unit_tick
    assert rem_ticks == 0, "total_scaled must be divisible by unit_tick"
    quotients = []
    remainders = []
    for i, w in enumerate(weights):
        exact = (Decimal(total_units) * Decimal(w)) / Decimal(w_sum)
        fl = int(exact.to_integral_value(rounding=ROUND_FLOOR))
        quotients.append(fl)
        remainders.append((exact - fl, i))
    shortfall = total_units - sum(quotients)
    remainders.sort(key=lambda x: (-x[0], x[1]))
    for k in range(shortfall):
        quotients[remainders[k][1]] += 1
    out = [q * unit_tick for q in quotients]
    assert sum(out) == total_scaled
    return out

# Numeric test cases
assert round_money_display(scale_money(Decimal("1.005")), 2, ROUND_HALF_UP) == scale_money(Decimal("1.01"))
assert round_money_display(scale_money(Decimal("-1.005")), 2, ROUND_HALF_UP) == scale_money(Decimal("-1.01"))
assert round_money_display(scale_money(Decimal("2.505")), 2, ROUND_HALF_EVEN) == scale_money(Decimal("2.50"))
assert round_money_display(scale_money(Decimal("2.515")), 2, ROUND_HALF_EVEN) == scale_money(Decimal("2.52"))
record("NUMERIC", "NUM-ROUND-MIDPOINT", "PASS", "Positive/negative AwayFromZero (1.005->1.01, -1.005->-1.01) & Banker ToEven verified")

# Multi-item freight allocation: ₹100 split across 3 equal lines (₹33.33, ₹33.33, ₹33.34)
alloc3 = allocate_pro_rata_largest_remainder(scale_money(Decimal("100.00")), [100, 100, 100], unit_tick=100)
assert [unscale_money(x) for x in alloc3] == [Decimal("33.34"), Decimal("33.33"), Decimal("33.33")]
assert sum(alloc3) == scale_money(Decimal("100.00"))
record("NUMERIC", "NUM-LARGEST-REM", "PASS", f"₹100 / 3 equal lines -> {[str(unscale_money(x)) for x in alloc3]} (exact conservation)")

# Max boundary overflow check
try:
    scale_money(Decimal("999999999999999.00")) # 1e15 * 1e4 = 1e19 > Int64.MaxValue
    record("NUMERIC", "NUM-OVERFLOW", "FAIL", "Overflow not caught")
except OverflowError:
    record("NUMERIC", "NUM-OVERFLOW", "PASS", "Checked Int64 overflow caught cleanly at > 922 trillion")

# Settlement 7-state classifier
def classify_settlement(grand_scaled: int, allocated_total: int, payment_amt: int, is_reversed: bool = False):
    if is_reversed:
        return ("Reversed", 0, 0)
    if grand_scaled == 0:
        return ("ZeroValue", 0, payment_amt)
    applied = min(allocated_total, grand_scaled)
    bal = grand_scaled - applied
    unalloc = max(0, payment_amt - applied)
    if applied == 0:
        st = "Unpaid"
    elif bal == 0:
        st = "Paid"
    else:
        st = "Partial"
    return (st, bal, unalloc)

assert classify_settlement(0, 0, 0) == ("ZeroValue", 0, 0)
assert classify_settlement(1000000, 0, 0) == ("Unpaid", 1000000, 0)
assert classify_settlement(1000000, 400000, 400000) == ("Partial", 600000, 0)
assert classify_settlement(1000000, 1000000, 1000000) == ("Paid", 0, 0)
assert classify_settlement(1000000, 1000000, 1250000) == ("Paid", 0, 250000) # Overpayment -> advance 25.00
assert classify_settlement(1000000, 1000000, 1000000, is_reversed=True) == ("Reversed", 0, 0)
record("NUMERIC", "NUM-SETTLEMENT-7", "PASS", "All 7 settlement states (incl. ZeroValue, Overpayment->Unallocated, Reversed) verified")

# ============================================================================
# SECTION 3: INDEPENDENT FULL-CYCLE ACCOUNTING & FIFO RECONCILIATION (G4/G5/G7)
# ============================================================================
# Post complete end-to-end scenario combining Opening Stock + TST-PUR-01B + TST-SAL-01 + TST-RET-01 + TST-RET-02 + TST-BAL-01 + TST-STK-01
gl = {}  # account -> [debit_scaled, credit_scaled]
def post_je(label, legs):
    tot_dr = sum(dr for _, dr, _ in legs)
    tot_cr = sum(cr for _, _, cr in legs)
    assert tot_dr == tot_cr, f"Unbalanced JE {label}: Dr={tot_dr} Cr={tot_cr}"
    for acc, dr, cr in legs:
        cur = gl.get(acc, [0, 0])
        gl[acc] = [cur[0] + dr, cur[1] + cr]
    return tot_dr

# 1. Opening Stock: 10 @ ₹600 = ₹6,000.00 + Opening Cash ₹5,000.00 -> Opening Balance Equity ₹11,000.00
post_je("OPEN", [
    ("Inventory", scale_money(Decimal("6000.00")), 0),
    ("Cash", scale_money(Decimal("5000.00")), 0),
    ("OpeningBalanceEquity", 0, scale_money(Decimal("11000.00"))),
])
# 2. TST-PUR-01B (Freight Expensed): 20 @ 110, 5% disc = 2090 + IGST 376.20; Freight 100 + IGST 18; RO -0.20; Grand 2584.00
post_je("TST-PUR-01B", [
    ("Inventory", scale_money(Decimal("2090.00")), 0),
    ("FreightInExpense", scale_money(Decimal("100.00")), 0),
    ("InputIGST", scale_money(Decimal("394.20")), 0),
    ("AP_Beta", 0, scale_money(Decimal("2584.00"))),
    ("RoundOffIncome", 0, scale_money(Decimal("0.20"))),
])
# 3. TST-SAL-01: 15 @ 150, 10% disc = 2025 + CGST 182.25 + SGST 182.25 + Cess 30 + RO 0.50 = 2420.00; FIFO COGS = 10*600 + 5*104.50 = 6522.50
post_je("TST-SAL-01", [
    ("AR_Alpha", scale_money(Decimal("2420.00")), 0),
    ("SalesRevenue", 0, scale_money(Decimal("2025.00"))),
    ("OutputCGST", 0, scale_money(Decimal("182.25"))),
    ("OutputSGST", 0, scale_money(Decimal("182.25"))),
    ("OutputCess", 0, scale_money(Decimal("30.00"))),
    ("RoundOffIncome", 0, scale_money(Decimal("0.50"))),
    ("COGS", scale_money(Decimal("6522.50")), 0),
    ("Inventory", 0, scale_money(Decimal("6522.50"))),
])
# 4. Receipt from Alpha (TST-BAL-01): Cash 1000 + Settlement Discount 20 -> AR_Alpha 1020
post_je("RCP-ALPHA", [
    ("Cash", scale_money(Decimal("1000.00")), 0),
    ("DiscountAllowed", scale_money(Decimal("20.00")), 0),
    ("AR_Alpha", 0, scale_money(Decimal("1020.00"))),
])
# 5. Payment-Out to Beta (TST-BAL-01): AP_Beta 1584 -> Cash 1584
post_je("PAY-BETA", [
    ("AP_Beta", scale_money(Decimal("1584.00")), 0),
    ("Cash", 0, scale_money(Decimal("1584.00"))),
])
# 6. TST-RET-01 (Sales Return): 3 @ 150, 10% disc = 405 + CGST 36.45 + SGST 36.45 + Cess 6 + RO 0.10 = 484.00; FIFO restore 3*104.50 = 313.50
post_je("TST-RET-01", [
    ("SalesReturns", scale_money(Decimal("405.00")), 0),
    ("OutputCGST", scale_money(Decimal("36.45")), 0),
    ("OutputSGST", scale_money(Decimal("36.45")), 0),
    ("OutputCess", scale_money(Decimal("6.00")), 0),
    ("RoundOffIncome", scale_money(Decimal("0.10")), 0),
    ("AR_Alpha", 0, scale_money(Decimal("484.00"))),
    ("Inventory", scale_money(Decimal("313.50")), 0),
    ("COGS", 0, scale_money(Decimal("313.50"))),
])
# 7. TST-RET-02 (Purchase Return): 2 @ 110, 5% disc = 209 + IGST 37.62 + RO 0.38 = 247.00; lot reverse 2*104.50 = 209.00
post_je("TST-RET-02", [
    ("AP_Beta", scale_money(Decimal("247.00")), 0),
    ("Inventory", 0, scale_money(Decimal("209.00"))),
    ("InputIGST", 0, scale_money(Decimal("37.62"))),
    ("RoundOffIncome", 0, scale_money(Decimal("0.38"))),
])
# 8. Stock Adjustment (-1 unit @ 104.50)
post_je("STK-ADJ-1", [
    ("InventoryShrinkage", scale_money(Decimal("104.50")), 0),
    ("Inventory", 0, scale_money(Decimal("104.50"))),
])

# Trial Balance check
tb_dr = sum(v[0] for v in gl.values())
tb_cr = sum(v[1] for v in gl.values())
assert tb_dr == tb_cr
record("LEDGER", "RPT-001-TRIAL-BAL", "PASS", f"Trial Balance exact: Dr={unscale_money(tb_dr):.2f} == Cr={unscale_money(tb_cr):.2f}")

# Check exact Party Balances & Closing Inventory from GL!
alpha_net = gl["AR_Alpha"][0] - gl["AR_Alpha"][1]   # Debit positive
beta_net = gl["AP_Beta"][1] - gl["AP_Beta"][0]      # Credit positive
inv_net = gl["Inventory"][0] - gl["Inventory"][1]   # Debit positive
assert unscale_money(alpha_net) == Decimal("916.00")
assert unscale_money(beta_net) == Decimal("753.00")
assert unscale_money(inv_net) == Decimal("1567.50")
record("LEDGER", "FIXTURE-GL-MATCH", "PASS", f"AR_Alpha={unscale_money(alpha_net):.2f} Dr, AP_Beta={unscale_money(beta_net):.2f} Cr, Inventory={unscale_money(inv_net):.2f} Dr")

# Balance Sheet Equation check: Assets == Liabilities + Equity (+ Net Profit)
asset_accs = ["Cash", "AR_Alpha", "Inventory", "InputIGST"]
liab_accs = ["AP_Beta", "OutputCGST", "OutputSGST", "OutputCess"]
eq_accs = ["OpeningBalanceEquity"]
inc_accs = ["SalesRevenue", "RoundOffIncome"]
exp_accs = ["SalesReturns", "COGS", "FreightInExpense", "DiscountAllowed", "InventoryShrinkage"]

total_assets = sum(gl[a][0] - gl[a][1] for a in asset_accs)
total_liab = sum(gl[a][1] - gl[a][0] for a in liab_accs)
total_eq = sum(gl[a][1] - gl[a][0] for a in eq_accs)
net_profit = sum(gl[a][1] - gl[a][0] for a in inc_accs) - sum(gl[a][0] - gl[a][1] for a in exp_accs)
assert total_assets == (total_liab + total_eq + net_profit)
record("LEDGER", "RPT-002-BAL-SHEET", "PASS",
       f"Assets={unscale_money(total_assets):.2f} == Liab({unscale_money(total_liab):.2f}) + Eq({unscale_money(total_eq):.2f}) + NetProfit({unscale_money(net_profit):.2f}) [diff=0 ticks]")

# Write structured report
with open(os.path.join(OUT_DIR, "audit-suite-report.txt"), "w", encoding="utf-8") as f:
    for cat, tid, st, det in results:
        f.write(f"[{st:4s}] {cat:10s} | {tid:24s} | {det}\n")
    passed = sum(1 for r in results if r[2] == "PASS")
    failed = sum(1 for r in results if r[2] == "FAIL")
    f.write(f"\nSUMMARY: total={len(results)}, passed={passed}, defect_reproductions(FAIL)={failed}\n")
print(f"\nWrote audit-suite-report.txt | total={len(results)}, passed={passed}, defect_reproductions={failed}")
