import 'air_quality_service.dart';
import 'charging_service.dart';
import 'grid_service.dart';
import 'profile_service.dart';
import 'station_api.dart';
import 'station_insight_service.dart';
import 'vehicle_service.dart';

/// Every data source the screens use, provided once at the app root so
/// tests and future real APIs can replace them.
class AppServices {
  AppServices({
    required this.stationApi,
    required this.profile,
    required this.vehicle,
    required this.airQuality,
    required this.grid,
    required this.charging,
    required this.stationInsights,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  /// Real station API plus sample data for everything else.
  factory AppServices.withSampleData({StationApi? stationApi}) => AppServices(
    stationApi: stationApi ?? StationApi(),
    profile: const SampleProfileService(),
    vehicle: const SampleVehicleService(),
    airQuality: const SampleAirQualityService(),
    grid: const SampleGridService(),
    charging: const SampleChargingService(),
    stationInsights: const SampleStationInsightService(),
  );

  final StationApi stationApi;
  final ProfileService profile;
  final VehicleService vehicle;
  final AirQualityService airQuality;
  final GridService grid;
  final ChargingService charging;
  final StationInsightService stationInsights;
  final DateTime Function() clock;
}
