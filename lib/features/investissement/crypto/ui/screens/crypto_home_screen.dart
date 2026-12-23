import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../rules/pricing/crypto_candles_builder.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import '../widgets/crypto_candle_chart.dart';
import '../widgets/crypto_top3_cards.dart';
import 'crypto_deposit_screen.dart';
import 'crypto_detail_market_screen.dart';
import 'crypto_market_screen.dart';
import 'crypto_my_assets_screen.dart';
import 'crypto_result_screen.dart';
import 'crypto_withdraw_screen.dart';

class CryptoHomeScreen extends StatelessWidget {
  const CryptoHomeScreen({super.key, required this.controller, this.onExit});

  final CryptoController controller;

  /// Présent quand le module est ouvert depuis une autre page.
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      void open(Widget screen) =>
          Navigator.of(context).push(cryptoRoute(screen));

      var value = 0;
      var previous = 0;
      for (final q in data.quotes) {
        value += q.valueMinor;
        if (q.heldUnits > 0 && q.priceMinor > 0) {
          previous +=
              (BigInt.from(q.valueMinor) *
                      BigInt.from(q.previousMinor) ~/
                      BigInt.from(q.priceMinor))
                  .toInt();
        }
      }

      return CryptoPage(
        background: const RadialGradient(
          center: Alignment.topLeft,
          radius: 0.8,
          colors: [CryptoColors.halo, CryptoColors.background],
        ),
        children: [
          Row(
            spacing: 8,
            children: [
              if (onExit != null)
                CryptoRoundButton(
                  label: '‹',
                  tooltip: 'Retour',
                  onTap: onExit!,
                ),
              Text(
                'Compte Crypto',
                style: cryptoText(14, color: CryptoColors.title),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    controller.balanceHidden
                        ? 'Lira ••••••'
                        : lira(data.cryptoMinor),
                    style: cryptoText(38, weight: FontWeight.w600),
                  ),
                ),
              ),
              IconButton(
                tooltip: controller.balanceHidden
                    ? 'Afficher le solde'
                    : 'Masquer le solde',
                onPressed: controller.toggleBalance,
                icon: Icon(
                  controller.balanceHidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 22,
                  color: const Color(0xFFE8E8E8),
                ),
              ),
            ],
          ),
          Text(
            'Portefeuille '
            '${controller.balanceHidden ? 'Lira ••••' : lira(value)}  '
            '${variationLabel(value, previous)}',
            style: cryptoText(
              13,
              weight: FontWeight.w500,
              color: variationColor(value, previous),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: _secondary(
                    Icons.add,
                    'Déposer',
                    () => open(CryptoDepositScreen(controller: controller)),
                  ),
                ),
                Expanded(
                  child: _secondary(
                    Icons.file_download_outlined,
                    'Retirer',
                    () => open(CryptoWithdrawScreen(controller: controller)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text.rich(
              TextSpan(
                text: 'Top 3 des meilleures cryptos ',
                style: cryptoText(16, weight: FontWeight.w600),
                children: [
                  TextSpan(
                    text: '· capitalisation',
                    style: cryptoText(11, color: CryptoColors.muted),
                  ),
                ],
              ),
            ),
          ),
          CryptoTop3Cards(
            quotes: data.top3,
            onTap: (q) => open(
              CryptoDetailMarketScreen(
                controller: controller,
                symbol: q.asset.symbol,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _entry(
              'Marché des\ncrypto-monnaies',
              'Cours et évolution des cryptos',
              _MiniChart(
                controller: controller,
                symbol: data.top3.first.asset.symbol,
              ),
              () => open(CryptoMarketScreen(controller: controller)),
            ),
          ),
          _entry(
            'Mes\ncrypto-monnaies',
            'Les cryptos que vous détenez',
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 52,
              color: CryptoColors.accent,
            ),
            () => open(CryptoMyAssetsScreen(controller: controller)),
          ),
        ],
      );
    },
  );

  Widget _secondary(IconData icon, String label, VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 22, color: const Color(0xFFE8E8E8)),
        label: Text(label, style: cryptoText(15, weight: FontWeight.w500)),
        style: FilledButton.styleFrom(
          backgroundColor: CryptoColors.secondaryButton,
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
          side: const BorderSide(color: Color(0x1AFFFFFF)),
        ),
      );

  Widget _entry(
    String title,
    String subtitle,
    Widget visual,
    VoidCallback onTap,
  ) => Material(
    color: CryptoColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0x14FFFFFF)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 152),
        padding: const EdgeInsets.all(18),
        child: Row(
          spacing: 14,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text(
                    title,
                    style: cryptoText(16, weight: FontWeight.w600, height: 1.3),
                  ),
                  Text(
                    subtitle,
                    style: cryptoText(12, color: CryptoColors.muted),
                  ),
                  Text(
                    'Voir ›',
                    style: cryptoText(
                      12,
                      color: CryptoColors.accent,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 104,
              height: 80,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: CryptoColors.control,
                borderRadius: BorderRadius.circular(14),
              ),
              child: visual,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Vignette tracée avec l'historique réel de la première capitalisation.
class _MiniChart extends StatefulWidget {
  const _MiniChart({required this.controller, required this.symbol});

  final CryptoController controller;
  final String symbol;

  @override
  State<_MiniChart> createState() => _MiniChartState();
}

class _MiniChartState extends State<_MiniChart> {
  late final Future<List<Candle>> _candles = widget.controller.api.candles(
    widget.symbol,
    CandleRange.day,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _candles,
    builder: (context, snapshot) => CryptoCandleChart(
      candles: snapshot.data ?? const [],
      height: 60,
      compact: true,
    ),
  );
}
