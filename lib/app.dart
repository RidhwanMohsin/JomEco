import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'screens/auth/sign_in_screen.dart';
import 'screens/home_shell.dart';
import 'screens/map_screen.dart';
import 'services/account_api.dart';
import 'services/app_services.dart';
import 'services/favourites_service.dart';
import 'state/auth_controller.dart';
import 'state/favourites_controller.dart';
import 'state/location_controller.dart';
import 'state/wallet_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/brand_mark.dart';

class JomEcoApp extends StatelessWidget {
  const JomEcoApp({super.key, required this.services, required this.auth});

  final AppServices services;
  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<LocationController>(
          create: (_) => LocationController(services.location),
        ),
      ],
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AppColors.ink,
        ),
        child: MaterialApp(
          title: 'JomEco',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          // Above the navigator, so dialogs and sheets can reach the wallet
          // and favourites.
          builder: (context, navigator) => _AccountScope(child: navigator!),
          home: const AuthGate(),
        ),
      ),
    );
  }
}

/// Shows sign-in until there is a session, then the app.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return switch (auth.status) {
      AuthStatus.checking => const _LaunchView(),
      AuthStatus.unreachable => const _UnreachableView(),
      AuthStatus.signedOut => const SignInScreen(),
      AuthStatus.guest => const _GuestMap(),
      // A new account starts on a fresh Home, with nothing kept from the last.
      AuthStatus.signedIn => HomeShell(key: ValueKey(auth.user!.id)),
    };
  }
}

class _GuestMap extends StatefulWidget {
  const _GuestMap();

  @override
  State<_GuestMap> createState() => _GuestMapState();
}

class _GuestMapState extends State<_GuestMap> {
  late final FavouritesController _favourites = FavouritesController(
    InMemoryFavouritesService(),
  );

  @override
  void dispose() {
    _favourites.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _favourites,
    child: Scaffold(
      body: MapScreen(onSignIn: context.read<AuthController>().restore),
    ),
  );
}

/// Gives the signed-in account its own wallet and favourites. Another
/// account gets new ones, so nothing leaks between users on one phone.
class _AccountScope extends StatefulWidget {
  const _AccountScope({required this.child});

  final Widget child;

  @override
  State<_AccountScope> createState() => _AccountScopeState();
}

class _AccountScopeState extends State<_AccountScope> {
  WalletController? _wallet;
  FavouritesController? _favourites;
  int? _userId;

  @override
  void dispose() {
    _wallet?.dispose();
    _favourites?.dispose();
    super.dispose();
  }

  void _retire(ChangeNotifier? controller) {
    // Dispose after this frame, once nothing listens to it any more.
    if (controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final userId = auth.status == AuthStatus.signedIn ? auth.user?.id : null;

    if (userId != _userId) {
      _retire(_wallet);
      _retire(_favourites);
      _userId = userId;
      final services = context.read<AppServices>();
      _wallet = userId == null
          ? null
          : (WalletController(services.walletFor(auth))..load());
      _favourites = userId == null
          ? null
          : (FavouritesController(services.favouritesFor(auth))..load());
    }

    final wallet = _wallet;
    final favourites = _favourites;
    if (wallet == null || favourites == null) return widget.child;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<WalletController>.value(value: wallet),
        ChangeNotifierProvider<FavouritesController>.value(value: favourites),
      ],
      child: widget.child,
    );
  }
}

class _LaunchView extends StatelessWidget {
  const _LaunchView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandMark(size: 72),
            SizedBox(height: AppSpace.xl),
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnreachableView extends StatelessWidget {
  const _UnreachableView();

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthController>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 48,
                    color: AppColors.danger,
                  ),
                  const SizedBox(height: AppSpace.l),
                  const Text(
                    networkErrorMessage,
                    style: AppText.heading,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpace.xxl),
                  FilledButton.icon(
                    onPressed: auth.restore,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                  const SizedBox(height: AppSpace.s),
                  TextButton(
                    onPressed: auth.useAnotherAccount,
                    child: const Text('Sign in with another account'),
                  ),
                  const SizedBox(height: AppSpace.s),
                  OutlinedButton.icon(
                    onPressed: auth.continueAsGuest,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Browse map as guest'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
