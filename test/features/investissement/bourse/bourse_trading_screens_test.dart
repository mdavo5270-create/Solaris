import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/contracts/trading_api.dart';
import 'package:solaris/features/investissement/bourse/rules/market/macro_model.dart';
import 'package:solaris/features/investissement/bourse/rules/market/market_session.dart';
import 'package:solaris/features/investissement/bourse/rules/market/order_book.dart';
import 'package:solaris/features/investissement/bourse/rules/orders/order_rules.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/orders_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_market_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/market_header.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/order_book_view.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/order_bottom_sheet.dart';

StockDefinition _stock(String ticker, String group) => StockDefinition(
  ticker: ticker,
  name: 'Société $ticker',
  sector: 'Test',
  sectorGroup: group,
  initialPriceMinor: 12500,
  totalShares: 2000000,
  floatShares: 1000000,
  dividendYieldBps: 200,
  betaBps: 100,
  volatility: MarketVolatility.medium,
  growth: false,
);

final _tech = _stock('TECH', 'Technologie');
final _bank = _stock('BANK', 'Finance');

StocksProviders _providers(_Api api) => StocksProviders(api)
  ..quotes = [
    StockQuote(stock: _tech, priceMinor: 12500, change24hBps: 10),
    StockQuote(stock: _bank, priceMinor: 9000, change24hBps: -10),
  ]
  ..stocksCashMinor = 1000000;

void main() {
  testWidgets('marché : filtre par secteur et recherche', (tester) async {
    final providers = _providers(_Api());
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockMarketScreen(
            providers: providers,
            sector: 'Tous',
            sort: 'Variation',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('TECH')), findsOneWidget);
    expect(find.byKey(const ValueKey('BANK')), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Finance'));
    await tester.pump();
    expect(find.byKey(const ValueKey('TECH')), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Tout'));
    await tester.enterText(find.byKey(const ValueKey('market-search')), 'tech');
    await tester.pump();
    expect(find.byKey(const ValueKey('TECH')), findsOneWidget);
    expect(find.byKey(const ValueKey('BANK')), findsNothing);
  });

  testWidgets('marché : le bandeau macro et actualité est absent', (
    tester,
  ) async {
    final api = _Api();
    final providers = _providers(api);
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockMarketScreen(
            providers: providers,
            sector: 'Tous',
            sort: 'Variation',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MarketHeader), findsOneWidget);
    expect(find.textContaining('Surchauffe'), findsNothing);
    expect(find.textContaining('Séance asiatique'), findsNothing);
    expect(find.textContaining('dépasse les attentes'), findsNothing);
    expect(api.overviewCalls, 0);
    expect(api.newsCalls, 0);
  });

  testWidgets('carnet : 10 niveaux et écart', (tester) async {
    final book = await _Api().getOrderBook('TECH');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderBookView(book: book)),
      ),
    );
    expect(find.textContaining('Écart :'), findsOneWidget);
    expect(find.textContaining('Lira'), findsNWidgets(10));
  });

  testWidgets('ticket : un achat limite est transmis', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => OrderBottomSheet(
                  providers: providers,
                  stock: _tech,
                  side: OrderSide.buy,
                ),
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Stop-Loss'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Limite'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('order-price-field')),
      '100',
    );
    await tester.enterText(
      find.byKey(const ValueKey('order-quantity-field')),
      '1',
    );
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Confirmer l’achat');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(api.placed?.type, OrderType.limit);
    expect(api.placed?.limitMinor, 10000);
    expect(api.placed?.quantity, 1);
  });

  testWidgets('ticket : contrôles espacés et libellé au-dessus du champ', (
    tester,
  ) async {
    final providers = _providers(_Api());
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => OrderBottomSheet(
                  providers: providers,
                  stock: _tech,
                  side: OrderSide.buy,
                ),
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    final typeButton = tester.getRect(find.text('Limite'));
    final modeButton = tester.getRect(find.text('Quantité'));
    final label = tester.getRect(find.text('Nombre de parts'));
    final field = tester.getRect(
      find.byKey(const ValueKey('order-quantity-field')),
    );
    final max = tester.getRect(find.byKey(const ValueKey('order-max-button')));
    expect(modeButton.top - typeButton.bottom, greaterThanOrEqualTo(8));
    expect(label.bottom, lessThanOrEqualTo(field.top));
    expect((max.center.dy - field.center.dy).abs(), lessThanOrEqualTo(8));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('order-quantity-field')))
          .decoration!
          .hintText,
      '0',
    );
  });

  testWidgets('ordres : annulation puis historique', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(home: OrdersScreen(providers: providers)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cancel-1')));
    await tester.pumpAndSettle();
    expect(find.text('Aucun ordre en attente.'), findsOneWidget);
    await tester.tap(find.text('Historique'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Annulé'), findsOneWidget);
  });
}

class _Api implements StocksApi, TradingApi {
  OrderRequest? placed;
  OrderStatus status = OrderStatus.pending;
  int overviewCalls = 0;
  int newsCalls = 0;

  @override
  Future<List<StockQuote>> getQuotes() async => [
    StockQuote(stock: _tech, priceMinor: 12500, change24hBps: 10),
  ];

  @override
  Future<List<StockPosition>> getPositions() async => const [];

  @override
  Future<int> getStocksCashMinor() async => 1000000;

  @override
  Future<int> getCheckingCashMinor() async => 0;

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async => const [];

  @override
  Future<MarketOverview> getOverview() async {
    overviewCalls++;
    return const MarketOverview(
      macro: MacroSnapshot(
        regime: MarketRegime.expansion,
        policyRateBps: 300,
        inflationBps: 200,
        sentimentBps: 0,
        tick: 1,
      ),
      session: TradingSession.european,
    );
  }

  @override
  Future<List<MarketNews>> getNews({
    String? ticker,
    String? sectorGroup,
    int limit = 40,
  }) async {
    newsCalls++;
    return const [];
  }

  @override
  Future<OrderBook> getOrderBook(String ticker) async => OrderBook.generate(
    stock: _tech,
    midMinor: 12500,
    seed: 1,
    tick: 1,
    session: TradingSession.european,
  );

  @override
  Future<OrderPreview> preview(OrderRequest request) async => OrderPreview(
    totalMinor: 10000,
    error: request.type == OrderType.limit && request.limitMinor == null
        ? OrderResult.invalidPrice
        : null,
  );

  @override
  Future<OrderResult> placeOrder(OrderRequest request) async {
    placed = request;
    return OrderResult.placed;
  }

  @override
  Future<bool> cancelOrder(int id) async {
    status = OrderStatus.cancelled;
    return true;
  }

  @override
  Future<List<StockOrder>> getOrders() async => [
    StockOrder(
      id: 1,
      ticker: 'TECH',
      side: OrderSide.buy,
      type: OrderType.limit,
      tif: TimeInForce.gtc,
      status: status,
      quantity: 3,
      filled: 0,
      reservedCashMinor: 0,
      reservedShares: 0,
      filledGrossMinor: 0,
      createdTick: 1,
      updatedAtMs: 0,
      limitMinor: 10000,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
