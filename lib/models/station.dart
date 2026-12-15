import 'driver_reports.dart';

/// One connector type at a station, from Open Charge Map via our API.
class StationConnector {
  const StationConnector({
    required this.type,
    this.currentType,
    this.powerKw,
    this.quantity,
    this.status,
  });

  /// For example "CCS (Type 2)" or "Type 2 (Socket Only)".
  final String type;

  /// "AC", "DC" or null when unknown.
  final String? currentType;
  final double? powerKw;

  /// How many of this connector the station has, when known.
  final int? quantity;
  final String? status;

  bool get isDc => currentType == 'DC';

  static StationConnector? tryParse(Object? item) {
    if (item is! Map) return null;
    final type = _text(item['type']);
    if (type == null) return null;
    final current = _text(item['current_type'])?.toUpperCase();
    return StationConnector(
      type: type,
      currentType: current == 'AC' || current == 'DC' ? current : null,
      powerKw: _positiveDouble(item['power_kw']),
      quantity: _positiveInt(item['quantity']),
      status: _text(item['status']),
    );
  }
}

/// A charging station as returned by `get_stations.php`.
class Station {
  const Station({
    this.id,
    required this.name,
    required this.status,
    required this.latitude,
    required this.longitude,
    this.addressLine1,
    this.addressLine2,
    this.town,
    this.state,
    this.postcode,
    this.operator,
    this.usageType,
    this.usageCost,
    this.numberOfPoints,
    this.maxPowerKw,
    this.connectors = const [],
    this.statusUpdatedAt,
    this.driverReports = DriverReports.none,
  });

  static const String defaultName = 'Stesen EV';
  static const String unknownStatus = 'Unknown';

  /// Server id, when the API sends one.
  final int? id;
  final String name;
  final String status;
  final double latitude;
  final double longitude;

  final String? addressLine1;
  final String? addressLine2;
  final String? town;
  final String? state;
  final String? postcode;
  final String? operator;

  /// For example "Public - Membership Required".
  final String? usageType;

  /// The operator's own price text, for example "RM1.35/kWh".
  final String? usageCost;
  final int? numberOfPoints;
  final double? maxPowerKw;
  final List<StationConnector> connectors;

  /// When Open Charge Map last confirmed the status.
  final DateTime? statusUpdatedAt;

  /// What JomCharge drivers reported recently.
  final DriverReports driverReports;

  /// The address as one line, skipping parts that repeat or are missing.
  String? get address {
    final parts = <String>[];
    void add(String? part) {
      if (part == null) return;
      final lower = part.toLowerCase();
      if (parts.any((p) => p.toLowerCase().contains(lower))) return;
      parts.add(part);
    }

    add(addressLine1);
    add(addressLine2);
    final townLine = [postcode, town].whereType<String>().join(' ');
    add(townLine.isEmpty ? null : townLine);
    add(state);
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Connectors counted with their quantity, or null when the data has none.
  int? get totalConnectors {
    if (connectors.isEmpty) return numberOfPoints;
    var total = 0;
    for (final connector in connectors) {
      total += connector.quantity ?? 1;
    }
    return total;
  }

  /// Highest power at the station: the API's value, else the best connector.
  double? get bestPowerKw {
    if (maxPowerKw != null) return maxPowerKw;
    double? best;
    for (final connector in connectors) {
      final power = connector.powerKw;
      if (power != null && (best == null || power > best)) best = power;
    }
    return best;
  }

  bool get hasDc => connectors.any((c) => c.isDc);

  /// [connectors] with identical type, current and power merged into one
  /// entry whose quantity is the total. Open Charge Map often lists each
  /// plug separately.
  List<StationConnector> get groupedConnectors {
    final groups = <(String, String?, double?), StationConnector>{};
    for (final connector in connectors) {
      final key = (connector.type, connector.currentType, connector.powerKw);
      final existing = groups[key];
      groups[key] = existing == null
          ? connector
          : StationConnector(
              type: connector.type,
              currentType: connector.currentType,
              powerKw: connector.powerKw,
              quantity: (existing.quantity ?? 1) + (connector.quantity ?? 1),
              status: existing.status == connector.status
                  ? existing.status
                  : null,
            );
    }
    return groups.values.toList(growable: false);
  }

  /// Parses one station from decoded JSON.
  ///
  /// Returns null when the entry is not an object or its coordinates are
  /// missing, non-numeric, non-finite or out of range. A blank name or status
  /// falls back to [defaultName] or [unknownStatus]. Optional details that
  /// are missing or malformed become null.
  static Station? tryParse(Object? item) {
    if (item is! Map) return null;

    final latitude = _parseCoordinate(item['latitude'], 90);
    final longitude = _parseCoordinate(item['longitude'], 180);
    if (latitude == null || longitude == null) return null;

    final id = item['id'];
    final rawConnectors = item['connectors'];
    return Station(
      id: id is int ? id : int.tryParse(id?.toString() ?? ''),
      name: _text(item['name']) ?? defaultName,
      status: _text(item['status']) ?? unknownStatus,
      latitude: latitude,
      longitude: longitude,
      addressLine1: _text(item['address_line1']),
      addressLine2: _text(item['address_line2']),
      town: _text(item['town']),
      state: _text(item['state']),
      postcode: _text(item['postcode']),
      operator: _text(item['operator']),
      usageType: _text(item['usage_type']),
      usageCost: _text(item['usage_cost']),
      numberOfPoints: _positiveInt(item['number_of_points']),
      maxPowerKw: _positiveDouble(item['max_power_kw']),
      connectors: rawConnectors is List
          ? rawConnectors
                .map(StationConnector.tryParse)
                .whereType<StationConnector>()
                .toList(growable: false)
          : const [],
      statusUpdatedAt: _date(item['status_updated_at']),
      driverReports: DriverReports.tryParse(item['driver_reports']),
    );
  }

  static double? _parseCoordinate(Object? value, double limit) {
    if (value is! num && value is! String) return null;
    final parsed = double.tryParse(value.toString().trim());
    if (parsed == null || !parsed.isFinite) return null;
    if (parsed < -limit || parsed > limit) return null;
    return parsed;
  }
}

String? _text(Object? value) {
  if (value is! String && value is! num) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

double? _positiveDouble(Object? value) {
  if (value is! num && value is! String) return null;
  final parsed = double.tryParse(value.toString().trim());
  if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
  return parsed;
}

int? _positiveInt(Object? value) {
  final parsed = _positiveDouble(value);
  if (parsed == null || parsed != parsed.roundToDouble()) return null;
  return parsed.toInt();
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

/// Parses the API response body (already JSON-decoded) into stations,
/// skipping invalid entries.
///
/// Throws a [FormatException] when the response is not a JSON array.
List<Station> parseStations(Object? data) {
  if (data is! List) {
    throw const FormatException('Expected a JSON array of stations.');
  }
  return data
      .map(Station.tryParse)
      .whereType<Station>()
      .toList(growable: false);
}
