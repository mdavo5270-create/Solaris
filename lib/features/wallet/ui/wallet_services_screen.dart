import 'package:flutter/material.dart';

import 'wallet_widgets.dart';

class WalletServicesScreen extends StatelessWidget {
  const WalletServicesScreen({
    super.key,
    required this.onBack,
    required this.onOpenCards,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenCards;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: walletBackground,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              key: const PageStorageKey('wallet-services'),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Retour',
                      onPressed: onBack,
                      icon: const Icon(Icons.chevron_left_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: walletSurface,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Services',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _ServiceTile(
                  icon: Icons.credit_card_rounded,
                  title: 'Mes cartes',
                  subtitle: 'Choisir et changer ma carte',
                  onTap: onOpenCards,
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  icon: Icons.north_east_rounded,
                  title: 'Envoyer de l’argent',
                  subtitle: 'Transférer depuis mon solde',
                  onTap: () => _showUnavailable(context, 'Envoi d’argent'),
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  icon: Icons.south_west_rounded,
                  title: 'Recevoir de l’argent',
                  subtitle: 'Obtenir un paiement sur mon compte',
                  onTap: () => _showUnavailable(context, 'Réception d’argent'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showUnavailable(BuildContext context, String title) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: walletSurface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Ce service sera disponible prochainement.',
                style: TextStyle(color: walletMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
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
  Widget build(BuildContext context) {
    return Material(
      color: walletSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: walletLine),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: walletElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: walletGold),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: walletMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: walletMuted),
            ],
          ),
        ),
      ),
    );
  }
}
