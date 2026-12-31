import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

abstract final class BusinessColors {
  static const gold = Color(0xFFFFC233);
  static const surface = Color(0xFF111214);
  static const outline = Color(0xFF2B2D31);
  static const subtle = Color(0xFF8E8E93);
}

/// En-tête des écrans secondaires : bouton retour rond et titre.
class BusinessScaffold extends StatelessWidget {
  const BusinessScaffold({
    super.key,
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: ListView(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Retour',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.chevron_left_rounded),
              style: IconButton.styleFrom(
                backgroundColor: BusinessColors.surface,
                foregroundColor: Colors.white,
                minimumSize: const Size.square(44),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        ...children,
      ],
    ),
  );
}

class BusinessPanel extends StatelessWidget {
  const BusinessPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: BusinessColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: BusinessColors.outline),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class BusinessServiceTile extends StatelessWidget {
  const BusinessServiceTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = BusinessColors.gold,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: BusinessPanel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1B1E),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: BusinessColors.subtle,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: BusinessColors.subtle,
            ),
          ],
        ),
      ),
    ),
  );
}

class BusinessEmptyState extends StatelessWidget {
  const BusinessEmptyState({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.work_outline_rounded, size: 44, color: BusinessColors.gold),
      SizedBox(height: 14),
      Text(
        'Les entreprises que vous fondez apparaîtront ici.',
        textAlign: TextAlign.center,
        style: TextStyle(color: BusinessColors.subtle, fontSize: 14),
      ),
    ],
  );
}
