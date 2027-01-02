import '../../../../core/format/money_format.dart';

String formatConstructionLira(int minor) => formatLira(minor);

String formatConstructionMajor(int lira) => formatConstructionLira(lira * 100);
