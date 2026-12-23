const cryptoMarketStateTable = 'crypto_market_state';

const createCryptoMarketStateTable = '''
CREATE TABLE IF NOT EXISTS crypto_market_state (
  symbol TEXT PRIMARY KEY,
  seed INTEGER NOT NULL,
  hour INTEGER NOT NULL,
  hour_open_minor INTEGER NOT NULL,
  step INTEGER NOT NULL,
  price_minor INTEGER NOT NULL,
  available_units INTEGER NOT NULL
)''';
