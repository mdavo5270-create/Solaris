const cryptoFavoritesTable = 'crypto_favorites';

const createCryptoFavoritesTable = '''
CREATE TABLE IF NOT EXISTS crypto_favorites (
  symbol TEXT PRIMARY KEY
)''';
