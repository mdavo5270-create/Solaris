class DatabaseMigrationV15 {
  static const statements = <String>[
    '''
CREATE TABLE debug_account_credit_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  account_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
  balance_after_minor INTEGER NOT NULL CHECK (balance_after_minor > 0),
  event_type TEXT NOT NULL CHECK (event_type = 'debug_credit'),
  note TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  FOREIGN KEY (account_id) REFERENCES bank_accounts(id)
)''',
    'CREATE INDEX debug_account_credit_account_time ON debug_account_credit_ledger(account_id, created_at)',
    "CREATE TRIGGER debug_account_credit_ledger_no_update BEFORE UPDATE ON debug_account_credit_ledger BEGIN SELECT RAISE(ABORT, 'debug_account_credit_ledger is append-only'); END",
    "CREATE TRIGGER debug_account_credit_ledger_no_delete BEFORE DELETE ON debug_account_credit_ledger BEGIN SELECT RAISE(ABORT, 'debug_account_credit_ledger is append-only'); END",
  ];
}
