import '../data/models/profil_models.dart';

class StatsRules {
  const StatsRules._();

  static bool companyIsBoughtOut({
    required int ownedShares,
    required int existingShares,
  }) {
    if (ownedShares < 0 || existingShares <= 0) {
      throw ArgumentError('Share counts must be positive.');
    }
    return ownedShares == existingShares;
  }

  static BigInt realizedStockGains(Iterable<StockLedgerEntry> ledger) {
    final positions = <String, ({int quantity, BigInt costBasis})>{};
    var gains = BigInt.zero;
    for (final entry in ledger) {
      if (entry.quantity <= 0 || entry.priceMinor < 0 || entry.feesMinor < 0) {
        throw StateError('Invalid stock ledger entry.');
      }
      final position =
          positions[entry.ticker] ?? (quantity: 0, costBasis: BigInt.zero);
      if (entry.side == 'buy') {
        final quantity = position.quantity + entry.quantity;
        final purchase =
            BigInt.from(entry.priceMinor) * BigInt.from(entry.quantity) +
            BigInt.from(entry.feesMinor);
        positions[entry.ticker] = (
          quantity: quantity,
          costBasis: position.costBasis + purchase,
        );
      } else if (entry.side == 'sell') {
        if (position.quantity < entry.quantity) {
          throw StateError('Stock ledger sells more shares than owned.');
        }
        final netProceeds =
            BigInt.from(entry.priceMinor) * BigInt.from(entry.quantity) -
            BigInt.from(entry.feesMinor);
        final disposedBasis = entry.quantity == position.quantity
            ? position.costBasis
            : position.costBasis *
                  BigInt.from(entry.quantity) ~/
                  BigInt.from(position.quantity);
        gains += entry.creditedMinor == null
            ? netProceeds - disposedBasis
            : BigInt.from(entry.creditedMinor!) - disposedBasis;
        final remaining = position.quantity - entry.quantity;
        positions[entry.ticker] = (
          quantity: remaining,
          costBasis: position.costBasis - disposedBasis,
        );
      } else {
        throw StateError('Unknown stock ledger side: ${entry.side}');
      }
    }
    return gains;
  }

  static BigInt realizedCryptoGains(Iterable<CryptoLedgerEntry> ledger) {
    final positions = <String, ({int units, BigInt costMinor})>{};
    var gains = BigInt.zero;
    for (final entry in ledger) {
      if (entry.units <= 0 || entry.totalMinor < 0) {
        if (entry.kind == 'buy' || entry.kind == 'sell') {
          throw StateError('Invalid crypto ledger entry.');
        }
      }
      if (entry.kind != 'buy' && entry.kind != 'sell' && entry.kind != 'nft') {
        continue;
      }
      final position =
          positions[entry.symbol] ?? (units: 0, costMinor: BigInt.zero);
      if (entry.kind == 'buy') {
        positions[entry.symbol] = (
          units: position.units + entry.units,
          costMinor: position.costMinor + BigInt.from(entry.totalMinor),
        );
      } else {
        if (position.units < entry.units) {
          throw StateError('Crypto ledger sells more units than owned.');
        }
        final disposedCost =
            position.costMinor *
            BigInt.from(entry.units) ~/
            BigInt.from(position.units);
        gains += BigInt.from(entry.totalMinor) - disposedCost;
        positions[entry.symbol] = (
          units: position.units - entry.units,
          costMinor: position.costMinor - disposedCost,
        );
      }
    }
    return gains;
  }

  static BigInt realizedPropertyGains(Iterable<PropertyLedgerEntry> ledger) {
    final basisByProperty = <String, BigInt>{};
    var gains = BigInt.zero;
    for (final entry in ledger) {
      final amount = BigInt.from(entry.amountMinor);
      switch (entry.kind) {
        case 'buy':
          basisByProperty[entry.propertyId] = amount;
        case 'upgrade':
          basisByProperty.update(
            entry.propertyId,
            (basis) => basis + amount,
            ifAbsent: () => amount,
          );
        case 'sell':
          final basis = basisByProperty.remove(entry.propertyId);
          if (basis == null) {
            throw StateError('Property sale has no recorded purchase.');
          }
          gains += entry.creditedMinor == null
              ? amount - basis
              : BigInt.from(entry.creditedMinor!) - basis;
        default:
          throw StateError('Unknown property ledger kind: ${entry.kind}');
      }
    }
    return gains;
  }

  static BigInt realizedPatrimoineGains(
    Iterable<PatrimoineLedgerEntry> ledger,
  ) {
    final purchasesByItem = <String, BigInt>{};
    final salesByItem = <String, BigInt>{};
    for (final entry in ledger) {
      final amount = BigInt.from(entry.amountCents);
      switch (entry.eventType) {
        case 'BUY':
          purchasesByItem.update(
            entry.ownedItemId,
            (total) => total + amount,
            ifAbsent: () => amount,
          );
        case 'SELL':
          salesByItem.update(
            entry.ownedItemId,
            (total) => total + amount,
            ifAbsent: () => amount,
          );
        default:
          throw StateError('Unknown patrimoine ledger event.');
      }
    }
    return salesByItem.entries.fold(
      BigInt.zero,
      (total, sale) =>
          total + sale.value - (purchasesByItem[sale.key] ?? BigInt.zero),
    );
  }
}
