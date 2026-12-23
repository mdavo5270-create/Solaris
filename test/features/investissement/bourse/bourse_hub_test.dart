import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/bourse_hub_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/my_portfolio_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_market_screen.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';
import 'package:solaris/features/wallet/ui/wallet_home_screen.dart';

void main() {
  testWidgets('Bourse keeps account, market and portfolio in one workspace', (
    tester,
  ) async {
    const stock = StockDefinition(
      ticker: 'TEST',
      name: 'Société test',
      sector: 'Technologie',
      initialPriceMinor: 12500,
      totalShares: 100000,
      floatShares: 90000,
      dividendYieldBps: 250,
      betaBps: 11000,
      volatility: MarketVolatility.medium,
      growth: false,
    );
    final quote = StockQuote(
      stock: stock,
      priceMinor: stock.initialPriceMinor,
      change24hBps: 175,
    );
    final providers = StocksProviders(_FakeStocksApi(quote));
    providers.quotes = [quote];
    providers.stocksCashMinor = 12345;
    providers.checkingCashMinor = 99999;
    final controller = WalletController(accounts: _FakeAccountDao());
    addTearDown(providers.dispose);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: BourseHubScreen(
          providers: providers,
          walletController: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WalletHomeScreen), findsOneWidget);
    expect(find.text('Compte Titres'), findsOneWidget);
    expect(find.text('123,45 Lira'), findsOneWidget);
    expect(find.text('999,99 Lira'), findsNothing);

    await tester.tap(find.text('Marché'));
    await tester.pumpAndSettle();
    expect(find.byType(StockMarketScreen), findsOneWidget);
    expect(find.text('TEST'), findsNWidgets(2));

    await tester.tap(find.text('Mes actions'));
    await tester.pumpAndSettle();
    expect(find.byType(MyPortfolioScreen), findsOneWidget);

    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();
    expect(find.byType(WalletHomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeAccountDao extends AccountDao {
  @override
  Future<Map<String, Object?>> getProfile() async => {
    'active_card_id': 'base',
    'unlocked_card_ids': 'base',
    'player_name': 'Joueur',
  };

  @override
  Future<Map<String, Object?>?> getAccount(String id) async => {
    'account_number': '123456785087',
    'display_name': 'Compte titres',
  };
}

class _FakeStocksApi implements StocksApi {
  _FakeStocksApi(this.quote);

  final StockQuote quote;

  @override
  Future<int> advanceMarket() async => 0;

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
  Future<bool> isFavorite(String ticker) async => false;

  @override
  Future<void> setFavorite(String ticker, bool isFavorite) async {}

  @override
  Future<List<StockPosition>> getPositions() async => const [];

  @override
  Future<List<StockQuote>> getQuotes() async => [quote];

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
