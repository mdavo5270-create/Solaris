import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/format/money_format.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/my_portfolio_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_detail_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_market_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/price_candle_chart.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/stock_candle_sparkline.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';
import 'package:solaris/features/wallet/ui/wallet_home_screen.dart';
import 'package:solaris/features/wallet/ui/wallet_widgets.dart';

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

  testWidgets('market rows keep the price and historical sparkline visible', (
    tester,
  ) async {
    final api = _FakeStocksApi(
      quote: quote,
      candles: const [
        StockCandle(
          bucketStartTick: 1,
          openMinor: 12000,
          highMinor: 13000,
          lowMinor: 11000,
          closeMinor: 12500,
          volume: 100,
        ),
        StockCandle(
          bucketStartTick: 2,
          openMinor: 12500,
          highMinor: 13500,
          lowMinor: 11800,
          closeMinor: 13200,
          volume: 100,
        ),
      ],
    );
    final providers = StocksProviders(api)..quotes = [quote];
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

    expect(find.text('125,00 Lira'), findsOneWidget);
    expect(find.byType(StockCandleSparkline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stock detail range labels start from selected intraday data', (
    tester,
  ) async {
    final api = _FakeStocksApi(
      quote: quote,
      candles: const [
        StockCandle(
          bucketStartTick: 1,
          openMinor: 12500,
          highMinor: 16250,
          lowMinor: 9800,
          closeMinor: 13000,
          volume: 100,
        ),
      ],
    );
    final providers = StocksProviders(api)..quotes = [quote];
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

    expect(find.text('MAX  162,50 Lira'), findsOneWidget);
    expect(find.text('MIN  98,00 Lira'), findsOneWidget);
    expect(api.requestedResolutions, hasLength(3));
    expect(
      api.requestedResolutions,
      everyElement(CandleResolution.fiveMinutes),
    );
  });

  testWidgets('period changes update the chart and matching MAX/MIN range', (
    tester,
  ) async {
    final dailyCandles = [
      for (var index = 0; index < 35; index++)
        StockCandle(
          bucketStartTick: index,
          openMinor: 12000,
          highMinor: index < 5 ? 99000 : 20000 + index,
          lowMinor: index < 5 ? 100 : 10000 + index,
          closeMinor: 12500 + index,
          volume: 100,
        ),
    ];
    final api = _FakeStocksApi(
      quote: quote,
      candlesByResolution: {
        CandleResolution.fiveMinutes: const [
          StockCandle(
            bucketStartTick: 1,
            openMinor: 12500,
            highMinor: 16250,
            lowMinor: 9800,
            closeMinor: 13000,
            volume: 100,
          ),
        ],
        CandleResolution.daily: dailyCandles,
      },
    );
    final providers = StocksProviders(api)..quotes = [quote];
    addTearDown(providers.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StockDetailScreen(providers: providers, quote: quote),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('MAX  162,50 Lira'), findsOneWidget);

    await tester.tap(find.text('1M'));
    await tester.pumpAndSettle();

    final chart = tester.widget<PriceCandleChart>(
      find.byType(PriceCandleChart),
    );
    expect(chart.candles, hasLength(30));
    expect(chart.candles.first.bucketStartTick, 5);
    expect(find.text('MAX  200,34 Lira'), findsOneWidget);
    expect(find.text('MIN  100,05 Lira'), findsOneWidget);
    expect(api.requestedResolutions.take(2), [
      CandleResolution.fiveMinutes,
      CandleResolution.fiveMinutes,
    ]);
    expect(api.requestedResolutions.skip(2).toList(), [
      CandleResolution.daily,
      CandleResolution.daily,
    ]);
  });

  testWidgets('chart history reloads once per changed tick or price', (
    tester,
  ) async {
    final api = _FakeStocksApi(
      quote: quote,
      candles: const [
        StockCandle(
          bucketStartTick: 1,
          openMinor: 12000,
          highMinor: 13000,
          lowMinor: 11000,
          closeMinor: 12500,
          volume: 100,
        ),
      ],
    );

    final providers = StocksProviders(api)..quotes = [quote];
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: StockDetailScreen(providers: providers, quote: quote),
      ),
    );
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(2));

    api.ticksToAdvance = 1;
    await providers.advanceMarket();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(4));

    await providers.refresh();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(4));

    api.quotes = [
      StockQuote(
        stock: stock,
        priceMinor: quote.priceMinor + 1,
        change24hBps: 176,
      ),
    ];
    await providers.refresh();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(6));
  });

  testWidgets('chart listeners move to replacement providers', (tester) async {
    final oldApi = _FakeStocksApi(quote: quote);
    final oldProviders = StocksProviders(oldApi)..quotes = [quote];
    final newApi = _FakeStocksApi(quote: quote);
    final newProviders = StocksProviders(newApi)..quotes = [quote];
    addTearDown(oldProviders.dispose);
    addTearDown(newProviders.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: StockDetailScreen(providers: oldProviders, quote: quote),
      ),
    );
    await tester.pumpAndSettle();
    expect(oldApi.requestedResolutions, hasLength(2));

    await tester.pumpWidget(
      MaterialApp(
        home: StockDetailScreen(providers: newProviders, quote: quote),
      ),
    );
    await tester.pumpAndSettle();
    expect(newApi.requestedResolutions, hasLength(2));

    oldApi.ticksToAdvance = 1;
    await oldProviders.advanceMarket();
    await tester.pumpAndSettle();
    expect(oldApi.requestedResolutions, hasLength(2));

    newApi.ticksToAdvance = 1;
    await newProviders.advanceMarket();
    await tester.pumpAndSettle();
    expect(newApi.requestedResolutions, hasLength(4));
  });

  testWidgets('stock detail paints the saved historical candles', (
    tester,
  ) async {
    final api = _FakeStocksApi(
      quote: quote,
      candles: const [
        StockCandle(
          bucketStartTick: 1,
          openMinor: 12000,
          highMinor: 13000,
          lowMinor: 11000,
          closeMinor: 12500,
          volume: 100,
        ),
        StockCandle(
          bucketStartTick: 2,
          openMinor: 12500,
          highMinor: 13500,
          lowMinor: 11800,
          closeMinor: 13200,
          volume: 100,
        ),
      ],
    );
    final providers = StocksProviders(api)..quotes = [quote];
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

    expect(find.byType(PriceCandleChart), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PriceCandleChart),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
    final chart = find.byType(PriceCandleChart);
    await tester.tapAt(tester.getTopLeft(chart) + const Offset(16, 100));
    await tester.pump();
    expect(find.text('Ouverture 120,00 Lira'), findsOneWidget);
    expect(find.text('Plus haut 130,00 Lira'), findsOneWidget);
    expect(find.text('Plus bas 110,00 Lira'), findsOneWidget);
    expect(find.text('Clôture 125,00 Lira'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stock favorite state survives leaving and reopening detail', (
    tester,
  ) async {
    final api = _FakeStocksApi(quote: quote);
    final providers = StocksProviders(api)..quotes = [quote];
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
    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    expect(api.favorite, isTrue);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TEST').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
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

  testWidgets('Wallet market sparklines refresh on a changed price', (
    tester,
  ) async {
    final api = _FakeStocksApi(quote: quote);
    final providers = StocksProviders(api)..quotes = [quote];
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
    expect(api.requestedResolutions, [CandleResolution.fiveMinutes]);

    await providers.refresh();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(1));

    api.ticksToAdvance = 1;
    await providers.advanceMarket();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, hasLength(2));

    api.quotes = [
      StockQuote(
        stock: stock,
        priceMinor: quote.priceMinor + 1,
        change24hBps: 176,
      ),
    ];
    await providers.refresh();
    await tester.pumpAndSettle();
    expect(api.requestedResolutions, [
      CandleResolution.fiveMinutes,
      CandleResolution.fiveMinutes,
      CandleResolution.fiveMinutes,
    ]);
  });

  testWidgets('market sparkline listener follows provider replacement', (
    tester,
  ) async {
    final oldApi = _FakeStocksApi(quote: quote);
    final oldProviders = StocksProviders(oldApi)..quotes = [quote];
    final newApi = _FakeStocksApi(quote: quote);
    final newProviders = StocksProviders(newApi)..quotes = [quote];
    addTearDown(oldProviders.dispose);
    addTearDown(newProviders.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockMarketScreen(
            providers: oldProviders,
            sector: 'Tous',
            sort: 'Variation',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(oldApi.requestedResolutions, [CandleResolution.fiveMinutes]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StockMarketScreen(
            providers: newProviders,
            sector: 'Tous',
            sort: 'Variation',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(newApi.requestedResolutions, [CandleResolution.fiveMinutes]);

    oldApi.ticksToAdvance = 1;
    await oldProviders.advanceMarket();
    await tester.pumpAndSettle();
    expect(oldApi.requestedResolutions, [CandleResolution.fiveMinutes]);

    newApi.ticksToAdvance = 1;
    await newProviders.advanceMarket();
    await tester.pumpAndSettle();
    expect(newApi.requestedResolutions, [
      CandleResolution.fiveMinutes,
      CandleResolution.fiveMinutes,
    ]);
  });

  testWidgets('Wallet highlights use the real sign and cards open details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final smallestMover = StockQuote(
      stock: stock,
      priceMinor: quote.priceMinor,
      change24hBps: 100,
    );
    final strongestMover = StockQuote(
      stock: StockDefinition(
        ticker: 'ALT',
        name: 'Société alternative',
        sector: stock.sector,
        initialPriceMinor: stock.initialPriceMinor,
        totalShares: stock.totalShares,
        floatShares: stock.floatShares,
        dividendYieldBps: stock.dividendYieldBps,
        betaBps: stock.betaBps,
        volatility: stock.volatility,
        growth: stock.growth,
      ),
      priceMinor: quote.priceMinor,
      change24hBps: 250,
    );
    final api = _FakeStocksApi(
      quote: smallestMover,
      quotes: [smallestMover, strongestMover],
      positions: [position],
    );
    final providers = StocksProviders(api)
      ..quotes = api.quotes
      ..positions = api.positions;
    final controller = WalletController();
    addTearDown(providers.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletHomeScreen(
            controller: controller,
            providers: providers,
            onOpenServices: () {},
            onOpenMarket: () {},
            onOpenPortfolio: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PLUS FORTE BAISSE'), findsOneWidget);
    final positiveChange = find.descendant(
      of: find.byKey(const ValueKey('wallet-market-TEST')),
      matching: find.text('↑ ${formatPercent(100)}'),
    );
    expect(positiveChange, findsOneWidget);
    expect(tester.widget<Text>(positiveChange).style?.color, walletGreen);
    await tester.tap(find.byKey(const ValueKey('wallet-market-TEST')));
    await tester.pumpAndSettle();
    expect(find.byType(StockDetailScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('wallet-holding-TEST')),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('wallet-holding-TEST')));
    await tester.pumpAndSettle();
    expect(find.byType(StockPositionDetailScreen), findsOneWidget);
  });
}

class _FakeStocksApi implements StocksApi {
  _FakeStocksApi({
    required this.quote,
    this.candles = const [],
    Map<CandleResolution, List<StockCandle>>? candlesByResolution,
    List<StockQuote>? quotes,
    List<StockPosition>? positions,
  }) : candlesByResolution = candlesByResolution ?? const {},
       quotes = quotes ?? [quote],
       positions = positions ?? const [];

  final StockQuote quote;
  final List<StockCandle> candles;
  final Map<CandleResolution, List<StockCandle>> candlesByResolution;
  final List<CandleResolution> requestedResolutions = [];
  List<StockQuote> quotes;
  List<StockPosition> positions;
  bool favorite = false;
  int ticksToAdvance = 0;

  @override
  Future<int> getStocksCashMinor() async => 1000000;

  @override
  Future<int> getCheckingCashMinor() async => 2000000;

  @override
  Future<bool> depositToStocks(int amountMinor) async => true;

  @override
  Future<bool> withdrawFromStocks(int amountMinor) async => true;

  @override
  Future<List<StockQuote>> getQuotes() async => quotes;

  @override
  Future<List<StockPosition>> getPositions() async => positions;

  @override
  Future<List<StockCandle>> getCandles(
    String ticker,
    CandleResolution resolution,
  ) async {
    requestedResolutions.add(resolution);
    return candlesByResolution[resolution] ?? candles;
  }

  @override
  Future<bool> isFavorite(String ticker) async => favorite;

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) async {
    favorite = isFavorite;
  }

  @override
  Future<int> advanceMarket() async => ticksToAdvance;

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
