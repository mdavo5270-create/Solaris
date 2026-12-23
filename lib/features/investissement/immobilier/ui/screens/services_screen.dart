import 'package:flutter/material.dart';

import '../../application/immobilier_controller.dart';
import '../immo_theme.dart';
import '../widgets/immo_widgets.dart';
import 'badges_screen.dart';
import 'cards_screen.dart';
import 'transfer_placeholder_screens.dart';

/// Écran 2 : services.
class ImmoServicesScreen extends StatelessWidget {
  const ImmoServicesScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  Widget build(BuildContext context) {
    final entries = [
      (
        Icons.credit_card_rounded,
        'Mes cartes',
        'Choisir et changer ma carte',
        ImmoCardsScreen(controller: controller) as Widget,
      ),
      (
        Icons.workspace_premium_outlined,
        'Badges',
        'Mes badges à débloquer',
        BadgesScreen(controller: controller),
      ),
      (
        Icons.north_east_rounded,
        'Envoyer de l’argent',
        'Transférer depuis mon solde',
        const SendMoneyScreen(),
      ),
      (
        Icons.south_west_rounded,
        'Recevoir de l’argent',
        'Obtenir un paiement',
        const ReceiveMoneyScreen(),
      ),
    ];
    return ImmoPage(
      controller: controller,
      title: 'Services',
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (icon, title, subtitle, page) in entries)
            ImmoTile(
              onTap: () => pushImmo(context, page),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: ImmoColors.gold),
                title: Text(title),
                subtitle: Text(subtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
        ],
      ),
    );
  }
}
