class MeanReversion {
  const MeanReversion();

  int apply({
    required int currentMinor,
    required int fairValueMinor,
    required int betaBps,
  }) {
    final distance = fairValueMinor - currentMinor;
    final strength = betaBps >= 150 ? 28 : 18;
    return currentMinor + (distance * strength ~/ 100);
  }
}
