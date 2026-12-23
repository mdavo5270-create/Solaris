const cryptoPositionsTable = 'crypto_positions';

const createCryptoPositionsTable = '''
CREATE TABLE IF NOT EXISTS crypto_positions (
  symbol TEXT PRIMARY KEY,
  units INTEGER NOT NULL,
  cost_minor INTEGER NOT NULL
)''';
