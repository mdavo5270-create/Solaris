import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../rules/pricing/crypto_candles_builder.dart';
import '../theme/crypto_theme.dart';

/// Chandeliers, volume, moyenne mobile (7) et prix actuel.
class CryptoCandleChart extends StatelessWidget {
  const CryptoCandleChart({
    super.key,
    required this.candles,
    this.height = 230,
    this.compact = false,
  });

  final List<Candle> candles;
  final double height;

  /// Vignette de l'accueil : bougies seules.
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Graphique en chandeliers',
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CandlePainter(
          candles,
          compact,
          DefaultTextStyle.of(context).style.fontFamily,
        ),
      ),
    ),
  );
}

class _CandlePainter extends CustomPainter {
  _CandlePainter(this.candles, this.compact, this.fontFamily);

  final String? fontFamily;

  final List<Candle> candles;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty) return;
    final width = size.width - (compact ? 0 : 48);
    var low = candles.map((c) => c.lowMinor).reduce(math.min);
    var high = candles.map((c) => c.highMinor).reduce(math.max);
    final margin = math.max(1, (high - low) ~/ 20);
    low -= margin;
    high += margin;
    final top = compact ? 2.0 : 6.0;
    final bottom = size.height - (compact ? 2.0 : 46.0);
    double y(num price) =>
        bottom - (price - low) / (high - low) * (bottom - top);

    if (!compact) {
      final grid = Paint()
        ..color = CryptoColors.grid
        ..strokeWidth = 1;
      for (var i = 0; i < 6; i++) {
        final price = high - (high - low) * i ~/ 5;
        _dashed(canvas, Offset(0, y(price)), Offset(width, y(price)), grid);
        _label(canvas, _axis(price), Offset(width + 5, y(price) - 6));
      }
      for (var i = 0; i <= 6; i++) {
        final x = width * i / 6;
        _dashed(canvas, Offset(x, 0), Offset(x, size.height - 2), grid);
      }
    }

    final slot = width / candles.length;
    final body = math.max(1.0, math.min(slot * 0.65, 8.0));
    final maxVolume = math.max(
      1,
      candles.map((c) => c.volume).reduce(math.max),
    );
    final average = Path();
    for (var i = 0; i < candles.length; i++) {
      final c = candles[i];
      final x = slot * (i + 0.5);
      final color = c.closeMinor >= c.openMinor
          ? CryptoColors.up
          : CryptoColors.down;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(x, y(c.highMinor)),
        Offset(x, y(c.lowMinor)),
        paint,
      );
      final a = y(c.openMinor);
      final b = y(c.closeMinor);
      canvas.drawRect(
        Rect.fromLTWH(
          x - body / 2,
          math.min(a, b),
          body,
          math.max(1, (a - b).abs()),
        ),
        paint,
      );
      if (compact) continue;
      final volume = 42 * c.volume / maxVolume;
      canvas.drawRect(
        Rect.fromLTWH(x - body / 2, size.height - 2 - volume, body, volume),
        Paint()..color = color.withValues(alpha: 0.35),
      );
      final from = math.max(0, i - 6);
      final window = candles.sublist(from, i + 1);
      final mean =
          window.fold<int>(0, (sum, v) => sum + v.closeMinor) / window.length;
      i == 0 ? average.moveTo(x, y(mean)) : average.lineTo(x, y(mean));
    }
    if (compact) return;

    canvas.drawPath(
      average,
      Paint()
        ..color = CryptoColors.warning
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    final last = candles.last;
    final color = last.closeMinor >= last.openMinor
        ? CryptoColors.up
        : CryptoColors.down;
    final level = y(last.closeMinor);
    _dashed(
      canvas,
      Offset(0, level),
      Offset(width, level),
      Paint()
        ..color = color
        ..strokeWidth = 1,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(width, level - 8, 48, 16),
        const Radius.circular(2),
      ),
      Paint()..color = color,
    );
    _label(
      canvas,
      _axis(last.closeMinor),
      Offset(width + 3, level - 6),
      color: const Color(0xFF0B1512),
    );
  }

  String _axis(int minor) {
    final text = lira(minor).replaceFirst(' Lira', '');
    return minor >= 100000 ? text.substring(0, text.length - 3) : text;
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at, {
    Color color = const Color(0xFF8D8F8A),
  }) {
    TextPainter(
        text: TextSpan(
          text: text,
          style: cryptoText(9, color: color).copyWith(fontFamily: fontFamily),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )
      ..layout(maxWidth: 45)
      ..paint(canvas, at)
      ..dispose();
  }

  void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    final length = (to - from).distance;
    final step = (to - from) / length;
    for (var d = 0.0; d < length; d += 5) {
      canvas.drawLine(
        from + step * d,
        from + step * math.min(d + 2, length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CandlePainter old) => old.candles != candles;
}
