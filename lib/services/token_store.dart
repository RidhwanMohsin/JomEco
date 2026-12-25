import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the sign-in token between app launches.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> delete();
}

/// Encrypted storage (Android Keystore; WebCrypto in a browser).
///
/// A browser only offers WebCrypto on https pages and localhost, so a phone
/// opening the web app at http://192.168.x.x has none and every storage call
/// throws. Then the token is kept in memory for this visit instead: signing
/// in still works, and reloading the page asks to sign in again.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  static const String _key = 'jomcharge_session_token';

  final FlutterSecureStorage _storage;
  MemoryTokenStore? _fallback;

  /// True once secure storage failed and tokens live in memory only.
  bool get usingMemoryOnly => _fallback != null;

  @override
  Future<String?> read() =>
      _guard(() => _storage.read(key: _key), (memory) => memory.read());

  @override
  Future<void> write(String token) => _guard(
    () => _storage.write(key: _key, value: token),
    (memory) => memory.write(token),
  );

  @override
  Future<void> delete() =>
      _guard(() => _storage.delete(key: _key), (memory) => memory.delete());

  Future<T> _guard<T>(
    Future<T> Function() secure,
    Future<T> Function(MemoryTokenStore memory) memory,
  ) async {
    final fallback = _fallback;
    if (fallback != null) return memory(fallback);
    try {
      return await secure();
    } catch (_) {
      return memory(_fallback = MemoryTokenStore());
    }
  }
}

/// Keeps the token in memory only. For tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String token) async => this.token = token;

  @override
  Future<void> delete() async => token = null;
}
