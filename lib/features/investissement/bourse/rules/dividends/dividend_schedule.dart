class DividendSchedule {
  const DividendSchedule();

  bool isPaymentTick(int tick) => tick > 0 && tick % 180 == 0;

  bool isEntitlementTick(int tick) => isPaymentTick(tick + 1);
}
