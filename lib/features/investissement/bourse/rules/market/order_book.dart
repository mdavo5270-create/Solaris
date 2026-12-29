import '../../catalog/stock_definition.dart';
import 'int_math.dart';
import 'market_random.dart';
import 'market_session.dart';

class BookLevel {
  const BookLevel(this.priceMinor, this.shares);

  final int priceMinor;
  final int shares;
}

/// Résultat du balayage du carnet par un ordre.
class BookWalk {
  const BookWalk({
    required this.shares,
    required this.grossMinor,
    required this.worstPriceMinor,
  });

  final int shares;
  final int grossMinor;
  final int worstPriceMinor;
}

/// Carnet L2 synthétique à 5 niveaux, jamais stocké : il est reconstruit à
/// l'identique à partir de la graine, du tick et du cours.
class OrderBook {
  const OrderBook({
    required this.midMinor,
    required this.floatShares,
    required this.bids,
    required this.asks,
  });

  static const depthLevels = 5;

  factory OrderBook.generate({
    required StockDefinition stock,
    required int midMinor,
    required int seed,
    required int tick,
    required TradingSession session,
    int volatilityBps = 16,
  }) {
    final key = MarketRandom.key(stock.ticker);
    final float = stock.floatShares;
    final sizeSpread = float > 2000000
        ? 6
        : float > 1000000
        ? 8
        : float > 500000
        ? 12
        : 18;
    final halfBps = sizeSpread * session.spreadPct ~/ 100 + volatilityBps ~/ 8;
    final stepBps = halfBps ~/ 2 + 2;

    List<BookLevel> side(int direction, int salt) {
      var previous = midMinor;
      final levels = <BookLevel>[];
      for (var i = 0; i < depthLevels; i++) {
        final bps = halfBps + stepBps * i;
        var price = midMinor + direction * mulDiv(midMinor, bps, 10000);
        // Au moins un centime entre deux niveaux, et jamais sous 1 centime.
        if (direction > 0 && price <= previous) price = previous + 1;
        if (direction < 0 && price >= previous) price = previous - 1;
        if (price < 1) price = 1;
        previous = price;
        final draw = MarketRandom.next(seed, key, tick, salt + i) % 8;
        final shares = mulDiv(
          float,
          (4 + draw + i) * session.volumePct,
          1000000,
        );
        levels.add(BookLevel(price, shares < 1 ? 1 : shares));
      }
      return levels;
    }

    return OrderBook(
      midMinor: midMinor,
      floatShares: float,
      bids: side(-1, 40),
      asks: side(1, 60),
    );
  }

  final int midMinor;
  final int floatShares;
  final List<BookLevel> bids;
  final List<BookLevel> asks;

  int get spreadBps =>
      mulDiv(asks.first.priceMinor - bids.first.priceMinor, 10000, midMinor);

  /// Parts disponibles sans dépasser [limitMinor], après [consumed] déjà
  /// échangées pendant ce tick.
  int sharesWithin({
    required bool buy,
    required int limitMinor,
    int consumed = 0,
  }) {
    var total = 0;
    for (final level in buy ? asks : bids) {
      final acceptable = buy
          ? level.priceMinor <= limitMinor
          : level.priceMinor >= limitMinor;
      if (!acceptable) break;
      total += level.shares;
    }
    return total > consumed ? total - consumed : 0;
  }

  /// Consomme le carnet. Au-delà des 5 niveaux, l'impact reste linéaire en
  /// proportion du flottant ; à la vente le prix ne descend pas sous 1 centime.
  BookWalk walk({required bool buy, required int shares, int consumed = 0}) {
    var skip = consumed;
    var left = shares;
    var gross = 0;
    var worst = buy ? asks.first.priceMinor : bids.first.priceMinor;
    for (final level in buy ? asks : bids) {
      if (left <= 0) break;
      var available = level.shares;
      if (skip >= available) {
        skip -= available;
        continue;
      }
      available -= skip;
      skip = 0;
      final taken = left < available ? left : available;
      gross += mulDiv(taken, level.priceMinor, 1);
      worst = level.priceMinor;
      left -= taken;
    }
    if (left > 0) {
      final edge = (buy ? asks : bids).last.priceMinor;
      final float = floatShares > 0 ? floatShares : 1;
      final middle = mulDiv(edge, skip + left ~/ 2, float);
      final last = mulDiv(edge, skip + left, float);
      var price = buy ? edge + middle : edge - middle;
      var end = buy ? edge + last : edge - last;
      if (price < 1) price = 1;
      if (end < 1) end = 1;
      gross += mulDiv(left, price, 1);
      worst = end;
    }
    return BookWalk(shares: shares, grossMinor: gross, worstPriceMinor: worst);
  }
}
