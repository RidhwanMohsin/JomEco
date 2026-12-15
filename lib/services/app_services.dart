import '../state/auth_controller.dart';
import 'account_api.dart';
import 'air_quality_service.dart';
import 'charging_service.dart';
import 'grid_service.dart';
import 'station_api.dart';
import 'station_report_service.dart';
import 'directions_service.dart';
import 'favourites_service.dart';
import 'location_service.dart';
import 'vehicle_service.dart';
import 'wallet_service.dart';

/// Every data source the screens use, provided once at the app root so
/// tests and future real APIs can replace them.
class AppServices {
  AppServices({
    required this.stationApi,
    required this.accountApi,
    required this.vehicle,
    required this.airQuality,
    required this.grid,
    required this.charging,
    required this.location,
    required this.directions,
    required this.walletFor,
    required this.favouritesFor,
    required this.reportsFor,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  /// Real station and account APIs plus sample data for everything else.
  factory AppServices.withSampleData({
    StationApi? stationApi,
    AccountApi? accountApi,
  }) {
    final accounts = accountApi ?? AccountApi();
    return AppServices(
      stationApi: stationApi ?? StationApi(),
      accountApi: accounts,
      vehicle: const SampleVehicleService(),
      airQuality: const SampleAirQualityService(),
      grid: const SampleGridService(),
      charging: const SampleChargingService(),
      location: const GeolocatorLocationService(),
      directions: const LauncherDirectionsService(),
      walletFor: (auth) => ApiWalletService(
        api: accounts,
        token: auth.token!,
        onSessionExpired: auth.sessionExpired,
      ),
      favouritesFor: (auth) => ApiFavouritesService(
        api: accounts,
        token: auth.token!,
        onSessionExpired: auth.sessionExpired,
      ),
      reportsFor: (auth) => ApiStationReportService(
        api: accounts,
        token: auth.token!,
        onSessionExpired: auth.sessionExpired,
      ),
    );
  }

  final StationApi stationApi;
  final AccountApi accountApi;
  final VehicleService vehicle;
  final AirQualityService airQuality;
  final GridService grid;
  final ChargingService charging;
  final LocationService location;
  final DirectionsService directions;

  /// The wallet for the signed-in account in [auth].
  final WalletService Function(AuthController auth) walletFor;

  /// The favourite stations of the signed-in account in [auth].
  final FavouritesService Function(AuthController auth) favouritesFor;

  /// Sends driver reports as the signed-in account in [auth].
  final StationReportService Function(AuthController auth) reportsFor;
  final DateTime Function() clock;
}
