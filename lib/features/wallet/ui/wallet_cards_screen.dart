import 'package:flutter/material.dart';

import '../../../core/format/money_format.dart';
import '../../../core/widgets/mobile_page_frame.dart';
import '../models/prestige_card.dart';
import '../state/wallet_controller.dart';
import 'wallet_widgets.dart';

class WalletCardsScreen extends StatelessWidget {
  const WalletCardsScreen({
    super.key,
    required this.controller,
    required this.balanceMinor,
    required this.onBack,
  });

  final WalletController controller;
  final int? balanceMinor;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: walletBackground,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: CustomScrollView(
              key: const PageStorageKey('wallet-cards'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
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
                            'Mes cartes',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) => WalletCardVisual(
                          card: controller.activeCard,
                          balanceMinor: balanceMinor,
                          title: controller.stocksAccountName,
                          playerName: controller.currentPlayerName,
                          accountNumber: controller.stocksAccountNumber,
                        ),
                      ),
                      const SizedBox(height: 26),
                      const Text(
                        'Choisissez votre carte',
                        style: TextStyle(color: walletMuted, fontSize: 14),
                      ),
                      const SizedBox(height: 12),
                      ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) => Column(
                          children: [
                            for (final card in PrestigeCard.cards)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _PrestigeCardRow(
                                  card: card,
                                  controller: controller,
                                  balanceMinor: balanceMinor,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrestigeCardRow extends StatelessWidget {
  const _PrestigeCardRow({
    required this.card,
    required this.controller,
    required this.balanceMinor,
  });

  final PrestigeCard card;
  final WalletController controller;
  final int? balanceMinor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final active = controller.activeCard.id == card.id;
        final unlocked = controller.unlockedCardIds.contains(card.id);
        return Material(
          color: walletSurface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WalletCardDetailScreen(
                  card: card,
                  controller: controller,
                  balanceMinor: balanceMinor,
                ),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: active ? card.accentColor : walletLine,
                  width: active ? 1.2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Carte ${card.name}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          active
                              ? 'Sélectionnée'
                              : unlocked
                              ? 'Débloquée'
                              : 'Verrouillée · fortune requise',
                          style: const TextStyle(
                            color: walletMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!unlocked)
                    const Icon(Icons.lock_outline_rounded, color: walletMuted)
                  else if (active)
                    Icon(
                      Icons.check_circle_rounded,
                      color: card.accentColor,
                      size: 21,
                    )
                  else
                    const Icon(Icons.chevron_right_rounded, color: walletMuted),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class WalletCardDetailScreen extends StatelessWidget {
  const WalletCardDetailScreen({
    super.key,
    required this.card,
    required this.controller,
    required this.balanceMinor,
  });

  final PrestigeCard card;
  final WalletController controller;
  final int? balanceMinor;

  @override
  Widget build(BuildContext context) {
    final unlocked = controller.unlockedCardIds.contains(card.id);
    return MobilePageFrame(
      child: Scaffold(
        backgroundColor: walletBackground,
        appBar: AppBar(
          backgroundColor: walletBackground,
          foregroundColor: Colors.white,
          centerTitle: false,
          leading: IconButton(
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          title: Text('Carte ${card.name}'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          children: [
            WalletCardVisual(
              card: card,
              balanceMinor: balanceMinor,
              title: controller.stocksAccountName,
              playerName: controller.currentPlayerName,
              accountNumber: controller.stocksAccountNumber,
            ),
            const SizedBox(height: 24),
            Text(
              card.description,
              style: const TextStyle(
                color: walletMuted,
                height: 1.5,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Condition de déblocage',
              style: TextStyle(
                color: card.accentColor,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              card.unlockThresholdMinor == 0
                  ? 'Carte de départ.'
                  : 'Fortune totale requise : '
                        '${formatLira(card.unlockThresholdMinor)}.',
              style: const TextStyle(color: walletMuted, height: 1.4),
            ),
            const SizedBox(height: 20),
            Text(
              'Plafond des gains',
              style: TextStyle(
                color: card.accentColor,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              card.earningsCapMinor == null
                  ? 'Illimité.'
                  : 'Les gains et dividendes crédités sont plafonnés à '
                        '${formatLira(card.earningsCapMinor!)} de solde.',
              style: const TextStyle(color: walletMuted, height: 1.4),
            ),
            const SizedBox(height: 28),
            if (unlocked)
              SizedBox(
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: walletGold,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () async {
                    await controller.activateCard(card);
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Utiliser la carte',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
