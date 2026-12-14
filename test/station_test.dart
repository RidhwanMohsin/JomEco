import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/station.dart';

void main() {
  group('Station.tryParse', () {
    test('parses numeric strings from the PHP API', () {
      final station = Station.tryParse({
        'id': '1',
        'name': "Lotus's Parit Raja",
        'latitude': '1.8496698813246581',
        'longitude': '103.07632025657153',
        'status': 'Operational',
      });

      expect(station, isNotNull);
      expect(station!.id, 1);
      expect(station.name, "Lotus's Parit Raja");
      expect(station.status, 'Operational');
      expect(station.latitude, closeTo(1.84967, 1e-5));
      expect(station.longitude, closeTo(103.07632, 1e-5));
    });

    test('reads a numeric id and tolerates a missing or bad one', () {
      Station? parse(Object? id) => Station.tryParse({
        'id': id,
        'name': 'A',
        'latitude': 1.5,
        'longitude': 103,
        'status': 'Available',
      });
      expect(parse(7)?.id, 7);
      expect(parse(null)?.id, isNull);
      expect(parse('abc')?.id, isNull);
      expect(parse('abc'), isNotNull);
    });

    test('parses numeric JSON values', () {
      final station = Station.tryParse({
        'name': 'A',
        'latitude': 1.5,
        'longitude': 103,
        'status': 'Available',
      });

      expect(station?.latitude, 1.5);
      expect(station?.longitude, 103.0);
    });

    test('rejects missing coordinates', () {
      expect(Station.tryParse({'name': 'A', 'longitude': '103'}), isNull);
      expect(Station.tryParse({'name': 'A', 'latitude': '1.5'}), isNull);
      expect(
        Station.tryParse({'name': 'A', 'latitude': null, 'longitude': null}),
        isNull,
      );
    });

    test('rejects non-numeric, non-finite and out-of-range coordinates', () {
      Station? parse(Object? lat, Object? lng) =>
          Station.tryParse({'name': 'A', 'latitude': lat, 'longitude': lng});

      expect(parse('abc', '103'), isNull);
      expect(parse('', '103'), isNull);
      expect(parse(true, '103'), isNull);
      expect(parse('NaN', '103'), isNull);
      expect(parse('Infinity', '103'), isNull);
      expect(parse('90.1', '103'), isNull);
      expect(parse('-90.1', '103'), isNull);
      expect(parse('1.5', '180.1'), isNull);
      expect(parse('1.5', '-180.1'), isNull);
      expect(parse('90', '-180'), isNotNull);
    });

    test('falls back when name or status is empty or missing', () {
      final blank = Station.tryParse({
        'name': '   ',
        'status': '',
        'latitude': '1.5',
        'longitude': '103',
      });
      final missing = Station.tryParse({'latitude': '1.5', 'longitude': '103'});

      for (final station in [blank, missing]) {
        expect(station?.name, Station.defaultName);
        expect(station?.status, Station.unknownStatus);
      }
    });

    test('trims name and status', () {
      final station = Station.tryParse({
        'name': '  Gentari  ',
        'status': ' Maintenance ',
        'latitude': '1.5',
        'longitude': '103',
      });

      expect(station?.name, 'Gentari');
      expect(station?.status, 'Maintenance');
    });

    test('rejects entries that are not objects', () {
      expect(Station.tryParse('station'), isNull);
      expect(Station.tryParse(null), isNull);
      expect(Station.tryParse([1, 2]), isNull);
    });
  });

  group('parseStations', () {
    test('keeps valid entries and skips invalid ones', () {
      final stations = parseStations([
        {'name': 'Good', 'latitude': '1.5', 'longitude': '103'},
        {'name': 'No coordinates'},
        'not an object',
        {'name': 'Also good', 'latitude': 2, 'longitude': 104},
      ]);

      expect(stations.map((s) => s.name), ['Good', 'Also good']);
    });

    test('throws FormatException when the body is not a list', () {
      expect(
        () => parseStations({'error': 'Could not load stations.'}),
        throwsFormatException,
      );
      expect(() => parseStations(null), throwsFormatException);
    });
  });
}
