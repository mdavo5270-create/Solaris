import '../../../investissement/bourse/catalog/stock_definition.dart';
import '../../../investissement/crypto/catalog/crypto_definition.dart';
import '../../../investissement/immobilier/catalog/property_definition.dart';
import '../../../patrimoine/data/models/patrimoine_models.dart';

class ProfilCatalog {
  const ProfilCatalog({
    required this.stocks,
    required this.cryptos,
    required this.properties,
    required this.patrimoine,
  });

  final List<StockDefinition> stocks;
  final CryptoCatalog cryptos;
  final List<PropertyDefinition> properties;
  final List<CatalogItem> patrimoine;
}

class ProfilValueLine {
  const ProfilValueLine({
    required this.section,
    required this.label,
    required this.amountMinor,
    this.isCash = false,
  });

  final String section;
  final String label;
  final BigInt amountMinor;
  final bool isCash;
}

class ProfilStatistic {
  const ProfilStatistic({
    required this.label,
    required this.owned,
    required this.total,
    this.completionLabel,
    this.showTotal = true,
  });

  final String label;
  final int owned;
  final int total;
  final String? completionLabel;
  final bool showTotal;
}

class ProfilGain {
  const ProfilGain({
    required this.label,
    required this.amountMinor,
    this.currencySymbol = 'Lira',
    this.note,
  });

  final String label;
  final BigInt amountMinor;
  final String currencySymbol;
  final String? note;
}

class ProfilSnapshot {
  const ProfilSnapshot({
    required this.playerName,
    required this.netWorthLines,
    required this.statistics,
    required this.gains,
  });

  final String playerName;
  final List<ProfilValueLine> netWorthLines;
  final List<ProfilStatistic> statistics;
  final List<ProfilGain> gains;

  BigInt get totalFortuneMinor => netWorthLines.fold(
    BigInt.zero,
    (total, line) => total + line.amountMinor,
  );

  BigInt get liquiditiesMinor => netWorthLines
      .where((line) => line.isCash)
      .fold(BigInt.zero, (total, line) => total + line.amountMinor);

  BigInt get assetsMinor => totalFortuneMinor - liquiditiesMinor;

  BigInt get totalGainsMinor =>
      gains.fold(BigInt.zero, (total, gain) => total + gain.amountMinor);
}

class StockLedgerEntry {
  const StockLedgerEntry({
    required this.ticker,
    required this.side,
    required this.quantity,
    required this.priceMinor,
    required this.feesMinor,
  });

  final String ticker;
  final String side;
  final int quantity;
  final int priceMinor;
  final int feesMinor;
}

class CryptoLedgerEntry {
  const CryptoLedgerEntry({
    required this.kind,
    required this.symbol,
    required this.units,
    required this.totalMinor,
  });

  final String kind;
  final String symbol;
  final int units;
  final int totalMinor;
}

class PropertyLedgerEntry {
  const PropertyLedgerEntry({
    required this.propertyId,
    required this.kind,
    required this.amountMinor,
  });

  final String propertyId;
  final String kind;
  final int amountMinor;
}

class PatrimoineLedgerEntry {
  const PatrimoineLedgerEntry({
    required this.ownedItemId,
    required this.eventType,
    required this.amountCents,
  });

  final String ownedItemId;
  final String eventType;
  final int amountCents;
}
