import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/smooth_sparkline.dart';
import '../../contracts/stocks_api.dart';

class StockCardItem extends StatelessWidget {
  const StockCardItem({
    super.key,
    required this.quote,
    required this.rank,
    required this.onTap,
    this.positionLabel,
  });

  final StockQuote quote;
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
    final seed = stableSparklineSeed(stock.ticker, quote.change24hBps);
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
                    Text(
                      stock.ticker,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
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
                  child: SmoothSparkline(
                    seed: seed,
                    color: changeColor,
                    positive: positive,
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
                    Text(
                      _formatLira(quote.priceMinor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${positive ? '+' : '−'}${(quote.change24hBps.abs() / 100).toStringAsFixed(2)}%',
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

  String _formatLira(int minor) {
    final whole = minor.abs() ~/ 100;
    final fraction = (minor.abs() % 100).toString().padLeft(2, '0');
    final grouped = whole.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    return '${minor < 0 ? '−' : ''}$grouped,$fraction ₤';
  }
}
