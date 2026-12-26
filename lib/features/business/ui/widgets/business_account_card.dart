import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/format/money_format.dart';
import '../../data/models/business_models.dart';

/// Carte Compte Business : recto (solde) et verso (revenu, numéro).
class BusinessAccountCard extends StatefulWidget {
  const BusinessAccountCard({
    super.key,
    required this.snapshot,
    required this.onServices,
  });

  final BusinessSnapshot snapshot;
  final VoidCallback onServices;

  /// « 123456789012 » → « 1234 5678 9012 ».
  static String groupedNumber(String number) =>
      number.replaceAllMapped(RegExp(r'.{4}(?=.)'), (m) => '${m[0]} ');

  @override
  State<BusinessAccountCard> createState() => _BusinessAccountCardState();
}

class _BusinessAccountCardState extends State<BusinessAccountCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  bool _flipped = false;

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _flip() {
    _flipped = !_flipped;
    _flipped ? _turn.forward() : _turn.reverse();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 206,
    child: AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final angle = Curves.easeInOut.transform(_turn.value) * math.pi;
        final back = angle > math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 1 / 900)
            ..rotateY(angle),
          // Seule la face visible existe : ses boutons seuls sont actifs.
          child: back
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(math.pi),
                  child: _face(_back()),
                )
              : _face(_front()),
        );
      },
    ),
  );

  Widget _face(List<Widget> children) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF29313A), Color(0xFF87919C), Color(0xFF252A30)],
        stops: [0, 0.52, 1],
      ),
    ),
    child: Stack(
      children: [
        for (final (right, top, size) in [
          (8.0, -10.0, 175.0),
          (38.0, -12.0, 148.0),
        ])
          Positioned(
            right: right,
            top: top,
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
            ),
          ),
        ...children,
      ],
    ),
  );

  static TextStyle _text(
    double size, {
    FontWeight weight = FontWeight.w400,
    double spacing = 0,
    Color color = Colors.white,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    color: color,
  );

  List<Widget> _front() {
    final data = widget.snapshot;
    final number = data.accountNumber;
    final last4 = number.length < 4
        ? number
        : number.substring(number.length - 4);
    return [
      Positioned(
        left: 24,
        top: 32,
        child: Text(
          'Compte Business',
          style: _text(12, weight: FontWeight.w700),
        ),
      ),
      Positioned(
        right: 22,
        top: 19,
        child: IconButton(
          tooltip: 'Services',
          onPressed: widget.onServices,
          icon: const Icon(Icons.grid_view_rounded, size: 22),
          color: const Color(0xFFE8EAEC),
        ),
      ),
      Positioned(
        left: 24,
        right: 24,
        top: 100,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatLira(data.balanceMinor),
            style: _text(28, weight: FontWeight.w700, spacing: -0.5),
          ),
        ),
      ),
      Positioned(
        left: 24,
        right: 70,
        bottom: 23,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data.playerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _text(11, weight: FontWeight.w700, spacing: 1.1),
            ),
            const SizedBox(height: 2),
            Text('Compte ** $last4', style: _text(10, spacing: 0.8)),
          ],
        ),
      ),
      Positioned(
        right: 21,
        bottom: 17,
        child: IconButton(
          tooltip: 'Voir le revenu',
          onPressed: _flip,
          icon: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: Color(0xFFDFE1E3),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.contactless_outlined,
              size: 16,
              color: Color(0xFF4A525B),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _back() {
    final data = widget.snapshot;
    return [
      Positioned(
        left: 24,
        right: 24,
        top: 30,
        height: 28,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.46),
          child: Center(
            child: Text(
              '${formatLira(data.revenuePerHourMinor)} / h',
              style: _text(14, weight: FontWeight.w700),
            ),
          ),
        ),
      ),
      Positioned(
        left: 24,
        top: 86,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NUMÉRO DE CARTE',
              style: _text(
                9,
                weight: FontWeight.w700,
                spacing: 1.2,
                color: const Color(0xFFD5D7DA),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              BusinessAccountCard.groupedNumber(data.accountNumber),
              style: _text(14, weight: FontWeight.w700, spacing: 1.1),
            ),
          ],
        ),
      ),
      Positioned(
        left: 24,
        bottom: 27,
        child: Text(
          data.playerName,
          style: _text(11, weight: FontWeight.w700, spacing: 1.1),
        ),
      ),
      Positioned(
        right: 22,
        bottom: 13,
        child: IconButton(
          tooltip: 'Retourner la carte',
          onPressed: _flip,
          icon: const Icon(Icons.credit_card_rounded),
          color: const Color(0xFFE8EAEC),
        ),
      ),
    ];
  }
}
