import '../catalog/property_definition.dart';
import 'immo_models.dart';

abstract interface class ImmoRepository {
  Future<void> initialize(List<PropertyDefinition> catalog);

  /// Verse les loyers échus puis renvoie l’état courant.
  Future<ImmoSnapshot> load();

  Future<ImmoResult> deposit(int amountMinor);
  Future<ImmoResult> withdraw(int amountMinor);
  Future<ImmoResult> buy(String propertyId);
  Future<ImmoResult> sell(String propertyId);
  Future<ImmoResult> upgrade(String propertyId, String upgradeId);
  Future<void> toggleFavorite(String propertyId);
  Future<ImmoResult> selectCard(String cardId);
  Future<ImmoResult> toggleEquippedBadge({
    required String cardId,
    required String badgeId,
    int? slotIndex,
  });
}
