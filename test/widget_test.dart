import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jomcharge/main.dart';
import 'package:jomcharge/screens/map_screen.dart';
import 'package:jomcharge/services/station_api.dart';

const _oneStation =
    '[{"id":"1","name":"Lotus\'s Parit Raja","latitude":"1.85",'
    '"longitude":"103.08","status":"Operational"}]';

/// Serves queued responses in order; the last one repeats.
class _FakeBackend {
  _FakeBackend(this._responses);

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

http.Response _ok() => http.Response(_oneStation, 200);
http.Response _serverError() =>
    http.Response('{"error":"Could not load stations."}', 500);

void main() {
  testWidgets('EV charging map screen renders', (tester) async {
    final backend = _FakeBackend([_ok()]);
    await tester.pumpWidget(MyApp(stationApi: backend.api));
    await tester.pump();

    expect(find.text('⚡ EV Charging Map (Auto)'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.byIcon(Icons.ev_station), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('shows a friendly error with retry when loading fails', (
    tester,
  ) async {
    final backend = _FakeBackend([_serverError()]);
    await tester.pumpWidget(MyApp(stationApi: backend.api));
    await tester.pump();

    expect(find.text(loadErrorMessage), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // Technical details are logged, not shown.
    expect(find.textContaining('500'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });

  testWidgets('retry recovers after a failure', (tester) async {
    final backend = _FakeBackend([_serverError(), _ok()]);
    await tester.pumpWidget(MyApp(stationApi: backend.api));
    await tester.pump();
    expect(find.text(loadErrorMessage), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    expect(backend.requests, 2);
    expect(find.text(loadErrorMessage), findsNothing);
    expect(find.byIcon(Icons.ev_station), findsOneWidget);
  });

  testWidgets('background refresh failure keeps the last stations', (
    tester,
  ) async {
    final backend = _FakeBackend([_ok(), _serverError()]);
    await tester.pumpWidget(MyApp(stationApi: backend.api));
    await tester.pump();
    expect(find.byIcon(Icons.ev_station), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    await tester.pump();

    expect(backend.requests, 2);
    expect(find.byIcon(Icons.ev_station), findsOneWidget);
    expect(find.text(refreshErrorMessage), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('auto refresh pauses in the background and resumes', (
    tester,
  ) async {
    final backend = _FakeBackend([_ok()]);
    await tester.pumpWidget(MyApp(stationApi: backend.api));
    await tester.pump();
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
}
