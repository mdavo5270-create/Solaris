import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/profil/data/models/profil_models.dart';
import 'package:solaris/features/profil/data/profil_repository.dart';
import 'package:solaris/features/profil/ui/profil_controller.dart';
import 'package:solaris/features/profil/ui/screens/profil_home_screen.dart';

class _ProfilStore implements ProfilStore {
  @override
  Future<ProfilSnapshot> read() async => ProfilSnapshot(
    playerName: 'Test',
    netWorthLines: [],
    statistics: [],
    gains: [],
  );
}

void main() {
  testWidgets('Impôts apparaît directement au-dessus de Statistiques', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ProfilController(store: _ProfilStore());
    addTearDown(controller.dispose);
    await controller.refresh();
    var openedTaxes = false;

    await tester.pumpWidget(
      MaterialApp(
        home: ProfilHomeScreen(
          controller: controller,
          onOpenTaxes: () => openedTaxes = true,
          onOpenStatistics: () {},
          onOpenSettings: () {},
        ),
      ),
    );
    await tester.ensureVisible(find.text('Statistiques'));

    expect(find.text('Impôts'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Impôts')).dy,
      lessThan(tester.getTopLeft(find.text('Statistiques')).dy),
    );
    await tester.tap(find.text('Impôts'));
    expect(openedTaxes, isTrue);
  });
}
