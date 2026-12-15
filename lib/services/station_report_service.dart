import '../models/driver_reports.dart';
import '../models/station.dart';
import 'account_api.dart';

/// Sends the signed-in driver's "Charged fine" / "Not working" reports.
abstract interface class StationReportService {
  /// Returns the station's updated counts. [station] must have an id.
  Future<DriverReports> report(Station station, ReportOutcome outcome);
}

class ApiStationReportService implements StationReportService {
  ApiStationReportService({
    required this._api,
    required this._token,
    required this._onSessionExpired,
  });

  final AccountApi _api;
  final String _token;
  final Future<void> Function() _onSessionExpired;

  @override
  Future<DriverReports> report(Station station, ReportOutcome outcome) async {
    try {
      return await _api.reportStation(_token, station.id!, outcome);
    } on AccountApiException catch (error) {
      if (error.isUnauthorized) await _onSessionExpired();
      rethrow;
    }
  }
}
