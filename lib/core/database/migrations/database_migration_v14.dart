class DatabaseMigrationV14 {
  static const statements = <String>[
    '''
CREATE TABLE holding_state (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  name TEXT NOT NULL,
  current_stage INTEGER NOT NULL CHECK (current_stage BETWEEN 0 AND 5),
  status TEXT NOT NULL CHECK (status IN ('en_cours', 'en_pause', 'active', 'cloturee')),
  stage_started_at_ms INTEGER NOT NULL,
  stage_ends_at_ms INTEGER,
  pause_started_at_ms INTEGER,
  reserved_budget_minor INTEGER NOT NULL CHECK (reserved_budget_minor >= 0),
  remaining_reserve_minor INTEGER NOT NULL CHECK (remaining_reserve_minor >= 0),
  cash_minor INTEGER NOT NULL CHECK (cash_minor >= 0),
  realized_gains_minor INTEGER NOT NULL DEFAULT 0 CHECK (realized_gains_minor >= 0),
  realized_losses_minor INTEGER NOT NULL DEFAULT 0 CHECK (realized_losses_minor >= 0),
  fees_minor INTEGER NOT NULL DEFAULT 0 CHECK (fees_minor >= 0),
  dividends_total_minor INTEGER NOT NULL DEFAULT 0 CHECK (dividends_total_minor >= 0),
  acquisition_cost_minor INTEGER NOT NULL DEFAULT 0 CHECK (acquisition_cost_minor >= 0),
  created_at_ms INTEGER NOT NULL,
  updated_at_ms INTEGER NOT NULL
)''',
    '''
CREATE TABLE holding_targets (
  ticker TEXT PRIMARY KEY,
  rank INTEGER NOT NULL UNIQUE CHECK (rank BETWEEN 1 AND 40),
  total_shares INTEGER NOT NULL CHECK (total_shares > 0),
  float_shares INTEGER NOT NULL CHECK (float_shares >= 0),
  min_required_shares INTEGER NOT NULL CHECK (min_required_shares >= 0),
  already_owned_shares INTEGER NOT NULL CHECK (already_owned_shares >= 0),
  ref_price_minor INTEGER NOT NULL CHECK (ref_price_minor > 0),
  acquired_cost_minor INTEGER NOT NULL DEFAULT 0 CHECK (acquired_cost_minor >= 0),
  status TEXT NOT NULL CHECK (status IN ('en_attente', 'scelle')),
  sealed_at_ms INTEGER
)''',
    '''
CREATE TABLE holding_sealed_positions (
  ticker TEXT PRIMARY KEY,
  sealed_at_ms INTEGER NOT NULL
)''',
    '''
CREATE TABLE holding_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  event_type TEXT NOT NULL,
  direction TEXT NOT NULL CHECK (direction IN ('debit', 'credit', 'information')),
  amount_minor INTEGER NOT NULL CHECK (amount_minor >= 0),
  balance_after_minor INTEGER NOT NULL,
  ticker TEXT,
  note TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL
)''',
    "CREATE INDEX holding_targets_status_rank ON holding_targets(status, rank)",
    "CREATE INDEX holding_ledger_event_time ON holding_ledger(event_type, created_at_ms)",
    "CREATE TRIGGER holding_ledger_no_update BEFORE UPDATE ON holding_ledger BEGIN SELECT RAISE(ABORT, 'holding_ledger is append-only'); END",
    "CREATE TRIGGER holding_ledger_no_delete BEFORE DELETE ON holding_ledger BEGIN SELECT RAISE(ABORT, 'holding_ledger is append-only'); END",
    "CREATE TRIGGER holding_targets_no_update AFTER UPDATE ON holding_targets WHEN OLD.ticker != NEW.ticker OR OLD.rank != NEW.rank OR OLD.total_shares != NEW.total_shares OR OLD.float_shares != NEW.float_shares OR OLD.min_required_shares != NEW.min_required_shares OR OLD.already_owned_shares != NEW.already_owned_shares OR OLD.ref_price_minor != NEW.ref_price_minor BEGIN SELECT RAISE(ABORT, 'holding target snapshot is immutable'); END",
    "CREATE TRIGGER holding_targets_no_delete BEFORE DELETE ON holding_targets BEGIN SELECT RAISE(ABORT, 'holding target snapshot is immutable'); END",
  ];
}
