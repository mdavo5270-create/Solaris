import '../../../investissement/bourse/catalog/stock_definition.dart';
import '../../../investissement/crypto/catalog/crypto_definition.dart';
import '../../../investissement/immobilier/catalog/property_definition.dart';
import '../../../patrimoine/data/models/patrimoine_models.dart';
import '../../../business/construction/data/models/construction_models.dart';

class ProfilCatalog {
  const ProfilCatalog({
    required this.stocks,
    required this.cryptos,
    required this.properties,
    required this.patrimoine,
    this.construction,
  });

  final List<StockDefinition> stocks;
  final CryptoCatalog cryptos;
  final List<PropertyDefinition> properties;
  final List<CatalogItem> patrimoine;
  final ConstructionCatalog? construction;
}

enum ProfilFortuneCategory {
  balance('Solde'),
  realEstate('Immobilier'),
  cryptoAndNft('Crypto et NFT'),
  linkedAccounts('Comptes liés'),
  transport('Transports'),
  stocks('Actions'),
  business('Entreprises'),
  collections('Collections');

  const ProfilFortuneCategory(this.label);

  final String label;
}

class ProfilFortuneValue {
  const ProfilFortuneValue({required this.category, required this.amountMinor});

  final ProfilFortuneCategory category;
  final BigInt amountMinor;
}

enum ProfilStatisticGroup { possessions, vehicles, collections }

class ProfilValueLine {
  const ProfilValueLine({
    required this.section,
    required this.label,
    required this.amountMinor,
    required this.category,
    this.isCash = false,
  });

  final String section;
  final String label;
  final BigInt amountMinor;
  final ProfilFortuneCategory category;
  final bool isCash;
}

class ProfilStatistic {
  const ProfilStatistic({
    required this.label,
    required this.owned,
    required this.total,
    required this.group,
    this.completionLabel,
    this.showTotal = true,
  });

  final String label;
  final int owned;
  final int total;
  final ProfilStatisticGroup group;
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
  ProfilSnapshot({
    required this.playerName,
    required this.netWorthLines,
    required this.statistics,
    required this.gains,
    BigInt? taxesPaidMinor,
    BigInt? taxesDueMinor,
  }) : taxesPaidMinor = taxesPaidMinor ?? BigInt.zero,
       taxesDueMinor = taxesDueMinor ?? BigInt.zero;

  final String playerName;
  final List<ProfilValueLine> netWorthLines;
  final List<ProfilStatistic> statistics;
  final List<ProfilGain> gains;
  final BigInt taxesPaidMinor;
  final BigInt taxesDueMinor;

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
    this.creditedMinor,
  });

  final String ticker;
  final String side;
  final int quantity;
  final int priceMinor;
  final int feesMinor;
  final int? creditedMinor;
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
    this.creditedMinor,
  });

  final String propertyId;
  final String kind;
  final int amountMinor;
  final int? creditedMinor;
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
