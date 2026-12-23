import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/crypto/catalog/crypto_catalog_loader.dart';
import 'package:solaris/features/investissement/crypto/data/crypto_dao.dart';
import 'package:solaris/features/investissement/crypto/rules/execution/crypto_order_validator.dart';
import 'package:solaris/features/investissement/crypto/rules/pricing/crypto_candles_builder.dart';
import 'package:solaris/features/investissement/crypto/ui/theme/crypto_theme.dart';

import 'crypto_test_support.dart';

void main() {
  group('1. Déterminisme', () {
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
      expect(result.missingMinor, greaterThan(4000));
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
      expect((await h.service.sell(lock, order.units)).isSuccess, isTrue);
      s = await h.service.snapshot();
      expect(s.cryptoMinor, before + sale.totalMinor);
      expect(s.quote('ETH').heldUnits, 0);
      expect(s.quote('ETH').costMinor, 0);
      expect(s.quote('ETH').availableUnits, initial);
    });
  });

  group('5. NFT et skins', () {
    test('un NFT ne peut être acheté qu’une fois', () async {
      final h = await openHarness();
      expect(
        (await h.service.buyCollectible('nft_1')).failure,
        CryptoFailure.insufficientFunds,
      );
      await h.service.deposit(50000000);
      expect((await h.service.buyCollectible('nft_1')).isSuccess, isTrue);
      final after = (await h.service.snapshot()).cryptoMinor;
      expect(
        (await h.service.buyCollectible('nft_1')).failure,
        CryptoFailure.alreadyOwned,
      );
      final s = await h.service.snapshot();
      expect(s.owned, {'nft_1'});
      expect(s.cryptoMinor, after);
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
      expect(catalog.assets, hasLength(20));
      expect(catalog.collectibles, hasLength(7));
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
      expect(lira(2740000), '₤ 27,400.00');
      expect(parseDecimal('12,5', 2), 1250);
      expect(parseDecimal('1.005', 2), isNull);
      expect(parseDecimal('abc', 2), isNull);
      expect(variationLabel(10050, 10000), '▲ +0.50%');
      expect(variationLabel(9900, 10000), '▼ -1.00%');
    });

    test('migration idempotente', () async {
      final h = await openHarness();
      await h.service.deposit(500);
      await CryptoSchema.migrate(h.db);
      expect(await h.dao.balance('acc_crypto'), 500);
    });
  });
}
