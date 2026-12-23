import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import 'crypto_buy_screen.dart';
import 'crypto_detail_market_screen.dart';
import 'crypto_result_screen.dart';
import 'crypto_sell_screen.dart';

/// Ma fiche crypto : achat et vente.
class CryptoDetailOwnedScreen extends StatelessWidget {
  const CryptoDetailOwnedScreen({
    super.key,
    required this.controller,
    required this.symbol,
  });

  final CryptoController controller;
  final String symbol;

  /// Part détenue, en dixièmes de pour cent calculés en entiers.
  static String share(int held, int available) {
    if (available <= 0) return '—';
    final tenths =
        (BigInt.from(held) * BigInt.from(1000) ~/ BigInt.from(available))
            .toInt();
    if (tenths == 0 && held > 0) return 'moins de 0.1 %';
    return '${tenths ~/ 10}.${tenths % 10} %';
  }

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(context).push(cryptoRoute(screen));
    return CryptoDetailView(
      controller: controller,
      symbol: symbol,
      panel: (q) => CryptoStockPanel(
        leftLabel: 'Prix actuel',
        left: unitPrice(q.asset, q.priceMinor),
        rightLabel: 'Quantité disponible',
        right: quantity(q.asset, q.availableUnits),
        headline:
            'Vous détenez : ${share(q.heldUnits, q.availableUnits)} '
            'de la quantité disponible',
        fraction: q.availableUnits <= 0 ? 0 : q.heldUnits / q.availableUnits,
        caption: 'Part détenue sur la quantité disponible',
      ),
      actions: (q) => [
        CryptoButton(
          'Acheter',
          height: 50,
          onTap: () =>
              open(CryptoBuyScreen(controller: controller, symbol: symbol)),
        ),
        CryptoButton(
          'Vendre',
          height: 50,
          color: CryptoColors.sell,
          foreground: Colors.white,
          onTap: q.heldUnits == 0
              ? null
              : () => open(
                  CryptoSellScreen(controller: controller, symbol: symbol),
                ),
        ),
      ],
    );
  }
}
