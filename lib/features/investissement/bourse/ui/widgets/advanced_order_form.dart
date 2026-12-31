import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/format/decimal_input_formatters.dart';
import '../../../../../core/format/money_format.dart';
import '../../application/stocks_providers.dart';
import '../../catalog/stock_definition.dart';
import '../../contracts/stocks_api.dart';
import '../../contracts/trading_api.dart';
import '../../rules/orders/order_rules.dart';
import 'market_sync_banner.dart';
import 'market_theme.dart';

String orderResultMessage(OrderResult result) => switch (result) {
  OrderResult.filled => 'Ordre exécuté.',
  OrderResult.placed => 'Ordre enregistré.',
  OrderResult.insufficientFunds => 'Solde insuffisant sur le Compte Titres.',
  OrderResult.insufficientShares => 'Quantité disponible insuffisante.',
  OrderResult.insufficientAvailableShares =>
    'Le flottant disponible ne permet pas cet achat.',
  OrderResult.invalidQuantity => 'Saisissez une quantité valide.',
  OrderResult.invalidPrice => 'Saisissez un prix valide.',
  OrderResult.marketUpdating => 'Mise à jour des prix en cours.',
};

/// Ticket d'ordre : marché, limite, stop-loss, take-profit.
class AdvancedOrderForm extends StatefulWidget {
  const AdvancedOrderForm({
    super.key,
    required this.providers,
    required this.stock,
    required this.side,
  });

  final StocksProviders providers;
  final StockDefinition stock;
  final OrderSide side;

  @override
  State<AdvancedOrderForm> createState() => _AdvancedOrderFormState();
}

class _AdvancedOrderFormState extends State<AdvancedOrderForm> {
  final _quantity = TextEditingController();
  final _amount = TextEditingController();
  final _price = TextEditingController();
  OrderType _type = OrderType.market;
  TimeInForce _tif = TimeInForce.gtc;
  bool _byAmount = false;
  bool _busy = false;
  OrderPreview? _preview;
  int _request = 0;
  int _resolved = 0;

  bool get _buy => widget.side == OrderSide.buy;
  bool get _usesAmount => _buy && _byAmount && _type == OrderType.market;
  bool get _isStop =>
      _type == OrderType.stopLoss || _type == OrderType.takeProfit;

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void dispose() {
    _quantity.dispose();
    _amount.dispose();
    _price.dispose();
    super.dispose();
  }

  OrderRequest _order(int quantity) => OrderRequest(
    ticker: widget.stock.ticker,
    side: widget.side,
    type: _type,
    quantity: quantity,
    tif: _type == OrderType.market ? TimeInForce.gtc : _tif,
    limitMinor: _type == OrderType.limit ? parseLiraToMinor(_price.text) : null,
    stopMinor: _isStop ? parseLiraToMinor(_price.text) : null,
  );

  Future<int> _resolveQuantity() async {
    if (!_usesAmount) return int.tryParse(_quantity.text) ?? 0;
    final budget = parseLiraToMinor(_amount.text) ?? 0;
    if (budget <= 0 || budget > widget.providers.stocksCashMinor) return 0;
    return widget.providers.trading!.maxQuantity(
      _order(0),
      budgetMinor: budget,
    );
  }

  Future<void> _update() async {
    final request = ++_request;
    final quantity = await _resolveQuantity();
    final preview = await widget.providers.trading!.preview(_order(quantity));
    if (!mounted || request != _request) return;
    setState(() {
      _resolved = quantity;
      _preview = preview;
    });
  }

  void _change(VoidCallback change) {
    // L'estimation précédente ne doit plus pouvoir être confirmée.
    setState(() {
      change();
      _preview = null;
    });
    _update();
  }

