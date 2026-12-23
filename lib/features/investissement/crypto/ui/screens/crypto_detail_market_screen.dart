import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import '../../contracts/crypto_api.dart';
import '../../rules/pricing/crypto_candles_builder.dart';
import '../theme/crypto_theme.dart';
import '../widgets/crypto_back_header.dart';
import '../widgets/crypto_candle_chart.dart';
import 'crypto_buy_screen.dart';
import 'crypto_result_screen.dart';

/// Fiche marché : achat uniquement.
class CryptoDetailMarketScreen extends StatelessWidget {
  const CryptoDetailMarketScreen({
    super.key,
    required this.controller,
    required this.symbol,
  });

  final CryptoController controller;
  final String symbol;

  @override
  Widget build(BuildContext context) => CryptoDetailView(
    controller: controller,
    symbol: symbol,
    panel: (q) {
      final initial = q.asset.availableUnits;
      return CryptoStockPanel(
        leftLabel: 'Prix actuel',
        left: unitPrice(q.asset, q.priceMinor),
        rightLabel: 'Capitalisation',
        right: lira(q.marketCapMinor),
        headline:
            'Disponible à l’achat : ${quantity(q.asset, q.availableUnits)}',
        fraction: initial == 0 ? 0 : q.availableUnits / initial,
        caption: 'Quantité disponible à l’achat',
      );
    },
    actions: (q) => [
      CryptoButton(
        'Acheter',
        height: 50,
        onTap: () => Navigator.of(context).push(
          cryptoRoute(CryptoBuyScreen(controller: controller, symbol: symbol)),
        ),
      ),
    ],
  );
}

class CryptoStockPanel extends StatelessWidget {
  const CryptoStockPanel({
    super.key,
    required this.leftLabel,
    required this.left,
    required this.rightLabel,
    required this.right,
    required this.headline,
    required this.fraction,
    required this.caption,
  });

  final String leftLabel;
  final String left;
  final String rightLabel;
  final String right;
  final String headline;
  final double fraction;
  final String caption;

  Widget _figure(String label, String value, CrossAxisAlignment align) =>
      Column(
        crossAxisAlignment: align,
        spacing: 6,
        children: [
          Text(label, style: cryptoText(11, color: CryptoColors.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: cryptoText(16, weight: FontWeight.w500)),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: CryptoColors.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(child: _figure(leftLabel, left, CrossAxisAlignment.start)),
            Expanded(
              child: _figure(rightLabel, right, CrossAxisAlignment.start),
            ),
          ],
        ),
        Text(headline, style: cryptoText(13)),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 14,
            color: CryptoColors.accent,
            backgroundColor: CryptoColors.track,
          ),
        ),
        Text(caption, style: cryptoText(11, color: CryptoColors.muted)),
      ],
    ),
  );
}

/// Structure commune aux deux fiches : favori, périodes, chandeliers.
class CryptoDetailView extends StatefulWidget {
  const CryptoDetailView({
    super.key,
    required this.controller,
    required this.symbol,
    required this.panel,
    required this.actions,
  });

  final CryptoController controller;
  final String symbol;
  final Widget Function(CryptoQuote) panel;
  final List<Widget> Function(CryptoQuote) actions;

  @override
  State<CryptoDetailView> createState() => _CryptoDetailViewState();
}

class _CryptoDetailViewState extends State<CryptoDetailView> {
  static const _months = [
    'Janv', 'Févr', 'Mars', 'Avr', 'Mai', 'Juin', //
    'Juil', 'Août', 'Sept', 'Oct', 'Nov', 'Déc',
  ];

  CandleRange _range = CandleRange.sixMonths;
  List<Candle> _candles = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final range = _range;
    final candles = await widget.controller.api.candles(widget.symbol, range);
    if (mounted && range == _range) setState(() => _candles = candles);
  }

  String _dateLabel(Candle c) {
    final unit = _range.resolution == 'h' ? 3600000 : 86400000;
    final date = DateTime.fromMillisecondsSinceEpoch(c.bucket * unit);
    return switch (_range) {
      CandleRange.day => '${date.hour} h',
      CandleRange.week || CandleRange.month => '${date.day}/${date.month}',
      _ => _months[date.month - 1],
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final q = widget.controller.snapshot!.quote(widget.symbol);
      final start = _candles.isEmpty ? q.priceMinor : _candles.first.openMinor;
      final actions = widget.actions(q);
      return CryptoPage(
        footer: [
          Row(
            spacing: 10,
            children: [for (final a in actions) Expanded(child: a)],
          ),
        ],
        children: [
          CryptoBackHeader(
            title: q.asset.name,
            trailing: CryptoRoundButton(
              label: q.favorite ? '★' : '☆',
              tooltip: q.favorite
                  ? 'Retirer des favoris'
                  : 'Ajouter aux favoris',
              color: CryptoColors.warning,
              size: 20,
              onTap: () => widget.controller.toggleFavorite(widget.symbol),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final range in CandleRange.values)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _period(range),
                  ),
                ),
            ],
          ),
          Text(
            '${q.asset.symbol} = ${unitPrice(q.asset, q.priceMinor)}',
            style: cryptoText(26, weight: FontWeight.w600),
          ),
          Text(
            variationLabel(q.priceMinor, start),
            style: cryptoText(13, color: variationColor(q.priceMinor, start)),
          ),
          CryptoCandleChart(candles: _candles),
          if (_candles.length > 6)
            Padding(
              padding: const EdgeInsets.only(right: 48),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 7; i++)
                    Text(
                      _dateLabel(_candles[i * (_candles.length - 1) ~/ 6]),
                      style: cryptoText(11, color: CryptoColors.muted),
                    ),
                ],
              ),
            ),
          widget.panel(q),
        ],
      );
    },
  );

  Widget _period(CandleRange range) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: () {
      setState(() => _range = range);
      _load();
    },
    child: Container(
      padding: EdgeInsets.symmetric(
        vertical: 8,
        horizontal: range == _range ? 12 : 4,
      ),
      decoration: BoxDecoration(
        color: range == _range ? CryptoColors.chip : null,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        range.label,
        style: cryptoText(
          12,
          color: range == _range ? Colors.white : CryptoColors.muted,
        ),
      ),
    ),
  );
}
