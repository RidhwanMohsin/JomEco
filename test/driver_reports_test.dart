import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/driver_reports.dart';
import 'package:jomcharge/models/station.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

/// Mersing with two drivers' reports, the newest saying it broke.
const _reportedJson =
    '[{"id":2,"name":"Mersing Harbour Centre","latitude":2.43,'
    '"longitude":103.84,"status":"Operational",'
    '"driver_reports":{"working":1,"not_working":1,'
    '"last_outcome":"not_working",'
    '"last_reported_at":"2026-12-13T06:00:00Z"}}]';

Future<void> _openMersing(WidgetTester tester) async {
  await openTab(tester, 'Map');
  await tester.enterText(find.byType(TextField), 'Mersing');
  await settle(tester);
  await tester.tap(find.byKey(const ValueKey('station-marker-2')));
  await settle(tester);
  await tester.ensureVisible(find.byKey(const Key('driver-reports')));
  await settle(tester);
}

Finder _button(ReportOutcome outcome) =>
    find.byKey(ValueKey('report-${outcome.apiValue}'));

void main() {
  final now = DateTime.utc(2026, 12, 15, 6);

  group('DriverReports.tryParse', () {
    test('reads counts, the last outcome and its time', () {
      final reports = DriverReports.tryParse({
        'working': 3,
        'not_working': 1,
        'last_outcome': 'working',
        'last_reported_at': '2026-12-13T06:00:00Z',
      });
      expect(reports.working, 3);
      expect(reports.notWorking, 1);
      expect(reports.total, 4);
      expect(reports.lastOutcome, ReportOutcome.working);
      expect(reports.lastReportedAt, DateTime.utc(2026, 12, 13, 6));
    });

    test('anything malformed counts as no reports', () {
      for (final bad in [
        null,
        'x',
        {'working': -2, 'not_working': '1', 'last_outcome': 'broken'},
      ]) {
        final reports = DriverReports.tryParse(bad);
        expect(reports.total, 0);
        expect(reports.lastOutcome, isNull);
      }
    });

    test('a station without reports from an older server has none', () {
      final station = Station.tryParse({
        'id': 1,
        'name': 'Old API',
        'latitude': 1.5,
        'longitude': 103.7,
      })!;
      expect(station.driverReports.total, 0);
    });
  });

  group('describeReports', () {
    test('invites a first report', () {
      final (headline, detail) = describeReports(DriverReports.none, now);
      expect(headline, 'No reports from drivers yet');
      expect(detail, contains('Tell other drivers'));
    });

    test('leads with the newest report and sums the month', () {
      final (headline, detail) = describeReports(
        DriverReports(
          working: 3,
          notWorking: 1,
          lastOutcome: ReportOutcome.notWorking,
          lastReportedAt: DateTime.utc(2026, 12, 13, 6),
        ),
        now,
      );
      expect(headline, 'Last report: not working, 2 days ago');
      expect(detail, '3 charged fine, 1 not working in the last 30 days.');
    });
  });

  testWidgets('a driver reports that charging worked', (tester) async {
    final server = FakeAccountServer();
    await pumpApp(tester, accounts: server);
    await _openMersing(tester);

    expect(find.text('No reports from drivers yet'), findsOneWidget);
    await tester.tap(_button(ReportOutcome.working));
    await settle(tester);

    expect(server.reports[(1, 2)], 'working');
    expect(find.text('Last report: charged fine, today'), findsOneWidget);
    expect(
      find.text('1 charged fine, 0 not working in the last 30 days.'),
      findsOneWidget,
    );
    expect(
      find.text('Thanks. Other drivers can now see your report.'),
      findsOneWidget,
    );
    expect(
      find.ancestor(
        of: find.text('Charged fine'),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );

    // Changing one's mind replaces the report instead of adding one.
    await tester.tap(_button(ReportOutcome.notWorking));
    await settle(tester);
    expect(server.reports, {(1, 2): 'not_working'});
    expect(find.byKey(const Key('reported-not-working')), findsOneWidget);
  });

  testWidgets('recent problem reports are flagged at the top', (tester) async {
    await pumpApp(tester, backend: FakeBackend([okStations(_reportedJson)]));
    await _openMersing(tester);

    expect(find.text('Drivers report a problem'), findsOneWidget);
    expect(find.text('Last report: not working, 2 days ago'), findsOneWidget);
  });

  testWidgets('a failed report says so and changes nothing', (tester) async {
    final server = FakeAccountServer()..failReports = true;
    await pumpApp(tester, accounts: server);
    await _openMersing(tester);

    await tester.tap(_button(ReportOutcome.notWorking));
    await settle(tester);
    expect(find.text("Couldn't send your report. Try again."), findsOneWidget);
    expect(find.text('No reports from drivers yet'), findsOneWidget);
    expect(find.byKey(const Key('reported-not-working')), findsNothing);
  });
}
