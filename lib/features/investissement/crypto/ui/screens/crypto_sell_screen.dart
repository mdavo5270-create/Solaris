import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/crypto_controller.dart';
import '../../catalog/crypto_definition.dart';
import '../../rules/execution/quote_lock.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import 'crypto_buy_screen.dart';
import 'crypto_result_screen.dart';

/// Vente : saisie de la quantité.
class CryptoSellScreen extends StatefulWidget {
  const CryptoSellScreen({
    super.key,
    required this.controller,
    required this.symbol,
  });

  final CryptoController controller;
  final String symbol;

  @override
  State<CryptoSellScreen> createState() => _CryptoSellScreenState();
}

class _CryptoSellScreenState extends State<CryptoSellScreen> {
  final _input = TextEditingController();
  QuoteLock? _lock;
  String? _lockError;

  @override
  void initState() {
    super.initState();
    _relock();
  }

  Future<void> _relock() async {
    try {
      final lock = await widget.controller.api.lockQuote(widget.symbol);
      if (mounted) {
        setState(() {
          _lock = lock;
          _lockError = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _lockError = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lock = _lock;
    if (lock == null) {
      if (_lockError != null) {
        return CryptoPage(
          children: [
            const CryptoBackHeader(title: 'Ordres suspendus'),
            Text(
              _lockError!,
              style: cryptoText(14, color: CryptoColors.warning),
            ),
          ],
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final api = widget.controller.api;
    final data = widget.controller.snapshot!;
    final q = data.quote(widget.symbol);
    final amount = parseDecimal(_input.text, q.asset.decimals) ?? 0;
    final order = api.previewSell(lock, amount);
    return CryptoPage(
      footer: [
        CryptoButton(
          'Confirmer la vente',
          color: CryptoColors.sell,
          foreground: Colors.white,
          onTap: amount <= 0 || order.totalMinor <= 0
              ? null
              : () async {
                  await Navigator.of(context).push(
                    cryptoRoute(
                      CryptoSellRecapScreen(
                        controller: widget.controller,
                        lock: lock,
                        units: amount,
                      ),
                    ),
                  );
                  // Retour depuis le récapitulatif : nouveau prix si expiré.
                  if (mounted && lock.isExpired(api.now())) await _relock();
                },
        ),
      ],
      children: [
        CryptoBackHeader(title: 'Vendre ${q.asset.symbol}'),
        CryptoAmountField(
          label: 'Quantité à vendre',
          suffix: q.asset.symbol,
          controller: _input,
          onChanged: (_) => setState(() {}),
          decimals: q.asset.decimals,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const ValueKey('crypto-sell-max-button'),
            onPressed: q.heldUnits > 0
                ? () {
                    _input.text = _quantityInput(q.asset, q.heldUnits);
                    setState(() {});
                  }
                : null,
            child: const Text('Max'),
          ),
        ),
        CryptoInfoPanel({
          'Crypto': q.asset.name,
          'Vous détenez': quantity(q.asset, q.heldUnits),
          'Prix unitaire': unitPrice(q.asset, lock.priceMinor),
          'Frais': lira(order.feesMinor),
          if (order.impactBps > 0)
            'Impact de marché': formatPercent(order.impactBps),
          'Vous recevez': lira(order.totalMinor),
        }),
        if (amount > q.heldUnits)
          Text(
            'Quantité détenue insuffisante',
            style: cryptoText(13, color: const Color(0xFFFF8A80)),
          ),
        QuoteCountdown(key: ValueKey(lock.createdAt), lock: lock, api: api),
      ],
    );
  }

  String _quantityInput(CryptoAsset asset, int units) {
    final scale = BigInt.from(10).pow(asset.decimals).toInt();
    if (asset.decimals == 0) return '$units';
    final whole = units ~/ scale;
    final fraction = (units % scale)
        .toString()
        .padLeft(asset.decimals, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$whole' : '$whole.$fraction';
  }
}

/// VenteRecap : confirmation au prix bloqué.
class CryptoSellRecapScreen extends StatefulWidget {
  const CryptoSellRecapScreen({
    super.key,
    required this.controller,
    required this.lock,
    required this.units,
  });

  final CryptoController controller;
  final QuoteLock lock;
  final int units;

  @override
  State<CryptoSellRecapScreen> createState() => _CryptoSellRecapScreenState();
}

class _CryptoSellRecapScreenState extends State<CryptoSellRecapScreen> {
  bool _busy = false;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    final result = await widget.controller.run(
      () => widget.controller.api.sell(widget.lock, widget.units),
    );
    if (mounted) {
      showCryptoResult(
        context,
        widget.controller,
        result,
        CryptoOperation.sell,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.controller.api;
    final asset = api.catalog.asset(widget.lock.symbol);
    final order = api.previewSell(widget.lock, widget.units);
    return CryptoPage(
      footer: [
        CryptoButton(
          'Confirmer la vente',
          color: CryptoColors.sell,
          foreground: Colors.white,
          onTap: _busy ? null : _confirm,
        ),
      ],
      children: [
        const CryptoBackHeader(title: 'Récapitulatif'),
        CryptoInfoPanel({
          'Crypto': asset.name,
          'Quantité vendue': '${quantity(asset, widget.units)} ${asset.symbol}',
          'Prix unitaire': unitPrice(asset, widget.lock.priceMinor),
          'Frais': lira(order.feesMinor),
          if (order.impactBps > 0)
            'Impact de marché': formatPercent(order.impactBps),
          'Vous recevez': lira(order.totalMinor),
        }),
        QuoteCountdown(lock: widget.lock, api: api),
      ],
    );
  }
}
