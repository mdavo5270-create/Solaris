import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/format/decimal_input_formatters.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';
import '../../catalog/stock_definition.dart';
import '../../contracts/stocks_api.dart';
import '../../rules/execution/fill_calculator.dart';
import 'advanced_order_form.dart';
import 'market_sync_banner.dart';

class OrderBottomSheet extends StatefulWidget {
  const OrderBottomSheet({
    super.key,
    required this.providers,
    required this.stock,
    required this.side,
  });

  final StocksProviders providers;
  final StockDefinition stock;
  final OrderSide side;

  @override
  State<OrderBottomSheet> createState() => _OrderBottomSheetState();
}

class _OrderBottomSheetState extends State<OrderBottomSheet> {
  bool _byAmount = false;
  final _quantityController = TextEditingController();
  final _amountController = TextEditingController();

  @override
  void dispose() {
    _quantityController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  int? get _quantity {
    final quantity = int.tryParse(_quantityController.text.trim());
    return quantity != null && quantity > 0 ? quantity : null;
  }

  Future<void> _submit() async {
    final quantity = _quantity;
    final amountMinor = _amountMinor;
    OrderResult result;
    if (widget.side == OrderSide.buy) {
      if (_byAmount) {
        if (amountMinor == null || amountMinor <= 0) return;
        result = await widget.providers.api.buyForAmount(
          widget.stock,
          amountMinor,
        );
      } else {
        if (quantity == null) return;
        result = await widget.providers.api.buy(widget.stock, quantity);
      }
    } else {
      if (quantity == null) return;
      result = await widget.providers.api.sell(widget.stock, quantity);
    }
    await widget.providers.refresh();
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_resultMessage(result))));
  }

  @override
  Widget build(BuildContext context) => widget.providers.trading != null
      ? AdvancedOrderForm(
          providers: widget.providers,
          stock: widget.stock,
          side: widget.side,
        )
      : ListenableBuilder(
          listenable: widget.providers,
          builder: (context, _) => _buildSheet(context),
        );

  Widget _buildSheet(BuildContext context) {
    final quote = widget.providers.quotes.firstWhere(
      (item) => item.stock.ticker == widget.stock.ticker,
    );
    final isBuy = widget.side == OrderSide.buy;
    final cashMinor = widget.providers.stocksCashMinor;
    final maximumQuantity = isBuy
        ? _maxAffordableQuantity(cashMinor, quote)
        : _ownedQuantity;
    final estimatedQuantity = _byAmount && isBuy
        ? _maxAffordableQuantity(_amountMinor ?? 0, quote)
        : _quantity ?? 0;
    final fill = FillCalculator();
    final estimatedFill = isBuy
        ? fill.buy(
            stock: widget.stock,
            midMinor: quote.priceMinor,
            quantity: estimatedQuantity,
          )
        : fill.sell(
            stock: widget.stock,
            midMinor: quote.priceMinor,
            quantity: estimatedQuantity,
          );
    final estimatedMinor = estimatedQuantity <= 0
        ? 0
        : isBuy
        ? estimatedFill.totalMinor
        : (estimatedFill.grossMinor - estimatedFill.feesMinor)
              .clamp(0, 1 << 62)
              .toInt();
    final inputValid = _byAmount && isBuy
        ? (_amountMinor ?? 0) > 0 && (_amountMinor ?? 0) <= cashMinor
        : (_quantity ?? 0) > 0 && (_quantity ?? 0) <= maximumQuantity;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${isBuy ? 'Acheter' : 'Vendre'} ${widget.stock.ticker}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              MarketSyncBanner(providers: widget.providers),
              Text(formatLira(quote.priceMinor)),
              if (isBuy) ...[
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Quantité')),
                    ButtonSegment(value: true, label: Text('Montant')),
                  ],
                  selected: {_byAmount},
                  onSelectionChanged: (values) =>
                      setState(() => _byAmount = values.first),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                isBuy && _byAmount
                    ? 'Montant'
                    : isBuy
                    ? 'Nombre total de parts'
                    : 'Nombre total de parts à vendre',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              if (isBuy && _byAmount)
                TextField(
                  key: const ValueKey('order-amount-field'),
                  controller: _amountController,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: decimalInputFormatters(2),
                  decoration: const InputDecoration(
                    hintText: '0',
                    suffixText: 'Lira',
                  ),
                )
              else
                TextField(
                  key: const ValueKey('order-quantity-field'),
                  controller: _quantityController,
                  onChanged: (_) => setState(() {}),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: '0',
                    suffixIcon: !isBuy
                        ? TextButton(
                            key: const ValueKey('sell-max-button'),
                            onPressed: _ownedQuantity > 0
                                ? () {
                                    _quantityController.text =
                                        '$_ownedQuantity';
                                    setState(() {});
                                  }
                                : null,
                            child: const Text('Max'),
                          )
                        : null,
                  ),
                ),
              if (isBuy)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: maximumQuantity > 0
                        ? () {
                            if (_byAmount) {
                              _amountController.text = _formatInputMinor(
                                cashMinor,
                              );
                            } else {
                              _quantityController.text = '$maximumQuantity';
                            }
                            setState(() {});
                          }
                        : null,
                    child: Text(
                      _byAmount
                          ? 'MAX · ${formatLira(cashMinor)}'
                          : 'MAX · $maximumQuantity parts',
                    ),
                  ),
                ),
              if (_byAmount && isBuy)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '$estimatedQuantity part${estimatedQuantity == 1 ? '' : 's'} estimée${estimatedQuantity == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total estimé',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ),
                    Text(
                      formatLira(estimatedMinor),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isBuy
                        ? AppColors.gold
                        : AppColors.negative,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: inputValid && !widget.providers.isCatchingUp
                      ? _submit
                      : null,
                  child: Text(
                    isBuy ? 'Confirmer l’achat' : 'Confirmer la vente',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int get _ownedQuantity => widget.providers.positions
      .where((position) => position.stock.ticker == widget.stock.ticker)
      .fold(
        0,
        (maximum, position) =>
            position.quantity > maximum ? position.quantity : maximum,
      );

  int _maxAffordableQuantity(int budgetMinor, StockQuote quote) {
    if (budgetMinor <= 0 || quote.priceMinor <= 0) return 0;
    var low = 0;
    var high = budgetMinor ~/ quote.priceMinor;
    if (widget.side == OrderSide.buy) {
      high = high < quote.availableShares ? high : quote.availableShares;
    }
    final calculator = FillCalculator();
    while (low < high) {
      final quantity = (low + high + 1) ~/ 2;
      final cost = calculator
          .buy(
            stock: widget.stock,
            midMinor: quote.priceMinor,
            quantity: quantity,
          )
          .totalMinor;
      if (cost <= budgetMinor) {
        low = quantity;
      } else {
        high = quantity - 1;
      }
    }
    return low;
  }

  String _formatInputMinor(int minor) {
    final whole = minor ~/ 100;
    final fraction = (minor % 100).toString().padLeft(2, '0');
    return '$whole.$fraction';
  }

  int? get _amountMinor => parseLiraToMinor(_amountController.text);

  String _resultMessage(OrderResult result) => switch (result) {
    OrderResult.filled => 'Ordre exécuté.',
    OrderResult.insufficientFunds => 'Solde insuffisant sur le Compte Titres.',
    OrderResult.insufficientShares => 'Quantité détenue insuffisante.',
    OrderResult.insufficientAvailableShares =>
      'Le flottant disponible ne permet pas cet achat.',
    OrderResult.invalidQuantity =>
      'Saisissez une quantité ou un montant valide.',
    OrderResult.marketUpdating => 'Mise à jour des prix en cours.',
    OrderResult.placed => 'Ordre enregistré.',
    OrderResult.invalidPrice => 'Saisissez un prix valide.',
  };
}