  Future<void> _max() async {
    if (_usesAmount) {
      final cash = widget.providers.stocksCashMinor;
      _change(() {
        _amount.text =
            '${cash ~/ 100}.${(cash % 100).toString().padLeft(2, '0')}';
      });
      return;
    }
    final maximum = await widget.providers.trading!.maxQuantity(_order(0));
    if (!mounted) return;
    _change(() => _quantity.text = '$maximum');
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await widget.providers.placeOrder(_order(_resolved));
    if (!mounted) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(orderResultMessage(result))));
  }

  Widget _line(String label, int minor, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label, style: MarketColors.small)),
        Text(
          formatLira(minor),
          style: TextStyle(
            color: Colors.white,
            fontSize: strong ? 16 : 13,
            fontWeight: strong ? FontWeight.w800 : FontWeight.w400,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.providers,
    builder: (context, _) {
      final preview = _preview;
      final error = preview?.error;
      final ready =
          preview != null &&
          error == null &&
          _resolved > 0 &&
          !_busy &&
          !widget.providers.isCatchingUp;
      final types = _buy
          ? const [OrderType.market, OrderType.limit]
          : OrderType.values;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${_buy ? 'Acheter' : 'Vendre'} ${widget.stock.ticker}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              MarketSyncBanner(providers: widget.providers),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final type in types)
                    ChoiceChip(
                      label: Text(type.label),
                      selected: _type == type,
                      onSelected: (_) => _change(() {
                        _type = type;
                        _price.clear();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (_type != OrderType.market) ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final tif in TimeInForce.values)
                      ChoiceChip(
                        label: Text(tif.label),
                        selected: _tif == tif,
                        onSelected: (_) => _change(() => _tif = tif),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _isStop ? 'Prix de déclenchement' : 'Prix limite',
                  style: MarketColors.small,
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey('order-price-field'),
                  controller: _price,
                  onChanged: (_) => _change(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: decimalInputFormatters(2),
                  decoration: InputDecoration(
                    hintText: '0',
                    suffixText: 'Lira',
                  ),
                ),
              ],
              if (_buy && _type == OrderType.market) ...[
                const SizedBox(height: 14),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Quantité')),
                    ButtonSegment(value: true, label: Text('Montant')),
                  ],
                  selected: {_byAmount},
                  onSelectionChanged: (values) =>
                      _change(() => _byAmount = values.first),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                _usesAmount ? 'Montant' : 'Nombre de parts',
                style: MarketColors.small,
              ),
              const SizedBox(height: 6),
              TextField(
                key: ValueKey(
                  _usesAmount ? 'order-amount-field' : 'order-quantity-field',
                ),
                controller: _usesAmount ? _amount : _quantity,
                onChanged: (_) => _change(() {}),
                keyboardType: TextInputType.numberWithOptions(
                  decimal: _usesAmount,
                ),
                inputFormatters: _usesAmount
                    ? decimalInputFormatters(2)
                    : [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '0',
                  suffixIcon: TextButton(
                    key: const ValueKey('order-max-button'),
                    onPressed: _max,
                    child: const Text('Max'),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 56,
                    minHeight: 48,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (preview != null) ...[
                if (_usesAmount)
                  Text('$_resolved parts estimées', style: MarketColors.small),
                _line('Sous-total', preview.subtotalMinor),
                _line('Frais', preview.feesMinor),
                if (_type == OrderType.market)
                  _line('Spread et impact estimés', preview.slippageMinor),
                if (preview.reservedCashMinor > 0)
                  _line('Montant réservé', preview.reservedCashMinor),
                if (preview.reservedShares > 0)
                  Text(
                    '${preview.reservedShares} parts seront réservées',
                    style: MarketColors.small,
                  ),
                _line(
                  _buy ? 'Total débité' : 'Net estimé',
                  preview.totalMinor,
                  strong: true,
                ),
                if (preview.cappedProfitLossMinor > 0)
                  Text(
                    'Plafond de carte : '
                    '${formatLira(preview.cappedProfitLossMinor)} '
                    'de bénéfice ne seront pas crédités.',
                    style: const TextStyle(
                      color: MarketColors.down,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (error != null &&
                    (_type == OrderType.market || _price.text.isNotEmpty))
                  Text(
                    orderResultMessage(error),
                    style: const TextStyle(color: MarketColors.down),
                  ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _buy ? MarketColors.gold : MarketColors.down,
                  foregroundColor: Colors.black,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: ready ? _submit : null,
                child: Text(_buy ? 'Confirmer l’achat' : 'Confirmer la vente'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
