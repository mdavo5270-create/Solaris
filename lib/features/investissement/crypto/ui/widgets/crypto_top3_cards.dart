import 'package:flutter/material.dart';

import '../../contracts/crypto_api.dart';
import '../theme/crypto_theme.dart';

class CryptoTop3Cards extends StatelessWidget {
  const CryptoTop3Cards({super.key, required this.quotes, required this.onTap});

  final List<CryptoQuote> quotes;
  final ValueChanged<CryptoQuote> onTap;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (var i = 0; i < quotes.length; i++)
        Expanded(child: _card(i, quotes[i])),
    ],
  );

  Widget _card(int rank, CryptoQuote q) => Material(
    color: CryptoColors.surface,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      key: ValueKey('top-${q.asset.symbol}'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => onTap(q),
      child: Container(
        height: 184,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: CryptoColors.podium[rank],
              child: Text(
                '${rank + 1}',
                style: cryptoText(13, weight: FontWeight.w600),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.asset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cryptoText(13, weight: FontWeight.w500),
                ),
                Text(
                  q.asset.symbol,
                  style: cryptoText(11, color: CryptoColors.subtle),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    lira(q.priceMinor),
                    style: cryptoText(14, weight: FontWeight.w600),
                  ),
                ),
                Text(
                  variationLabel(q.priceMinor, q.previousMinor),
                  style: cryptoText(
                    11,
                    color: variationColor(q.priceMinor, q.previousMinor),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
