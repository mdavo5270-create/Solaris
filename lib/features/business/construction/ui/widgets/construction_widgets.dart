import 'package:flutter/material.dart';

import '../../data/models/construction_models.dart';

abstract final class ConstructionColors {
  static const background = Color(0xFF07080A);
  static const card = Color(0xFF14161A);
  static const cardTop = Color(0xFF1A1D24);
  static const outline = Color(0xFF2A2E38);
  static const muted = Color(0xFFA7ABB4);
  static const gold = Color(0xFFFFC533);
  static const green = Color(0xFF5FD49A);
  static const red = Color(0xFFFF8A8A);
  static const blue = Color(0xFF54B9EF);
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
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          Row(
            children: [
              Material(
                color: ConstructionColors.cardTop,
                shape: const CircleBorder(
                  side: BorderSide(color: ConstructionColors.outline),
                ),
                child: IconButton(
                  tooltip: 'Retour',
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: ConstructionColors.gold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 18),
          ...children,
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
        gradient:
            gradient ??
            const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ConstructionColors.cardTop, ConstructionColors.card],
            ),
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
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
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
        foregroundColor: ConstructionColors.background,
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
        backgroundColor: const Color(0xFF1C1F25),
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF1C1F25),
        disabledForegroundColor: ConstructionColors.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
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
              color: emphasized ? Colors.white : ConstructionColors.muted,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: emphasized ? ConstructionColors.gold : Colors.white,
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
