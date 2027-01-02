class DatabaseMigrationV17 {
  static const statements = <String>[
    '''
CREATE TABLE bank_company (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  status TEXT NOT NULL CHECK (status IN ('active', 'bankrupt', 'closed')),
  level INTEGER NOT NULL CHECK (level BETWEEN 1 AND 35),
  equity_minor INTEGER NOT NULL CHECK (equity_minor >= 0),
  deposits_minor INTEGER NOT NULL CHECK (deposits_minor >= 0),
  invested_minor INTEGER NOT NULL CHECK (invested_minor >= 0),
  year_profit_minor INTEGER NOT NULL DEFAULT 0,
  cycle_count INTEGER NOT NULL DEFAULT 0,
  total_paid_minor INTEGER NOT NULL DEFAULT 0,
  last_cycle_ms INTEGER NOT NULL,
  last_index_minor INTEGER NOT NULL DEFAULT 0,
  upgrade_end_ms INTEGER NOT NULL DEFAULT 0,
  last_new_deposits_minor INTEGER NOT NULL DEFAULT 0,
  last_credit_minor INTEGER NOT NULL DEFAULT 0,
  last_interest_minor INTEGER NOT NULL DEFAULT 0,
  last_tax_minor INTEGER NOT NULL DEFAULT 0,
  last_net_minor INTEGER NOT NULL DEFAULT 0
)''',
    '''
CREATE TABLE account_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL,
  balance_after_minor INTEGER NOT NULL CHECK (balance_after_minor >= 0),
  event_type TEXT NOT NULL,
  reference TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL,
  FOREIGN KEY (account_id) REFERENCES bank_accounts(id)
)''',
    'CREATE INDEX account_ledger_account_time ON account_ledger(account_id, created_at_ms, id)',
    "CREATE TRIGGER account_ledger_no_update BEFORE UPDATE ON account_ledger BEGIN SELECT RAISE(ABORT, 'account_ledger is append-only'); END",
    "CREATE TRIGGER account_ledger_no_delete BEFORE DELETE ON account_ledger BEGIN SELECT RAISE(ABORT, 'account_ledger is append-only'); END",
    '''
CREATE TABLE bank_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  event_type TEXT NOT NULL,
  amount_minor INTEGER NOT NULL CHECK (amount_minor >= 0),
  balance_after_minor INTEGER NOT NULL,
  note TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL
)''',
    "CREATE TRIGGER bank_ledger_no_update BEFORE UPDATE ON bank_ledger BEGIN SELECT RAISE(ABORT, 'bank_ledger is append-only'); END",
    "CREATE TRIGGER bank_ledger_no_delete BEFORE DELETE ON bank_ledger BEGIN SELECT RAISE(ABORT, 'bank_ledger is append-only'); END",
    '''
CREATE TABLE tax_periods (
  period_key TEXT PRIMARY KEY,
  starts_at_ms INTEGER NOT NULL,
  ends_at_ms INTEGER NOT NULL,
  due_at_ms INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('open', 'due', 'paid'))
)''',
    '''
CREATE TABLE taxable_income_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  source TEXT NOT NULL CHECK (source IN ('bank', 'stocks', 'realEstate', 'crypto', 'business', 'construction', 'holding')),
  reference TEXT NOT NULL,
  description TEXT NOT NULL,
  period_key TEXT NOT NULL,
  amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
  tax_rate_bps INTEGER NOT NULL CHECK (tax_rate_bps BETWEEN 0 AND 10000),
  tax_due_minor INTEGER NOT NULL CHECK (tax_due_minor >= 0),
  created_at_ms INTEGER NOT NULL,
  UNIQUE(source, reference),
  FOREIGN KEY (period_key) REFERENCES tax_periods(period_key)
)''',
    'CREATE INDEX taxable_income_source_time ON taxable_income_events(source, created_at_ms, id)',
    "CREATE TRIGGER taxable_income_events_no_update BEFORE UPDATE ON taxable_income_events BEGIN SELECT RAISE(ABORT, 'taxable_income_events is append-only'); END",
    "CREATE TRIGGER taxable_income_events_no_delete BEFORE DELETE ON taxable_income_events BEGIN SELECT RAISE(ABORT, 'taxable_income_events is append-only'); END",
    '''
CREATE TABLE tax_payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  period_key TEXT NOT NULL,
  account_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
  balance_after_minor INTEGER NOT NULL CHECK (balance_after_minor >= 0),
  created_at_ms INTEGER NOT NULL,
  FOREIGN KEY (period_key) REFERENCES tax_periods(period_key),
  FOREIGN KEY (account_id) REFERENCES bank_accounts(id)
)''',
    "CREATE TRIGGER tax_payments_no_update BEFORE UPDATE ON tax_payments BEGIN SELECT RAISE(ABORT, 'tax_payments is append-only'); END",
    "CREATE TRIGGER tax_payments_no_delete BEFORE DELETE ON tax_payments BEGIN SELECT RAISE(ABORT, 'tax_payments is append-only'); END",
    '''
CREATE TABLE tax_payment_allocations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  payment_id INTEGER NOT NULL,
  taxable_event_id INTEGER NOT NULL,
  amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
  FOREIGN KEY (payment_id) REFERENCES tax_payments(id),
  FOREIGN KEY (taxable_event_id) REFERENCES taxable_income_events(id)
)''',
    "CREATE TRIGGER tax_payment_allocations_no_update BEFORE UPDATE ON tax_payment_allocations BEGIN SELECT RAISE(ABORT, 'tax_payment_allocations is append-only'); END",
    "CREATE TRIGGER tax_payment_allocations_no_delete BEFORE DELETE ON tax_payment_allocations BEGIN SELECT RAISE(ABORT, 'tax_payment_allocations is append-only'); END",
  ];
}
