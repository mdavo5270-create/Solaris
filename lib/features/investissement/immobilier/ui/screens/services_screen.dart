import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import 'badges_screen.dart';
import 'cards_screen.dart';

/// Écran 2 : services.
class ImmoServicesScreen extends StatelessWidget {
  const ImmoServicesScreen({
    super.key,
    required this.controller,
    required this.onDeposit,
    required this.onWithdraw,
  });

  final ImmobilierController controller;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final entries =
        <
          ({
            IconData icon,
            String title,
            String subtitle,
            Widget? page,
            VoidCallback? action,
          })
        >[
          (
            icon: Icons.credit_card_rounded,
            title: 'Mes cartes',
            subtitle: 'Choisir et changer ma carte',
            page: ImmoCardsScreen(controller: controller),
            action: null,
          ),
          (
            icon: Icons.workspace_premium_outlined,
            title: 'Badges',
            subtitle: 'Mes badges à débloquer',
            page: BadgesScreen(controller: controller),
            action: null,
          ),
          (
            icon: Icons.add_rounded,
            title: 'Dépôt',
            subtitle: 'Transférer depuis le solde principal',
            page: null,
            action: onDeposit,
          ),
          (
            icon: Icons.file_download_outlined,
            title: 'Retrait',
            subtitle: 'Transférer vers le solde principal',
            page: null,
            action: onWithdraw,
          ),
        ];
    return ImmoPage(
      controller: controller,
      title: 'Services',
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final entry in entries)
            ImmoTile(
              onTap:
                  entry.action ??
                  (entry.page == null
                      ? null
                      : () => pushImmo(context, entry.page!)),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(entry.icon, color: ImmoColors.gold),
                title: Text(entry.title),
                subtitle: Text(entry.subtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
        ],
      ),
    );
  }
}
