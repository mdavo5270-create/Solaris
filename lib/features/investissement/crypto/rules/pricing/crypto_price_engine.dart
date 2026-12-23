import '../../catalog/crypto_definition.dart';
import 'crypto_candles_builder.dart';

/// Moteur déterministe, en entiers uniquement et identique sur mobile et web.
/// Une heure est découpée en [stepsPerHour] pas de 5 minutes.
class CryptoPriceEngine {
  const CryptoPriceEngine(this.seed);

  static const stepsPerHour = 12;
  static const _cycleHours = 24 * 45;

  final int seed;

  static int _mul32(int a, int b) =>
      (a * (b & 0xffff) + (((a * (b >>> 16)) & 0xffff) << 16)) & 0xffffffff;

  /// Bruit reproductible dans [-1 000 000, 1 000 000].
  int _noise(String symbol, int hour, int salt) {
    var h = (0x811c9dc5 ^ seed) & 0xffffffff;
    for (final value in [...symbol.codeUnits, hour, salt]) {
      h = _mul32((h ^ value) & 0xffffffff, 0x01000193);
    }
    h = _mul32((h ^ (h >>> 16)) & 0xffffffff, 0x7feb352d);
    h = _mul32((h ^ (h >>> 15)) & 0xffffffff, 0x846ca68b);
    h = (h ^ (h >>> 16)) & 0xffffffff;
    return h % 2000001 - 1000000;
  }

  /// Les [stepsPerHour] prix d'une heure ouverte à [open].
  List<int> hourPath(CryptoAsset asset, int hour, int open) {
    final symbol = asset.symbol;
    final base = asset.priceMinor;
    if (asset.stable) {
      final tick = base ~/ 1000 > 0 ? base ~/ 1000 : 1;
      return List.generate(stepsPerHour, (i) {
        final n = _noise(symbol, hour, i);
        return base + (n > 850000 ? tick : (n < -850000 ? -tick : 0));
      });
    }
    // Cycle triangulaire d'environ 45 jours + rappel vers le prix de base.
    final phase =
        (hour + _noise(symbol, 0, 99).abs() % _cycleHours) % _cycleHours;
    final drift = phase < _cycleHours ~/ 2 ? 500 : -500;
    final reversion = ((base - open) * 1000000 ~/ base) ~/ 300;
    final amplitude = asset.volatilityBps * 100;
    final returnPpm =
        _noise(symbol, hour, 100) * amplitude ~/ 1000000 + drift + reversion;
    final target = _bounded(base, open + open * returnPpm ~/ 1000000);
    return List.generate(stepsPerHour, (i) {
      if (i == stepsPerHour - 1) return target;
      final wiggle = _noise(symbol, hour, i) * amplitude ~/ 1000000 * 3 ~/ 10;
      return _bounded(
        base,
        open +
            (target - open) * (i + 1) ~/ stepsPerHour +
            open * wiggle ~/ 1000000,
      );
    });
  }

  int _bounded(int base, int price) {
    final low = base ~/ 8 > 0 ? base ~/ 8 : 1;
    return price.clamp(low, base * 8);
  }

  /// Bougie de l'heure après [steps] pas (12 = heure close).
  Candle candle(
    CryptoAsset asset,
    int hour,
    int open, {
    int steps = stepsPerHour,
  }) {
    final path = hourPath(asset, hour, open).sublist(0, steps);
    var high = open;
    var low = open;
    for (final p in path) {
      if (p > high) high = p;
      if (p < low) low = p;
    }
    final volume = (_noise(asset.symbol, hour, 101).abs() ~/ 100 + 500);
    return Candle(
      bucket: hour,
      openMinor: open,
      highMinor: high,
      lowMinor: low,
      closeMinor: path.last,
      volume: volume * steps ~/ stepsPerHour,
    );
  }
}
