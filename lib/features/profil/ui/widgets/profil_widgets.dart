import 'package:flutter/material.dart';

class ProfilPalette {
  static const background = Color(0xFF07080A);
  static const card = Color(0xFF14161A);
  static const cardTop = Color(0xFF1A1D24);
  static const button = Color(0xFF1C1F25);
  static const outline = Color(0xFF2A2E38);
  static const muted = Color(0xFFA7ABB4);
  static const gold = Color(0xFFFFC533);
  static const danger = Color(0xFFFF8A8A);
  static const positive = Color(0xFF6FD68F);
}

class ProfilPanel extends StatelessWidget {
  const ProfilPanel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.gradient,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(20),
    child: Ink(
      decoration: BoxDecoration(
        color: gradient == null ? ProfilPalette.card : null,
        gradient:
            gradient ??
            const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ProfilPalette.cardTop, Color(0xFF111318)],
            ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ProfilPalette.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity,
          padding: padding,
          child: child,
        ),
      ),
    ),
  );
}

class ProfilPageHeader extends StatelessWidget {
  const ProfilPageHeader({
    super.key,
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Material(
        color: ProfilPalette.cardTop,
        shape: const CircleBorder(
          side: BorderSide(color: ProfilPalette.outline),
        ),
        child: IconButton(
          tooltip: 'Retour au profil',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded, color: ProfilPalette.gold),
        ),
      ),
      const SizedBox(width: 14),
      Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class ProfilSectionTitle extends StatelessWidget {
  const ProfilSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 22),
    child: Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
