import 'package:flutter/material.dart';

import '../theme/crypto_theme.dart';

/// Ligne de 60 px : pastille, nom, sous-titre, prix et variation.
class CryptoRowCard extends StatelessWidget {
  const CryptoRowCard({
    super.key,
    required this.badge,
    required this.name,
    required this.subtitle,
    required this.value,
    required this.onTap,
    this.detail = '',
    this.detailColor = CryptoColors.accent,
  });

  final String badge;
  final String name;
  final String subtitle;
  final String value;
  final String detail;
  final Color detailColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(
      height: 60,
      child: Row(
        spacing: 10,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: CryptoColors.avatar,
            child: Text(badge, style: cryptoText(13, weight: FontWeight.w600)),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cryptoText(13),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cryptoText(11, color: CryptoColors.subtle),
                ),
              ],
            ),
          ),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: cryptoText(13),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: cryptoText(11, color: detailColor),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
