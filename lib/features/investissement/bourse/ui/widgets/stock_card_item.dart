import 'package:flutter/material.dart';

import '../../../../../core/format/money_format.dart';
import '../../../../../core/theme/app_theme.dart';
import '../../application/stocks_providers.dart';
import '../../contracts/stocks_api.dart';
import 'stock_candle_sparkline.dart';
import 'holding_stock_badge.dart';

class StockCardItem extends StatelessWidget {
  const StockCardItem({
    super.key,
    required this.quote,
    required this.providers,
    required this.rank,
    required this.onTap,
    this.positionLabel,
  });

  final StockQuote quote;
  final StocksProviders providers;
  final int rank;
  final VoidCallback onTap;
  final String? positionLabel;

  @override
  Widget build(BuildContext context) {
    final stock = quote.stock;
    final positive = quote.change24hBps >= 0;
    final changeColor = positive ? AppColors.positive : AppColors.negative;
    final logoColor = stock.growth
        ? const Color(0xFFFF9C33)
        : const Color(0xFF42D49B);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 82,
          child: Row(
            children: [
              SizedBox(
                width: 20,
                child: Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.outline),
                ),
                alignment: Alignment.center,
                child: Text(
                  stock.ticker.length > 4
                      ? stock.ticker.substring(0, 4)
                      : stock.ticker,
                  style: TextStyle(
                    color: logoColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 5,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            stock.ticker,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (quote.holdingTarget || quote.sealedByHolding) ...[
                          const SizedBox(width: 5),
                          HoldingStockBadge(
                            isTarget: quote.holdingTarget,
                            isSealed: quote.sealedByHolding,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      positionLabel ?? stock.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 44,
                  child: _CandleSparkline(
                    providers: providers,
                    ticker: stock.ticker,
                    quote: quote,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 102,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        formatLira(quote.priceMinor),
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${positive ? '+' : '−'}${formatPercent(quote.change24hBps.abs())}',
                      style: TextStyle(
                        color: changeColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CandleSparkline extends StatefulWidget {
  const _CandleSparkline({
    required this.providers,
    required this.ticker,
    required this.quote,
  });

  final StocksProviders providers;
  final String ticker;
  final StockQuote quote;

  @override
  State<_CandleSparkline> createState() => _CandleSparklineState();
}

class _CandleSparklineState extends State<_CandleSparkline> {
  late Future<List<StockCandle>> _candles;
  int? _lastPriceMinor;
  late int _lastMarketRevision;

  @override
  void initState() {
    super.initState();
    _lastPriceMinor = _currentPriceMinor();
    _lastMarketRevision = widget.providers.marketRevision;
    widget.providers.addListener(_onProvidersChanged);
    _loadCandles();
  }

  @override
  void didUpdateWidget(covariant _CandleSparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providers != widget.providers) {
      oldWidget.providers.removeListener(_onProvidersChanged);
      widget.providers.addListener(_onProvidersChanged);
      _lastPriceMinor = _currentPriceMinor();
      _lastMarketRevision = widget.providers.marketRevision;
    } else if (oldWidget.ticker != widget.ticker) {
      _lastPriceMinor = _currentPriceMinor();
    }
    if (oldWidget.ticker != widget.ticker ||
        oldWidget.providers != widget.providers) {
      _loadCandles();
    }
  }

  int? _currentPriceMinor() {
    for (final quote in widget.providers.quotes) {
      if (quote.stock.ticker == widget.ticker) return quote.priceMinor;
    }
    return widget.quote.priceMinor;
  }

  void _onProvidersChanged() {
    if (!mounted || widget.providers.loading) return;
    final priceMinor = _currentPriceMinor();
    final marketRevision = widget.providers.marketRevision;
    if (priceMinor == _lastPriceMinor &&
        marketRevision == _lastMarketRevision) {
      return;
    }
    _lastPriceMinor = priceMinor;
    _lastMarketRevision = marketRevision;
    setState(_loadCandles);
  }

  void _loadCandles() {
    _candles = widget.providers.api.getCandles(
      widget.ticker,
      CandleResolution.fiveMinutes,
    );
  }

  @override
  void dispose() {
    widget.providers.removeListener(_onProvidersChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<StockCandle>>(
    future: _candles,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Tooltip(
          message: 'Historique des cours indisponible.',
          child: Icon(Icons.error_outline, color: AppColors.muted, size: 15),
        );
      }
      return StockCandleSparkline(candles: snapshot.data ?? const []);
    },
  );
}
