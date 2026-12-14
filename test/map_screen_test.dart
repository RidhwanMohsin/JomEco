import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/station.dart';
import 'package:jomcharge/screens/map_screen.dart';
import 'package:jomcharge/services/directions_service.dart';
import 'package:jomcharge/services/location_service.dart';
import 'package:jomcharge/state/location_controller.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

/// Filters to one station, so it gets its own marker instead of a cluster.
Future<void> _showSingleMarkers(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Mersing');
  await settle(tester);
}

Future<void> _openMersing(WidgetTester tester) async {
  await _showSingleMarkers(tester);
  await tester.tap(find.byKey(const ValueKey('station-marker-2')));
  await settle(tester);
}

void main() {
  test('filterStations matches names, ignoring case and spaces', () {
    const stations = [
      Station(
        name: 'Mersing Harbour Centre',
        latitude: 2,
        longitude: 103,
        status: 'Operational',
      ),
      Station(
        name: "Lotus's Parit Raja",
        latitude: 1,
        longitude: 103,
        status: 'Operational',
      ),
    ];
    expect(filterStations(stations, ''), stations);
    expect(
      filterStations(stations, '  mersing ').single.name,
      'Mersing Harbour Centre',
    );
    expect(filterStations(stations, 'zzz'), isEmpty);
  });

  test('formatKw, formatAgo and formatDistance', () {
    expect(formatKw(22), '22 kW');
    expect(formatKw(7.4), '7.4 kW');
    final now = DateTime.utc(2026, 12, 15);
    expect(formatAgo(now, now), 'today');
    expect(formatAgo(DateTime.utc(2026, 12, 14), now), 'yesterday');
    expect(formatAgo(DateTime.utc(2026, 12, 1), now), '14 days ago');
    expect(formatAgo(DateTime.utc(2026, 9, 10), now), '3 months ago');
    expect(formatAgo(DateTime.utc(2024, 6, 1), now), '2 years ago');
    expect(formatDistance(0.444), '440 m');
    expect(formatDistance(3.26), '3.3 km');
    expect(formatDistance(42.4), '42 km');
  });

  test('directions links start driving to the station', () {
    expect(
      directionsUri(NavigationApp.waze, 2.43, 103.84).toString(),
      'https://waze.com/ul?ll=2.430000%2C103.840000&navigate=yes',
    );
    final maps = directionsUri(NavigationApp.googleMaps, 2.43, 103.84);
    expect(maps.host, 'www.google.com');
    expect(maps.queryParameters['destination'], '2.430000,103.840000');
    expect(maps.queryParameters['travelmode'], 'driving');
    expect(maps.queryParameters['dir_action'], 'navigate');
    expect(
      directionsUri(
        NavigationApp.browser,
        2.43,
        103.84,
      ).queryParameters.containsKey('dir_action'),
      isFalse,
    );
  });

  test('distanceKm and nearest-first sorting', () {
    expect(
      distanceKm(nearMersing, const GeoPoint(2.43, 103.84)),
      closeTo(1.0, 0.01),
    );
    final controller = LocationController(
      FakeLocationService(position: nearMersing),
    );
    final stations = parseStations(jsonDecode(twoStationsJson));
    expect(controller.nearestFirst(stations).first.name, "Lotus's Parit Raja");
    return controller.locate().then((_) {
      expect(
        controller.nearestFirst(stations).first.name,
        'Mersing Harbour Centre',
      );
    });
  });

  testWidgets('shows a friendly error with retry when loading fails', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend([serverError()]));
    await openTab(tester, 'Map');

    expect(find.text(loadErrorMessage), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('500'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });

  testWidgets('retry recovers after a failure', (tester) async {
    final backend = FakeBackend([serverError(), okStations()]);
    await pumpApp(tester, backend: backend);
    await openTab(tester, 'Map');

    await tester.tap(find.text('Retry'));
    await settle(tester);

    expect(backend.requests, 2);
    expect(find.text(loadErrorMessage), findsNothing);
  });

  testWidgets('background refresh failure keeps the last stations', (
    tester,
  ) async {
    final backend = FakeBackend([okStations(), serverError()]);
    await pumpApp(tester, backend: backend);
    await openTab(tester, 'Map');
    await _showSingleMarkers(tester);
    expect(stationMarkers, findsWidgets);

    await tester.pump(const Duration(seconds: 30));
    await settle(tester);

    expect(backend.requests, 2);
    expect(stationMarkers, findsWidgets);
    expect(find.text(refreshErrorMessage), findsOneWidget);
  });

  testWidgets('auto refresh pauses in the background and resumes', (
    tester,
  ) async {
    final backend = FakeBackend([okStations()]);
    await pumpApp(tester, backend: backend);
    expect(backend.requests, 1);

    await tester.pump(const Duration(seconds: 30));
    expect(backend.requests, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 120));
    expect(backend.requests, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(backend.requests, 3);

    await tester.pump(const Duration(seconds: 30));
    expect(backend.requests, 4);
  });

  testWidgets('search filters stations and shows a no-match state', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');

    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text('No stations named "zzz".'), findsOneWidget);
    expect(stationMarkers, findsNothing);

    await tester.tap(find.text('Clear search'));
    await settle(tester);
    expect(find.text('No stations named "zzz".'), findsNothing);
    expect(find.text('Search stations by name'), findsOneWidget);
  });

  testWidgets('Air Quality layer hides markers and says it is a placeholder', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');
    await _showSingleMarkers(tester);
    expect(stationMarkers, findsWidgets);

    await tester.tap(find.text('Air Quality'));
    await settle(tester);
    expect(find.text(airQualityPlaceholderMessage), findsOneWidget);
    expect(stationMarkers, findsNothing);

    await tester.tap(find.text('EV Chargers'));
    await settle(tester);
    expect(find.text(airQualityPlaceholderMessage), findsNothing);
  });

  testWidgets('station sheet shows the real station details', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    expect(find.text('Mersing Harbour Centre'), findsOneWidget);
    expect(find.text('Operational'), findsOneWidget);
    expect(find.text('Status checked 3 months ago'), findsOneWidget);
    expect(find.text('Jalan Abu Bakar, 86800 Mersing, Johor'), findsOneWidget);
    expect(find.text('Run by ChargeSini'), findsOneWidget);
    expect(find.text('Public - Pay At Location'), findsOneWidget);
    expect(find.text('60 kW'), findsOneWidget);
    expect(find.text('DC fast charging'), findsOneWidget);
    expect(find.text('3'), findsOneWidget); // 1 CCS + 2 Type 2
    expect(find.text('RM1.20/kWh'), findsOneWidget);
    await tester.ensureVisible(find.text('Type 2 (Socket Only)'));
    expect(find.text('AC, 22 kW'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);
    expect(find.textContaining('Sample'), findsNothing);
  });

  testWidgets('a station with no details says what is not listed', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');
    await tester.enterText(find.byType(TextField), 'Lotus');
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('station-marker-1')));
    await settle(tester);

    expect(find.text(notListed), findsNWidgets(3));
    expect(find.text('Connectors'), findsOneWidget); // the metric only
  });

  testWidgets('Get directions lets the user pick Waze, then opens it', (
    tester,
  ) async {
    final directions = FakeDirectionsService();
    await pumpApp(tester, directions: directions);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    await tester.ensureVisible(find.text(directionsLabel));
    await tester.tap(find.text(directionsLabel));
    await settle(tester);
    expect(find.text('Get directions with'), findsOneWidget);
    await tester.tap(find.text('Waze'));
    await settle(tester);

    expect(directions.opened.single, (NavigationApp.waze, 2.43, 103.84));
  });

  testWidgets('with one navigation app, directions open straight away', (
    tester,
  ) async {
    final directions = FakeDirectionsService(
      apps: const [NavigationApp.googleMaps],
    );
    await pumpApp(tester, directions: directions);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    await tester.ensureVisible(find.text(directionsLabel));
    await tester.tap(find.text(directionsLabel));
    await settle(tester);

    expect(find.text('Get directions with'), findsNothing);
    expect(directions.opened.single.$1, NavigationApp.googleMaps);
  });

  testWidgets('a failed hand-off says so', (tester) async {
    final directions = FakeDirectionsService(
      apps: const [NavigationApp.browser],
      opens: false,
    );
    await pumpApp(tester, directions: directions);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    await tester.ensureVisible(find.text(directionsLabel));
    await tester.tap(find.text(directionsLabel));
    await settle(tester);

    expect(
      find.textContaining("Couldn't open Google Maps in browser"),
      findsOneWidget,
    );
  });

  testWidgets('distance appears after the user shares their location', (
    tester,
  ) async {
    final location = FakeLocationService(position: nearMersing);
    await pumpApp(tester, location: location);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    expect(location.requests, 0); // Never asked until the user taps.
    expect(find.text('Tap to see'), findsOneWidget);
    await tester.tap(find.byKey(const Key('metric-distance')));
    await settle(tester);

    expect(location.requests, 1);
    expect(find.text('1.0 km'), findsOneWidget);
    expect(find.text('Straight line from you'), findsOneWidget);
  });

  testWidgets('My location shows the user and their nearest charger', (
    tester,
  ) async {
    final location = FakeLocationService(position: nearMersing);
    await pumpApp(tester, location: location);
    await openTab(tester, 'Map');

    await tester.tap(find.byTooltip('Show my location'));
    await settle(tester);

    expect(find.byKey(const Key('my-location-dot')), findsOneWidget);
    final card = find.byKey(const Key('nearest-card'));
    expect(
      find.descendant(of: card, matching: find.text('Mersing Harbour Centre')),
      findsOneWidget,
    );
    expect(find.textContaining('1.0 km away'), findsOneWidget);

    await tester.tap(find.text('View station'));
    await settle(tester);
    expect(find.text('Run by ChargeSini'), findsOneWidget);
    expect(find.text('1.0 km'), findsOneWidget);

    Navigator.of(tester.element(find.text('Run by ChargeSini'))).pop();
    await settle(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(card, findsNothing);
  });

  testWidgets('blocked location explains and opens settings', (tester) async {
    final location = FakeLocationService(
      problem: LocationProblem.deniedForever,
    );
    await pumpApp(tester, location: location);
    await openTab(tester, 'Map');

    await tester.tap(find.byTooltip('Show my location'));
    await settle(tester);
    expect(
      find.text(const LocationException(LocationProblem.deniedForever).message),
      findsOneWidget,
    );
    await tester.tap(find.text('Open settings'));
    await settle(tester);
    expect(location.settingsOpened, [LocationProblem.deniedForever]);
  });

  testWidgets('a refused permission offers to ask again', (tester) async {
    final location = FakeLocationService(problem: LocationProblem.denied);
    await pumpApp(tester, location: location);
    await openTab(tester, 'Map');

    await tester.tap(find.byTooltip('Show my location'));
    await settle(tester);
    location
      ..problem = null
      ..position = nearMersing;
    await tester.tap(find.text('Try again'));
    await settle(tester);

    expect(location.requests, 2);
    expect(find.byKey(const Key('my-location-dot')), findsOneWidget);
  });

  testWidgets('Start charging here opens the payment dialog', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');
    await _openMersing(tester);

    await tester.ensureVisible(find.text(startChargingHereLabel));
    await tester.tap(find.text(startChargingHereLabel));
    await settle(tester);

    expect(find.text('Unlock connector?'), findsOneWidget);
    expect(find.text('Run by ChargeSini'), findsNothing);
  });

  testWidgets('far from Johor, the card says so instead of "nearest"', (
    tester,
  ) async {
    final location = FakeLocationService(
      position: const GeoPoint(37.42, -122.08), // California
    );
    await pumpApp(tester, location: location);
    await openTab(tester, 'Map');
    await tester.tap(find.byTooltip('Show my location'));
    await settle(tester);

    expect(find.text('No chargers near you'), findsOneWidget);
    expect(
      find.textContaining('JomCharge lists stations in Johor'),
      findsOneWidget,
    );
  });
}
