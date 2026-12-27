import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/ui/solaris_shell.dart';
import 'package:solaris/features/hub/hub_module.dart';
import 'package:solaris/features/investissement/investissement_shell.dart';

void main() {
  testWidgets('propagates active state to Investment and Hub tabs', (
    tester,
  ) async {
    final accounts = _FakeAccountDao();
    await tester.pumpWidget(
      MaterialApp(home: SolarisShell(hubAccountDao: accounts)),
    );

    final navigationBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );
    expect(navigationBar.selectedIndex, 0);
    expect(find.text('Investissement'), findsOneWidget);
    expect(find.text('Business'), findsOneWidget);
    expect(find.text('Hub'), findsOneWidget);
    expect(find.text('Patrimoine'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Bourse'), findsOneWidget);
    expect(
      tester
          .widget<InvestissementShell>(
            find.byType(InvestissementShell, skipOffstage: false),
          )
          .active,
      isTrue,
    );

    await tester.tap(find.text('Hub'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(HubModule), findsOneWidget);
    expect(tester.widget<HubModule>(find.byType(HubModule)).active, isTrue);
    expect(
      tester
          .widget<InvestissementShell>(
            find.byType(InvestissementShell, skipOffstage: false),
          )
          .active,
      isFalse,
    );
    expect(find.text('Compte courant'), findsOneWidget);
    expect(find.text('Bourse'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}

class _FakeAccountDao extends AccountDao {
  @override
  Future<List<Map<String, Object?>>> getAccounts() async => [
    {
      'id': 'acc_checking',
      'balance_minor': 123456,
      'account_number': '123456789012',
    },
    {'id': 'acc_stocks', 'balance_minor': 20000, 'account_number': '2345'},
    {'id': 'acc_immo', 'balance_minor': 30000, 'account_number': '3456'},
    {'id': 'acc_crypto', 'balance_minor': 40000, 'account_number': '4567'},
    {'id': 'acc_business', 'balance_minor': 50000, 'account_number': '5678'},
  ];
}
