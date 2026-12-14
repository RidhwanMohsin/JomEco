import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jomcharge/services/station_api.dart';

final _endpoint = Uri.parse('https://api.test/get_stations.php');

StationApi _apiReturning(String body, int status) => StationApi(
  client: MockClient((_) async => http.Response(body, status)),
  endpoint: _endpoint,
);

void main() {
  group('StationApi.fetchStations', () {
    test('returns parsed stations and sends Accept header', () async {
      late http.Request sent;
      final api = StationApi(
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            '[{"name":"A","latitude":"1.5","longitude":"103","status":"Operational"},'
            '{"name":"Bad","latitude":"x","longitude":"103"}]',
            200,
          );
        }),
        endpoint: _endpoint,
      );

      final stations = await api.fetchStations();

      expect(sent.url, _endpoint);
      expect(sent.headers['Accept'], 'application/json');
      expect(stations, hasLength(1));
      expect(stations.single.name, 'A');
    });

    test('throws StationApiException on a server error', () {
      final api = _apiReturning('{"error":"Could not load stations."}', 500);
      expect(api.fetchStations(), throwsA(isA<StationApiException>()));
    });

    test('throws StationApiException on invalid JSON', () {
      final api = _apiReturning('<html>oops</html>', 200);
      expect(api.fetchStations(), throwsA(isA<StationApiException>()));
    });

    test('throws StationApiException when the body is not a list', () {
      final api = _apiReturning('{"error":"x"}', 200);
      expect(api.fetchStations(), throwsA(isA<StationApiException>()));
    });
  });

  group('resolveApiEndpoint', () {
    test('debug builds fall back to the emulator URL', () {
      expect(
        resolveApiEndpoint(definedEndpoint: '', isDebugBuild: true),
        Uri.parse(debugApiEndpoint),
      );
    });

    test('debug builds accept an http URL', () {
      expect(
        resolveApiEndpoint(
          definedEndpoint: 'http://192.168.1.10:8080/get_stations.php',
          isDebugBuild: true,
        ).host,
        '192.168.1.10',
      );
    });

    test('release builds do not fall back to the local URL', () {
      expect(
        () => resolveApiEndpoint(definedEndpoint: '', isDebugBuild: false),
        throwsA(isA<ApiConfigException>()),
      );
    });

    test('release builds reject http and malformed URLs', () {
      for (final value in [
        'http://example.com/get_stations.php',
        'example.com/get_stations.php',
        'https://',
      ]) {
        expect(
          () => resolveApiEndpoint(definedEndpoint: value, isDebugBuild: false),
          throwsA(isA<ApiConfigException>()),
          reason: value,
        );
      }
    });

    test('release builds accept an https URL', () {
      expect(
        resolveApiEndpoint(
          definedEndpoint: ' https://example.com/api/get_stations.php ',
          isDebugBuild: false,
        ),
        Uri.parse('https://example.com/api/get_stations.php'),
      );
    });
  });
}
