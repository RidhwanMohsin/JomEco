import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/station.dart';

import 'helpers/test_app.dart';

void main() {
  test('parses the full API station', () {
    final mersing = parseStations(jsonDecode(twoStationsJson))[1];
    expect(mersing.id, 2);
    expect(mersing.address, 'Jalan Abu Bakar, 86800 Mersing, Johor');
    expect(mersing.operator, 'ChargeSini');
    expect(mersing.usageCost, 'RM1.20/kWh');
    expect(mersing.maxPowerKw, 60);
    expect(mersing.connectors, hasLength(2));
    expect(mersing.connectors.first.isDc, isTrue);
    expect(mersing.connectors.last.status, isNull);
    expect(mersing.totalConnectors, 3);
    expect(mersing.statusUpdatedAt, DateTime.utc(2026, 9, 10, 3, 51));
  });

  test('a bare station has no details and no made-up values', () {
    final lotus = parseStations(jsonDecode(twoStationsJson))[0];
    expect(lotus.address, isNull);
    expect(lotus.connectors, isEmpty);
    expect(lotus.totalConnectors, isNull);
    expect(lotus.bestPowerKw, isNull);
    expect(lotus.statusUpdatedAt, isNull);
  });

  test('malformed details are dropped, not trusted', () {
    final station = Station.tryParse({
      'name': 'X',
      'latitude': 1.5,
      'longitude': 103.7,
      'max_power_kw': 'lots',
      'number_of_points': -2,
      'operator': '   ',
      'status_updated_at': 'yesterday',
      'connectors': [
        {
          'type': 'Type 2',
          'current_type': 'ac',
          'power_kw': 7.4,
          'quantity': 1.5,
        },
        {'current_type': 'DC'},
        'junk',
      ],
    })!;
    expect(station.maxPowerKw, isNull);
    expect(station.numberOfPoints, isNull);
    expect(station.operator, isNull);
    expect(station.statusUpdatedAt, isNull);
    expect(station.connectors, hasLength(1));
    expect(station.connectors.single.currentType, 'AC');
    expect(station.connectors.single.quantity, isNull);
    expect(station.bestPowerKw, 7.4);
    expect(station.totalConnectors, 1);
  });

  test('identical connectors are grouped with their total', () {
    final station = Station.tryParse({
      'latitude': 1.5,
      'longitude': 103.7,
      'connectors': [
        for (var i = 0; i < 3; i++)
          {
            'type': 'Type 2 (Tethered Connector)',
            'power_kw': 22,
            'quantity': 1,
          },
        {'type': 'CCS (Type 2)', 'current_type': 'DC', 'power_kw': 60},
      ],
    })!;
    final grouped = station.groupedConnectors;
    expect(grouped, hasLength(2));
    expect(grouped.first.type, 'Type 2 (Tethered Connector)');
    expect(grouped.first.quantity, 3);
    expect(grouped.last.quantity, isNull);
    expect(station.totalConnectors, 4);
  });

  test('the address skips parts that repeat', () {
    const station = Station(
      name: 'Summit',
      status: 'Operational',
      latitude: 1.8,
      longitude: 102.9,
      addressLine1: 'The Summit Batu Pahat',
      town: 'Batu Pahat',
      state: 'Johor',
    );
    expect(station.address, 'The Summit Batu Pahat, Johor');
  });
}
