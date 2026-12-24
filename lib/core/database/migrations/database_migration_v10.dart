class DatabaseMigrationV10 {
  static const statements = <String>[
    '''
CREATE TABLE patrimoine_owned_items (
  id TEXT PRIMARY KEY,
  item_id TEXT NOT NULL,
  category TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('vehicle','collection')),
  purchase_price_cents INTEGER NOT NULL,
  purchased_at INTEGER NOT NULL,
  sold_at INTEGER NULL,
  sale_price_cents INTEGER NULL
)''',
    '''
CREATE TABLE patrimoine_ledger (
  id TEXT PRIMARY KEY,
  item_id TEXT NOT NULL,
  owned_item_id TEXT NOT NULL,
  event_type TEXT NOT NULL CHECK (event_type IN ('BUY','SELL')),
  amount_cents INTEGER NOT NULL,
  balance_after_cents INTEGER NOT NULL,
  created_at INTEGER NOT NULL
)''',
    'CREATE INDEX idx_patrimoine_owned_category ON patrimoine_owned_items(category, sold_at)',
    'CREATE INDEX idx_patrimoine_owned_item ON patrimoine_owned_items(item_id, sold_at)',
    "CREATE UNIQUE INDEX idx_patrimoine_unique_collection ON patrimoine_owned_items(item_id) WHERE kind = 'collection' AND sold_at IS NULL",
    // Le journal est en ajout seul : toute réécriture est refusée par SQLite.
    '''
CREATE TRIGGER trg_patrimoine_ledger_no_update
BEFORE UPDATE ON patrimoine_ledger
BEGIN SELECT RAISE(ABORT, 'patrimoine_ledger est en ajout seul'); END''',
    '''
CREATE TRIGGER trg_patrimoine_ledger_no_delete
BEFORE DELETE ON patrimoine_ledger
BEGIN SELECT RAISE(ABORT, 'patrimoine_ledger est en ajout seul'); END''',
  ];
}
