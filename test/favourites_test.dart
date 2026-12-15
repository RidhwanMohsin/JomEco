import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/station.dart';
import 'package:jomcharge/models/station_filter.dart';
import 'package:jomcharge/screens/home_screen.dart';
import 'package:jomcharge/screens/map_screen.dart';
import 'package:jomcharge/services/favourites_service.dart';
import 'package:jomcharge/state/favourites_controller.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

const _bare = Station(
  id: 1,
  name: 'No plugs listed',
  status: 'Operational',
  latitude: 1.85,
  longitude: 103.08,
);

const _ccsOnly = Station(
  id: 3,
  name: 'CCS only',
  status: 'Not Operational',
  latitude: 1.5,
  longitude: 103.7,
  connectors: [
    StationConnector(type: 'CCS (Type 2)', currentType: 'DC', powerKw: 50),
  ],
);

const _type2Only = Station(
  id: 4,
  name: 'Type 2 only',
  status: 'Operational',
  latitude: 1.6,
  longitude: 103.6,
  connectors: [
    StationConnector(
      type: 'Type 2 (Tethered Connector)',
      currentType: 'AC',
      powerKw: 22,
    ),
  ],
);

List<String> _names(Iterable<Station> stations) => [
  for (final s in stations) s.name,
];

/// Opens Mersing's sheet on the map, alone so it has its own marker.
Future<void> _openMersing(WidgetTester tester) async {
  await openTab(tester, 'Map');
  await tester.enterText(find.byType(TextField), 'Mersing');
  await settle(tester);
  await tester.tap(find.byKey(const ValueKey('station-marker-2')));
  await settle(tester);
}

Finder get _heart => find.byKey(const Key('save-station'));

void main() {
  group('applyFilters', () {
    const all = [_bare, _ccsOnly, _type2Only];
    List<String> run(Set<StationFilter> filters, {Set<int> saved = const {}}) =>
        _names(
          applyFilters(all, filters, isSaved: (s) => saved.contains(s.id)),
        );

    test('no filters keeps every station', () {
      expect(run({}), _names(all));
    });

    test('plug filters tell CCS2 from AC Type 2', () {
      expect(run({StationFilter.ccs2}), ['CCS only']);
      expect(run({StationFilter.type2}), ['Type 2 only']);
      expect(run({StationFilter.dcFast}), ['CCS only']);
    });

    test('stations without listed plugs never match a plug filter', () {
      for (final filter in [
        StationFilter.ccs2,
        StationFilter.type2,
        StationFilter.dcFast,
      ]) {
        expect(run({filter}), isNot(contains('No plugs listed')));
      }
    });

    test('working now uses the reported status', () {
      expect(run({StationFilter.working}), ['No plugs listed', 'Type 2 only']);
    });

    test('filters combine, and saved uses the account list', () {
      expect(run({StationFilter.saved}, saved: {1, 3}), [
        'No plugs listed',
        'CCS only',
      ]);
      expect(run({StationFilter.saved, StationFilter.working}, saved: {1, 3}), [
        'No plugs listed',
      ]);
    });
  });

  group('FavouritesController', () {
    test('saves newest first and removes', () async {
      final controller = FavouritesController(InMemoryFavouritesService());
      await controller.load();
      await controller.toggle(_ccsOnly);
      await controller.toggle(_type2Only);
      expect(_names(controller.stations!), ['Type 2 only', 'CCS only']);
      await controller.toggle(_ccsOnly);
      expect(_names(controller.stations!), ['Type 2 only']);
      expect(controller.isFavourite(_ccsOnly), isFalse);
    });

    test('a station without an id cannot be saved', () async {
      const noId = Station(
        name: 'No id',
        status: 'Operational',
        latitude: 1,
        longitude: 103,
      );
      final controller = FavouritesController(InMemoryFavouritesService());
      await controller.load();
      expect(controller.canSave(noId), isFalse);
      await controller.toggle(noId);
      expect(controller.stations, isEmpty);
    });
  });

  testWidgets('saving a station from its sheet keeps it on the account '
      'and on Home', (tester) async {
    final server = FakeAccountServer();
    await pumpApp(tester, accounts: server);
    await _openMersing(tester);

    expect(find.byTooltip(saveStationLabel), findsOneWidget);
    await tester.tap(_heart);
    await settle(tester);
    expect(server.favourites[1], [2]);
    expect(find.byTooltip(unsaveStationLabel), findsOneWidget);

    Navigator.of(tester.element(find.byType(StationSheet))).pop();
    await settle(tester);
    await openTab(tester, 'Home');
    await scrollTo(tester, find.text('Mersing Harbour Centre'), HomeScreen);
    expect(find.text('Operational, 60 kW'), findsOneWidget);

    // Tapping it opens the same details, where it can be removed.
    await tester.tap(find.text('Mersing Harbour Centre'));
    await settle(tester);
    await tester.tap(_heart);
    await settle(tester);
    expect(server.favourites[1], isEmpty);
  });

  testWidgets('a failed save is undone and explained', (tester) async {
    final server = FakeAccountServer()..failFavourites = true;
    await pumpApp(tester, accounts: server);
    await _openMersing(tester);

    await tester.tap(_heart);
    await settle(tester);
    expect(find.text("Couldn't save this station. Try again."), findsOneWidget);
    expect(find.byTooltip(saveStationLabel), findsOneWidget);
  });

  testWidgets('Home invites saving when nothing is saved', (tester) async {
    await pumpApp(tester);
    await scrollTo(tester, find.text('Find stations'), HomeScreen);
    await tester.tap(find.text('Find stations'));
    await settle(tester);
    expect(find.byType(MapScreen), findsOneWidget);
    expect(find.text('Search stations by name'), findsOneWidget);
  });

  testWidgets('the Saved filter shows only saved stations', (tester) async {
    final server = FakeAccountServer()..favourites[1] = [2];
    await pumpApp(tester, accounts: server);
    await openTab(tester, 'Map');

    await tester.tap(find.byKey(const ValueKey('filter-saved')));
    await settle(tester);
    expect(find.byKey(const ValueKey('station-marker-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('station-marker-1')), findsNothing);
  });

  testWidgets('filters that match nothing explain why and clear', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Map');

    await tester.tap(find.byKey(const ValueKey('filter-saved')));
    await settle(tester);
    expect(find.text('No saved stations yet.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('filter-ccs2')));
    await tester.tap(find.byKey(const ValueKey('filter-ccs2')));
    await settle(tester);
    expect(find.text('No stations match these filters.'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await settle(tester);
    expect(find.byKey(const Key('no-filter-match')), findsNothing);
  });
}
