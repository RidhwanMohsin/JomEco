import 'driver_reports.dart';

/// Statuses an admin can set by hand. The server accepts exactly these.
enum AdminStatus {
  operational('Operational'),
  maintenance('Under Maintenance'),
  notOperational('Not Operational');

  const AdminStatus(this.apiValue);

  final String apiValue;
}

/// One driver's report, as admins see it.
class AdminReport {
  const AdminReport({
    required this.stationId,
    required this.stationName,
    required this.userId,
    required this.reporterName,
    required this.outcome,
    required this.reportedAt,
  });

  final int stationId;
  final String stationName;
  final int userId;
  final String reporterName;
  final ReportOutcome outcome;

  /// UTC, or null when unknown.
  final DateTime? reportedAt;

  static AdminReport? tryParse(Object? value) {
    if (value is! Map) return null;
    final stationId = value['station_id'];
    final userId = value['user_id'];
    final outcome = ReportOutcome.tryParse(value['outcome']);
    final at = value['reported_at'];
    if (stationId is! int || userId is! int || outcome == null) return null;
    return AdminReport(
      stationId: stationId,
      stationName: '${value['station_name'] ?? 'Station $stationId'}',
      userId: userId,
      reporterName: '${value['reporter_name'] ?? 'A driver'}',
      outcome: outcome,
      reportedAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
    );
  }
}

/// A station whose status an admin set by hand.
class AdminOverride {
  const AdminOverride({
    required this.stationId,
    required this.stationName,
    required this.status,
    this.sourceStatus,
  });

  final int stationId;
  final String stationName;
  final String status;

  /// What Open Charge Map says, shown again when the override is cleared.
  final String? sourceStatus;

  static AdminOverride? tryParse(Object? value) {
    if (value is! Map) return null;
    final stationId = value['station_id'];
    final status = value['status'];
    if (stationId is! int || status is! String) return null;
    final source = value['source_status'];
    return AdminOverride(
      stationId: stationId,
      stationName: '${value['station_name'] ?? 'Station $stationId'}',
      status: status,
      sourceStatus: source is String ? source : null,
    );
  }
}

class AdminOverview {
  const AdminOverview({
    required this.users,
    required this.stations,
    required this.reports30Days,
    required this.problemReports30Days,
    required this.reports,
    required this.overrides,
  });

  final int users;
  final int stations;
  final int reports30Days;
  final int problemReports30Days;
  final List<AdminReport> reports;
  final List<AdminOverride> overrides;

  /// Throws [FormatException] when the totals are missing.
  factory AdminOverview.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'];
    if (totals is! Map) throw const FormatException('Missing totals.');
    int count(String key) {
      final value = totals[key];
      return value is int && value >= 0 ? value : 0;
    }

    List<T> list<T>(Object? raw, T? Function(Object?) parse) => raw is List
        ? raw.map(parse).whereType<T>().toList(growable: false)
        : const [];

    return AdminOverview(
      users: count('users'),
      stations: count('stations'),
      reports30Days: count('reports_30_days'),
      problemReports30Days: count('problem_reports_30_days'),
      reports: list(json['reports'], AdminReport.tryParse),
      overrides: list(json['overrides'], AdminOverride.tryParse),
    );
  }
}
