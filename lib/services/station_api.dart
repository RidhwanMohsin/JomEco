import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/station.dart';

/// Local PHP server as seen from the Android emulator. Debug builds only.
const String debugApiEndpoint = 'http://10.0.2.2:8080/get_stations.php';

const String _definedApiEndpoint = String.fromEnvironment('API_ENDPOINT');

/// Thrown when the API endpoint is missing or not allowed for this build.
class ApiConfigException implements Exception {
  const ApiConfigException(this.message);

  final String message;

  @override
  String toString() => 'ApiConfigException: $message';
}

/// Thrown when the station API responds with an error or unusable data.
class StationApiException implements Exception {
  const StationApiException(this.message);

  final String message;

  @override
  String toString() => 'StationApiException: $message';
}

/// Resolves the station API URL from `--dart-define=API_ENDPOINT=...`.
///
/// Debug builds fall back to [debugApiEndpoint] and may use plain HTTP.
/// Profile and release builds require an explicit HTTPS URL.
Uri resolveApiEndpoint({
  String definedEndpoint = _definedApiEndpoint,
  bool isDebugBuild = kDebugMode,
}) {
  final value = definedEndpoint.trim();
  if (value.isEmpty) {
    if (isDebugBuild) return Uri.parse(debugApiEndpoint);
    throw const ApiConfigException(
      'API_ENDPOINT is not set. Build with '
      '--dart-define=API_ENDPOINT=https://<host>/get_stations.php',
    );
  }

  final uri = Uri.tryParse(value);
  final allowedSchemes = isDebugBuild
      ? const {'http', 'https'}
      : const {'https'};
  if (uri == null || uri.host.isEmpty || !allowedSchemes.contains(uri.scheme)) {
    throw ApiConfigException(
      isDebugBuild
          ? 'API_ENDPOINT must be an http(s) URL: "$value"'
          : 'API_ENDPOINT must be an HTTPS URL in this build: "$value"',
    );
  }
  return uri;
}

/// Loads stations from the JomCharge PHP backend.
class StationApi {
  StationApi({http.Client? client, this.endpoint})
    : _client = client ?? http.Client();

  static const Duration timeout = Duration(seconds: 10);

  final http.Client _client;

  /// Overrides [resolveApiEndpoint]; used in tests.
  final Uri? endpoint;

  Future<List<Station>> fetchStations() async {
    final endpoint = this.endpoint ?? resolveApiEndpoint();
    final response = await _client
        .get(endpoint, headers: const {'Accept': 'application/json'})
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw StationApiException('HTTP ${response.statusCode} from $endpoint');
    }

    final Object? data;
    try {
      data = json.decode(response.body);
    } on FormatException catch (error) {
      throw StationApiException(
        'Invalid JSON from $endpoint: ${error.message}',
      );
    }

    try {
      return parseStations(data);
    } on FormatException catch (error) {
      throw StationApiException('${error.message} ($endpoint)');
    }
  }

  void close() => _client.close();
}
