import 'package:flutter/material.dart';

abstract final class MarketColors {
  static const background = Color(0xFF07080A);
  static const surface = Color(0xFF111216);
  static const gold = Color(0xFFFFC533);
  static const up = Color(0xFF10B981);
  static const down = Color(0xFFEF4444);
  static const muted = Color(0xFF9CA3AF);

  static const small = TextStyle(color: muted, fontSize: 12);
}

String signedPercent(int bps) {
  final sign = bps < 0 ? '-' : '+';
  final abs = bps.abs();
  return '$sign${abs ~/ 100},${(abs % 100).toString().padLeft(2, '0')} %';
}
