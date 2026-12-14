import 'dart:math' as math;

import '../models/station.dart';
import '../models/station_insight.dart';
import 'sample_service.dart';

abstract interface class StationInsightService implements DataSource {
  StationInsight insightFor(Station station);

  /// Where distances are measured from, shown to the user.
  String get originLabel;
}

/// Sample details. Distance is measured from a fixed point in Johor Bahru
/// (there is no location access yet); power, plugs and AQI are generated
/// from the station so they stay the same between refreshes.
class SampleStationInsightService implements StationInsightService {
  const SampleStationInsightService();

  static const double _originLat = 1.4927;
  static const double _originLng = 103.7414;
  static const double _averageSpeedKmh = 60;
  static const List<int> _powerOptions = [7, 11, 22, 50, 60, 120, 180];

  @override
  bool get isSample => true;

  @override
  String get originLabel => 'Johor Bahru city centre';

  @override
  StationInsight insightFor(Station station) {
    final random = math.Random(
      station.id ??
          Object.hash(station.name, station.latitude, station.longitude),
    );
    final distance = _haversineKm(
      _originLat,
      _originLng,
      station.latitude,
      station.longitude,
    );
    final plugsTotal = 2 + random.nextInt(5);

    return StationInsight(
      distanceKm: distance,
      driveMinutes: math.max(
        1,
        (distance / _averageSpeedKmh * 60 * 1.2).round(),
      ),
      powerKw: _powerOptions[random.nextInt(_powerOptions.length)],
      plugsAvailable: random.nextInt(plugsTotal + 1),
      plugsTotal: plugsTotal,
      airQualityIndex: 25 + random.nextInt(60),
    );
  }

  static double _haversineKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusKm = 6371.0;
    double toRadians(double degrees) => degrees * math.pi / 180;
    final dLat = toRadians(lat2 - lat1);
    final dLng = toRadians(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(toRadians(lat1)) *
            math.cos(toRadians(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.sqrt(a));
  }
}
