import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/home_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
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

      await pumpApp(tester, balanceSen: 300);

      // Home, then its two dialogs.
      await scrollTo(tester, find.text('Grid Info'), HomeScreen);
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
      // Pan the marker out from under the controls, as a user would.
      await tester.dragFrom(const Offset(160, 420), const Offset(0, 160));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('station-marker-2')));
      await settle(tester);
      expect(find.text('Plugs available'), findsOneWidget);
      await tester.ensureVisible(find.text(navigateLabel));
      await settle(tester);
      Navigator.of(tester.element(find.text('Plugs available'))).pop();
      await settle(tester);

      // Wallet and its top-up sheet.
      await openTab(tester, 'Wallet');
      await tester.tap(find.text('Top up'));
      await settle(tester);
      expect(find.text('Top up wallet'), findsOneWidget);
      await tester.ensureVisible(find.text('Add RM20.00'));
      await settle(tester);
      Navigator.of(tester.element(find.text('Top up wallet'))).pop();
      await settle(tester);
      await scrollTo(tester, find.text('Type 2'), WalletScreen);
    });
  }
}
