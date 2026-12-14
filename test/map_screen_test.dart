import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/station.dart';
import 'package:jomcharge/screens/map_screen.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

/// Filters to one station, so it gets its own marker instead of a cluster.
Future<void> _showSingleMarkers(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), 'Mersing');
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

  test('formatDriveTime', () {
    expect(formatDriveTime(9), '9 min');
    expect(formatDriveTime(60), '1 h');
    expect(formatDriveTime(126), '2 h 6 min');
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

  testWidgets('station sheet shows details and a placeholder navigate', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');
    await _showSingleMarkers(tester);

    await tester.tap(find.byKey(const ValueKey('station-marker-2')));
    await settle(tester);

    expect(find.text('Mersing Harbour Centre'), findsOneWidget);
    expect(find.text('Operational'), findsOneWidget);
    expect(find.text('Sample details'), findsOneWidget);
    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('Power'), findsOneWidget);
    expect(find.text('Plugs available'), findsOneWidget);
    expect(find.text('Air quality'), findsOneWidget);

    await tester.ensureVisible(find.text(navigateLabel));
    await tester.tap(find.text(navigateLabel));
    await settle(tester);
    expect(find.text(navigatePlaceholderMessage), findsOneWidget);
    expect(find.text('Sample details'), findsNothing);
  });
}
