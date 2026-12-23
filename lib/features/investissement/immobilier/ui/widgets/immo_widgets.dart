import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/widgets/mobile_page_frame.dart';
import '../../application/immobilier_controller.dart';
import '../../contracts/immo_models.dart';
import '../immo_theme.dart';

/// Pousse une page sur le navigateur racine (barre du bas et sélecteur masqués).
Future<void> pushImmo(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(MaterialPageRoute(builder: (_) => page));

void showImmoMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Structure commune des pages poussées, reconstruite à chaque changement.
class ImmoPage extends StatelessWidget {
  const ImmoPage({
    super.key,
    required this.controller,
    required this.title,
    required this.builder,
  });

  final ImmobilierController controller;
  final String title;
  final Widget Function(BuildContext context, ImmoSnapshot snapshot) builder;

  @override
  Widget build(BuildContext context) => MobilePageFrame(
    child: Scaffold(
      backgroundColor: ImmoColors.background,
      appBar: AppBar(
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final snapshot = controller.snapshot;
          return snapshot == null
              ? const Center(child: CircularProgressIndicator())
              : builder(context, snapshot);
        },
      ),
    ),
  );
}

class ImmoTile extends StatelessWidget {
  const ImmoTile({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: ImmoColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: ImmoColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    ),
  );
}

class ImmoButton extends StatelessWidget {
  const ImmoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? ImmoColors.border : ImmoColors.gold,
        foregroundColor: secondary ? ImmoColors.text : Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
      child: Text(label),
    ),
  );
}

class PriceText extends StatelessWidget {
  const PriceText(this.minor, {super.key, this.size = 14});

  final int minor;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      formatLira(minor),
      style: TextStyle(
        color: ImmoColors.price,
        fontSize: size,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// Illustration dessinée d’un bien, reprise de la maquette.
class PropertyArt extends StatelessWidget {
  const PropertyArt({super.key, required this.variant});

  final int variant;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: CustomPaint(
      painter: _HousePainter(variant),
      child: const SizedBox.expand(),
    ),
  );
}

class _HousePainter extends CustomPainter {
  const _HousePainter(this.variant);

  final int variant;

  static const _skies = [
    Color(0xFF27406A),
    Color(0xFF4A3560),
    Color(0xFF1F5560),
    Color(0xFF6B4226),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void rect(double x, double y, double rw, double rh, Color color) =>
        canvas.drawRect(
          Rect.fromLTWH(x * w, y * h, rw * w, rh * h),
          Paint()..color = color,
        );
    const wall = Color(0xFFD9C3A0);
    const roof = Color(0xFF3A3D42);
    const window = Color(0xFFFFD36B);
    rect(0, 0, 1, 1, _skies[variant % _skies.length]);
    rect(.14, .45, .50, .47, wall);
    rect(.55, .62, .33, .30, wall);
    rect(.10, .36, .58, .09, roof);
    rect(.54, .55, .38, .07, roof);
    rect(.20, .55, .16, .37, window);
    rect(.42, .55, .16, .17, window);
    rect(.66, .68, .16, .15, window);
    rect(0, .92, 1, .08, const Color(0xFF2E8FB0));
  }

  @override
  bool shouldRepaint(_HousePainter oldDelegate) =>
      oldDelegate.variant != variant;
}
