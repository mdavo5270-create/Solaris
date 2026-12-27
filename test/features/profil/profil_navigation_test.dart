import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/engine/market_update_events.dart';
import 'package:solaris/core/theme/app_theme.dart';
import 'package:solaris/core/ui/solaris_shell.dart';
import 'package:solaris/features/profil/data/models/profil_models.dart';
import 'package:solaris/features/profil/data/profil_repository.dart';
import 'package:solaris/features/profil/ui/profil_controller.dart';

class _Store implements ProfilStore {
  int readCount = 0;

  @override
  Future<ProfilSnapshot> read() async {
    readCount++;
    return ProfilSnapshot(
      playerName: 'Joueur test',
      netWorthLines: [
        ProfilValueLine(
          section: 'A. Compte courant',
          label: 'Compte courant',
          amountMinor: BigInt.from(10000),
          isCash: true,
        ),
        ProfilValueLine(
          section: 'E. Crypto et NFT',
          label: 'Bitcoin',
          amountMinor: BigInt.from(25000),
        ),
      ],
      statistics: [ProfilStatistic(label: 'Emplacements', owned: 0, total: 3)],
      gains: [ProfilGain(label: 'Trading Bourse', amountMinor: BigInt.from(0))],
    );
  }
}

class _Accounts extends AccountDao {
  @override
  Future<List<Map<String, Object?>>> getAccounts() async => [
    {
      'id': 'acc_checking',
      'balance_minor': 0,
      'account_number': '123456789012',
    },
    for (final id in ['acc_stocks', 'acc_immo', 'acc_crypto', 'acc_business'])
      {'id': id, 'balance_minor': 0, 'account_number': '1234'},
  ];
}

void main() {
  testWidgets('navigates from Profil to net worth and statistics', (
    tester,
  ) async {
    final store = _Store();
    final controller = ProfilController(store: store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SolarisShell(
          hubAccountDao: _Accounts(),
          profilController: controller,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Profil').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Joueur test'), findsOneWidget);
    expect(find.text('350,00 Lira'), findsOneWidget);
    expect(find.text('Liquidités'), findsOneWidget);
    expect(find.text('100,00 Lira'), findsOneWidget);
    expect(store.readCount, 1);

    MarketUpdateEvents.publish(MarketUpdate.stocks);
    await tester.pump();
    await tester.pump();
    expect(store.readCount, 2);

    await tester.tap(find.text('Fortune totale'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.text('250,00 Lira'), findsAtLeastNWidgets(1));

    await tester.tap(find.widgetWithText(FilledButton, 'Statistiques').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Possessions'), findsOneWidget);
    expect(find.text('Gains cumulés depuis le début'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
