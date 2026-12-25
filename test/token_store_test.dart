import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/services/token_store.dart';

/// Secure storage that fails every call, like a browser without WebCrypto
/// (an http page that is not localhost, e.g. a phone on the home Wi-Fi).
class _UnavailableStorage implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(UnsupportedError('crypto.subtle is undefined'));
}

void main() {
  test('falls back to memory when secure storage is unavailable', () async {
    final store = SecureTokenStore(_UnavailableStorage());

    expect(await store.read(), isNull);
    expect(store.usingMemoryOnly, isTrue);

    await store.write('token-abc');
    expect(await store.read(), 'token-abc');

    await store.delete();
    expect(await store.read(), isNull);
  });

  test('a failing write still keeps the token for this visit', () async {
    final store = SecureTokenStore(_UnavailableStorage());

    await store.write('token-xyz');

    expect(store.usingMemoryOnly, isTrue);
    expect(await store.read(), 'token-xyz');
  });
}
