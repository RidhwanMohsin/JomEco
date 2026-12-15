import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/home_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
import 'package:jomcharge/services/location_service.dart';
import 'package:jomcharge/widgets/station_sheet.dart';

import 'helpers/test_app.dart';

/// Overflow errors fail these tests automatically.
void main() {
  for (final textScale in [1.0, 2.0]) {
    testWidgets('no overflow on a 320 x 640 phone at text scale $textScale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final location = FakeLocationService(
        problem: LocationProblem.deniedForever,
      );
      final wallet = await pumpApp(tester, balanceSen: 700, location: location);
      await wallet.pay(500); // Leaves RM2.00 and a Recent activity row.
      await settle(tester);

      // Home, then its two dialogs.
      await scrollTo(tester, find.text('Charge'), HomeScreen);
      await tester.tap(find.text('Charge'));
      await settle(tester);
      expect(find.textContaining('Balance too low'), findsOneWidget);
      await tester.ensureVisible(find.text('Cancel'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      await scrollTo(tester, find.text('Grid Info'), HomeScreen);
      await tester.tap(find.text('Grid Info'));
      await settle(tester);
      await tester.ensureVisible(find.text('Got it'));
      await settle(tester);
      await tester.tap(find.text('Got it'));
      await settle(tester);
      await scrollTo(tester, find.text('Find stations'), HomeScreen);

      // Map, with the no-match and Air Quality cards.
      await openTab(tester, 'Map');
      await tester.enterText(find.byType(TextField), 'zzz');
      await settle(tester);
      await tester.tap(find.text('Air Quality'));
      await settle(tester);

      // Map station sheet.
      await tester.tap(find.text('EV Chargers'));
      await tester.enterText(find.byType(TextField), 'Mersing');
      await settle(tester);
      // Saved filter with nothing saved, then off again.
      await tester.ensureVisible(find.byKey(const ValueKey('filter-type2')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('filter-saved')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('filter-saved')));
      await settle(tester);
      expect(find.byKey(const Key('no-filter-match')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('filter-saved')));
      await settle(tester);
      // Pan the marker out from under the controls, as a user would.
      await tester.dragFrom(const Offset(160, 420), const Offset(0, 160));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('station-marker-2')));
      await settle(tester);
      expect(find.text('Max power'), findsOneWidget);
      await tester.tap(find.byKey(const Key('save-station')));
      await settle(tester);
      // Driver report, which adds the problem badge at the top.
      await tester.ensureVisible(
        find.byKey(const ValueKey('report-not_working')),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('report-not_working')));
      await settle(tester);
      expect(find.byKey(const Key('reported-not-working')), findsOneWidget);
      // Distance with location blocked shows the settings prompt.
      await tester.ensureVisible(find.byKey(const Key('metric-distance')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('metric-distance')));
      await settle(tester);
      expect(
        find.descendant(
          of: find.byType(StationSheet),
          matching: find.text('Open settings'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text(startChargingHereLabel));
      await settle(tester);
      Navigator.of(tester.element(find.text('Max power'))).pop();
      await settle(tester);

      // Nearest charger card once the phone has a position.
      location
        ..problem = null
        ..position = nearMersing;
      await tester.tap(find.byTooltip('Show my location'));
      await settle(tester);
      expect(find.byKey(const Key('nearest-card')), findsOneWidget);

      // Wallet and its top-up sheet.
      await openTab(tester, 'Wallet');
      await tester.tap(find.text('Top up'));
      await settle(tester);
      expect(find.text('Top up wallet'), findsOneWidget);
      await tester.ensureVisible(find.text('Add RM20.00'));
      await settle(tester);
      Navigator.of(tester.element(find.text('Top up wallet'))).pop();
      await settle(tester);
      await scrollTo(tester, find.text('Charging unlock fee'), WalletScreen);
      await scrollTo(tester, find.text('Type 2'), WalletScreen);

      // Account pages.
      await scrollTo(tester, find.text('Change password'), WalletScreen);
      await tester.tap(find.text('Change password'));
      await settle(tester);
      await tester.ensureVisible(find.byType(FilledButton));
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      await scrollTo(tester, find.text('Delete account'), WalletScreen);
      await tester.tap(find.text('Delete account'));
      await settle(tester);
      await tester.ensureVisible(find.text('Keep my account'));
      await settle(tester);
      await tester.tap(find.text('Keep my account'));
      await settle(tester);

      // Home with a saved station.
      await openTab(tester, 'Home');
      await scrollTo(tester, find.text('Mersing Harbour Centre'), HomeScreen);
    });
  }
}
