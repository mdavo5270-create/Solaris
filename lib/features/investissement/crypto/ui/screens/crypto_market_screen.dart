import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../catalog/crypto_definition.dart';
import '../../contracts/crypto_api.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import '../widgets/crypto_row_card.dart';
import 'crypto_detail_market_screen.dart';
import 'crypto_nft_detail_screen.dart';
import 'crypto_result_screen.dart';
import 'crypto_skin_detail_screen.dart';

enum CryptoMarketTab {
  all('Tout'),
  coins('Coins'),
  tokens('Tokens'),
  favorites('Favoris'),
  packs('Packs BERM'),
  nft('NFT');

  const CryptoMarketTab(this.label);

  final String label;
}

class CryptoMarketScreen extends StatefulWidget {
  const CryptoMarketScreen({
    super.key,
    required this.controller,
    this.initialTab = CryptoMarketTab.all,
  });

  final CryptoController controller;
  final CryptoMarketTab initialTab;

  @override
  State<CryptoMarketScreen> createState() => _CryptoMarketScreenState();
}

class _CryptoMarketScreenState extends State<CryptoMarketScreen> {
  late CryptoMarketTab _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final rows = _rows(context, widget.controller.snapshot!);
      return CryptoPage(
        fullWidth: true,
        children: [
          const CryptoBackHeader(title: 'Marché des crypto-monnaies'),
          SizedBox(
            key: const ValueKey('crypto-market-filters'),
            width: double.infinity,
            child: Wrap(
              textDirection: TextDirection.ltr,
              spacing: 4,
              runSpacing: 8,
              children: [for (final tab in CryptoMarketTab.values) _chip(tab)],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _tab == CryptoMarketTab.favorites
                    ? 'Aucun favori. Touchez ☆ sur une fiche.'
                    : 'Plus rien de disponible.',
                textAlign: TextAlign.center,
                style: cryptoText(13, color: CryptoColors.muted),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
        ],
      );
    },
  );

  Widget _chip(CryptoMarketTab tab) => Material(
    key: ValueKey('crypto-market-tab-${tab.name}'),
    color: tab == _tab ? CryptoColors.tabActive : CryptoColors.surface,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: () => setState(() => _tab = tab),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        child: Center(
          widthFactor: 1,
          child: Text(
            tab.label,
            style: cryptoText(
              12,
              color: tab == _tab ? Colors.white : CryptoColors.muted,
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _rows(BuildContext context, CryptoSnapshot data) {
    void open(Widget screen) => Navigator.of(context).push(cryptoRoute(screen));
    final controller = widget.controller;

    if (_tab == CryptoMarketTab.packs || _tab == CryptoMarketTab.nft) {
      final nft = _tab == CryptoMarketTab.nft;
      final kind = nft ? CollectibleKind.nft : CollectibleKind.skin;
      return [
        for (final item in controller.api.catalog.collectibles)
          // Un NFT acheté quitte définitivement le marché.
          if (item.kind == kind && !(nft && data.owned.contains(item.id)))
            CryptoRowCard(
              badge: '?',
              name: item.name,
              subtitle: nft ? item.collection : 'Skin BERM',
              value: nft
                  ? '${quantity(controller.api.catalog.asset(item.priceCurrency!), item.priceUnits!)} '
                        '${item.priceCurrency}'
                  : 'Non disponible',
              detail: data.owned.contains(item.id) ? 'Possédé' : '',
              onTap: () => open(
                nft
                    ? CryptoNftDetailScreen(controller: controller, id: item.id)
                    : CryptoSkinDetailScreen(
                        controller: controller,
                        id: item.id,
                      ),
              ),
            ),
      ];
    }

    bool visible(CryptoQuote q) => switch (_tab) {
      CryptoMarketTab.all => true,
      CryptoMarketTab.coins => q.asset.type == CryptoType.coin,
      CryptoMarketTab.tokens => q.asset.type == CryptoType.token,
      CryptoMarketTab.favorites => q.favorite,
      CryptoMarketTab.packs || CryptoMarketTab.nft => false,
    };

    return [
      for (final q in data.quotes.where(visible))
        CryptoRowCard(
          key: ValueKey(q.asset.symbol),
          badge: q.asset.symbol[0],
          name: q.asset.name,
          subtitle: q.asset.symbol,
          value: unitPrice(q.asset, q.priceMinor),
          detail: variationLabel(q.priceMinor, q.previousMinor),
          detailColor: variationColor(q.priceMinor, q.previousMinor),
          onTap: () => open(
            CryptoDetailMarketScreen(
              controller: controller,
              symbol: q.asset.symbol,
            ),
          ),
        ),
    ];
  }
}
