import 'package:flutter/material.dart';

import '../../../../../core/widgets/transfer_screens.dart';
import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../immo_theme.dart';
import '../widgets/immo_card_visual.dart';
import '../widgets/immo_widgets.dart';
import 'market_screen.dart';
import 'my_properties_screen.dart';
import 'services_screen.dart';
import 'immo_transfer_flow.dart';

/// Écran 1 : accueil Immobilier.
class ImmoHomeScreen extends StatefulWidget {
  const ImmoHomeScreen({super.key, required this.controller});

  final ImmobilierController controller;

  @override
  State<ImmoHomeScreen> createState() => _ImmoHomeScreenState();
}

class _ImmoHomeScreenState extends State<ImmoHomeScreen> {
  bool _showBack = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final ImmoSnapshot? snapshot = widget.controller.snapshot;
      if (snapshot == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FlipCard(
            showBack: _showBack,
            onTap: () => setState(() => _showBack = !_showBack),
            front: ImmoCardFront(
              snapshot: snapshot,
              cardId: snapshot.selectedCardId,
              title: snapshot.accountName,
              onFlip: () => setState(() => _showBack = !_showBack),
              onOpenServices: () => pushImmo(
                context,
                ImmoServicesScreen(
                  controller: widget.controller,
                  onDeposit: () => openImmoTransfer(
                    context,
                    widget.controller,
                    TransferDirection.deposit,
                  ),
                  onWithdraw: () => openImmoTransfer(
                    context,
                    widget.controller,
                    TransferDirection.withdraw,
                  ),
                ),
              ),
            ),
            back: ImmoCardBack(snapshot: snapshot, card: snapshot.selectedCard),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ImmoButton(
                  label: 'Dépôt',
                  onPressed: () => openImmoTransfer(
                    context,
                    widget.controller,
                    TransferDirection.deposit,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ImmoButton(
                  label: 'Retrait',
                  secondary: true,
                  onPressed: () => openImmoTransfer(
                    context,
                    widget.controller,
                    TransferDirection.withdraw,
                  ),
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
                pushImmo(context, MarketScreen(controller: widget.controller)),
          ),
          _BigTile(
            icon: Icons.apartment_rounded,
            title: 'Mes biens immobiliers',
            subtitle: 'Voir ce que je possède',
            onTap: () => pushImmo(
              context,
              MyPropertiesScreen(controller: widget.controller),
            ),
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
