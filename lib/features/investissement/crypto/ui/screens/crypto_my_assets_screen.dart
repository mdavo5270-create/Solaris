import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../catalog/crypto_definition.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import '../widgets/crypto_row_card.dart';
import 'crypto_detail_owned_screen.dart';
import 'crypto_nft_detail_screen.dart';
import 'crypto_result_screen.dart';
import 'crypto_skin_detail_screen.dart';

class CryptoMyAssetsScreen extends StatelessWidget {
  const CryptoMyAssetsScreen({super.key, required this.controller});

  final CryptoController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final data = controller.snapshot!;
      final held = data.quotes.where((q) => q.heldUnits > 0).toList();
      final items = controller.api.catalog.collectibles
          .where((c) => data.owned.contains(c.id))
          .toList();
      void open(Widget screen) =>
          Navigator.of(context).push(cryptoRoute(screen));
      return CryptoPage(
        children: [
          const CryptoBackHeader(title: 'Mes crypto-monnaies'),
          if (held.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Vous ne détenez aucune crypto.',
                textAlign: TextAlign.center,
                style: cryptoText(14, color: CryptoColors.muted),
              ),
            )
          else
            Column(
              children: [
                for (final q in held)
                  CryptoRowCard(
                    key: ValueKey('owned-${q.asset.symbol}'),
                    badge: q.asset.symbol[0],
                    name: q.asset.name,
                    subtitle:
                        '${quantity(q.asset, q.heldUnits)} ${q.asset.symbol}',
                    value: lira(q.valueMinor),
                    detail: variationLabel(q.priceMinor, q.previousMinor),
                    detailColor: variationColor(q.priceMinor, q.previousMinor),
                    onTap: () => open(
                      CryptoDetailOwnedScreen(
                        controller: controller,
                        symbol: q.asset.symbol,
                      ),
                    ),
                  ),
              ],
            ),
          if (items.isNotEmpty) ...[
            Text(
              'Skins et NFT',
              style: cryptoText(16, weight: FontWeight.w600),
            ),
            Column(
              children: [
                for (final item in items)
                  CryptoRowCard(
                    badge: item.kind == CollectibleKind.nft ? 'N' : 'S',
                    name: item.name,
                    subtitle: item.collection,
                    value: item.kind == CollectibleKind.nft
                        ? '${quantity(controller.api.catalog.asset(item.priceCurrency!), item.priceUnits!)} '
                              '${item.priceCurrency}'
                        : 'Non disponible',
                    detail: 'Possédé',
                    onTap: () => open(
                      item.kind == CollectibleKind.nft
                          ? CryptoNftDetailScreen(
                              controller: controller,
                              id: item.id,
                            )
                          : CryptoSkinDetailScreen(
                              controller: controller,
                              id: item.id,
                            ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}
