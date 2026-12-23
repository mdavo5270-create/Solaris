import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../immo_theme.dart';
import '../widgets/amount_sheet.dart';
import '../widgets/immo_card_visual.dart';
import '../widgets/immo_widgets.dart';
import 'market_screen.dart';
import 'my_properties_screen.dart';
import 'services_screen.dart';

/// Écran 1 : accueil Immobilier.
class ImmoHomeScreen extends StatelessWidget {
  const ImmoHomeScreen({super.key, required this.controller});

  final ImmobilierController controller;

  Future<void> _move(BuildContext context, {required bool deposit}) async {
    final amount = await askAmount(
      context,
      title: deposit
          ? 'Dépôt depuis le compte courant'
          : 'Retrait vers le compte courant',
    );
    if (amount == null) return;
    final result = deposit
        ? await controller.deposit(amount)
        : await controller.withdraw(amount);
    if (context.mounted) showImmoMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final ImmoSnapshot? snapshot = controller.snapshot;
      if (snapshot == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Immobilier',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          ImmoCardFront(
            snapshot: snapshot,
            cardId: snapshot.selectedCardId,
            title: snapshot.accountName,
            onOpenServices: () =>
                pushImmo(context, ImmoServicesScreen(controller: controller)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ImmoButton(
                  label: 'Déposer',
                  onPressed: () => _move(context, deposit: true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ImmoButton(
                  label: 'Retirer',
                  secondary: true,
                  onPressed: () => _move(context, deposit: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _BigTile(
            icon: Icons.home_outlined,
            title: 'Marché de l’immobilier',
            subtitle: 'Voir les biens à vendre',
            onTap: () =>
                pushImmo(context, MarketScreen(controller: controller)),
          ),
          _BigTile(
            icon: Icons.apartment_rounded,
            title: 'Mes biens immobiliers',
            subtitle: 'Voir ce que je possède',
            onTap: () =>
                pushImmo(context, MyPropertiesScreen(controller: controller)),
          ),
        ],
      );
    },
  );
}

class _BigTile extends StatelessWidget {
  const _BigTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ImmoTile(
    onTap: onTap,
    child: SizedBox(
      width: double.infinity,
      height: 150,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: ImmoColors.gold),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          Text(subtitle, style: const TextStyle(color: ImmoColors.muted)),
        ],
      ),
    ),
  );
}
