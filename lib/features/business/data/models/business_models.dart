import '../../rules/business_config.dart';
import '../../rules/business_rules.dart';

class BusinessSnapshot {
  const BusinessSnapshot({
    required this.checkingBalanceMinor,
    required this.balanceMinor,
    required this.accountNumber,
    required this.playerName,
    required this.slotsOwned,
    this.companies = const [],
  });

  final int checkingBalanceMinor;
  final int balanceMinor;
  final String accountNumber;
  final String playerName;
  final int slotsOwned;

  final List<BusinessCompany> companies;

  /// Revenu horaire total : nul sans entreprise.
  int get revenuePerHourMinor => 0;

  int get slotsUsed => companies.length;

  int get slotsFree => slotsOwned - companies.length;

  BigInt get nextSlotPriceMinor => BusinessRules.nextSlotPriceMinor(slotsOwned);
}

class BusinessCompany {
  const BusinessCompany({required this.category, required this.name});

  final BusinessCategory category;
  final String name;

  String get displayName => name.trim().isEmpty ? category.label : name.trim();
}

enum SlotPurchaseResult {
  success,
  insufficientFunds,
  maxSlotsReached,
  minimumCategoriesRequired,
}

enum BusinessTransferKind { deposit, withdraw }
