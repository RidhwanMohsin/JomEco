/// Price to start a charging session.
class ChargingOffer {
  const ChargingOffer({
    required this.pricePerKwhSen,
    required this.unlockFeeSen,
  });

  /// Energy price in sen per kWh.
  final int pricePerKwhSen;

  /// Paid up front to unlock the connector, in sen.
  final int unlockFeeSen;
}
