import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../data/models/profil_models.dart';
import '../../rules/net_worth_rules.dart';
import '../profil_controller.dart';
import '../widgets/profil_widgets.dart';

class ProfilHomeScreen extends StatelessWidget {
  const ProfilHomeScreen({
    super.key,
    required this.controller,
    required this.onOpenTaxes,
    required this.onOpenStatistics,
    required this.onOpenSettings,
  });

  final ProfilController controller;
  final VoidCallback onOpenTaxes;
  final VoidCallback onOpenStatistics;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ProfilPalette.background,
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        if (snapshot == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final total = NetWorthRules.total(snapshot.netWorthLines);
        final categories = NetWorthRules.categories(snapshot.netWorthLines);
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 28, 18, 30),
            children: [
              const Text(
                'Profil',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _FortuneCard(total: total, categories: categories),
              const SizedBox(height: 14),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: categories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.38,
                ),
                itemBuilder: (context, index) =>
                    _CategoryCard(value: categories[index], total: total),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: onOpenTaxes,
                style: FilledButton.styleFrom(
                  backgroundColor: ProfilPalette.button,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Text(
                  'Impôts',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: onOpenStatistics,
                style: FilledButton.styleFrom(
                  backgroundColor: ProfilPalette.gold,
                  foregroundColor: ProfilPalette.card,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Text(
                  'Statistiques',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: onOpenSettings,
                style: FilledButton.styleFrom(
                  backgroundColor: ProfilPalette.button,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Text(
                  'Aide et paramètres',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const ProfilSectionTitle('Rejoignez notre communauté'),
              const _CommunityLinks(),
              const SizedBox(height: 4),
              const Text(
                'Bientôt disponible',
                textAlign: TextAlign.center,
                style: TextStyle(color: ProfilPalette.muted, fontSize: 12),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _FortuneCard extends StatelessWidget {
  const _FortuneCard({required this.total, required this.categories});

  final BigInt total;
  final List<ProfilFortuneValue> categories;

  @override
  Widget build(BuildContext context) => Ink(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3A2D08), Color(0xFF15130D)],
      ),
      border: Border.all(color: const Color(0xFF6B5415)),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fortune totale',
            style: TextStyle(color: Color(0xFFE8D9A8), fontSize: 14),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatBigIntLira(total),
              style: const TextStyle(
                color: ProfilPalette.gold,
                fontSize: 32,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: ColoredBox(
                color: ProfilPalette.outline,
                child: Row(
                  children: [
                    for (final value in categories)
                      if (value.amountMinor > BigInt.zero &&
                          _share(value.amountMinor, total) > 0)
                        Expanded(
                          flex: _share(value.amountMinor, total),
                          child: ColoredBox(
                            color: _categoryColor(value.category),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.value, required this.total});

  final ProfilFortuneValue value;
  final BigInt total;

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(value.category);
    return ProfilPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _categoryIcon(value.category),
                  color: color,
                  size: 20,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  formatPercent(_share(value.amountMinor, total)),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            value.category.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ProfilPalette.muted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatBigIntLira(value.amountMinor),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityLinks extends StatelessWidget {
  const _CommunityLinks();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _CommunityButton(label: 'Facebook', icon: Icons.facebook),
      _CommunityButton(label: 'Discord', icon: Icons.sports_esports_rounded),
      _CommunityButton(label: 'Telegram', icon: Icons.send_rounded),
      const _CommunityButton(label: 'VK', text: 'VK'),
    ],
  );
}

class _CommunityButton extends StatelessWidget {
  const _CommunityButton({required this.label, this.icon, this.text});

  final String label;
  final IconData? icon;
  final String? text;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Tooltip(
      message: 'Bientôt disponible',
      child: Column(
        children: [
          IconButton(
            onPressed: null,
            tooltip: label,
            icon: icon == null
                ? Text(
                    text!,
                    style: const TextStyle(
                      color: ProfilPalette.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : Icon(icon),
          ),
          Text(
            label,
            style: const TextStyle(color: ProfilPalette.muted, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

int _share(BigInt amount, BigInt total) =>
    NetWorthRules.shareBasisPoints(amount: amount, total: total);

Color _categoryColor(ProfilFortuneCategory category) => switch (category) {
  ProfilFortuneCategory.balance => const Color(0xFF3FB6E8),
  ProfilFortuneCategory.realEstate => const Color(0xFFB58CFF),
  ProfilFortuneCategory.cryptoAndNft => const Color(0xFF43E0B8),
  ProfilFortuneCategory.linkedAccounts => const Color(0xFFFF7A85),
  ProfilFortuneCategory.transport => const Color(0xFF9BD46A),
  ProfilFortuneCategory.stocks => ProfilPalette.gold,
  ProfilFortuneCategory.business => const Color(0xFFFF9F5A),
  ProfilFortuneCategory.collections => const Color(0xFF8F9BFF),
};

IconData _categoryIcon(ProfilFortuneCategory category) => switch (category) {
  ProfilFortuneCategory.balance => Icons.account_balance_wallet_outlined,
  ProfilFortuneCategory.realEstate => Icons.home_outlined,
  ProfilFortuneCategory.cryptoAndNft => Icons.currency_bitcoin_rounded,
  ProfilFortuneCategory.linkedAccounts => Icons.account_balance_outlined,
  ProfilFortuneCategory.transport => Icons.directions_car_outlined,
  ProfilFortuneCategory.stocks => Icons.show_chart_rounded,
  ProfilFortuneCategory.business => Icons.business_center_outlined,
  ProfilFortuneCategory.collections => Icons.diamond_outlined,
};
