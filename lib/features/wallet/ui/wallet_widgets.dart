import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/smooth_sparkline.dart';
import '../models/prestige_card.dart';
import '../state/wallet_controller.dart';

const walletBackground = AppColors.background;
const walletSurface = AppColors.surface;
const walletElevated = AppColors.elevated;
const walletLine = AppColors.outline;
const walletMuted = AppColors.muted;
const walletGold = AppColors.gold;
const walletGreen = AppColors.positive;
const walletRed = AppColors.negative;

String formatLira(int minor) {
  final sign = minor < 0 ? '−' : '';
  final absolute = minor.abs();
  final whole = absolute ~/ 100;
  final fraction = (absolute % 100).toString().padLeft(2, '0');
  final grouped = whole.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return '$sign$grouped,$fraction ₤';
}

class WalletCardVisual extends StatefulWidget {
  const WalletCardVisual({
    super.key,
    required this.card,
    required this.balanceMinor,
    this.compact = false,
    this.onOpenServices,
    this.title,
  });

  final PrestigeCard card;
  final int? balanceMinor;
  final bool compact;
  final VoidCallback? onOpenServices;
  final String? title;

  @override
  State<WalletCardVisual> createState() => _WalletCardVisualState();
}

class _WalletCardVisualState extends State<WalletCardVisual>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  bool _showBack = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      duration: const Duration(milliseconds: 480),
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(covariant WalletCardVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.id != widget.card.id) {
      _showBack = false;
      _flipController.reset();
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _toggleSide() {
    _showBack = !_showBack;
    if (_showBack) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = widget.compact ? 17.0 : 24.0;
    return AspectRatio(
      aspectRatio: 1.68,
      child: AnimatedBuilder(
        animation: _flipController,
        builder: (context, _) {
          if (widget.compact) {
            return _cardShell(
              horizontalPadding,
              Icon(
                Icons.credit_card_rounded,
                color: widget.card.accentColor,
                size: 23,
              ),
            );
          }
          final progress = _flipController.value;
          final isBack = progress >= 0.5;
          final angle = isBack ? (1 - progress) * math.pi : progress * math.pi;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: _cardShell(
              horizontalPadding,
              isBack ? _backFace() : _frontFace(),
            ),
          );
        },
      ),
    );
  }

  Widget _cardShell(double horizontalPadding, Widget child) => Container(
    padding: EdgeInsets.all(horizontalPadding),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: widget.card.colors,
      ),
      borderRadius: BorderRadius.circular(widget.compact ? 20 : 24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      boxShadow: [
        BoxShadow(
          color: widget.card.accentColor.withValues(alpha: 0.08),
          blurRadius: widget.compact ? 16 : 28,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: widget.compact
        ? Center(child: child)
        : Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(right: -16, top: -34, child: _ring(175, 0.055)),
              Positioned(right: 15, top: -25, child: _ring(148, 0.045)),
              Positioned.fill(child: child),
            ],
          ),
  );

  Widget _ring(double size, double opacity) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: Colors.white.withValues(alpha: opacity),
        width: 1,
      ),
    ),
  );

  Widget _frontFace() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            widget.title ?? 'Carte ${widget.card.name}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          if (widget.onOpenServices != null)
            IconButton(
              tooltip: 'Services',
              visualDensity: VisualDensity.compact,
              onPressed: widget.onOpenServices,
              icon: const Icon(Icons.grid_view_rounded),
              color: Colors.white.withValues(alpha: 0.85),
            ),
        ],
      ),
      const Spacer(),
      Text(
        widget.balanceMinor == null
            ? '[Solde]'
            : formatLira(widget.balanceMinor!),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  WalletController.playerName,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                  ),
                ),
                Text(
                  'Compte ** ${WalletController.accountNumber}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.74),
                    fontSize: 10,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Afficher le numéro de carte',
            onPressed: _toggleSide,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.contactless_rounded),
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ],
      ),
    ],
  );

  Widget _backFace() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        height: 34,
        width: double.infinity,
        color: Colors.black.withValues(alpha: 0.46),
      ),
      const SizedBox(height: 13),
      Text(
        'NUMÉRO DE CARTE',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.72),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        widget.card.demoNumber,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
      const Spacer(),
      Row(
        children: [
          Expanded(
            child: Text(
              WalletController.playerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Masquer le numéro de carte',
            onPressed: _toggleSide,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.credit_card_rounded),
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ],
      ),
    ],
  );
}

class WalletSparkline extends StatelessWidget {
  const WalletSparkline({
    super.key,
    required this.seed,
    required this.color,
    this.positive = true,
  });

  final int seed;
  final Color color;
  final bool positive;

  @override
  Widget build(BuildContext context) => SmoothSparkline(
    seed: seed,
    color: color,
    positive: positive,
    strokeWidth: 1.4,
  );
}

class WalletSectionTitle extends StatelessWidget {
  const WalletSectionTitle({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: walletGold,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              visualDensity: VisualDensity.compact,
            ),
            child: Text(
              '$actionLabel  ›',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

class WalletLogo extends StatelessWidget {
  const WalletLogo({
    super.key,
    required this.ticker,
    required this.color,
    this.size = 46,
  });

  final String ticker;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: walletElevated,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: walletLine),
      ),
      alignment: Alignment.center,
      child: Text(
        ticker.length > 4 ? ticker.substring(0, 4) : ticker,
        style: TextStyle(
          color: color,
          fontSize: size * 0.22,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
