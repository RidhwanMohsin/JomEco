import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/models/wallet_transaction.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
import 'package:jomcharge/services/wallet_service.dart';
import 'package:jomcharge/state/wallet_controller.dart';

import 'helpers/test_app.dart';

void main() {
  test('WalletTransaction parses the API shape', () {
    final entry = WalletTransaction.fromJson({
      'id': 4,
      'kind': 'charge',
      'amount_sen': -500,
      'balance_after_sen': 1500,
      'created_at': '2026-12-15T06:05:00Z',
    });
    expect(entry.title, 'Charging unlock fee');
    expect(entry.isTopUp, isFalse);
    expect(entry.createdAt, DateTime.utc(2026, 12, 15, 6, 5));
    expect(
      () => WalletTransaction.fromJson({'id': '4', 'kind': 'charge'}),
      throwsFormatException,
    );
  });

  test('formatWhen uses 12-hour time', () {
    expect(formatWhen(DateTime(2026, 12, 15, 14, 5)), '15 Dec, 2:05 pm');
    expect(formatWhen(DateTime(2026, 1, 2, 0, 30)), '2 Jan, 12:30 am');
  });

  test('in-memory wallet keeps history newest first', () async {
    final controller = WalletController(
      InMemoryWalletService(initialBalanceSen: 0),
    );
    await controller.load();
    await controller.loadHistory();
    expect(controller.history, isEmpty);
    await controller.topUp(2000);
    await controller.pay(500);
    await pumpEventQueue();
    expect(controller.history!.map((e) => e.amountSen), [-500, 2000]);
    expect(controller.history!.first.balanceAfterSen, 1500);
  });

  testWidgets('a new wallet says there is no activity yet', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Wallet');
    expect(find.text('Recent activity'), findsOneWidget);
    expect(find.textContaining('No activity yet'), findsOneWidget);
  });

  testWidgets('top-ups and charges appear in Recent activity', (tester) async {
    final accounts = FakeAccountServer();
    final wallet = await pumpApp(tester, accounts: accounts, balanceSen: 0);
    await openTab(tester, 'Wallet');

    await wallet.topUp(2000);
    await wallet.pay(500);
    await settle(tester);

    expect(find.text('Charging unlock fee'), findsOneWidget);
    expect(find.text('−RM5.00'), findsOneWidget);
    expect(find.text('Balance RM15.00'), findsOneWidget);
    expect(find.text('Top-up'), findsOneWidget);
    expect(find.text('+RM20.00'), findsOneWidget);
    // Charge is newest, so it is listed first.
    expect(
      tester.getTopLeft(find.text('Charging unlock fee')).dy,
      lessThan(tester.getTopLeft(find.text('Top-up')).dy),
    );
  });

  testWidgets('a failed history load offers Retry', (tester) async {
    final accounts = FakeAccountServer();
    final wallet = await pumpApp(tester, accounts: accounts);
    accounts.offline = true;
    await wallet.loadHistory();
    await openTab(tester, 'Wallet');
    expect(find.text("Couldn't load your activity."), findsOneWidget);

    accounts.offline = false;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.textContaining('No activity yet'), findsOneWidget);
  });
}
