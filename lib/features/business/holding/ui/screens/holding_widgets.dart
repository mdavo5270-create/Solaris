import 'package:flutter/material.dart';

abstract final class HoldingColors {
  static const background = Color(0xFF0C0C0F);
  static const card = Color(0xFF1C1C22);
  static const blue = Color(0xFF2160D8);
  static const lightBlue = Color(0xFF6FA8FF);
  static const violet = Color(0xFF7B3F8C);
  static const muted = Color(0xFFA9ADBD);
  static const green = Color(0xFF5FD08A);
  static const red = Color(0xFFFF7B7B);
}

class HoldingPage extends StatelessWidget {
  const HoldingPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 28),
    this.roundedHeader = false,
    this.largeTitle = false,
    this.onBack,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final EdgeInsets padding;
  final bool roundedHeader;
  final bool largeTitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HoldingColors.background,
    body: SafeArea(
      child: Column(
        children: [
          if (roundedHeader)
            Container(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 20),
              decoration: const BoxDecoration(
                color: Color(0xFF17171C),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Row(
                children: [
                  _backButton(context, rounded: true),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SizedBox(width: 44, height: 44, child: trailing),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              padding: padding,
              children: [
                if (!roundedHeader) ...[
                  Row(
                    children: [
                      _backButton(context),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: largeTitle ? 27 : 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                ...children,
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _backButton(BuildContext context, {bool rounded = false}) =>
      IconButton(
        tooltip: 'Retour',
        onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: rounded
              ? const Color(0x26FFFFFF)
              : Colors.transparent,
          minimumSize: const Size.square(44),
        ),
      );
}

class HoldingCard extends StatelessWidget {
  const HoldingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: HoldingColors.card,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(padding: padding, child: child),
    ),
  );
}

class HoldingPrimaryButton extends StatelessWidget {
  const HoldingPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      style: FilledButton.styleFrom(
        backgroundColor: HoldingColors.blue,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF34343E),
        shape: const StadiumBorder(),
      ),
    ),
  );
}
