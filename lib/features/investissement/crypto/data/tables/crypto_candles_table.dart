const cryptoCandlesTable = 'crypto_candles';

/// resolution : 'h' (horaire) ou 'd' (journalière).
const createCryptoCandlesTable = '''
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
)''';
