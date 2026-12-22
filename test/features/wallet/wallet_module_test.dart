import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/wallet/ui/wallet_home_screen.dart';
import 'package:solaris/features/wallet/ui/wallet_module.dart';
import 'package:solaris/features/wallet/ui/wallet_widgets.dart';

void main() {
  testWidgets('the root Wallet shows account content on a desktop viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(952, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: WalletModule()));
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
    expect(tester.takeException(), isNull);
  });
}
