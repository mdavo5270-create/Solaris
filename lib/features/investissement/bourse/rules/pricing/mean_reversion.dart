class MeanReversion {
  const MeanReversion();

  int apply({
    required int currentMinor,
    required int fairValueMinor,
    required int strengthBps,
  }) {
    final distance = BigInt.from(fairValueMinor) - BigInt.from(currentMinor);
    return (BigInt.from(currentMinor) +
            distance * BigInt.from(strengthBps) ~/ BigInt.from(10000))
        .toInt();
  }
}
