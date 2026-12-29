import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';

abstract final class ConstructionColors {
  static const background = Color(0xFFF4F5FA);
  static const card = Color(0xFFFFFFFF);
  static const cardTop = Color(0xFFFFFFFF);
  static const outline = Color(0xFFDDE0EA);
  static const navy = Color(0xFF17213F);
  static const text = Color(0xFF17213F);
  static const muted = Color(0xFF5A6078);
  static const gold = Color(0xFFD92B4E);
  static const green = Color(0xFF2F8A66);
  static const red = Color(0xFFD92B4E);
  static const blue = Color(0xFF2160D8);
}

class ConstructionScaffold extends StatelessWidget {
  const ConstructionScaffold({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.onBack,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ConstructionColors.background,
    body: SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: ConstructionColors.navy,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(28),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(18, 36, 18, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: Colors.white.withValues(alpha: 0.13),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Retour',
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    ),
  );
}

class ConstructionPanel extends StatelessWidget {
  const ConstructionPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(20),
    child: Ink(
      decoration: BoxDecoration(
        color: ConstructionColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ConstructionColors.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class ConstructionSection extends StatelessWidget {
  const ConstructionSection(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ConstructionColors.text,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class ConstructionPrimaryButton extends StatelessWidget {
  const ConstructionPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 52,
    child: FilledButton.icon(
      onPressed: busy ? null : onPressed,
      icon: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ConstructionColors.background,
              ),
            )
          : Icon(icon ?? Icons.arrow_forward_rounded),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: ConstructionColors.gold,
        foregroundColor: Colors.white,
        disabledBackgroundColor: ConstructionColors.gold.withValues(
          alpha: 0.45,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class ConstructionSecondaryButton extends StatelessWidget {
  const ConstructionSecondaryButton({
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
    width: double.infinity,
    height: 50,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon ?? Icons.chevron_right_rounded),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: ConstructionColors.red,
        disabledBackgroundColor: Colors.white,
        disabledForegroundColor: ConstructionColors.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      ),
    ),
  );
}

class ConstructionBlueButton extends StatelessWidget {
  const ConstructionBlueButton({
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
    width: double.infinity,
    height: 54,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon ?? Icons.arrow_forward_rounded),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: ConstructionColors.blue,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class ConstructionMoneyRow extends StatelessWidget {
  const ConstructionMoneyRow({
    super.key,
    required this.label,
    required this.amount,
    this.emphasized = false,
  });

  final String label;
  final String amount;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasized
                  ? ConstructionColors.text
                  : ConstructionColors.muted,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: emphasized
                ? ConstructionColors.red
                : ConstructionColors.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

IconData constructionResourceIcon(ConstructionResource resource) =>
    switch (resource) {
      ConstructionResource.builders => Icons.engineering_outlined,
      ConstructionResource.metal => Icons.hardware_outlined,
      ConstructionResource.wood => Icons.forest_outlined,
      ConstructionResource.concrete => Icons.view_quilt_outlined,
    };
