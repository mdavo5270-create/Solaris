import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';
import '../../catalog/stock_definition.dart';
import '../../contracts/stocks_api.dart';
import '../../rules/execution/fill_calculator.dart';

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
  final _quantityController = TextEditingController(text: '1');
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

  int? get _amountMinor => _parseAmountMinor(_amountController.text);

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == OrderResult.filled ? 'Ordre exécuté' : result.name,
        ),
      ),
    );
  }

  Future<void> _sellAll() async {
    final result = await widget.providers.api.sellAll(widget.stock);
    await widget.providers.refresh();
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == OrderResult.filled ? 'Ordre exécuté' : result.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
    final estimatedMinor = isBuy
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
              Text(_formatLira(quote.priceMinor)),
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
              if (isBuy && _byAmount)
                TextField(
                  key: const ValueKey('order-amount-field'),
                  controller: _amountController,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Montant total',
                    suffixText: '₤',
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
                    labelText: isBuy
                        ? 'Nombre total de parts'
                        : 'Nombre total de parts à vendre',
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: maximumQuantity > 0
                      ? () {
                          if (_byAmount && isBuy) {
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
                    _byAmount && isBuy
                        ? 'MAX · ${_formatLira(cashMinor)}'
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
                      _formatLira(estimatedMinor),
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
                  onPressed: inputValid ? _submit : null,
                  child: Text(
                    isBuy ? 'Confirmer l’achat' : 'Confirmer la vente',
                  ),
                ),
              ),
              if (!isBuy)
                Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: _ownedQuantity > 0 ? _sellAll : null,
                    child: const Text('Tout vendre'),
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

  int? _parseAmountMinor(String input) {
    final normalized = input.trim().replaceAll(' ', '').replaceAll(',', '.');
    if (!RegExp(r'^\d+(?:\.\d{0,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = parts.length == 1
        ? 0
        : int.tryParse(parts[1].padRight(2, '0'));
    if (whole == null || fraction == null) return null;
    return whole * 100 + fraction;
  }

  String _formatInputMinor(int minor) {
    final whole = minor ~/ 100;
    final fraction = (minor % 100).toString().padLeft(2, '0');
    return '$whole.$fraction';
  }

  String _formatLira(int minor) {
    final absolute = minor.abs();
    final whole = absolute ~/ 100;
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    final grouped = whole.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    return '${minor < 0 ? '−' : ''}$grouped,$fraction ₤';
  }
}
