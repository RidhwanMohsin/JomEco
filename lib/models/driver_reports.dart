/// What a driver said after visiting a station.
enum ReportOutcome {
  working('working', 'Charged fine'),
  notWorking('not_working', 'Not working');

  const ReportOutcome(this.apiValue, this.label);

  /// The value the API sends and expects.
  final String apiValue;

  /// Button text and summary wording.
  final String label;

  static ReportOutcome? tryParse(Object? value) {
    for (final outcome in values) {
      if (outcome.apiValue == value) return outcome;
    }
    return null;
  }
}

/// Drivers' reports for one station from the last [days] days. Counts
/// only; the API never says who reported.
class DriverReports {
  const DriverReports({
    this.working = 0,
    this.notWorking = 0,
    this.lastOutcome,
    this.lastReportedAt,
  });

  static const int days = 30;
  static const DriverReports none = DriverReports();

  final int working;
  final int notWorking;
  final ReportOutcome? lastOutcome;

  /// UTC.
  final DateTime? lastReportedAt;

  int get total => working + notWorking;

  /// Lenient: anything malformed counts as no reports.
  static DriverReports tryParse(Object? value) {
    if (value is! Map) return none;
    int count(Object? raw) => raw is int && raw > 0 ? raw : 0;
    final at = value['last_reported_at'];
    return DriverReports(
      working: count(value['working']),
      notWorking: count(value['not_working']),
      lastOutcome: ReportOutcome.tryParse(value['last_outcome']),
      lastReportedAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
    );
  }
}
