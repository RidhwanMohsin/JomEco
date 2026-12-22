import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/account_api.dart';
import '../services/token_store.dart';

enum AuthStatus {
  /// Checking a saved token on launch.
  checking,

  /// A saved token exists but the server could not be reached to check it.
  unreachable,

  /// Browsing the map without an account session.
  guest,
  signedOut,
  signedIn,
}

/// Who is signed in. Screens watch this; the token never leaves it except
/// through [token] for authenticated requests.
class AuthController extends ChangeNotifier {
  AuthController({required this._api, required this._tokens});

  final AccountApi _api;
  final TokenStore _tokens;

  AuthStatus _status = AuthStatus.checking;
  AppUser? _user;
  String? _token;

  AuthStatus get status => _status;
  AppUser? get user => _user;

  /// The current session token, or null when signed out.
  String? get token => _token;

  /// Checks the saved token, if any. Call once on launch, and to retry.
  Future<void> restore() async {
    _set(AuthStatus.checking);
    final saved = await _tokens.read();
    if (saved == null || saved.isEmpty) {
      _set(AuthStatus.signedOut);
      return;
    }
    try {
      final user = await _api.me(saved);
      _token = saved;
      _user = user;
      _set(AuthStatus.signedIn);
    } on AccountApiException catch (error) {
      if (error.isUnauthorized) {
        await _forget();
      } else {
        _set(AuthStatus.unreachable);
      }
    }
  }

  /// Throws [AccountApiException] with a message to show on failure.
  Future<void> signIn({required String email, required String password}) =>
      _start(_api.signIn(email: email.trim(), password: password));

  /// Throws [AccountApiException] with a message to show on failure.
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _start(
    _api.register(name: name.trim(), email: email.trim(), password: password),
  );

  /// Signs out on this device. The server session is ended when reachable;
  /// the local token is removed either way.
  Future<void> signOut() async {
    final token = _token;
    if (token != null) {
      try {
        await _api.signOut(token);
      } on AccountApiException {
        // The token is forgotten locally below; it expires on the server.
      }
    }
    await _forget();
  }

  /// Sets a new password. Other devices are signed out; this one stays
  /// signed in. Throws [AccountApiException] with a message to show.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _api.changePassword(
    _requireToken(),
    currentPassword: currentPassword,
    newPassword: newPassword,
  );

  /// Deletes the account on the server, then signs out here. Throws
  /// [AccountApiException] with a message to show; nothing changes then.
  Future<void> deleteAccount({required String password}) async {
    await _api.deleteAccount(_requireToken(), password: password);
    await _forget();
  }

  String _requireToken() {
    final token = _token;
    if (token == null) {
      throw const AccountApiException('Sign in to continue.', statusCode: 401);
    }
    return token;
  }

  /// Called when the server rejects the token, for example after it expires.
  Future<void> sessionExpired() => _forget();

  /// Stops waiting for the server and shows the sign-in screen instead.
  Future<void> useAnotherAccount() => _forget();

  /// Opens the map without clearing a saved account token.
  void continueAsGuest() => _set(AuthStatus.guest);

  Future<void> _start(Future<Session> request) async {
    final session = await request;
    await _tokens.write(session.token);
    _token = session.token;
    _user = session.user;
    _set(AuthStatus.signedIn);
  }

  Future<void> _forget() async {
    await _tokens.delete();
    _token = null;
    _user = null;
    _set(AuthStatus.signedOut);
  }

  void _set(AuthStatus status) {
    _status = status;
    notifyListeners();
  }
}
