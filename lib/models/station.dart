/// A charging station as returned by `get_stations.php`.
class Station {
  const Station({
    this.id,
    required this.name,
    required this.status,
    required this.latitude,
    required this.longitude,
  });

  static const String defaultName = 'Stesen EV';
  static const String unknownStatus = 'Unknown';

  /// Server id, when the API sends one.
  final int? id;
  final String name;
  final String status;
  final double latitude;
  final double longitude;

  /// Parses one station from decoded JSON.
  ///
  /// Returns null when the entry is not an object or its coordinates are
  /// missing, non-numeric, non-finite or out of range. A blank name or status
  /// falls back to [defaultName] or [unknownStatus].
  static Station? tryParse(Object? item) {
    if (item is! Map) return null;

    final latitude = _parseCoordinate(item['latitude'], 90);
    final longitude = _parseCoordinate(item['longitude'], 180);
    if (latitude == null || longitude == null) return null;

    final id = item['id'];
    return Station(
      id: id is int ? id : int.tryParse(id?.toString() ?? ''),
      name: _textOr(item['name'], defaultName),
      status: _textOr(item['status'], unknownStatus),
      latitude: latitude,
      longitude: longitude,
    );
  }

  static double? _parseCoordinate(Object? value, double limit) {
    if (value is! num && value is! String) return null;
    final parsed = double.tryParse(value.toString().trim());
    if (parsed == null || !parsed.isFinite) return null;
    if (parsed < -limit || parsed > limit) return null;
    return parsed;
  }

  static String _textOr(Object? value, String fallback) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? fallback : text;
  }
}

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
