import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/admin_overview.dart';
import 'package:jomcharge/models/app_user.dart';
import 'package:jomcharge/models/driver_reports.dart';
import 'package:jomcharge/screens/admin_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
import 'package:jomcharge/widgets/status_badge.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

Future<void> _openMersing(WidgetTester tester) async {
  await openTab(tester, 'Map');
  await tester.enterText(find.byType(TextField), 'Mersing');
  await settle(tester);
  await tester.tap(find.byKey(const ValueKey('station-marker-2')));
  await settle(tester);
}

Future<void> _openAdminTools(WidgetTester tester) async {
  await openTab(tester, 'Wallet');
  await scrollTo(tester, find.text('Admin tools'), WalletScreen);
  await tester.tap(find.text('Admin tools'));
  await settle(tester);
}

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(StationSheet), matching: finder);

void main() {
  group('parsing', () {
    test('the admin flag defaults to false', () {
      final user = AppUser.fromJson({'id': 1, 'name': 'A', 'email': 'a@b.c'});
      expect(user.isAdmin, isFalse);
      expect(
        AppUser.fromJson({
          'id': 1,
          'name': 'A',
          'email': 'a@b.c',
          'is_admin': true,
        }).isAdmin,
        isTrue,
      );
    });

    test('the overview skips malformed rows', () {
      final overview = AdminOverview.fromJson({
        'totals': {
          'users': 3,
          'stations': 76,
          'reports_30_days': 2,
          'problem_reports_30_days': 1,
        },
        'reports': [
          {
            'station_id': 2,
            'station_name': 'Mersing',
            'user_id': 1,
            'reporter_name': 'Aina',
            'outcome': 'not_working',
            'reported_at': '2026-12-15T05:00:00Z',
          },
          {'station_id': 'x'},
        ],
        'overrides': [
          {'station_id': 4, 'station_name': 'Summit', 'status': 'Maintenance'},
          'junk',
        ],
      });
      expect(overview.users, 3);
      expect(overview.reports.single.outcome, ReportOutcome.notWorking);
      expect(overview.overrides.single.stationName, 'Summit');
    });

    test('an overview without totals is refused', () {
      expect(() => AdminOverview.fromJson({}), throwsFormatException);
    });
  });

  testWidgets('drivers see no admin controls', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Wallet');
    await scrollTo(tester, find.text('Change password'), WalletScreen);
    expect(find.text('Admin tools'), findsNothing);

    await _openMersing(tester);
    expect(find.byKey(const Key('admin-status')), findsNothing);
  });

  testWidgets('an admin sets a station status and clears it', (tester) async {
    final server = FakeAccountServer()..makeAdmin(testEmail);
    await pumpApp(tester, accounts: server);
    await _openMersing(tester);

    final maintenance = find.byKey(const ValueKey('admin-status-maintenance'));
    await tester.ensureVisible(maintenance);
    await settle(tester);
    await tester.tap(maintenance);
    await settle(tester);
    expect(server.overrides, {2: 'Under Maintenance'});
    expect(
      _inSheet(find.widgetWithText(StatusBadge, 'Under Maintenance')),
      findsOneWidget,
    );
    // Charging is not offered at a station under maintenance.
    expect(
      tester
          .widget<OutlinedButton>(
            find.ancestor(
              of: find.text(startChargingHereLabel),
              matching: find.byType(OutlinedButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const ValueKey('admin-status-source')));
    await settle(tester);
    expect(server.overrides, isEmpty);
    expect(
      _inSheet(find.widgetWithText(StatusBadge, 'Operational')),
      findsOneWidget,
    );
  });

  testWidgets('Admin tools lists totals, reports and hand-set statuses', (
    tester,
  ) async {
    final server = FakeAccountServer()
      ..makeAdmin(testEmail)
      ..reports[(1, 2)] = 'not_working'
      ..overrides[2] = 'Under Maintenance';
    await pumpApp(tester, accounts: server);
    await _openAdminTools(tester);

    expect(find.byType(AdminScreen), findsOneWidget);
    expect(find.text('Problem reports'), findsOneWidget);
    expect(find.text('Not working, by Aina Rahman, today'), findsOneWidget);

    // Remove the report, after confirming.
    await tester.tap(find.byTooltip('Remove report'));
    await settle(tester);
    await tester.tap(find.text('Remove'));
    await settle(tester);
    expect(server.reports, isEmpty);
    expect(find.text('No driver reports yet.'), findsOneWidget);

    // Clear the hand-set status.
    await tester.tap(find.text('Use Open Charge Map status'));
    await settle(tester);
    expect(server.overrides, isEmpty);
    expect(find.textContaining('No station has a hand-set status'), findsOne);
  });

  testWidgets('admin pages fit a 320 x 640 phone at text scale 2', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final server = FakeAccountServer()
      ..makeAdmin(testEmail)
      ..reports[(1, 2)] = 'working'
      ..overrides[2] = 'Not Operational';
    await pumpApp(tester, accounts: server);
    await _openAdminTools(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await settle(tester);
    await tester.pageBack();
    await settle(tester);

    await openTab(tester, 'Map');
    await tester.enterText(find.byType(TextField), 'Mersing');
    await settle(tester);
    await tester.dragFrom(const Offset(160, 420), const Offset(0, 160));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('station-marker-2')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const Key('admin-status')));
    await settle(tester);
  });

  testWidgets('a server refusal is shown, not hidden', (tester) async {
    final server = FakeAccountServer()..makeAdmin(testEmail);
    await pumpApp(tester, accounts: server);
    await _openAdminTools(tester);
    expect(find.byType(AdminScreen), findsOneWidget);

    // The account loses admin rights on the server: the next load says so.
    server.revokeAdmin(testEmail);
    await tester.tap(find.byTooltip('Refresh'));
    await settle(tester);
    expect(find.text('Only JomCharge admins can do this.'), findsOneWidget);
  });
}
