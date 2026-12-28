class DatabaseMigrationV12 {
  static const statements = <String>[
    '''
CREATE TABLE business_companies (
  id TEXT PRIMARY KEY,
  category TEXT NOT NULL,
  name TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL,
  UNIQUE(category)
)''',
    '''
CREATE TABLE construction_companies (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  name TEXT NOT NULL,
  started_at_ms INTEGER NOT NULL,
  capitalization_minor INTEGER NOT NULL CHECK (capitalization_minor >= 0)
)''',
    '''
CREATE TABLE construction_inventory (
  resource_id TEXT PRIMARY KEY CHECK (resource_id IN ('builders', 'metal', 'wood', 'concrete')),
  quantity INTEGER NOT NULL CHECK (quantity >= 0)
)''',
    "INSERT INTO construction_inventory (resource_id, quantity) VALUES ('builders', 0), ('metal', 0), ('wood', 0), ('concrete', 0)",
    '''
CREATE TABLE construction_jobs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  building_id TEXT NOT NULL,
  started_at_ms INTEGER NOT NULL,
  ends_at_ms INTEGER NOT NULL CHECK (ends_at_ms > started_at_ms),
  cost_minor INTEGER NOT NULL CHECK (cost_minor > 0),
  sale_minor INTEGER NOT NULL CHECK (sale_minor > 0),
  profit_minor INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('building', 'sold'))
)''',
    '''
CREATE TABLE construction_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  event_type TEXT NOT NULL CHECK (event_type IN ('founding', 'resource_purchase', 'site_fee', 'sale', 'rename', 'closure_refund')),
  direction TEXT NOT NULL CHECK (direction IN ('debit', 'credit')),
  amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
  balance_after_minor INTEGER NOT NULL CHECK (balance_after_minor >= 0),
  resource_id TEXT NULL,
  quantity INTEGER NULL,
  job_id INTEGER NULL,
  created_at_ms INTEGER NOT NULL
)''',
    "CREATE TRIGGER construction_ledger_no_update BEFORE UPDATE ON construction_ledger BEGIN SELECT RAISE(ABORT, 'construction_ledger is append-only'); END",
    "CREATE TRIGGER construction_ledger_no_delete BEFORE DELETE ON construction_ledger BEGIN SELECT RAISE(ABORT, 'construction_ledger is append-only'); END",
    'CREATE INDEX construction_jobs_status_end ON construction_jobs(status, ends_at_ms)',
    'CREATE INDEX construction_ledger_event ON construction_ledger(event_type, created_at_ms)',
  ];
}
