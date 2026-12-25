import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/data/stocks_dao.dart';

import 'support/market_fixture.dart';

void main() {
  final start = DateTime.utc(2026, 12, 20, 8);

  for (final (resolution, name, period) in [
    (CandleResolution.hourly, '1h', 72),
    (CandleResolution.daily, '1d', 1728),
  ]) {
    for (final startTick in [0, 200000]) {
      test(
        'historique $name complété après un rattrapage (tick $startTick)',
        () async {
          final config = realConfig();
          final catalog = realCatalog().take(2).toList();
          final db = await openMarket(
            catalog: catalog,
            config: config,
            currentTick: startTick,
            lastTickAt: start,
          );
          addTearDown(db.close);
          final dao = StocksDao(databaseProvider: () async => db);
          await dao.catchUp(
            catalog,
            config,
            start.add(Duration(seconds: 360 * config.tickSeconds)),
          );
          final stock = catalog.first;
          Future<List<Map<String, Object?>>> candles() => db.query(
            'stock_candles',
            where: 'ticker = ? AND timeframe = ?',
            whereArgs: [stock.ticker, name],
            orderBy: 'bucket_start_tick',
          );
          final recent = await candles();
          final target = name == '1h'
              ? config.retention1h
              : config.initialHistoryDays;
          expect(recent.length, lessThan(target));

          await dao.ensureCandleHistory(stock, config, resolution);
          final full = await candles();
          expect(full, hasLength(target));
          // Les bougies récentes ne sont pas réécrites.
          expect(full.sublist(full.length - recent.length), recent);
          // Série continue, raccordée à la première bougie existante.
          for (var i = 1; i < full.length; i++) {
            expect(
              (full[i]['bucket_start_tick']! as int) -
                  (full[i - 1]['bucket_start_tick']! as int),
              period,
            );
          }
          final joint = full.length - recent.length;
          expect(full[joint - 1]['close_minor'], recent.first['open_minor']);

          await dao.ensureCandleHistory(stock, config, resolution);
          expect(await candles(), full);
          expect(
            await dao.getCandles(stock.ticker, resolution),
            hasLength(target),
          );
        },
      );
    }
  }
}
