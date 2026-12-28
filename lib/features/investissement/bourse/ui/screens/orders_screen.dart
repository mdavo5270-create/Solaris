import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import '../../contracts/trading_api.dart';
import '../widgets/advanced_order_form.dart';
import '../widgets/market_sync_banner.dart';
import '../widgets/market_theme.dart';

/// Ordres en attente (annulables) et historique.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.providers});

  final StocksProviders providers;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  @override
  void initState() {
    super.initState();
    // Après la première image : un refresh notifie d'autres écrans.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.providers.refresh();
    });
  }

  String _reason(String code) {
    final known = OrderResult.values.where((r) => r.name == code);
    return known.isEmpty ? code : orderResultMessage(known.first);
  }

  Widget _tile(StockOrder order) {
    final price = order.limitMinor ?? order.stopMinor;
    final average = order.averagePriceMinor;
    return Card(
      color: MarketColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${order.side == OrderSide.buy ? 'Achat' : 'Vente'} '
              '${order.ticker} · ${order.type.label} · ${order.tif.label}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${order.status.label} · ${order.filled} / ${order.quantity} parts',
              style: const TextStyle(color: MarketColors.gold, fontSize: 13),
            ),
            if (price != null)
              Text('Prix : ${formatLira(price)}', style: MarketColors.small),
            if (average != null)
              Text(
                'Prix moyen exécuté : ${formatLira(average)}',
                style: MarketColors.small,
              ),
            if (order.reservedCashMinor > 0)
              Text(
                'Réservé : ${formatLira(order.reservedCashMinor)}',
                style: MarketColors.small,
              ),
            if (order.failReason != null)
              Text(_reason(order.failReason!), style: MarketColors.small),
            if (order.status.isOpen)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  key: ValueKey('cancel-${order.id}'),
                  onPressed: widget.providers.isCatchingUp
                      ? null
                      : () => widget.providers.cancelOrder(order.id),
                  child: const Text('Annuler'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<StockOrder> orders, String empty) => orders.isEmpty
      ? Center(child: Text(empty, style: MarketColors.small))
      : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: orders.length,
          itemBuilder: (context, index) => _tile(orders[index]),
        );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      backgroundColor: MarketColors.background,
      appBar: AppBar(
        backgroundColor: MarketColors.background,
        title: const Text('Ordres'),
        bottom: const TabBar(
          indicatorColor: MarketColors.gold,
          tabs: [
            Tab(text: 'En attente'),
            Tab(text: 'Historique'),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: widget.providers,
        builder: (context, _) {
          final orders = widget.providers.orders;
          return Column(
            children: [
              MarketSyncBanner(providers: widget.providers),
              Expanded(
                child: TabBarView(
                  children: [
                    _list(
                      orders.where((o) => o.status.isOpen).toList(),
                      'Aucun ordre en attente.',
                    ),
                    _list(
                      orders.where((o) => !o.status.isOpen).toList(),
                      'Aucun ordre passé.',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
