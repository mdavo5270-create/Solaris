import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/migrations/database_migration_v3.dart';
import 'package:solaris/features/investissement/crypto/catalog/crypto_catalog_loader.dart';
import 'package:solaris/features/investissement/crypto/catalog/crypto_definition.dart';
import 'package:solaris/features/investissement/crypto/data/crypto_dao.dart';
import 'package:solaris/features/investissement/crypto/rules/execution/crypto_fees.dart';
import 'package:solaris/features/investissement/crypto/rules/execution/crypto_order_validator.dart';
import 'package:solaris/features/investissement/crypto/rules/pricing/crypto_candles_builder.dart';
import 'package:solaris/features/investissement/crypto/rules/pricing/crypto_price_engine.dart';
import 'package:solaris/features/investissement/crypto/ui/theme/crypto_theme.dart';
import 'package:solaris/features/investissement/crypto/ui/screens/crypto_detail_owned_screen.dart';

import 'crypto_test_support.dart';

void main() {
  test('les frais restent exacts sur un gros sous-total', () {
    const subtotalMinor = 9007199254740991;
    final expected =
        (BigInt.from(subtotalMinor) * BigInt.from(99) + BigInt.from(9999)) ~/
        BigInt.from(10000);

    expect(const CryptoFees().fee(subtotalMinor, 99), expected.toInt());
  });

  group('1. Déterminisme', () {
    test('60 pas par heure et régimes de marché multi-jours déterministes', () {
      expect(CryptoPriceEngine.stepsPerHour, 60);
      final a = CryptoPriceEngine(42);
      final b = CryptoPriceEngine(42);
      final regimes = [
        for (var day = 0; day < 3500; day += CryptoPriceEngine.regimeWindowDays)
          a.regimeAt(day * 24),
      ];
      expect(regimes, [
        for (var day = 0; day < 3500; day += CryptoPriceEngine.regimeWindowDays)
          b.regimeAt(day * 24),
      ]);
      expect(regimes.toSet(), hasLength(CryptoMarketRegime.values.length));
    });

    test('les rendements des actifs suivent le mouvement du Bitcoin', () async {
      final h = await openHarness(seed: 47);
      final bitcoin = h.service.catalog.asset('BTC');
      final correlated = h.service.catalog.asset('BNB');
      var aligned = 0;
      var observed = 0;
      for (var hour = 1; hour < 1000; hour++) {
        final btc = CryptoPriceEngine(47).hourlyReturnBps(bitcoin, hour);
        final other = CryptoPriceEngine(47).hourlyReturnBps(correlated, hour);
        if (btc == 0 || other == 0) continue;
        observed++;
        if ((btc > 0) == (other > 0)) aligned++;
      }
      expect(aligned, greaterThan(observed * 0.6));
    });

    test('même graine = mêmes prix et bougies OHLCV', () async {
      final a = await openHarness(seed: 42);
      final b = await openHarness(seed: 42);
      final c = await openHarness(seed: 43);
      for (final range in CandleRange.values) {
        final first = await a.service.candles('BTC', range);
        expect(first, isNotEmpty);
        expect(await b.service.candles('BTC', range), first);
        expect(await c.service.candles('BTC', range), isNot(first));
      }
    });

    test('historique compact garde le même cours de clôture', () async {
      final h = await openHarness(seed: 42);
      final asset = h.service.catalog.asset('BTC');
      const engine = CryptoPriceEngine(42);
      final detailed = engine.candle(asset, 120, asset.priceMinor);
      final compact = engine.candle(
        asset,
        120,
        asset.priceMinor,
        includeIntrahourDetails: false,
      );

      expect(compact.closeMinor, detailed.closeMinor);
      expect(compact.highMinor, greaterThanOrEqualTo(compact.closeMinor));
      expect(compact.lowMinor, lessThanOrEqualTo(compact.closeMinor));
    });

    test('indépendant de la fréquence de mise à jour', () async {
      final often = await openHarness(seed: 9);
      final once = await openHarness(seed: 9);
      await often.service.sync();
      await once.service.sync();
      for (var i = 0; i < 40; i++) {
        often.clock.advance(const Duration(minutes: 47));
        await often.service.sync();
      }
      once.clock.advance(const Duration(minutes: 47 * 40));
      for (final range in [CandleRange.week, CandleRange.all]) {
        expect(
          await often.service.candles('ETH', range),
          await once.service.candles('ETH', range),
        );
      }
    });

    test('bougies cohérentes et stablecoins à la parité', () async {
      final h = await openHarness();
      for (final symbol in ['BTC', 'SHIB', 'USDT']) {
        for (final c in await h.service.candles(symbol, CandleRange.all)) {
          expect(c.highMinor, greaterThanOrEqualTo(c.openMinor));
          expect(c.highMinor, greaterThanOrEqualTo(c.closeMinor));
          expect(c.lowMinor, lessThanOrEqualTo(c.openMinor));
          expect(c.lowMinor, lessThanOrEqualTo(c.closeMinor));
          if (symbol == 'USDT') expect(c.closeMinor, inInclusiveRange(99, 101));
        }
      }
    });
  });

  group('2. Étanchéité bancaire', () {
    test('solde initial 0, dépôt et retrait entre les deux comptes', () async {
      final h = await openHarness(checking: 10000);
      var s = await h.service.snapshot();
      expect(s.cryptoMinor, 0);

      expect((await h.service.deposit(6000)).isSuccess, isTrue);
      s = await h.service.snapshot();
      expect((s.checkingMinor, s.cryptoMinor), (4000, 6000));

      expect((await h.service.withdraw(1000)).isSuccess, isTrue);
      s = await h.service.snapshot();
      expect((s.checkingMinor, s.cryptoMinor), (5000, 5000));
      expect(await h.dao.balance('acc_stocks'), 0);

      final tooMuch = await h.service.deposit(5001);
      expect(tooMuch.failure, CryptoFailure.insufficientFunds);
      expect(tooMuch.missingMinor, 1);
      expect(
        (await h.service.withdraw(5001)).failure,
        CryptoFailure.insufficientFunds,
      );
      expect(
        (await h.service.deposit(-5)).failure,
        CryptoFailure.invalidAmount,
      );
      s = await h.service.snapshot();
      expect((s.checkingMinor, s.cryptoMinor), (5000, 5000));
    });
  });

  group('3. Achat refusé sans débit', () {
    test('solde insuffisant', () async {
      final h = await openHarness();
      await h.service.deposit(1000);
      final lock = await h.service.lockQuote('BTC');
      final result = await h.service.buy(lock, 5000);
      expect(result.failure, CryptoFailure.insufficientFunds);
      expect(result.missingMinor, 4000);
      expect((await h.service.snapshot()).cryptoMinor, 1000);
    });

    test('stock épuisé', () async {
      final h = await openHarness();
      await h.service.deposit(100000000);
      await h.service.sync();
      await h.dao.setAvailable('SOL', 0);
      final lock = await h.service.lockQuote('SOL');
      expect(
        (await h.service.buy(lock, 100000)).failure,
        CryptoFailure.stockExhausted,
      );
      expect((await h.service.snapshot()).cryptoMinor, 100000000);
    });

    test('lock de 30 s expiré', () async {
      final h = await openHarness();
      await h.service.deposit(100000);
      final lock = await h.service.lockQuote('DOT');
      h.clock.advance(const Duration(seconds: 30));
      expect(
        (await h.service.buy(lock, 50000)).failure,
        CryptoFailure.priceExpired,
      );
      expect((await h.service.snapshot()).cryptoMinor, 100000);
    });

    test('lock valide à 29 s et utilisable une seule fois', () async {
      final h = await openHarness();
      await h.service.deposit(100000);
      final lock = await h.service.lockQuote('DOT');
      h.clock.advance(const Duration(seconds: 29));
      expect((await h.service.buy(lock, 20000)).isSuccess, isTrue);
      expect(
        (await h.service.buy(lock, 20000)).failure,
        CryptoFailure.priceExpired,
      );
    });
  });

  test(
    'un achat par quantité exécute exactement les unités demandées',
    () async {
      final h = await openHarness();
      const depositMinor = 10000000;
      await h.service.deposit(depositMinor);
      final lock = await h.service.lockQuote('ETH');
      final asset = h.service.catalog.asset('ETH');
      final units = BigInt.from(10).pow(asset.decimals).toInt();
      final order = h.service.previewBuyUnits(lock, units);

      expect(order.units, units);
      expect(order.totalMinor, lessThanOrEqualTo(depositMinor));
      expect((await h.service.buyUnits(lock, units)).isSuccess, isTrue);

      final snapshot = await h.service.snapshot();
      expect(snapshot.quote('ETH').heldUnits, units);
      expect(snapshot.cryptoMinor, depositMinor - order.totalMinor);
    },
  );

  test(
    'un achat par montant incluant tout le solde réussit sans dépasser le budget',
    () async {
      const budgetMinor = 1000000;
      final h = await openHarness(checking: budgetMinor);
      await h.service.snapshot();
      expect((await h.service.deposit(budgetMinor)).isSuccess, isTrue);
      final lock = await h.service.lockQuote('USDT');
      final order = h.service.previewBuy(lock, budgetMinor);

      expect(order.units, greaterThan(0));
      expect(order.totalMinor, lessThanOrEqualTo(budgetMinor));
      expect((await h.service.buy(lock, budgetMinor)).isSuccess, isTrue);
      expect(
        (await h.service.snapshot()).cryptoMinor,
        budgetMinor - order.totalMinor,
      );
    },
  );

  group('4. Vente', () {
    test('limitée à la quantité détenue, met à jour stock et solde', () async {
      final h = await openHarness();
      await h.service.deposit(10000000);
      final initial = (await h.service.snapshot()).quote('ETH').availableUnits;
      final buyLock = await h.service.lockQuote('ETH');
      final order = h.service.previewBuy(buyLock, 1000000);
      expect((await h.service.buy(buyLock, 1000000)).isSuccess, isTrue);
      var s = await h.service.snapshot();
      expect(s.quote('ETH').heldUnits, order.units);
      expect(s.quote('ETH').availableUnits, initial - order.units);
      expect(s.cryptoMinor, 10000000 - order.totalMinor);

      final lock = await h.service.lockQuote('ETH');
      expect(
        (await h.service.sell(lock, order.units + 1)).failure,
        CryptoFailure.insufficientHoldings,
      );
      final before = s.cryptoMinor;
      final sale = h.service.previewSell(lock, order.units);
      await h.db.update(
        'crypto_positions',
        {'cost_minor': 1},
        where: 'symbol = ?',
        whereArgs: ['ETH'],
      );
      expect((await h.service.sell(lock, order.units)).isSuccess, isTrue);
      expect(
        await h.db.query(
          'taxable_income_events',
          where: 'source = ?',
          whereArgs: ['crypto'],
        ),
        isNotEmpty,
      );
      s = await h.service.snapshot();
      expect(s.cryptoMinor, before + sale.totalMinor);
      expect(s.quote('ETH').heldUnits, 0);
      expect(s.quote('ETH').costMinor, 0);
      expect(s.quote('ETH').availableUnits, initial);
    });

    group('Impact et horloge', () {
      test(
        'un gros ordre affiche un impact appliqué au prix d’exécution',
        () async {
          final h = await openHarness();
          await h.service.snapshot();
          await h.dao.setAvailable('BTC', 100000);
          final lock = await h.service.lockQuote('BTC');
          final small = h.service.previewBuyUnits(lock, 1000);
          final large = h.service.previewBuyUnits(lock, 100000);
          expect(large.impactBps, greaterThan(small.impactBps));
          expect(large.executionPriceMinor, greaterThan(lock.priceMinor));
        },
      );

      test(
        'un recul d’horloge ne change pas le cours et bloque les ordres',
        () async {
          final h = await openHarness();
          await h.service.snapshot();
          await h.service.deposit(10000000);
          final before = (await h.service.snapshot()).quote('BTC').priceMinor;
          final lock = await h.service.lockQuote('BTC');
          h.clock.now = h.clock.now.subtract(const Duration(minutes: 3));

          await h.service.sync();
          expect((await h.service.snapshot()).quote('BTC').priceMinor, before);
          expect(
            (await h.service.buy(lock, 500000)).failure,
            CryptoFailure.clockRollback,
          );
          await expectLater(
            h.service.lockQuote('BTC'),
            throwsA(isA<StateError>()),
          );
        },
      );
    });
  });

  test(
    'le slippage cumule les unités consommées pendant la même période',
    () async {
      final h = await openHarness();
      await h.service.deposit(100000000);
      final firstLock = await h.service.lockQuote('BTC');
      final units = 50;
      final firstPreview = h.service.previewBuyUnits(firstLock, units);
      expect((await h.service.buyUnits(firstLock, units)).isSuccess, isTrue);

      final secondLock = await h.service.lockQuote('BTC');
      final secondPreview = h.service.previewBuyUnits(secondLock, units);
      expect(
        secondPreview.impactBps,
        greaterThanOrEqualTo(firstPreview.impactBps),
      );
    },
  );

  group('5. NFT et skins', () {
    test('un skin BERM ne peut pas être payé avec le compte Crypto', () async {
      final h = await openHarness();
      await h.service.deposit(10000000);
      final before = (await h.service.snapshot()).cryptoMinor;
      final ledgerBefore = await h.db.query('crypto_ledger');

      final result = await h.service.buyCollectible('skin_berm_1');

      expect(result.failure, CryptoFailure.realMoneyUnavailable);
      expect((await h.service.snapshot()).cryptoMinor, before);
      expect(await h.db.query('crypto_ledger'), ledgerBefore);
      expect((await h.service.snapshot()).owned, isEmpty);
    });

    test('un NFT est payé en ETH et ne peut être acheté qu’une fois', () async {
      final h = await openHarness();
      await h.service.deposit(50000000);
      expect(
        (await h.service.buyCollectible('nft_1')).failure,
        CryptoFailure.insufficientHoldings,
      );
      final eth = h.service.catalog.asset('ETH');
      final lock = await h.service.lockQuote('ETH');
      expect(
        (await h.service.buyUnits(
          lock,
          BigInt.from(10).pow(eth.decimals).toInt(),
        )).isSuccess,
        isTrue,
      );
      final unitsBeforeNft = (await h.service.snapshot())
          .quote('ETH')
          .heldUnits;
      final liraBeforeNft = (await h.service.snapshot()).cryptoMinor;
      expect((await h.service.buyCollectible('nft_1')).isSuccess, isTrue);
      final after = (await h.service.snapshot()).quote('ETH').heldUnits;
      expect(
        (await h.service.buyCollectible('nft_1')).failure,
        CryptoFailure.alreadyOwned,
      );
      final s = await h.service.snapshot();
      expect(s.owned, {'nft_1'});
      expect(after, lessThan(unitsBeforeNft));
      expect(s.quote('ETH').heldUnits, after);
      expect(s.cryptoMinor, liraBeforeNft);
    });
  });

  group('6. Persistance', () {
    test('favoris et inventaire survivent à la réouverture', () async {
      final dir = await Directory.systemTemp.createTemp('crypto');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/solaris.db';
      final first = await openHarness(path: path);
      await first.service.setFavorite('QNT', true);
      await first.service.setFavorite('BTC', true);
      await first.service.setFavorite('BTC', false);
      await first.db.close();

      final second = await openHarness(path: path);
      final s = await second.service.snapshot();
      expect(s.quotes.where((q) => q.favorite).map((q) => q.asset.symbol), [
        'QNT',
      ]);
      await second.db.close();
    });
  });

  group('Catalogue et formats', () {
    final source = File('assets/catalogs/cryptos.json').readAsStringSync();

    test('contenu attendu', () {
      final catalog = const CryptoCatalogLoader().parse(source);
      expect(catalog.assets, hasLength(35));
      expect(catalog.collectibles, hasLength(7));
      expect(
        catalog.assets.where((a) => a.type == CryptoType.coin),
        hasLength(20),
      );
      expect(catalog.assets.where((a) => a.stable), hasLength(5));
      expect(
        catalog.assets.where((a) => a.type == CryptoType.token && !a.stable),
        hasLength(10),
      );
      expect(catalog.asset('BNB').btcBetaBps, 90);
      expect(catalog.asset('BTC').availableUnits, greaterThan(50000000000));
      expect(
        catalog.asset('BNB').availableUnits,
        catalog.asset('BNB').circulatingSupply *
            10 *
            BigInt.from(10).pow(catalog.asset('BNB').decimals).toInt() ~/
            100,
      );
      expect(CryptoDetailOwnedScreen.share(1250, 10000), '12,5 %');
    });

    test('met à niveau une fois le stock crypto déjà persisté', () async {
      final h = await openHarness();
      final btc = h.service.catalog.asset('BTC');
      final currentHour = h.clock.now.millisecondsSinceEpoch ~/ 3600000;
      const heldUnits = 200000000;
      await h.dao.saveMarket(
        MarketRow(
          symbol: btc.symbol,
          seed: 7,
          hour: currentHour,
          hourOpenMinor: btc.priceMinor,
          step: 1,
          priceMinor: btc.priceMinor,
          availableUnits: 500 * 100000000,
        ),
      );
      await h.dao.savePosition(btc.symbol, heldUnits, 1000);

      await h.service.sync();
      expect(
        (await h.service.snapshot()).quote('BTC').availableUnits,
        btc.availableUnits - heldUnits,
      );
      expect(await h.dao.catalogVersion(), 2);

      await h.dao.setAvailable(btc.symbol, 0);
      h.clock.advance(const Duration(minutes: 1));
      await h.service.sync();
      expect((await h.service.snapshot()).quote('BTC').availableUnits, 0);
    });

    test('rejette doublon, prix nul et stock négatif', () {
      for (final breakIt in <void Function(List<dynamic>)>[
        (a) => a.add(a.first),
        (a) => (a.first as Map)['priceMinor'] = 0,
        (a) => (a.first as Map)['availableUnits'] = -1,
      ]) {
        final json = jsonDecode(source) as Map<String, dynamic>;
        breakIt(json['assets'] as List);
        expect(
          () => const CryptoCatalogLoader().parse(jsonEncode(json)),
          throwsFormatException,
        );
      }
    });

    test('Top 3 par capitalisation', () async {
      final s = await (await openHarness()).service.snapshot();
      final caps = s.quotes.map((q) => q.marketCapMinor).toList()
        ..sort((a, b) => b.compareTo(a));
      expect(s.top3.map((q) => q.marketCapMinor), caps.take(3));
    });

    test('montants et quantités sans double', () {
      expect(lira(2740000), '27 400,00 L');
      expect(parseDecimal('12,5', 2), 1250);
      expect(parseDecimal('1.005', 2), isNull);
      expect(parseDecimal('abc', 2), isNull);
      expect(variationLabel(10050, 10000), '▲ +0.50%');
      expect(variationLabel(9900, 10000), '▼ -1.00%');
    });

    test('migration idempotente', () async {
      final h = await openHarness();
      await h.service.deposit(500);
      for (final statement in DatabaseMigrationV3.statements) {
        await h.db.execute(statement);
      }
      expect(await h.dao.balance('acc_crypto'), 500);
    });
  });
}
