import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jomcharge/app.dart';
import 'package:jomcharge/services/air_quality_service.dart';
import 'package:jomcharge/services/app_services.dart';
import 'package:jomcharge/services/charging_service.dart';
import 'package:jomcharge/services/grid_service.dart';
import 'package:jomcharge/services/profile_service.dart';
import 'package:jomcharge/services/station_api.dart';
import 'package:jomcharge/services/station_insight_service.dart';
import 'package:jomcharge/services/vehicle_service.dart';
import 'package:jomcharge/services/wallet_service.dart';
import 'package:jomcharge/state/wallet_controller.dart';

const twoStationsJson =
    '[{"id":"1","name":"Lotus\'s Parit Raja","latitude":"1.85",'
    '"longitude":"103.08","status":"Operational"},'
    '{"id":"2","name":"Mersing Harbour Centre","latitude":"2.43",'
    '"longitude":"103.84","status":"Operational"}]';

http.Response okStations([String body = twoStationsJson]) =>
    http.Response(body, 200);

http.Response serverError() =>
    http.Response('{"error":"Could not load stations."}', 500);

/// Serves queued responses in order; the last one repeats. No real network.
class FakeBackend {
  FakeBackend(this._responses);

  final List<http.Response> _responses;
  int requests = 0;

  StationApi get api => StationApi(
    client: MockClient((_) async {
      final index = requests < _responses.length
          ? requests
          : _responses.length - 1;
      requests++;
      return _responses[index];
    }),
    endpoint: Uri.parse('https://api.test/get_stations.php'),
  );
}

/// Sample services with no artificial delay, and a fixed clock (2 pm).
AppServices testServices(FakeBackend backend) => AppServices(
  stationApi: backend.api,
  profile: const SampleProfileService(delay: Duration.zero),
  vehicle: const SampleVehicleService(delay: Duration.zero),
  airQuality: const SampleAirQualityService(delay: Duration.zero),
  grid: const SampleGridService(delay: Duration.zero),
  charging: const SampleChargingService(delay: Duration.zero),
  stationInsights: const SampleStationInsightService(),
  clock: () => DateTime(2026, 12, 15, 14),
);

/// Pumps the whole app and waits for sample data and stations to load.
Future<WalletController> pumpApp(
  WidgetTester tester, {
  FakeBackend? backend,
  int balanceSen = 2550,
}) async {
  final wallet = WalletController(
    InMemoryWalletService(initialBalanceSen: balanceSen),
  );
  await wallet.load();
  await tester.pumpWidget(
    JomChargeApp(
      services: testServices(backend ?? FakeBackend([okStations()])),
      wallet: wallet,
    ),
  );
  await settle(tester);
  return wallet;
}

/// Lets futures and short animations finish without waiting on the
/// 30-second refresh timer.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await settle(tester);
}

/// The text shown inside the widget with [key], including rich text.
String textOf(WidgetTester tester, Key key) {
  final finder = find.descendant(
    of: find.byKey(key),
    matching: find.byWidgetPredicate((w) => w is Text || w is RichText),
    matchRoot: true,
  );
  final widget = tester.widget(finder.first);
  if (widget is Text) return widget.data ?? widget.textSpan!.toPlainText();
  return (widget as RichText).text.toPlainText();
}

/// Single-station map markers (not clusters).
final Finder stationMarkers = find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('station-marker-'),
);

/// Scrolls the visible tab's list (not a hidden tab's) until [finder] shows.
Future<void> scrollTo(WidgetTester tester, Finder finder, Type screen) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(of: find.byType(screen), matching: find.byType(Scrollable))
        .first,
  );
  await settle(tester);
}
