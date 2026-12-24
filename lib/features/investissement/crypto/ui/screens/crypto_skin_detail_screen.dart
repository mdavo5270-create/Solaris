import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../catalog/crypto_definition.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import 'crypto_result_screen.dart';

/// Structure commune aux fiches Skin BERM et NFT.
class CryptoCollectibleView extends StatefulWidget {
  const CryptoCollectibleView({
    super.key,
    required this.controller,
    required this.id,
  });

  final CryptoController controller;
  final String id;

  @override
  State<CryptoCollectibleView> createState() => _CryptoCollectibleViewState();
}

class _CryptoCollectibleViewState extends State<CryptoCollectibleView> {
  bool _busy = false;

  Future<void> _buy(CryptoOperation operation) async {
    setState(() => _busy = true);
    final result = await widget.controller.run(
      () => widget.controller.api.buyCollectible(widget.id),
    );
    if (mounted) {
      showCryptoResult(context, widget.controller, result, operation);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final item = widget.controller.api.catalog.collectible(widget.id);
      final skin = item.kind == CollectibleKind.skin;
      final data = widget.controller.snapshot!;
      final owned = data.owned.contains(item.id);
      final priceAsset = skin
          ? null
          : widget.controller.api.catalog.asset(item.priceCurrency!);
      final purchaseLabel = skin
          ? 'Achat hors-jeu indisponible'
          : 'Acheter avec ${priceAsset!.symbol}';
      return CryptoPage(
        footer: [
          CryptoButton(
            owned ? 'Déjà possédé' : purchaseLabel,
            onTap: owned || skin || _busy
                ? null
                : () => _buy(skin ? CryptoOperation.skin : CryptoOperation.nft),
          ),
        ],
        children: [
          CryptoBackHeader(title: item.name),
          Container(
            height: skin ? 340 : 300,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: CryptoColors.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: item.image == null
                ? Icon(
                    Icons.image_not_supported_outlined,
                    size: 52,
                    color: CryptoColors.muted,
                  )
                : Image.asset(item.image!, fit: BoxFit.contain),
          ),
          CryptoInfoPanel(
            skin
                ? {
                    'Type': 'Skin du jeu BERM',
                    'Disponibilité': 'Achat en argent réel non disponible',
                  }
                : {
                    'Collection': item.collection,
                    'Prix':
                        '${quantity(priceAsset!, item.priceUnits!)} '
                        '${priceAsset.symbol}',
                    'Exemplaire': 'Unique',
                  },
          ),
        ],
      );
    },
  );
}

class CryptoSkinDetailScreen extends StatelessWidget {
  const CryptoSkinDetailScreen({
    super.key,
    required this.controller,
    required this.id,
  });

  final CryptoController controller;
  final String id;

  @override
  Widget build(BuildContext context) =>
      CryptoCollectibleView(controller: controller, id: id);
}
