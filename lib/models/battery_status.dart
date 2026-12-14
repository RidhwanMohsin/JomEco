/// The driver's vehicle battery.
class BatteryStatus {
  const BatteryStatus({
    required this.percent,
    required this.rangeKm,
    required this.energyKwh,
    required this.capacityKwh,
  });

  /// State of charge, 0 to 100.
  final int percent;
  final int rangeKm;
  final double energyKwh;
  final double capacityKwh;
}
