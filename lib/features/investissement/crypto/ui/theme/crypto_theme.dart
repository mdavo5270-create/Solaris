import 'package:flutter/material.dart';

import '../../catalog/crypto_definition.dart';

/// Jetons visuels relevés dans la maquette.
abstract final class CryptoColors {
  static const background = Color(0xFF121311);
  static const halo = Color(0xFF35431D);
  static const surface = Color(0xFF1B1C1B);
  static const control = Color(0xFF252624);
  static const chip = Color(0xFF2A2B28);
  static const tabActive = Color(0xFF35362F);
  static const track = Color(0xFF343531);
  static const avatar = Color(0xFF3A3B3D);
  static const secondaryButton = Color(0xFF282C21);
  static const accent = Color(0xFFC4E538);
  static const sell = Color(0xFFC8371A);
  static const warning = Color(0xFFF0B429);
  static const muted = Color(0xFFA9ABA5);
  static const subtle = Color(0xFF9A9C96);
  static const title = Color(0xFFB4B7AE);
  static const up = Color(0xFF26A69A);
  static const down = Color(0xFFEF5350);
  static const grid = Color(0xFF2C2E2A);
  static const podium = [
    Color(0xFF7A35D6),
    Color(0xFF1652E0),
    Color(0xFF4A4B4E),
  ];
}

ThemeData cryptoTheme() => ThemeData(
  brightness: Brightness.dark,
  useMaterial3: true,
  scaffoldBackgroundColor: CryptoColors.background,
  colorScheme: const ColorScheme.dark(
    primary: CryptoColors.accent,
    surface: CryptoColors.background,
  ),
);

TextStyle cryptoText(
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.w400,
  double? height,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
  fontFeatures: const [FontFeature.tabularFigures()],
);

String _grouped(int value) => value.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// 2740000 → « ₤ 27,400.00 ».
String lira(int minor) {
  final abs = minor.abs();
  final cents = (abs % 100).toString().padLeft(2, '0');
  return '${minor < 0 ? '-' : ''}₤ ${_grouped(abs ~/ 100)}.$cents';
}

/// Quantité sans zéros inutiles.
String quantity(CryptoAsset asset, int units) {
  final scale = BigInt.from(10).pow(asset.decimals).toInt();
  var fraction = asset.decimals == 0
      ? ''
      : (units % scale).toString().padLeft(asset.decimals, '0');
  fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  final whole = _grouped(units ~/ scale);
  return fraction.isEmpty ? whole : '$whole.$fraction';
}

/// Prix unitaire, avec la taille du lot pour les très petits jetons.
String unitPrice(CryptoAsset asset, int minor) => asset.lotSize == 1
    ? lira(minor)
    : '${lira(minor)} / ${_grouped(asset.lotSize)}';

/// « 12,5 » → 1250 pour 2 décimales, sans passer par un double.
int? parseDecimal(String input, int decimals) {
  final text = input.replaceAll(' ', '').replaceAll(',', '.');
  if (!RegExp(r'^(\d+(\.\d*)?|\.\d+)$').hasMatch(text)) return null;
  final parts = text.split('.');
  final fraction = parts.length > 1 ? parts[1] : '';
  if (fraction.length > decimals) return null;
  final value = BigInt.parse(
    '${parts[0].isEmpty ? '0' : parts[0]}${fraction.padRight(decimals, '0')}',
  );
  return value > BigInt.from(9007199254740991) ? null : value.toInt();
}

/// Pourcentage à deux décimales calculé en entiers : « ▲ +0.50% ».
String variationLabel(int current, int previous) {
  if (previous <= 0) return '▲ +0.00%';
  final diff = current - previous;
  final bps = (diff.abs() * 10000 + previous ~/ 2) ~/ previous;
  final sign = diff < 0 && bps > 0 ? '▼ -' : '▲ +';
  return '$sign${bps ~/ 100}.${(bps % 100).toString().padLeft(2, '0')}%';
}

Color variationColor(int current, int previous) =>
    current < previous ? CryptoColors.down : CryptoColors.accent;
