class DatabaseMigrationV3 {
  static const statements = <String>[
    '''
CREATE TABLE IF NOT EXISTS crypto_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,
  ref TEXT,
  units INTEGER NOT NULL,
  price_minor INTEGER NOT NULL,
  fees_minor INTEGER NOT NULL,
  total_minor INTEGER NOT NULL,
  created_at INTEGER NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS crypto_positions (
  symbol TEXT PRIMARY KEY,
  units INTEGER NOT NULL,
  cost_minor INTEGER NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS crypto_candles (
  symbol TEXT NOT NULL,
  resolution TEXT NOT NULL,
  bucket INTEGER NOT NULL,
  open_minor INTEGER NOT NULL,
  high_minor INTEGER NOT NULL,
  low_minor INTEGER NOT NULL,
  close_minor INTEGER NOT NULL,
  volume INTEGER NOT NULL,
  PRIMARY KEY (symbol, resolution, bucket)
)''',
    'CREATE INDEX IF NOT EXISTS idx_crypto_candles_lookup ON crypto_candles(symbol, resolution, bucket DESC)',
    '''
CREATE TABLE IF NOT EXISTS crypto_favorites (
  symbol TEXT PRIMARY KEY
)''',
    '''
CREATE TABLE IF NOT EXISTS crypto_collectibles (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  price_minor INTEGER NOT NULL,
  acquired_at INTEGER NOT NULL
)''',
    '''
CREATE TABLE IF NOT EXISTS crypto_market_state (
  symbol TEXT PRIMARY KEY,
  seed INTEGER NOT NULL,
  hour INTEGER NOT NULL,
  hour_open_minor INTEGER NOT NULL,
  step INTEGER NOT NULL,
  price_minor INTEGER NOT NULL,
  available_units INTEGER NOT NULL
)''',
    'DELETE FROM crypto_market_state',
    'DELETE FROM crypto_candles',
    "INSERT OR IGNORE INTO bank_accounts (id, balance_minor) VALUES ('acc_crypto', 0)",
  ];
}
