import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/database/daos/account_dao.dart';
import 'package:solaris/core/engine/account_balance_events.dart';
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
          category: ProfilFortuneCategory.balance,
          isCash: true,
        ),
        ProfilValueLine(
          section: 'E. Crypto et NFT',
          label: 'Bitcoin',
          amountMinor: BigInt.from(25000),
          category: ProfilFortuneCategory.cryptoAndNft,
        ),
      ],
      statistics: [
        ProfilStatistic(
          label: 'Entreprises',
          owned: 0,
          total: 0,
          group: ProfilStatisticGroup.possessions,
          showTotal: false,
        ),
        ProfilStatistic(
          label: 'Emplacements',
          owned: 0,
          total: 3,
          group: ProfilStatisticGroup.possessions,
        ),
        ProfilStatistic(
          label: 'Voitures',
          owned: 0,
          total: 70,
          group: ProfilStatisticGroup.vehicles,
        ),
        ProfilStatistic(
          label: 'Pièces',
          owned: 0,
          total: 18,
          group: ProfilStatisticGroup.collections,
        ),
      ],
      gains: [
        ProfilGain(label: 'Trading bourse', amountMinor: BigInt.from(500)),
        ProfilGain(label: 'Patrimoine', amountMinor: BigInt.from(-200)),
      ],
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
  testWidgets('navigates through the three BERM profile screens', (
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
    expect(find.text('350,00 L'), findsOneWidget);
    expect(find.text('Solde'), findsOneWidget);
    expect(find.text('Crypto et NFT'), findsOneWidget);
    expect(store.readCount, 1);

    MarketUpdateEvents.publish(MarketUpdate.stocks);
    await tester.pump();
    await tester.pump();
    expect(store.readCount, 2);

    AccountBalanceEvents.publish();
    await tester.pump();
    await tester.pump();
    expect(store.readCount, 3);

    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(FilledButton, 'Statistiques'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Possessions'), findsOneWidget);
    expect(find.text('Véhicules'), findsOneWidget);
    expect(find.text('Collections'), findsAtLeastNWidgets(1));
    expect(find.text('0 / 3'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pump();
    expect(find.text('Gains depuis le début'), findsOneWidget);
    expect(find.text('+ 5,00 L'), findsOneWidget);
    expect(find.text('−2,00 L'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView).last, const Offset(0, 500));
    await tester.pump();
    await tester.tap(find.byTooltip('Retour au profil'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Aide et paramètres'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Paramètres'), findsOneWidget);
    expect(find.text('Sauvegarde'), findsOneWidget);
    expect(find.text('Se connecter'), findsNWidgets(3));
    await tester.tap(find.text('Se connecter').first);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Bientôt disponible'),
      ),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Mode test : créditer tous les comptes'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    final resetButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Réinitialiser la progression'),
    );
    expect(resetButton.onPressed, isNull);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
