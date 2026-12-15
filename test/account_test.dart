import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/account/change_password_screen.dart';
import 'package:jomcharge/screens/account/delete_account_screen.dart';
import 'package:jomcharge/screens/auth/auth_layout.dart';
import 'package:jomcharge/screens/auth/sign_in_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';

import 'helpers/test_app.dart';

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(TextFormField),
);

Future<void> _openAccountPage(WidgetTester tester, String button) async {
  await openTab(tester, 'Wallet');
  await scrollTo(tester, find.text(button), WalletScreen);
  await tester.tap(find.text(button));
  await settle(tester);
}

Future<void> _submit(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settle(tester);
}

void main() {
  group('Change password', () {
    testWidgets('a wrong current password is reported', (tester) async {
      final server = FakeAccountServer();
      await pumpApp(tester, accounts: server);
      await _openAccountPage(tester, 'Change password');

      await tester.enterText(_field('Current password'), 'not-my-password');
      await tester.enterText(_field('New password'), 'brand-new-pass');
      await _submit(tester, 'Change password');

      expect(find.text('Your current password is incorrect.'), findsOneWidget);
      expect(server.passwordOf(testEmail), testPassword);
    });

    testWidgets('the new password must differ and follow the rules', (
      tester,
    ) async {
      await pumpApp(tester);
      await _openAccountPage(tester, 'Change password');

      await tester.enterText(_field('Current password'), testPassword);
      await tester.enterText(_field('New password'), 'short');
      await _submit(tester, 'Change password');
      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );

      await tester.enterText(_field('New password'), testPassword);
      await _submit(tester, 'Change password');
      expect(
        find.text('Choose a password different from your current one.'),
        findsOneWidget,
      );
    });

    testWidgets('success keeps this phone signed in and ends other '
        'sessions', (tester) async {
      final server = FakeAccountServer()..tokens['other-phone'] = 1;
      await pumpApp(tester, accounts: server);
      await _openAccountPage(tester, 'Change password');

      await tester.enterText(_field('Current password'), testPassword);
      await tester.enterText(_field('New password'), 'brand-new-pass');
      await _submit(tester, 'Change password');

      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(find.text(passwordChangedMessage), findsOneWidget);
      expect(server.passwordOf(testEmail), 'brand-new-pass');
      expect(server.tokens.containsKey(testToken), isTrue);
      expect(server.tokens.containsKey('other-phone'), isFalse);
    });
  });

  group('Delete account', () {
    testWidgets('a wrong password deletes nothing', (tester) async {
      final server = FakeAccountServer();
      await pumpApp(tester, accounts: server);
      await _openAccountPage(tester, 'Delete account');

      expect(find.textContaining(testEmail), findsOneWidget);
      await tester.enterText(_field('Enter your password to confirm'), 'nope');
      await _submit(tester, deleteAccountLabel);

      expect(find.text('Your current password is incorrect.'), findsOneWidget);
      expect(server.hasUser(testEmail), isTrue);
    });

    testWidgets('Keep my account goes back', (tester) async {
      await pumpApp(tester);
      await _openAccountPage(tester, 'Delete account');
      await tester.ensureVisible(find.text('Keep my account'));
      await tester.tap(find.text('Keep my account'));
      await settle(tester);
      expect(find.byType(DeleteAccountScreen), findsNothing);
      expect(find.byType(WalletScreen), findsOneWidget);
    });

    testWidgets('the right password deletes the account and signs out', (
      tester,
    ) async {
      final server = FakeAccountServer()..favourites[1] = [2];
      await pumpApp(tester, accounts: server);
      await _openAccountPage(tester, 'Delete account');

      await tester.enterText(
        _field('Enter your password to confirm'),
        testPassword,
      );
      await _submit(tester, deleteAccountLabel);

      expect(find.byType(DeleteAccountScreen), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(server.hasUser(testEmail), isFalse);
      expect(server.favourites.containsKey(1), isFalse);
      expect(server.tokens, isEmpty);
    });
  });
}
