import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/auth/auth_layout.dart';
import 'package:jomcharge/screens/map_screen.dart';
import 'package:jomcharge/screens/wallet_screen.dart';
import 'package:jomcharge/services/account_api.dart';
import 'package:jomcharge/state/auth_controller.dart';

import 'helpers/test_app.dart';

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(TextFormField),
);

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(_field('Email'), email);
  await tester.enterText(_field('Password'), password);
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await settle(tester);
}

void main() {
  group('AuthRules', () {
    test('match the server rules', () {
      expect(AuthRules.name('  '), 'Enter your name.');
      expect(AuthRules.name('Aina'), isNull);
      expect(AuthRules.email('aina@'), 'Enter a valid email address.');
      expect(AuthRules.email(' aina@example.com '), isNull);
      expect(
        AuthRules.newPassword('1234567'),
        'Password must be at least 8 characters.',
      );
      expect(AuthRules.newPassword('12345678'), isNull);
      expect(
        AuthRules.newPassword('a' * 73),
        'Password must be 72 characters or fewer.',
      );
      expect(AuthRules.newPassword(' ' * 8), 'Password cannot be only spaces.');
    });
  });

  testWidgets('with no saved session, the sign-in screen shows', (
    tester,
  ) async {
    await pumpAppWithToken(tester, token: null);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('signing in opens the app with the user name and wallet', (
    tester,
  ) async {
    final auth = await pumpAppWithToken(tester, token: null);
    await _signIn(tester, 'AINA@example.com ', testPassword);

    expect(auth.status, AuthStatus.signedIn);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);
    expect(textOf(tester, const Key('home-balance')), 'RM25.50');
  });

  testWidgets('a wrong password shows the server message and stays put', (
    tester,
  ) async {
    await pumpAppWithToken(tester, token: null);
    await _signIn(tester, testEmail, 'wrong-password');

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('empty fields are caught before sending', (tester) async {
    final accounts = FakeAccountServer();
    await pumpAppWithToken(tester, token: null, accounts: accounts);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await settle(tester);

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(accounts.calls, isNot(contains('auth_login.php')));
  });

  testWidgets('no connection shows a friendly message', (tester) async {
    final accounts = FakeAccountServer();
    await pumpAppWithToken(tester, token: null, accounts: accounts);
    accounts.offline = true;
    await _signIn(tester, testEmail, testPassword);
    expect(find.text(networkErrorMessage), findsOneWidget);
  });

  testWidgets('signed out users can open map browsing as a guest', (
    tester,
  ) async {
    await pumpAppWithToken(tester, token: null);
    await tester.tap(find.text('Browse map as guest'));
    await settle(tester);

    expect(find.byType(MapScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });

  testWidgets('creating an account signs in with an empty wallet', (
    tester,
  ) async {
    final accounts = FakeAccountServer();
    await pumpAppWithToken(tester, token: null, accounts: accounts);

    await tester.tap(find.text('Create an account'));
    await settle(tester);
    expect(find.text('Create account'), findsWidgets);

    await tester.enterText(_field('Name'), '  Daniel Tan ');
    await tester.enterText(_field('Email'), 'daniel@example.com');
    await tester.enterText(_field('Password'), 'short');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);
    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );

    await tester.enterText(_field('Password'), 'long-enough-1');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Daniel'), findsOneWidget);
    expect(textOf(tester, const Key('home-balance')), 'RM0.00');
    expect(accounts.balanceOf('daniel@example.com'), 0);
  });

  testWidgets('an email already in use shows the server message', (
    tester,
  ) async {
    await pumpAppWithToken(tester, token: null);
    await tester.tap(find.text('Create an account'));
    await settle(tester);
    await tester.enterText(_field('Name'), 'Aina');
    await tester.enterText(_field('Email'), testEmail);
    await tester.enterText(_field('Password'), 'another-pass');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);

    expect(
      find.text('An account with this email already exists. Sign in instead.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved session is restored on launch', (tester) async {
    await pumpAppWithToken(tester, token: testToken);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);
  });

  testWidgets('an expired saved session goes to sign-in', (tester) async {
    final auth = await pumpAppWithToken(
      tester,
      token: 'expired-token-000000000000000000000',
    );
    expect(auth.status, AuthStatus.signedOut);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('offline at launch offers Retry, which recovers', (tester) async {
    final accounts = FakeAccountServer()..offline = true;
    final auth = await pumpAppWithToken(
      tester,
      token: testToken,
      accounts: accounts,
    );
    expect(auth.status, AuthStatus.unreachable);
    expect(find.text(networkErrorMessage), findsOneWidget);

    accounts.offline = false;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(auth.status, AuthStatus.signedIn);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets(
    'offline users can browse as guest without losing saved session',
    (tester) async {
      final accounts = FakeAccountServer()..offline = true;
      final stations = FakeBackend([okStations()])..offline = true;
      final auth = await pumpAppWithToken(
        tester,
        token: testToken,
        accounts: accounts,
        backend: stations,
      );
      await tester.tap(find.text('Browse map as guest'));
      await settle(tester);

      expect(auth.status, AuthStatus.guest);
      expect(find.byType(MapScreen), findsOneWidget);
      expect(find.text(loadErrorMessage), findsOneWidget);

      accounts.offline = false;
      await auth.restore();
      await settle(tester);

      expect(auth.status, AuthStatus.signedIn);
      expect(find.byType(NavigationBar), findsOneWidget);
    },
  );

  testWidgets('signing out ends the server session and shows sign-in', (
    tester,
  ) async {
    final accounts = FakeAccountServer();
    await pumpApp(tester, accounts: accounts);
    await openTab(tester, 'Wallet');
    await scrollTo(tester, find.text('Sign out'), WalletScreen);
    expect(find.text(testEmail), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Sign out'));
    await settle(tester);
    expect(find.text('Sign out of JomEco?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await settle(tester);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(accounts.tokens.containsKey(testToken), isFalse);
  });

  testWidgets('a session rejected mid-use signs the user out', (tester) async {
    final accounts = FakeAccountServer();
    final wallet = await pumpApp(tester, accounts: accounts);
    accounts.tokens.clear(); // The server ends every session.

    await expectLater(wallet.topUp(1000), throwsA(isA<AccountApiException>()));
    await settle(tester);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('each account sees only its own wallet', (tester) async {
    final accounts = FakeAccountServer();
    await pumpApp(tester, accounts: accounts, balanceSen: 9900);
    expect(textOf(tester, const Key('home-balance')), 'RM99.00');

    await openTab(tester, 'Wallet');
    await scrollTo(tester, find.text('Sign out'), WalletScreen);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Sign out'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await settle(tester);

    await tester.tap(find.text('Create an account'));
    await settle(tester);
    await tester.enterText(_field('Name'), 'Mei Ling');
    await tester.enterText(_field('Email'), 'mei@example.com');
    await tester.enterText(_field('Password'), 'long-enough-2');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);

    expect(find.text('Mei'), findsOneWidget);
    expect(textOf(tester, const Key('home-balance')), 'RM0.00');
  });
}
