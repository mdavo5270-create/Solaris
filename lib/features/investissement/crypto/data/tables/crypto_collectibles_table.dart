/// Inventaire du joueur : skins BERM et NFT acquis.
const cryptoCollectiblesTable = 'crypto_collectibles';

const createCryptoCollectiblesTable = '''
CREATE TABLE IF NOT EXISTS crypto_collectibles (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  price_minor INTEGER NOT NULL,
  acquired_at INTEGER NOT NULL
)''';
