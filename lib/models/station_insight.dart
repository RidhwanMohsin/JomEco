/// Details shown in a station's sheet beyond what the station API returns.
class StationInsight {
  const StationInsight({
    required this.distanceKm,
    required this.driveMinutes,
    required this.powerKw,
    required this.plugsAvailable,
    required this.plugsTotal,
    required this.airQualityIndex,
  });

  final double distanceKm;
  final int driveMinutes;
  final int powerKw;
  final int plugsAvailable;
  final int plugsTotal;
  final int airQualityIndex;
}
