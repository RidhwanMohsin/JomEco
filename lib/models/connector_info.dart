/// A charging connector at the driver's selected charger.
class ConnectorInfo {
  const ConnectorInfo({
    required this.name,
    required this.currentType,
    required this.powerKw,
    required this.isAvailable,
  });

  /// For example "CCS2" or "Type 2".
  final String name;

  /// "AC" or "DC".
  final String currentType;
  final int powerKw;
  final bool isAvailable;
}
