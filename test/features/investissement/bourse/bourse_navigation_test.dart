import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/my_portfolio_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_detail_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_market_screen.dart';

void main() {
  final stock = StockDefinition(
    ticker: 'TEST',
    name: 'Société test',
    sector: 'Technologie',
    initialPriceMinor: 12500,
    totalShares: 100000,
    floatShares: 100000,
    dividendYieldBps: 250,
    betaBps: 11000,
    volatility: MarketVolatility.medium,
    growth: false,
  );
  final quote = StockQuote(stock: stock, priceMinor: 12500, change24hBps: 175);
  final position = StockPosition(
    stock: stock,
    quantity: 3,
    averageCostMinor: 11000,
  );

  testWidgets('market row opens its buy-only detail screen', (tester) async {
    final providers = StocksProviders(_FakeStocksApi(quote: quote));
    providers.quotes = [quote];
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
    await tester.tap(find.text('TEST').first);
    await tester.pumpAndSettle();

    expect(find.byType(StockDetailScreen), findsOneWidget);
    expect(find.text('L’entreprise'), findsOneWidget);
    expect(find.text('Acheter'), findsOneWidget);
    expect(find.text('Vendre'), findsNothing);
  });

  testWidgets('owned row opens a sell-only position detail', (tester) async {
    final providers = StocksProviders(_FakeStocksApi(quote: quote));
    providers.quotes = [quote];
    providers.positions = [position];
    addTearDown(providers.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MyPortfolioScreen(providers: providers)),
      ),
    );
    await tester.tap(find.text('TEST').first);
    await tester.pumpAndSettle();

    expect(find.byType(StockPositionDetailScreen), findsOneWidget);
    expect(find.text('Coût total'), findsOneWidget);
    expect(find.text('Ma part dans l’entreprise'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Vendre'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Vendre'), findsOneWidget);
    expect(find.text('Acheter'), findsNothing);
  });
}

class _FakeStocksApi implements StocksApi {
  _FakeStocksApi({required this.quote});

  final StockQuote quote;

  @override
  Future<int> getStocksCashMinor() async => 1000000;

  @override
  Future<int> getCheckingCashMinor() async => 2000000;

  @override
  Future<bool> depositToStocks(int amountMinor) async => true;

  @override
  Future<bool> withdrawFromStocks(int amountMinor) async => true;

  @override
  Future<List<StockQuote>> getQuotes() async => [quote];

  @override
  Future<List<StockPosition>> getPositions() async => const [];

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async => const [];

  @override
  Future<int> advanceMarket() async => 0;

  @override
  Future<OrderResult> buy(StockDefinition stock, int quantity) async =>
      OrderResult.filled;

  @override
  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
  ) async => OrderResult.filled;

  @override
  Future<OrderResult> sell(StockDefinition stock, int quantity) async =>
      OrderResult.filled;

  @override
  Future<OrderResult> sellAll(StockDefinition stock) async =>
      OrderResult.filled;
}
