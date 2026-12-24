import '../catalog/crypto_definition.dart';
import '../rules/execution/crypto_order_validator.dart';
import '../rules/execution/quote_lock.dart';
import '../rules/pricing/crypto_candles_builder.dart';

class CryptoQuote {
  const CryptoQuote({
    required this.asset,
    required this.priceMinor,
    required this.previousMinor,
    required this.availableUnits,
    required this.marketCapMinor,
    required this.favorite,
    required this.heldUnits,
    required this.costMinor,
    required this.valueMinor,
  });

  final CryptoAsset asset;
  final int priceMinor;

  /// Prix 24 heures plus tôt.
  final int previousMinor;
  final int availableUnits;
  final int marketCapMinor;
  final bool favorite;
  final int heldUnits;
  final int costMinor;
  final int valueMinor;
}

class CryptoSnapshot {
  const CryptoSnapshot({
    required this.checkingMinor,
    required this.cryptoMinor,
    required this.quotes,
    required this.owned,
  });

  final int checkingMinor;
  final int cryptoMinor;
  final List<CryptoQuote> quotes;

  /// Identifiants des skins et NFT possédés.
  final Set<String> owned;

  CryptoQuote quote(String symbol) =>
      quotes.firstWhere((q) => q.asset.symbol == symbol);

  List<CryptoQuote> get top3 =>
      ([...quotes]
            ..sort((a, b) => b.marketCapMinor.compareTo(a.marketCapMinor)))
          .take(3)
          .toList();
}

/// Détail chiffré d'un ordre.
class CryptoOrder {
  const CryptoOrder({
    required this.units,
    required this.subtotalMinor,
    required this.feesMinor,
    required this.totalMinor,
    required this.executionPriceMinor,
    required this.impactBps,
  });

  final int units;
  final int subtotalMinor;
  final int feesMinor;
  final int executionPriceMinor;
  final int impactBps;

  /// Achat : montant débité. Vente : montant net reçu.
  final int totalMinor;
}

abstract interface class CryptoApi {
  CryptoCatalog get catalog;
  DateTime now();

  Future<CryptoSnapshot> snapshot();
  Future<List<Candle>> candles(String symbol, CandleRange range);

  Future<CryptoResult> deposit(int amountMinor);
  Future<CryptoResult> withdraw(int amountMinor);

  Future<QuoteLock> lockQuote(String symbol);
  CryptoOrder previewBuy(QuoteLock lock, int amountMinor);
  CryptoOrder previewBuyUnits(QuoteLock lock, int units);
  CryptoOrder previewSell(QuoteLock lock, int units);
  Future<CryptoResult> buy(QuoteLock lock, int amountMinor);
  Future<CryptoResult> buyUnits(QuoteLock lock, int units);
  Future<CryptoResult> sell(QuoteLock lock, int units);
  Future<CryptoResult> buyCollectible(String id);
  Future<void> setFavorite(String symbol, bool favorite);
}
