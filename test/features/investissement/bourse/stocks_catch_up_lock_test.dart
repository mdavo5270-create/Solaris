import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/features/investissement/bourse/application/order_service.dart';
import 'package:solaris/features/investissement/bourse/application/stocks_providers.dart';
import 'package:solaris/features/investissement/bourse/bourse_module.dart';
import 'package:solaris/features/investissement/bourse/catalog/stock_definition.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_api.dart';
import 'package:solaris/features/investissement/bourse/contracts/stocks_repository.dart';
import 'package:solaris/features/investissement/bourse/rules/execution/fill_calculator.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/bourse_hub_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/screens/stock_detail_screen.dart';
import 'package:solaris/features/investissement/bourse/ui/widgets/order_bottom_sheet.dart';
import 'package:solaris/features/wallet/state/wallet_controller.dart';

const _banner = 'Mise à jour des prix…';
const _stock = StockDefinition(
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
const _quote = StockQuote(stock: _stock, priceMinor: 12500, change24hBps: 175);
const _position = StockPosition(
  stock: _stock,
  quantity: 3,
  averageCostMinor: 11000,
);

StocksProviders _providers(_Api api) =>
    StocksProviders(api, catchUpPending: true)
      ..quotes = [_quote]
      ..positions = [_position]
      ..stocksCashMinor = 1000000;

VoidCallback? _onPressed(WidgetTester tester, String label) => tester
    .widget<FilledButton>(find.widgetWithText(FilledButton, label))
    .onPressed;

void main() {
  test('OrderService refuse tout ordre pendant le rattrapage', () async {
    var catchingUp = true;
    final repository = _Repository();
    final orders = OrderService(repository, isCatchingUp: () => catchingUp);

    expect(await orders.buy(_stock, 1), OrderResult.marketUpdating);
    expect(await orders.buyForAmount(_stock, 500), OrderResult.marketUpdating);
    expect(await orders.sell(_stock, 1), OrderResult.marketUpdating);
    expect(await orders.sellAll(_stock), OrderResult.marketUpdating);
    expect(repository.orders, 0);

    catchingUp = false;
    expect(await orders.buy(_stock, 1), OrderResult.filled);
    expect(repository.orders, 1);
  });

  test('un échec de rattrapage laisse les ordres verrouillés', () async {
    final api = _Api();
    final providers = _providers(api);
    final done = providers.catchUp();
    api.catchUp.completeError(StateError('panne'));
    await expectLater(done, throwsStateError);
    expect(providers.isCatchingUp, isTrue);
  });

  test('dispose pendant le rattrapage ne notifie plus', () async {
    final api = _Api();
    final providers = _providers(api);
    final done = providers.catchUp();
    providers.dispose();
    api.catchUp.complete(360);
    await done;
  });

  testWidgets('détail marché : bandeau et Acheter désactivé', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: StockDetailScreen(providers: providers, quote: _quote),
      ),
    );
    unawaited(providers.catchUp());
    await tester.pump();

    expect(find.text(_banner), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Acheter'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_onPressed(tester, 'Acheter'), isNull);

    api.catchUp.complete(360);
    await tester.pump();
    await tester.pump();
    expect(find.text(_banner), findsNothing);
    expect(_onPressed(tester, 'Acheter'), isNotNull);
  });

  testWidgets('détail position : Vendre désactivé', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    addTearDown(providers.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: StockPositionDetailScreen(
          providers: providers,
          position: _position,
          quote: _quote,
        ),
      ),
    );
    expect(find.text(_banner), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Vendre'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_onPressed(tester, 'Vendre'), isNull);
  });

  for (final (side, label) in [
    (OrderSide.buy, 'Confirmer l’achat'),
    (OrderSide.sell, 'Confirmer la vente'),
  ]) {
    testWidgets('feuille d’ordre : « $label » désactivé', (tester) async {
      final providers = _providers(_Api());
      addTearDown(providers.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderBottomSheet(
              providers: providers,
              stock: _stock,
              side: side,
            ),
          ),
        ),
      );
      expect(find.text(_banner), findsOneWidget);
      expect(_onPressed(tester, label), isNull);
    });
  }

  testWidgets('module : écran immédiat, puis rattrapage', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    final wallet = _Wallet();
    addTearDown(providers.dispose);
    addTearDown(wallet.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: BourseModule(providers: providers, walletController: wallet),
      ),
    );
    await tester.pump();

    expect(find.byType(BourseHubScreen), findsOneWidget);
    expect(find.text(_banner), findsOneWidget);
    expect(wallet.saves, 0);

    api.catchUp.complete(360);
    await tester.pump();
    await tester.pump();
    expect(find.text(_banner), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox()); // arrête le ticker
  });

  testWidgets(
    'retour après absence : rattrapage immédiat et ordres verrouillés',
    (tester) async {
      final api = _Api();
      final providers = StocksProviders(api)
        ..quotes = [_quote]
        ..positions = [_position]
        ..stocksCashMinor = 1000000;
      final wallet = _Wallet();
      addTearDown(providers.dispose);
      addTearDown(wallet.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: BourseModule(
            providers: providers,
            walletController: wallet,
            initialTabIndex: 1,
            active: false,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(BourseHubScreen), findsOneWidget);
      expect(find.text(_banner), findsNothing);
      expect(providers.isCatchingUp, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: BourseModule(
            providers: providers,
            walletController: wallet,
            initialTabIndex: 1,
            active: true,
          ),
        ),
      );
      await tester.pump();

      expect(providers.isCatchingUp, isTrue);
      expect(find.text(_banner), findsOneWidget);
      await tester.tap(find.text('TEST').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(StockDetailScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Acheter'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(_onPressed(tester, 'Acheter'), isNull);

      api.catchUp.complete(360);
      await tester.pump();
      await tester.pump();

      expect(providers.isCatchingUp, isFalse);
      expect(find.text(_banner), findsNothing);
      expect(_onPressed(tester, 'Acheter'), isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('module retiré pendant le rattrapage', (tester) async {
    final api = _Api();
    final providers = _providers(api);
    final wallet = _Wallet();
    addTearDown(providers.dispose);
    addTearDown(wallet.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: BourseModule(providers: providers, walletController: wallet),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    api.catchUp.complete(360);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _Wallet extends WalletController {
  _Wallet() : super(accounts: _Accounts());

  int saves = 0;

  @override
  Future<void> updateFortune({
    required int checkingCashMinor,
    required int stocksCashMinor,
    required BigInt portfolioMarketValueMinor,
    BigInt? totalFortuneMinor,
  }) async {
    saves++;
  }
}

class _Accounts extends AccountDao {
  @override
  Future<Map<String, Object?>> getProfile() async => {
    'active_card_id': 'base',
    'unlocked_card_ids': 'base',
    'player_name': 'Joueur',
  };

  @override
  Future<Map<String, Object?>?> getAccount(String id) async => {
    'balance_minor': 0,
    'account_number': '123456785087',
  };
}

class _Api implements StocksApi {
  final catchUp = Completer<int>();

  @override
  Future<int> advanceMarket() => catchUp.future;

  @override
  Future<List<StockQuote>> getQuotes() async => [_quote];

  @override
  Future<List<StockPosition>> getPositions() async => [_position];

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
  Future<bool> isFavorite(String ticker) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository implements StocksRepository {
  int orders = 0;

  Future<OrderResult> _fill() async {
    orders++;
    return OrderResult.filled;
  }

  @override
  Future<OrderResult> buy(
    StockDefinition stock,
    int quantity,
    FillCalculator calculator,
  ) => _fill();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
