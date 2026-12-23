import 'dart:math' as math;

class Candle {
  const Candle({
    required this.bucket,
    required this.openMinor,
    required this.highMinor,
    required this.lowMinor,
    required this.closeMinor,
    required this.volume,
  });

  /// Heure ou jour depuis l'epoch, selon la résolution.
  final int bucket;
  final int openMinor;
  final int highMinor;
  final int lowMinor;
  final int closeMinor;
  final int volume;

  /// Fusionne avec une bougie postérieure.
  Candle merge(Candle next) => Candle(
    bucket: bucket,
    openMinor: openMinor,
    highMinor: math.max(highMinor, next.highMinor),
    lowMinor: math.min(lowMinor, next.lowMinor),
    closeMinor: next.closeMinor,
    volume: volume + next.volume,
  );

  Candle withBucket(int value) => Candle(
    bucket: value,
    openMinor: openMinor,
    highMinor: highMinor,
    lowMinor: lowMinor,
    closeMinor: closeMinor,
    volume: volume,
  );

  @override
  bool operator ==(Object other) =>
      other is Candle &&
      other.bucket == bucket &&
      other.openMinor == openMinor &&
      other.highMinor == highMinor &&
      other.lowMinor == lowMinor &&
      other.closeMinor == closeMinor &&
      other.volume == volume;

  @override
  int get hashCode =>
      Object.hash(bucket, openMinor, highMinor, lowMinor, closeMinor, volume);
}

enum CandleRange {
  day('1 j', 'h', 24, 1),
  week('1 sem', 'h', 168, 4),
  month('1 mois', 'h', 720, 12),
  sixMonths('6 mois', 'd', 182, 3),
  year('1 an', 'd', 365, 6),
  all('Tout', 'd', null, null);

  const CandleRange(this.label, this.resolution, this.span, this.group);

  final String label;
  final String resolution;

  /// Nombre de bougies sources couvertes (null : tout l'historique).
  final int? span;

  /// Bougies sources par bougie affichée.
  final int? group;
}

class CryptoCandlesBuilder {
  const CryptoCandlesBuilder();

  static const maxCandles = 60;

  /// [source] est triée ; le regroupement part de la bougie la plus récente.
  List<Candle> build(List<Candle> source, CandleRange range) {
    if (source.isEmpty) return const [];
    final span = range.span;
    final kept = span == null || source.length <= span
        ? source
        : source.sublist(source.length - span);
    final group = range.group ?? (kept.length / maxCandles).ceil();
    final result = <Candle>[];
    var start = 0;
    var end = kept.length % group;
    if (end == 0) end = group;
    while (start < kept.length) {
      result.add(kept.sublist(start, end).reduce((a, b) => a.merge(b)));
      start = end;
      end += group;
    }
    return result;
  }
}
