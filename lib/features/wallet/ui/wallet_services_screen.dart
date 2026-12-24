import 'package:flutter/material.dart';

import 'wallet_widgets.dart';

class WalletServicesScreen extends StatelessWidget {
  const WalletServicesScreen({
    super.key,
    required this.onBack,
    required this.onOpenCards,
    required this.onDeposit,
    required this.onWithdraw,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenCards;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;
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
                  icon: Icons.add_rounded,
                  title: 'Dépôt',
                  subtitle: 'Transférer depuis le solde principal',
                  onTap: onDeposit,
                ),
                const SizedBox(height: 12),
                _ServiceTile(
                  icon: Icons.file_download_outlined,
                  title: 'Retrait',
                  subtitle: 'Transférer vers le solde principal',
                  onTap: onWithdraw,
                ),
              ],
            ),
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
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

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
                      style: TextStyle(
                        color: onTap == null ? walletMuted : Colors.white,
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
              if (onTap == null)
                const Icon(Icons.lock_outline_rounded, color: walletMuted)
              else
                const Icon(Icons.chevron_right_rounded, color: walletMuted),
            ],
          ),
        ),
      ),
    );
  }
}
