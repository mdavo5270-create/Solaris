import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/crypto_controller.dart';
import '../../contracts/crypto_api.dart';
import '../../rules/execution/quote_lock.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import 'crypto_result_screen.dart';

/// Mention du prix bloqué avec le décompte réel.
class QuoteCountdown extends StatefulWidget {
  const QuoteCountdown({super.key, required this.lock, required this.api});

  final QuoteLock lock;
  final CryptoApi api;

  @override
  State<QuoteCountdown> createState() => _QuoteCountdownState();
}

class _QuoteCountdownState extends State<QuoteCountdown> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.lock.remainingSeconds(widget.api.now());
    return Text(
      left > 0
          ? 'Le prix est bloqué pendant 30 secondes. Reste $left s.'
          : 'Prix expiré. Revenez en arrière pour obtenir un nouveau prix.',
      style: cryptoText(
        12,
        color: left > 0 ? CryptoColors.muted : CryptoColors.warning,
        height: 1.5,
      ),
    );
  }
}

/// Achat : saisie du montant.
class CryptoBuyScreen extends StatefulWidget {
  const CryptoBuyScreen({
    super.key,
    required this.controller,
    required this.symbol,
  });

  final CryptoController controller;
  final String symbol;

  @override
  State<CryptoBuyScreen> createState() => _CryptoBuyScreenState();
}

class _CryptoBuyScreenState extends State<CryptoBuyScreen> {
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
    final amount = parseDecimal(_input.text, 2) ?? 0;
    final order = api.previewBuy(lock, amount);
    return CryptoPage(
      footer: [
        CryptoButton(
          'Confirmer l’achat',
          onTap: order.units <= 0
              ? null
              : () async {
                  await Navigator.of(context).push(
                    cryptoRoute(
                      CryptoBuyRecapScreen(
                        controller: widget.controller,
                        lock: lock,
                        amountMinor: amount,
                      ),
                    ),
                  );
                  // Retour depuis le récapitulatif : nouveau prix si expiré.
                  if (mounted && lock.isExpired(api.now())) await _relock();
                },
        ),
      ],
      children: [
        CryptoBackHeader(title: 'Acheter ${q.asset.symbol}'),
        CryptoAmountField(
          label: 'Montant à payer',
          suffix: 'Lira',
          controller: _input,
          onChanged: (_) => setState(() {}),
        ),
        CryptoInfoPanel({
          'Crypto': q.asset.name,
          'Vous recevez': '${quantity(q.asset, order.units)} ${q.asset.symbol}',
          'Prix unitaire': unitPrice(q.asset, lock.priceMinor),
          'Frais': lira(order.feesMinor),
          if (order.impactBps > 0)
            'Impact de marché': formatPercent(order.impactBps),
          'Total à payer': lira(order.totalMinor),
          'Votre solde': lira(data.cryptoMinor),
          'Stock disponible': quantity(q.asset, q.availableUnits),
        }),
        QuoteCountdown(key: ValueKey(lock.createdAt), lock: lock, api: api),
      ],
    );
  }
}

/// AchatRecap : confirmation au prix bloqué.
class CryptoBuyRecapScreen extends StatefulWidget {
  const CryptoBuyRecapScreen({
    super.key,
    required this.controller,
    required this.lock,
    required this.amountMinor,
  });

  final CryptoController controller;
  final QuoteLock lock;
  final int amountMinor;

  @override
  State<CryptoBuyRecapScreen> createState() => _CryptoBuyRecapScreenState();
}

class _CryptoBuyRecapScreenState extends State<CryptoBuyRecapScreen> {
  bool _busy = false;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    final result = await widget.controller.run(
      () => widget.controller.api.buy(widget.lock, widget.amountMinor),
    );
    if (mounted) {
      showCryptoResult(context, widget.controller, result, CryptoOperation.buy);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.controller.api;
    final asset = api.catalog.asset(widget.lock.symbol);
    final order = api.previewBuy(widget.lock, widget.amountMinor);
    return CryptoPage(
      footer: [
        CryptoButton('Confirmer l’achat', onTap: _busy ? null : _confirm),
      ],
      children: [
        const CryptoBackHeader(title: 'Récapitulatif'),
        CryptoInfoPanel({
          'Crypto': asset.name,
          'Quantité': '${quantity(asset, order.units)} ${asset.symbol}',
          'Prix unitaire': unitPrice(asset, widget.lock.priceMinor),
          'Frais': lira(order.feesMinor),
          if (order.impactBps > 0)
            'Impact de marché': formatPercent(order.impactBps),
          'Total à payer': lira(order.totalMinor),
        }),
        QuoteCountdown(lock: widget.lock, api: api),
      ],
    );
  }
}
