import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/engine/account_balance_events.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';

void main() {
  test('computes portfolio wealth from current quotes with BigInt', () {
    const stock = StockDefinition(
      ticker: 'TEST',
      name: 'Société test',
      sector: 'Technologie',
      initialPriceMinor: 12500,
      totalShares: 100000,
      floatShares: 45000,
      dividendYieldBps: 250,
      betaBps: 10000,
      volatility: MarketVolatility.low,
      growth: false,
    );
    final providers = StocksProviders(_CountingStocksApi())
      ..quotes = [
        const StockQuote(stock: stock, priceMinor: 2000000000, change24hBps: 0),
      ]
      ..positions = [
        const StockPosition(
          stock: stock,
          quantity: 1000000000,
          averageCostMinor: 100,
        ),
      ];
    addTearDown(providers.dispose);

    expect(
      providers.portfolioMarketValueMinor,
      BigInt.from(2000000000000000000),
    );
  });

  test('does not reload market data when no game tick advanced', () async {
    final api = _CountingStocksApi();
    final providers = StocksProviders(api);
    addTearDown(providers.dispose);

    await providers.refresh();
    expect(api.quoteReads, 1);

    await providers.advanceMarket();
    expect(api.quoteReads, 1);

    api.ticksToAdvance = 1;
    await providers.advanceMarket();
    expect(api.quoteReads, 2);
  });

  test('catch-up refreshes account data even when no tick advanced', () async {
    final api = _CountingStocksApi();
    final providers = StocksProviders(api);
    addTearDown(providers.dispose);

    await providers.refresh();
    expect(api.quoteReads, 1);
    await providers.catchUp();

    expect(api.quoteReads, 2);
  });

  test('successful transfers publish account balance changes', () async {
    final api = _CountingStocksApi();
    final providers = StocksProviders(api);
    addTearDown(providers.dispose);
    final event = AccountBalanceEvents.stream.first;

    expect(await providers.deposit(100), isTrue);
    await expectLater(event, completes);
  });
}

class _CountingStocksApi implements StocksApi {
  int quoteReads = 0;
  int ticksToAdvance = 0;

  @override
  Future<int> advanceMarket() async => ticksToAdvance;

  @override
  Future<bool> depositToStocks(int amountMinor) async => true;

  @override
  Future<bool> withdrawFromStocks(int amountMinor) async => true;

  @override
  Future<int> getCheckingCashMinor() async => 100000;

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async => const [];

  @override
  Future<List<StockPosition>> getPositions() async => const [];

  @override
  Future<List<StockQuote>> getQuotes() async {
    quoteReads++;
    return const [];
  }

  @override
  Future<bool> isFavorite(String ticker) async => false;

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) async {}

  @override
  Future<int> getStocksCashMinor() async => 0;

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
