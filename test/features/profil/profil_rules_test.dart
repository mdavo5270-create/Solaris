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
        category: ProfilFortuneCategory.balance,
        isCash: true,
      ),
      ProfilValueLine(
        section: 'E',
        label: 'Crypto',
        amountMinor: BigInt.from(7),
        category: ProfilFortuneCategory.cryptoAndNft,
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
        category: ProfilFortuneCategory.balance,
        isCash: true,
      ),
      ProfilValueLine(
        section: 'E',
        label: 'Bitcoin',
        amountMinor: BigInt.from(275000),
        category: ProfilFortuneCategory.cryptoAndNft,
      ),
    ];

    expect(NetWorthRules.total(lines), greaterThan(BigInt.zero));
  });

  test('fortune categories add exactly and show two-decimal shares', () {
    final lines = [
      for (final (category, amount) in [
        (ProfilFortuneCategory.balance, 30),
        (ProfilFortuneCategory.realEstate, 15),
        (ProfilFortuneCategory.cryptoAndNft, 10),
        (ProfilFortuneCategory.linkedAccounts, 5),
        (ProfilFortuneCategory.transport, 10),
        (ProfilFortuneCategory.stocks, 20),
        (ProfilFortuneCategory.business, 0),
        (ProfilFortuneCategory.collections, 10),
      ])
        ProfilValueLine(
          section: 'Fortune',
          label: category.label,
          amountMinor: BigInt.from(amount),
          category: category,
        ),
    ];
    final categories = NetWorthRules.categories(lines);

    expect(NetWorthRules.total(lines), BigInt.from(100));
    expect(
      categories.fold(BigInt.zero, (total, value) => total + value.amountMinor),
      BigInt.from(100),
    );
    expect(categories.map((value) => value.amountMinor), [
      BigInt.from(30),
      BigInt.from(15),
      BigInt.from(10),
      BigInt.from(5),
      BigInt.from(10),
      BigInt.from(20),
      BigInt.zero,
      BigInt.from(10),
    ]);
    expect(
      NetWorthRules.shareBasisPoints(amount: BigInt.one, total: BigInt.from(3)),
      3333,
    );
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

  test('buyout comparison uses floatShares rather than totalShares', () {
    expect(
      StatsRules.companyIsBoughtOut(ownedShares: 40, existingShares: 40),
      isTrue,
    );
    expect(
      StatsRules.companyIsBoughtOut(ownedShares: 40, existingShares: 100),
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

  test('stock gain reconstruction retains the full cent cost basis', () {
    expect(
      StatsRules.realizedStockGains([
        const StockLedgerEntry(
          ticker: 'SOL',
          side: 'buy',
          quantity: 3,
          priceMinor: 100,
          feesMinor: 1,
        ),
        const StockLedgerEntry(
          ticker: 'SOL',
          side: 'sell',
          quantity: 1,
          priceMinor: 100,
          feesMinor: 0,
        ),
        const StockLedgerEntry(
          ticker: 'SOL',
          side: 'sell',
          quantity: 2,
          priceMinor: 100,
          feesMinor: 0,
        ),
      ]),
      BigInt.from(-1),
    );
  });

  test('stock and property gains use the amount actually credited', () {
    final stock = StatsRules.realizedStockGains([
      const StockLedgerEntry(
        ticker: 'SOL',
        side: 'buy',
        quantity: 1,
        priceMinor: 100,
        feesMinor: 0,
      ),
      const StockLedgerEntry(
        ticker: 'SOL',
        side: 'sell',
        quantity: 1,
        priceMinor: 150,
        feesMinor: 0,
        creditedMinor: 110,
      ),
    ]);
    final property = StatsRules.realizedPropertyGains([
      const PropertyLedgerEntry(
        propertyId: 'p1',
        kind: 'buy',
        amountMinor: 100,
      ),
      const PropertyLedgerEntry(
        propertyId: 'p1',
        kind: 'sell',
        amountMinor: 150,
        creditedMinor: 110,
      ),
    ]);

    expect(stock, BigInt.from(10));
    expect(property, BigInt.from(10));
  });

  test('NFT purchases use average cost when units leave the position', () {
    final gain = StatsRules.realizedCryptoGains([
      const CryptoLedgerEntry(
        kind: 'buy',
        symbol: 'BTC',
        units: 4,
        totalMinor: 400,
      ),
      const CryptoLedgerEntry(
        kind: 'nft',
        symbol: 'BTC',
        units: 1,
        totalMinor: 120,
      ),
    ]);
    expect(gain, BigInt.from(20));
  });
}
