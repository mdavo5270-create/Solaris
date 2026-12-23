class MeanReversion {
  const MeanReversion();

  int apply({
    required int currentMinor,
    required int fairValueMinor,
    required int strengthBps,
  }) {
    final distance = fairValueMinor - currentMinor;
    return currentMinor + (distance * strengthBps ~/ 10000);
  }
}
