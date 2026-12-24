import '../../catalog/crypto_definition.dart';
import 'crypto_candles_builder.dart';

enum CryptoMarketRegime {
  accumulation(2),
  bull(12),
  euphoria(30),
  bear(-12),
  capitulation(-30);

  const CryptoMarketRegime(this.hourlyDriftBps);

  final int hourlyDriftBps;
}

/// Marché reproductible : les fenêtres de régime durent plusieurs jours et
/// tous les calculs de prix restent en entiers.
class CryptoPriceEngine {
  const CryptoPriceEngine(this.seed);

  static const stepsPerHour = 60;
  static const regimeWindowDays = 7;
  static const _ppm = 1000000;
  static const _bps = 10000;

  final int seed;

  static int _mul32(int a, int b) =>
      (a * (b & 0xffff) + (((a * (b >>> 16)) & 0xffff) << 16)) & 0xffffffff;

  int _hash(String symbol, int period, int salt) {
    var h = (0x811c9dc5 ^ seed) & 0xffffffff;
    for (final value in [...symbol.codeUnits, period, salt]) {
      h = _mul32((h ^ value) & 0xffffffff, 0x01000193);
    }
    h = _mul32((h ^ (h >>> 16)) & 0xffffffff, 0x7feb352d);
    h = _mul32((h ^ (h >>> 15)) & 0xffffffff, 0x846ca68b);
    return (h ^ (h >>> 16)) & 0xffffffff;
  }

  /// Bruit reproductible dans [-1 000 000, 1 000 000].
  int _noise(String symbol, int period, int salt) =>
      _hash(symbol, period, salt) % 2000001 - 1000000;

  CryptoMarketRegime regimeAt(int hour) {
    final window = (hour ~/ 24) ~/ regimeWindowDays;
    final index = _hash('REGIME', window, 0) % CryptoMarketRegime.values.length;
    return CryptoMarketRegime.values[index];
  }

  int _clusterBps(int hour) =>
      7000 + _hash('VOLATILITY', hour ~/ 24, 1) % 23001;

  int _btcReturnBps(int hour) {
    final regime = regimeAt(hour);
    final clusteredNoise =
        _noise('BTC', hour, 2) * 60 * _clusterBps(hour) ~/ (_ppm * _bps);
    final shockHash = _hash('BTC_SHOCK', hour, 3);
    final shock = shockHash % 997 == 0
        ? (shockHash.isEven ? 1 : -1) * 60 * 8
        : 0;
    return (regime.hourlyDriftBps + clusteredNoise + shock).clamp(-1500, 1500);
  }

  /// Rendement horaire en points de base, avec composante BTC corrélée.
  int hourlyReturnBps(CryptoAsset asset, int hour) {
    if (asset.stable) return 0;
    final common = _btcReturnBps(hour) * asset.btcBetaBps ~/ 100;
    if (asset.symbol == 'BTC') return common;
    final idiosyncratic =
        _noise(asset.symbol, hour, 4) *
        asset.volatilityBps *
        _clusterBps(hour) ~/
        (_ppm * _bps * 4);
    final shockHash = _hash(asset.symbol, hour, 5);
    final shock = shockHash % 1499 == 0
        ? (shockHash.isEven ? 1 : -1) * asset.volatilityBps * 5
        : 0;
    return (common + idiosyncratic + shock).clamp(-2500, 2500);
  }

  /// Prix des [stepsPerHour] pas d'une heure ouverte à [open].
  List<int> hourPath(CryptoAsset asset, int hour, int open) {
    if (asset.stable) return List<int>.filled(stepsPerHour, asset.priceMinor);

    final target = hourlyCloseMinor(asset, hour, open);
    return List.generate(stepsPerHour, (index) {
      if (index == stepsPerHour - 1) return target;
      final progress = (index + 1) * 10000 ~/ stepsPerHour;
      final wiggleBps =
          _noise(asset.symbol, hour * stepsPerHour + index, 6) *
          asset.volatilityBps *
          _clusterBps(hour) ~/
          (_ppm * _bps * 8);
      return _bounded(
        asset.priceMinor,
        open + (target - open) * progress ~/ 10000 + open * wiggleBps ~/ _bps,
      );
    });
  }

  int hourlyCloseMinor(CryptoAsset asset, int hour, int openMinor) {
    if (asset.stable) return asset.priceMinor;
    final changeBps = hourlyReturnBps(asset, hour);
    return _bounded(
      asset.priceMinor,
      openMinor + openMinor * changeBps ~/ _bps,
    );
  }

  int _bounded(int base, int price) {
    final minimum = base ~/ 8 > 0 ? base ~/ 8 : 1;
    return price.clamp(minimum, base * 8);
  }

  /// Bougie horaire après [steps] pas (60 = heure close).
  Candle candle(
    CryptoAsset asset,
    int hour,
    int open, {
    int steps = stepsPerHour,
    bool includeIntrahourDetails = true,
  }) {
    if (!includeIntrahourDetails) {
      final close = hourlyCloseMinor(asset, hour, open);
      final high = open > close ? open : close;
      final low = open < close ? open : close;
      final amplitude = high - low;
      final averagePrice = (open + close) ~/ 2;
      final volume = amplitude == 0 || averagePrice <= 0
          ? 0
          : (BigInt.from(asset.availableUnits) *
                    BigInt.from(amplitude) ~/
                    BigInt.from(averagePrice) ~/
                    BigInt.from(200))
                .toInt();
      return Candle(
        bucket: hour,
        openMinor: open,
        highMinor: high,
        lowMinor: low,
        closeMinor: close,
        volume: volume,
      );
    }

    final count = steps.clamp(1, stepsPerHour);
    final path = hourPath(asset, hour, open).sublist(0, count);
    var high = open;
    var low = open;
    for (final price in path) {
      if (price > high) high = price;
      if (price < low) low = price;
    }
    final amplitude = high - low;
    final averagePrice = (open + path.last) ~/ 2;
    final volume = amplitude == 0 || averagePrice <= 0
        ? 0
        : (BigInt.from(asset.availableUnits) *
                  BigInt.from(amplitude) ~/
                  BigInt.from(averagePrice) ~/
                  BigInt.from(200))
              .toInt();
    return Candle(
      bucket: hour,
      openMinor: open,
      highMinor: high,
      lowMinor: low,
      closeMinor: path.last,
      volume: volume * count ~/ stepsPerHour,
    );
  }
}
