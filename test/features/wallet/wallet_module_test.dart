import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/my_portfolio_screen.dart';
import 'package:solaris/features/wallet/ui/wallet_home_screen.dart';
import 'package:solaris/features/wallet/ui/wallet_module.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';
import 'package:solaris/features/wallet/ui/wallet_widgets.dart';

void main() {
  testWidgets('the root Wallet shows account content on a desktop viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(952, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = WalletController(accounts: _FakeAccountDao());
    final providers = StocksProviders(_FakeStocksApi());
    addTearDown(controller.dispose);
    addTearDown(providers.dispose);
    await providers.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: WalletModule(
          controller: controller,
          providers: providers,
          onOpenMarket: () {},
          onOpenPortfolio: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(WalletHomeScreen), findsOneWidget);
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(
      tester.getSize(find.byType(CustomScrollView)).height,
      greaterThan(0),
    );
    expect(find.byType(WalletCardVisual), findsOneWidget);
    expect(find.text('Compte ** 5087'), findsOneWidget);
    expect(find.text('Carte **** 3264'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Services'));
    await tester.pump();
    expect(find.text('Services'), findsOneWidget);
    expect(find.text('INVESTISSEMENT'), findsNothing);

    await tester.tap(find.text('Mes cartes'));
    await tester.pump();
    expect(find.text('Choisissez votre carte'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pump();
    expect(find.text('Services'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pump();
    expect(find.byType(WalletHomeScreen), findsOneWidget);

    expect(find.text('Dépôt'), findsNothing);
    await tester.tap(find.byTooltip('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dépôt'));
    await tester.pumpAndSettle();
    expect(find.text('Montant à déposer'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Dépôt'));
    await tester.pumpAndSettle();
    expect(find.text('Opération réussie'), findsOneWidget);
    expect(find.text('Voir mes actions'), findsOneWidget);
    await tester.tap(find.text('Voir mes actions'));
    await tester.pumpAndSettle();
    expect(find.byType(MyPortfolioScreen), findsOneWidget);
    expect(find.text('Mes actions'), findsOneWidget);
    expect(find.byTooltip('Retour'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Services'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Services'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retrait'));
    await tester.pumpAndSettle();
    expect(find.text('Montant à retirer'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '50');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Retrait'));
    await tester.pumpAndSettle();
    expect(find.text('Opération réussie'), findsOneWidget);
    expect(find.textContaining('Solde Compte Titres'), findsOneWidget);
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
  };
}

class _FakeStocksApi implements StocksApi {
  final stock = const StockDefinition(
    ticker: 'TEST',
    name: 'Société test',
    sector: 'Technologie',
    initialPriceMinor: 12500,
    totalShares: 100000,
    floatShares: 90000,
    dividendYieldBps: 250,
    betaBps: 100,
    volatility: MarketVolatility.medium,
    growth: false,
  );
  int stocksBalanceMinor = 0;
  int checkingBalanceMinor = 100000;

  @override
  Future<int> getStocksCashMinor() async => stocksBalanceMinor;

  @override
  Future<int> getCheckingCashMinor() async => checkingBalanceMinor;

  @override
  Future<bool> depositToStocks(int amountMinor) async {
    if (amountMinor > checkingBalanceMinor) return false;
    checkingBalanceMinor -= amountMinor;
    stocksBalanceMinor += amountMinor;
    return true;
  }

  @override
  Future<bool> withdrawFromStocks(int amountMinor) async {
    if (amountMinor > stocksBalanceMinor) return false;
    stocksBalanceMinor -= amountMinor;
    checkingBalanceMinor += amountMinor;
    return true;
  }

  @override
  Future<List<StockQuote>> getQuotes() async => [
    StockQuote(
      stock: stock,
      priceMinor: stock.initialPriceMinor,
      change24hBps: 0,
    ),
  ];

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
