/// Taux effectifs configurés ici en points de base (1 point = 0,01 %).
/// Une catégorie peut être ajustée indépendamment lorsque son taux final est validé.
enum TaxSource {
  bank('Banque', 2500),
  stocks('Bourse', 1500),
  realEstate('Immobilier', 1500),
  crypto('Crypto et NFT', 1500),
  business('Business', 2000),
  construction('Construction', 2000),
  holding('Business / Holding', 2000);

  const TaxSource(this.label, this.rateBps);

  final String label;
  final int rateBps;
}

abstract final class TaxRules {
  static const periodGraceDays = 7;

  static BigInt taxDue({required BigInt taxableMinor, required int rateBps}) {
    if (taxableMinor < BigInt.zero || rateBps < 0 || rateBps > 10000) {
      throw ArgumentError('Invalid taxable amount or tax rate.');
    }
    return taxableMinor * BigInt.from(rateBps) ~/ BigInt.from(10000);
  }
}
