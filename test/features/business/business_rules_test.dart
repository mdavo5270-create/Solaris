import 'package:flutter_test/flutter_test.dart';
import 'package:solaris/features/business/rules/business_config.dart';
import 'package:solaris/features/business/rules/business_rules.dart';

void main() {
  test('emplacements : 1 000 Lira puis +30 % à chaque achat', () {
    expect(
      [
        for (var owned = 3; owned <= 8; owned++)
          BusinessRules.nextSlotPriceMinor(owned).toInt(),
      ],
      [100000, 130000, 169000, 219700, 285610, 371293],
    );
  });

  test('pas de dépassement pour un très grand nombre d’emplacements', () {
    final price = BusinessRules.nextSlotPriceMinor(203);
    expect(price > BigInt.from(10).pow(25), isTrue);
    expect(() => BusinessRules.nextSlotPriceMinor(2), throwsArgumentError);
  });

  test('neuf catégories et trois fusions conditionnées', () {
    expect(BusinessCategory.values, hasLength(9));
    expect(BusinessConfig.merges, hasLength(3));
    final hotel = BusinessConfig.merges.first;
    expect(BusinessRules.canMerge(hotel, {}), isFalse);
    expect(BusinessRules.canMerge(hotel, {BusinessCategory.hotel}), isFalse);
    expect(
      BusinessRules.canMerge(hotel, {
        BusinessCategory.hotel,
        BusinessCategory.restaurant,
      }),
      isTrue,
    );
  });
}
