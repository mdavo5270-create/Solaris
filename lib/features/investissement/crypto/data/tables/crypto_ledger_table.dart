const cryptoLedgerTable = 'crypto_ledger';

const createCryptoLedgerTable = '''
CREATE TABLE IF NOT EXISTS crypto_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,
  ref TEXT,
  units INTEGER NOT NULL,
  price_minor INTEGER NOT NULL,
  fees_minor INTEGER NOT NULL,
  total_minor INTEGER NOT NULL,
  created_at INTEGER NOT NULL
)''';
