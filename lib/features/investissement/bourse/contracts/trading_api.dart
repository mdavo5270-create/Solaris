import '../rules/analysis/indicators.dart';
import '../rules/market/macro_model.dart';
import '../rules/market/market_session.dart';
import '../rules/market/order_book.dart';
import '../rules/orders/order_rules.dart';
import 'stocks_api.dart';

class OrderRequest {
  const OrderRequest({
    required this.ticker,
    required this.side,
    required this.type,
    required this.quantity,
    this.tif = TimeInForce.gtc,
    this.limitMinor,
    this.stopMinor,
  });

  final String ticker;
  final OrderSide side;
  final OrderType type;
  final int quantity;
  final TimeInForce tif;
  final int? limitMinor;
  final int? stopMinor;
}

class OrderPreview {
  const OrderPreview({
    this.subtotalMinor = 0,
    this.feesMinor = 0,
    this.slippageMinor = 0,
    this.reservedCashMinor = 0,
    this.reservedShares = 0,
    this.totalMinor = 0,
    this.cappedProfitLossMinor = 0,
    this.error,
  });

  final int subtotalMinor;
  final int feesMinor;

  /// Coût de l'écart au cours affiché (spread et impact).
  final int slippageMinor;
  final int reservedCashMinor;
  final int reservedShares;

  /// Achat : montant débité ou bloqué. Vente : net estimé.
  final int totalMinor;
  final int cappedProfitLossMinor;
  final OrderResult? error;
}

class StockOrder {
  const StockOrder({
    required this.id,
    required this.ticker,
    required this.side,
    required this.type,
    required this.tif,
    required this.status,
    required this.quantity,
    required this.filled,
    required this.reservedCashMinor,
    required this.reservedShares,
    required this.filledGrossMinor,
    required this.createdTick,
    required this.updatedAtMs,
    this.limitMinor,
    this.stopMinor,
    this.failReason,
  });

  final int id;
  final String ticker;
  final OrderSide side;
  final OrderType type;
  final TimeInForce tif;
  final OrderStatus status;
  final int quantity;
  final int filled;
  final int reservedCashMinor;
  final int reservedShares;
  final int filledGrossMinor;
  final int createdTick;
  final int updatedAtMs;
  final int? limitMinor;
  final int? stopMinor;
  final String? failReason;

  int? get averagePriceMinor => filled == 0 ? null : filledGrossMinor ~/ filled;
}

class MarketNews {
  const MarketNews({
    required this.tick,
    required this.title,
    required this.summary,
    required this.severityBps,
    this.ticker,
    this.sectorGroup,
  });

  final int tick;
  final String title;
  final String summary;
  final int severityBps;
  final String? ticker;
  final String? sectorGroup;
}

class MarketOverview {
  const MarketOverview({required this.macro, required this.session});

  final MacroSnapshot macro;
  final TradingSession session;
}

/// Fonctions avancées, en complément de [StocksApi].
abstract interface class TradingApi {
  Future<OrderPreview> preview(OrderRequest request);

  /// Quantité maximale acceptée ; [budgetMinor] limite un achat au marché.
  Future<int> maxQuantity(OrderRequest request, {int? budgetMinor});
  Future<OrderResult> placeOrder(OrderRequest request);
  Future<bool> cancelOrder(int id);
  Future<List<StockOrder>> getOrders();
  Future<OrderBook> getOrderBook(String ticker);
  Future<List<MarketNews>> getNews({
    String? ticker,
    String? sectorGroup,
    int limit = 40,
  });
  Future<MarketOverview> getOverview();
  Future<Fundamentals> getFundamentals(String ticker);
}
