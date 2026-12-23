import 'package:flutter/material.dart';

abstract final class ImmoColors {
  static const background = Color(0xFF000000);
  static const card = Color(0xFF121315);
  static const border = Color(0xFF2A2C2F);
  static const borderStrong = Color(0xFF3B3F45);
  static const gold = Color(0xFFFFC533);
  static const price = Color(0xFFFFD36B);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFF9A9CA0);
}

const cardGradients = <String, List<Color>>{
  'base': [Color(0xFF17191D), Color(0xFF34373C), Color(0xFF101113)],
  'silver': [Color(0xFF29313A), Color(0xFF87919C), Color(0xFF252A30)],
  'gold': [Color(0xFF5A421C), Color(0xFFB7924C), Color(0xFF392A15)],
  'platinum': [Color(0xFF263440), Color(0xFF758A99), Color(0xFF17212B)],
  'sapphire': [Color(0xFF0E1F52), Color(0xFF2F58B8), Color(0xFF0A1431)],
  'emerald': [Color(0xFF0D3B2B), Color(0xFF248A64), Color(0xFF08241A)],
  'ruby': [Color(0xFF4A0D18), Color(0xFFA92A40), Color(0xFF2B070E)],
  'diamond': [Color(0xFF173844), Color(0xFF55A5B5), Color(0xFF12242E)],
  'black': [Color(0xFF090A0C), Color(0xFF28292C), Color(0xFF050505)],
  'legend': [Color(0xFF2A1248), Color(0xFF8A5A2B), Color(0xFF12081F)],
};
