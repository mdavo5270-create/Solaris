/// Hachage 32 bits reproductible, identique sur mobile et web.
abstract final class MarketRandom {
  static int _mul(int a, int b) =>
      (a * (b & 0xffff) + (((a * (b >>> 16)) & 0xffff) << 16)) & 0xffffffff;

  /// Empreinte d'un texte, à mettre en cache par l'appelant.
  static int key(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      h = _mul((h ^ unit) & 0xffffffff, 0x01000193);
    }
    return h;
  }

  static int next(int seed, int key, int tick, [int salt = 0]) {
    var h = (seed ^ key) & 0xffffffff;
    h = _mul((h ^ tick) & 0xffffffff, 0x7feb352d);
    h = _mul((h ^ (h >>> 15) ^ salt) & 0xffffffff, 0x846ca68b);
    h = _mul((h ^ (h >>> 16)) & 0xffffffff, 0x45d9f3b);
    return (h ^ (h >>> 16)) & 0x7fffffff;
  }

  /// Entier dans [-10 000, 10 000].
  static int signed(int seed, int key, int tick, [int salt = 0]) =>
      next(seed, key, tick, salt) % 20001 - 10000;
}
