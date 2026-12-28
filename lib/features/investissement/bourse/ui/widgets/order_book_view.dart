import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../rules/market/order_book.dart';
import 'market_theme.dart';

/// Carnet L2 : 5 ventes en rouge, 5 achats en vert, barres de profondeur.
class OrderBookView extends StatelessWidget {
  const OrderBookView({super.key, required this.book});

  final OrderBook book;

  @override
  Widget build(BuildContext context) {
    final most = [
      ...book.bids,
      ...book.asks,
    ].fold(1, (m, level) => level.shares > m ? level.shares : m);
    Widget row(BookLevel level, Color color) => Stack(
      children: [
        Positioned.fill(
          child: FractionallySizedBox(
            alignment: Alignment.centerRight,
            widthFactor: (level.shares / most).clamp(0.02, 1.0),
            child: ColoredBox(color: color.withValues(alpha: 0.14)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  formatLira(level.priceMinor),
                  style: TextStyle(color: color, fontSize: 13),
                ),
              ),
              Text('${level.shares}', style: MarketColors.small),
            ],
          ),
        ),
      ],
    );
    final spread = book.spreadBps;
    return Column(
      children: [
        for (final level in book.asks.reversed) row(level, MarketColors.down),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'Écart : $spread pb',
            style: const TextStyle(color: MarketColors.gold, fontSize: 12),
          ),
        ),
        for (final level in book.bids) row(level, MarketColors.up),
      ],
    );
  }
}
