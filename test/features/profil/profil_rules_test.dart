import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/profil/data/models/profil_models.dart';
import 'package:solaris/features/profil/rules/net_worth_rules.dart';
import 'package:solaris/features/profil/rules/stats_rules.dart';

void main() {
  test('fortune is the exact sum of every line, beyond JS safe integers', () {
    final lines = [
      ProfilValueLine(
        section: 'A',
        label: 'Compte courant',
        amountMinor: BigInt.parse('9007199254740993'),
        isCash: true,
      ),
      ProfilValueLine(
        section: 'E',
        label: 'Crypto',
        amountMinor: BigInt.from(7),
      ),
    ];

    expect(NetWorthRules.total(lines), BigInt.parse('9007199254741000'));
    expect(NetWorthRules.liquidities(lines), BigInt.parse('9007199254740993'));
    expect(NetWorthRules.assets(lines), BigInt.from(7));
  });

  test('a zero account balance does not hide crypto fortune', () {
    final lines = [
      ProfilValueLine(
        section: 'A',
        label: 'Compte courant',
        amountMinor: BigInt.zero,
        isCash: true,
      ),
      ProfilValueLine(
        section: 'E',
        label: 'Bitcoin',
        amountMinor: BigInt.from(275000),
      ),
    ];

    expect(NetWorthRules.total(lines), greaterThan(BigInt.zero));
  });

  test('a company is bought out only when exactly all shares are owned', () {
    expect(
      StatsRules.companyIsBoughtOut(ownedShares: 100, existingShares: 100),
      isTrue,
    );
    expect(
      StatsRules.companyIsBoughtOut(ownedShares: 99, existingShares: 100),
      isFalse,
    );
    expect(
      StatsRules.companyIsBoughtOut(ownedShares: 101, existingShares: 100),
      isFalse,
    );
  });

  test('realized gains are reconstructed separately from each ledger', () {
    final stock = StatsRules.realizedStockGains([
      const StockLedgerEntry(
        ticker: 'SOL',
        side: 'buy',
        quantity: 10,
        priceMinor: 100,
        feesMinor: 10,
      ),
      const StockLedgerEntry(
        ticker: 'SOL',
        side: 'sell',
        quantity: 4,
        priceMinor: 130,
        feesMinor: 12,
      ),
    ]);
    final crypto = StatsRules.realizedCryptoGains([
      const CryptoLedgerEntry(
        kind: 'buy',
        symbol: 'BTC',
        units: 3,
        totalMinor: 11,
      ),
      const CryptoLedgerEntry(
        kind: 'sell',
        symbol: 'BTC',
        units: 1,
        totalMinor: 7,
      ),
      const CryptoLedgerEntry(
        kind: 'sell',
        symbol: 'BTC',
        units: 2,
        totalMinor: 4,
      ),
    ]);
    final property = StatsRules.realizedPropertyGains([
      const PropertyLedgerEntry(
        propertyId: 'p1',
        kind: 'buy',
        amountMinor: 1000,
      ),
      const PropertyLedgerEntry(
        propertyId: 'p1',
        kind: 'upgrade',
        amountMinor: 100,
      ),
      const PropertyLedgerEntry(
        propertyId: 'p1',
        kind: 'sell',
        amountMinor: 1050,
      ),
    ]);
    final patrimoine = StatsRules.realizedPatrimoineGains([
      const PatrimoineLedgerEntry(
        ownedItemId: 'sold',
        eventType: 'BUY',
        amountCents: 1000,
      ),
      const PatrimoineLedgerEntry(
        ownedItemId: 'sold',
        eventType: 'SELL',
        amountCents: 850,
      ),
      const PatrimoineLedgerEntry(
        ownedItemId: 'held',
        eventType: 'BUY',
        amountCents: 1000,
      ),
    ]);

    expect(stock, BigInt.from(104));
    expect(crypto, BigInt.zero);
    expect(property, BigInt.from(-50));
    expect(patrimoine, BigInt.from(-150));
  });
}
