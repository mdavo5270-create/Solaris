import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/core/ui/solaris_shell.dart';

void main() {
  testWidgets('starts in Investment and keeps Hub as an empty destination', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SolarisShell()));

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

    await tester.tap(find.text('Hub'));
    await tester.pump();
    expect(find.text('Bientôt disponible'), findsOneWidget);
    expect(find.text('Bourse'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
