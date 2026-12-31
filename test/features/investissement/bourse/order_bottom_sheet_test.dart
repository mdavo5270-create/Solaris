import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/format/money_format.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/trading_api.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/order_bottom_sheet.dart';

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
  final expectedSevenShareTotal = formatLira(
    const FillCalculator()
        .buy(stock: stock, midMinor: quote.priceMinor, quantity: 7)
        .totalMinor,
  );

  testWidgets(
    'buy quantity uses a numeric field and max fills affordable shares',
    (tester) async {
      final api = _FakeStocksApi(quote: quote);
      final providers = StocksProviders(api)
        ..quotes = [quote]
        ..stocksCashMinor = 100000;
      addTearDown(providers.dispose);
      await _openSheet(tester, providers, stock);

      expect(find.text('Nombre total de parts'), findsOneWidget);
      expect(find.byIcon(Icons.add), findsNothing);
      await tester.tap(find.text('MAX · 7 parts'));
      await tester.pump();

      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('order-quantity-field')),
            )
            .controller
            ?.text,
        '7',
      );
      expect(find.text(expectedSevenShareTotal), findsOneWidget);
      await tester.tap(find.text('Confirmer l’achat'));
      await tester.pumpAndSettle();
      expect(api.lastBuyQuantity, 7);
    },
  );

  testWidgets('buy amount max fills the amount and shows estimated shares', (
    tester,
  ) async {
    final api = _FakeStocksApi(quote: quote);
    final providers = StocksProviders(api)
      ..quotes = [quote]
      ..stocksCashMinor = 100000;
    addTearDown(providers.dispose);
    await _openSheet(tester, providers, stock);

    await tester.tap(find.text('Montant'));
    await tester.pump();
    await tester.tap(find.text('MAX · 1 000,00 Lira'));
    await tester.pump();

    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('order-amount-field')))
          .controller
          ?.text,
      '1000.00',
    );
    expect(find.text('7 parts estimées'), findsOneWidget);
    expect(find.text(expectedSevenShareTotal), findsOneWidget);
    await tester.tap(find.text('Confirmer l’achat'));
    await tester.pumpAndSettle();
    expect(api.lastBuyAmountMinor, 100000);
  });

  testWidgets('sell Max is inside the field and updates the total live', (
    tester,
  ) async {
    final api = _FakeStocksApi(quote: quote);
    final providers = StocksProviders(api)
      ..quotes = [quote]
      ..positions = [
        StockPosition(stock: stock, quantity: 5, averageCostMinor: 10000),
      ];
    addTearDown(providers.dispose);
    await _openSheet(tester, providers, stock, side: OrderSide.sell);

    expect(find.text('Tout vendre'), findsNothing);
    final field = find.byKey(const ValueKey('order-quantity-field'));
    final max = find.byKey(const ValueKey('sell-max-button'));
    expect(tester.getRect(field).contains(tester.getRect(max).center), isTrue);

    await tester.enterText(field, '1');
    await tester.pump();
    final calculator = FillCalculator();
    final oneShare = calculator.sell(
      stock: stock,
      midMinor: quote.priceMinor,
      quantity: 1,
    );
    expect(
      find.text(formatLira(oneShare.grossMinor - oneShare.feesMinor)),
      findsOneWidget,
    );

    await tester.tap(max);
    await tester.pump();
    expect(tester.widget<TextField>(field).controller?.text, '5');
    final fiveShares = calculator.sell(
      stock: stock,
      midMinor: quote.priceMinor,
      quantity: 5,
    );
    expect(
      find.text(formatLira(fiveShares.grossMinor - fiveShares.feesMinor)),
      findsOneWidget,
    );
    await tester.tap(find.text('Confirmer la vente'));
    await tester.pumpAndSettle();
    expect(api.lastSellQuantity, 5);
  });

  testWidgets('warns about capped profit before confirming a sale', (
    tester,
  ) async {
    final api = _CappedTradingApi(quote: quote);
    final providers = StocksProviders(api)
      ..quotes = [quote]
      ..positions = [
        StockPosition(stock: stock, quantity: 5, averageCostMinor: 10000),
      ];
    addTearDown(providers.dispose);
    await _openSheet(tester, providers, stock, side: OrderSide.sell);

    expect(
      find.textContaining('de bénéfice ne seront pas crédités'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}

Future<void> _openSheet(
  WidgetTester tester,
  StocksProviders providers,
  StockDefinition stock, {
  OrderSide side = OrderSide.buy,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => OrderBottomSheet(
                  providers: providers,
                  stock: stock,
                  side: side,
                ),
              ),
              child: const Text('Ouvrir ordre'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Ouvrir ordre'));
  await tester.pumpAndSettle();
}

class _FakeStocksApi implements StocksApi {
  _FakeStocksApi({required this.quote});

  final StockQuote quote;
  int? lastBuyQuantity;
  int? lastBuyAmountMinor;
  int? lastSellQuantity;

  @override
  Future<int> getStocksCashMinor() async => 100000;

  @override
  Future<int> getCheckingCashMinor() async => 200000;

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
  Future<bool> isFavorite(String ticker) async => false;

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) async {}

  @override
  Future<int> advanceMarket() async => 0;

  @override
  Future<OrderResult> buy(StockDefinition stock, int quantity) async {
    lastBuyQuantity = quantity;
    return OrderResult.filled;
  }

  @override
  Future<OrderResult> buyForAmount(
    StockDefinition stock,
    int amountMinor,
  ) async {
    lastBuyAmountMinor = amountMinor;
    return OrderResult.filled;
  }

  @override
  Future<OrderResult> sell(StockDefinition stock, int quantity) async {
    lastSellQuantity = quantity;
    return OrderResult.filled;
  }

  @override
  Future<OrderResult> sellAll(StockDefinition stock) async =>
      OrderResult.filled;
}

class _CappedTradingApi extends _FakeStocksApi implements TradingApi {
  _CappedTradingApi({required super.quote});

  @override
  Future<int> maxQuantity(OrderRequest request, {int? budgetMinor}) async => 5;

  @override
  Future<OrderPreview> preview(OrderRequest request) async =>
      const OrderPreview(
        subtotalMinor: 12500,
        feesMinor: 100,
        totalMinor: 12400,
        cappedProfitLossMinor: 12345,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
