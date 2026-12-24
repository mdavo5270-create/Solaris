import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/stock_candle_sparkline.dart';

void main() {
  testWidgets('renders compact real candles and tolerates flat or empty data', (
    tester,
  ) async {
    final candles = [
      for (var index = 0; index < 60; index++)
        StockCandle(
          bucketStartTick: index,
          openMinor: 1200 + index,
          highMinor: 1220 + index,
          lowMinor: 1190 + index,
          closeMinor: index.isEven ? 1210 + index : 1195 + index,
          volume: index + 1,
        ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 120,
          height: 44,
          child: StockCandleSparkline(candles: candles),
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Graphique miniature des cours de l’action'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 120,
          height: 44,
          child: StockCandleSparkline(
            candles: [
              StockCandle(
                bucketStartTick: 0,
                openMinor: 100,
                highMinor: 100,
                lowMinor: 100,
                closeMinor: 100,
                volume: 0,
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 120,
          height: 44,
          child: StockCandleSparkline(candles: []),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
