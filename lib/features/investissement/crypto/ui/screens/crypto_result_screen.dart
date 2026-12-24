import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../rules/execution/crypto_order_validator.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import '../widgets/crypto_status_screen.dart';
import 'crypto_deposit_screen.dart';
import 'crypto_market_screen.dart';
import 'crypto_my_assets_screen.dart';

enum CryptoOperation { deposit, withdraw, buy, sell, skin, nft }

/// Route avec retour à l'accueil du module.
Route<void> cryptoRoute(Widget screen) =>
    MaterialPageRoute<void>(builder: (_) => screen);

void showCryptoResult(
  BuildContext context,
  CryptoController controller,
  CryptoResult result,
  CryptoOperation operation, {
  int? amountMinor,
}) => Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
  cryptoRoute(
    CryptoResultScreen(
      controller: controller,
      result: result,
      operation: operation,
      amountMinor: amountMinor,
    ),
  ),
  (route) => route.isFirst,
);

class CryptoResultScreen extends StatelessWidget {
  const CryptoResultScreen({
    super.key,
    required this.controller,
    required this.result,
    required this.operation,
    this.amountMinor,
  });

  final CryptoController controller;
  final CryptoResult result;
  final CryptoOperation operation;
  final int? amountMinor;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context, rootNavigator: true);
    void home() => navigator.popUntil((r) => r.isFirst);
    void open(Widget screen) =>
        navigator.pushAndRemoveUntil(cryptoRoute(screen), (r) => r.isFirst);
    Widget secondary(String label, VoidCallback onTap) => CryptoButton(
      label,
      onTap: onTap,
      color: CryptoColors.control,
      foreground: Colors.white,
    );
    final homeButton = secondary('Retour à l’accueil', home);

    if (result.isSuccess && operation == CryptoOperation.skin) {
      return CryptoStatusScreen(
        success: false,
        title: 'Achat indisponible',
        message:
            'L’achat des skins BERM en argent réel n’est pas disponible.\n'
            'Aucun montant n’a été débité.',
        actions: [homeButton],
      );
    }

    if (result.isSuccess) {
      final transferMessage =
          operation == CryptoOperation.deposit ||
              operation == CryptoOperation.withdraw
          ? 'Votre compte est à jour.\n'
                'Montant : ${lira(amountMinor ?? 0)}\n'
                'Solde Compte Courant : '
                '${lira(controller.snapshot!.checkingMinor)}\n'
                'Solde Compte Crypto : '
                '${lira(controller.snapshot!.cryptoMinor)}\n'
                'Frais : ${lira(0)}'
          : 'Votre compte est à jour.';
      return CryptoStatusScreen(
        success: true,
        title: 'Opération réussie',
        message: transferMessage,
        actions: [
          CryptoButton('Retour à l’accueil', onTap: home),
          secondary(
            'Voir mes cryptos',
            () => open(CryptoMyAssetsScreen(controller: controller)),
          ),
        ],
      );
    }

    final deposit = CryptoButton(
      'Faire un dépôt',
      onTap: () => open(CryptoDepositScreen(controller: controller)),
    );
    final (title, message, actions) = switch (result.failure!) {
      CryptoFailure.insufficientFunds => (
        'Solde insuffisant',
        'Il vous manque ${lira(result.missingMinor)}.\n'
            'Aucune somme n’a été débitée.',
        [
          // Un dépôt ne s'alimente pas lui-même.
          if (operation != CryptoOperation.deposit &&
              operation != CryptoOperation.withdraw)
            deposit,
          homeButton,
        ],
      ),
      CryptoFailure.stockExhausted => (
        'Stock épuisé',
        'Cette crypto n’est plus disponible pour le moment.\n'
            'Aucune somme n’a été débitée.',
        [
          CryptoButton(
            'Retour au marché',
            onTap: () => open(CryptoMarketScreen(controller: controller)),
          ),
        ],
      ),
      CryptoFailure.priceExpired => (
        'Opération échouée',
        'Prix expiré.\nAucune somme n’a été débitée.',
        [homeButton],
      ),
      CryptoFailure.insufficientHoldings => (
        'Opération échouée',
        'Quantité détenue insuffisante.\nAucune somme n’a été débitée.',
        [homeButton],
      ),
      CryptoFailure.alreadyOwned => (
        'Opération échouée',
        'Vous possédez déjà cet objet.\nAucune somme n’a été débitée.',
        [homeButton],
      ),
      CryptoFailure.invalidAmount => (
        'Montant invalide',
        'Montant invalide.\nAucune somme n’a été débitée.',
        [homeButton],
      ),
      CryptoFailure.realMoneyUnavailable => (
        'Achat indisponible',
        'L’achat des skins BERM en argent réel n’est pas disponible.\n'
            'Aucun montant n’a été débité.',
        [homeButton],
      ),
      CryptoFailure.clockRollback => (
        'Opérations suspendues',
        'L’horloge de l’appareil a reculé. Les ordres sont bloqués '
            'jusqu’au retour à une heure cohérente.\n'
            'Aucune somme n’a été débitée.',
        [homeButton],
      ),
      CryptoFailure.operationsSuspended => (
        'Opérations suspendues',
        'Le transfert n’a pas pu être effectué.\n'
            'Aucune somme n’a été débitée.',
        [homeButton],
      ),
    };
    return CryptoStatusScreen(
      success: false,
      topGap: 146,
      title: title,
      message: message,
      actions: actions,
    );
  }
}
