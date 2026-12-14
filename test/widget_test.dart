import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/home_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
import 'package:jomcharge/widgets/dialogs/start_charging_dialog.dart';

import 'helpers/test_app.dart';

const _homeBalance = Key('home-balance');
const _walletBalance = Key('wallet-balance');

void main() {
  group('navigation', () {
    testWidgets('starts on Home and switches between all three tabs', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Good afternoon'), findsOneWidget);
      expect(find.text('Aina'), findsOneWidget);
      expect(find.text('Eco actions'), findsOneWidget);

      await openTab(tester, 'Map');
      expect(find.text('Search stations by name'), findsOneWidget);
      expect(find.text('EV Chargers'), findsOneWidget);

      await openTab(tester, 'Wallet');
      expect(find.text('JomCharge Wallet'), findsOneWidget);
      expect(find.text('Live Grid Insights'), findsOneWidget);
      await scrollTo(tester, find.text('Type 2'), WalletScreen);
      expect(find.text('CCS2'), findsOneWidget);
      expect(find.text('Busy'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);

      await openTab(tester, 'Home');
      expect(find.text('Eco actions'), findsOneWidget);
    });

    testWidgets('tapping the balance on Home opens Wallet', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(_homeBalance));
      await settle(tester);
      expect(find.text('JomCharge Wallet'), findsOneWidget);
    });

    testWidgets('sample values are labelled as sample data', (tester) async {
      await pumpApp(tester);
      expect(find.text('Sample balance'), findsOneWidget);
      expect(find.text('Sample data'), findsNWidgets(2));
    });

    test('greeting follows the time of day', () {
      expect(greetingFor(DateTime(2026, 1, 1, 7)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 13)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 21)), 'Good evening');
      expect(greetingFor(DateTime(2026, 1, 1, 2)), 'Good evening');
    });
  });

  group('top-up', () {
    testWidgets('adds the chosen amount and both screens show it', (
      tester,
    ) async {
      final wallet = await pumpApp(tester);
      await openTab(tester, 'Wallet');
      expect(textOf(tester, _walletBalance), 'RM25.50');

      await tester.tap(find.text('Top up'));
      await settle(tester);
      await tester.tap(find.text('RM50'));
      await tester.pump();
      await tester.tap(find.text('Add RM50.00'));
      await settle(tester);

      expect(wallet.balanceSen, 7550);
      expect(textOf(tester, _walletBalance), 'RM75.50');
      expect(find.text('Added RM50.00 to your wallet.'), findsOneWidget);

      await openTab(tester, 'Home');
      expect(textOf(tester, _homeBalance), 'RM75.50');
    });
  });

  group('charging', () {
    testWidgets('paying deducts RM5.00 and shows Charging Started', (
      tester,
    ) async {
      final wallet = await pumpApp(tester);

      await tester.tap(find.text('Charge'));
      await settle(tester);
      expect(find.text('Unlock connector?'), findsOneWidget);
      expect(find.text('RM1.30'), findsOneWidget); // price per kWh

      await tester.tap(find.text('Pay RM5.00'));
      await settle(tester);

      expect(wallet.balanceSen, 2050);
      expect(find.text(chargingStartedMessage), findsOneWidget);
      expect(textOf(tester, _homeBalance), 'RM20.50');

      await openTab(tester, 'Wallet');
      expect(textOf(tester, _walletBalance), 'RM20.50');
    });

    testWidgets('Cancel closes the dialog without paying', (tester) async {
      final wallet = await pumpApp(tester);
      await tester.tap(find.text('Charge'));
      await settle(tester);
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect(find.text('Unlock connector?'), findsNothing);
      expect(wallet.balanceSen, 2550);
      expect(find.text(chargingStartedMessage), findsNothing);
    });

    testWidgets('an available connector in Wallet opens the same dialog', (
      tester,
    ) async {
      await pumpApp(tester);
      await openTab(tester, 'Wallet');
      await scrollTo(tester, find.text('Type 2'), WalletScreen);
      await tester.tap(find.text('Type 2'));
      await settle(tester);
      expect(find.text('Unlock connector?'), findsOneWidget);
    });

    testWidgets('a busy connector does not open the dialog', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Wallet');
      await scrollTo(tester, find.text('Type 2'), WalletScreen);
      await tester.tap(find.text('CCS2'));
      await settle(tester);
      expect(find.text('Unlock connector?'), findsNothing);
    });
  });

  group('insufficient balance', () {
    testWidgets('blocks payment and leaves the balance unchanged', (
      tester,
    ) async {
      final wallet = await pumpApp(tester, balanceSen: 300);

      await tester.tap(find.text('Charge'));
      await settle(tester);

      expect(find.textContaining('Balance too low'), findsOneWidget);
      final pay = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Pay RM5.00'),
      );
      expect(pay.onPressed, isNull);

      await tester.tap(find.text('Pay RM5.00'), warnIfMissed: false);
      await settle(tester);

      expect(wallet.balanceSen, 300);
      expect(find.text(chargingStartedMessage), findsNothing);
    });

    testWidgets('topping up unblocks payment', (tester) async {
      final wallet = await pumpApp(tester, balanceSen: 300);
      await wallet.topUp(1000);
      await settle(tester);

      await tester.tap(find.text('Charge'));
      await settle(tester);
      expect(find.textContaining('Balance too low'), findsNothing);

      await tester.tap(find.text('Pay RM5.00'));
      await settle(tester);
      expect(wallet.balanceSen, 800);
    });
  });

  group('grid insights', () {
    testWidgets('Grid Info shows the renewable share and closes', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.text('Grid Info'));
      await settle(tester);

      expect(find.text('Power grid insights'), findsOneWidget);
      expect(find.text('Optimal time to charge!'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await settle(tester);
      expect(find.text('Power grid insights'), findsNothing);
    });
  });
}
