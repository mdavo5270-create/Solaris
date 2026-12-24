import 'package:flutter/material.dart';

import '../../../../../core/format/decimal_input_formatters.dart';
import '../theme/crypto_theme.dart';

class CryptoRoundButton extends StatelessWidget {
  const CryptoRoundButton({
    super.key,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.color = Colors.white,
    this.size = 22,
  });

  final String label;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Material(
      color: CryptoColors.control,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Text(label, style: cryptoText(size, color: color)),
          ),
        ),
      ),
    ),
  );
}

class CryptoBackHeader extends StatelessWidget {
  const CryptoBackHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CryptoRoundButton(
        label: '‹',
        tooltip: 'Retour',
        onTap: () => Navigator.of(context).maybePop(),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: cryptoText(17, weight: FontWeight.w500),
        ),
      ),
      const SizedBox(width: 8),
      trailing ?? const SizedBox(width: 44),
    ],
  );
}

/// Cadre commun : marges de la maquette (40/16/24), défilable sur petit
/// écran, et actions ancrées en bas.
class CryptoPage extends StatelessWidget {
  const CryptoPage({
    super.key,
    required this.children,
    this.footer = const [],
    this.background,
  });

  final List<Widget> children;
  final List<Widget> footer;
  final Gradient? background;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(
        color: CryptoColors.background,
        gradient: background,
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const padding = EdgeInsets.fromLTRB(16, 24, 16, 24);
                return SingleChildScrollView(
                  padding: padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - padding.vertical,
                      minWidth: constraints.maxWidth - padding.horizontal,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 14,
                          children: children,
                        ),
                        if (footer.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 10,
                              children: footer,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class CryptoButton extends StatelessWidget {
  const CryptoButton(
    this.label, {
    super.key,
    required this.onTap,
    this.color = CryptoColors.accent,
    this.foreground = CryptoColors.background,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color foreground;
  final double height;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onTap,
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: foreground,
      minimumSize: Size.fromHeight(height),
      shape: const StadiumBorder(),
    ),
    child: Text(
      label,
      style: cryptoText(
        15,
        weight: FontWeight.w600,
        color: onTap == null ? CryptoColors.muted : foreground,
      ),
    ),
  );
}

/// Panneau libellé / valeur des écrans de saisie et de récapitulatif.
class CryptoInfoPanel extends StatelessWidget {
  const CryptoInfoPanel(this.rows, {super.key});

  final Map<String, String> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    decoration: BoxDecoration(
      color: CryptoColors.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        for (final row in rows.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Text(row.key, style: cryptoText(13, color: CryptoColors.muted)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.value,
                    textAlign: TextAlign.right,
                    style: cryptoText(13),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class CryptoAmountField extends StatelessWidget {
  const CryptoAmountField({
    super.key,
    required this.label,
    required this.suffix,
    required this.controller,
    required this.onChanged,
    this.decimals = 2,
  });

  final String label;
  final String suffix;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final int decimals;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(label, style: cryptoText(12, color: CryptoColors.muted)),
      Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: CryptoColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: decimalInputFormatters(decimals),
                style: cryptoText(26, weight: FontWeight.w600),
                decoration: InputDecoration.collapsed(
                  hintText: '0',
                  hintStyle: cryptoText(26, color: CryptoColors.muted),
                ),
              ),
            ),
            Text(suffix, style: cryptoText(15)),
          ],
        ),
      ),
    ],
  );
}
