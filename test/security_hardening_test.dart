import 'package:flutter_test/flutter_test.dart';
import 'package:tugtog/core/logging/app_logger.dart';
import 'package:tugtog/core/storage/secure_auth_storage.dart';

final class _InMemoryKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> _data = {};
  bool throwOnRead = false;

  @override
  Future<String?> read(String key) async {
    if (throwOnRead) {
      throw StateError('Simulated keystore corruption');
    }
    return _data[key];
  }

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}

void main() {
  group('AppLogger.redactSensitive', () {
    test('redacts bearer tokens, JWTs, API keys, and emails', () {
      const sample =
          'Header Authorization: Bearer abcdef.123456-xyz '
          'jwt=eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.signature_part '
          'key=xnd_production_secret123456 '
          'user=buyer@example.com';

      final redacted = AppLogger.redactSensitive(sample);
      expect(redacted, contains('Bearer [REDACTED]'));
      expect(redacted, contains('[REDACTED_JWT]'));
      expect(redacted, contains('[REDACTED_KEY]'));
      expect(redacted, contains('[REDACTED_EMAIL]'));
      expect(redacted, isNot(contains('abcdef.123456-xyz')));
      expect(redacted, isNot(contains('xnd_production_secret123456')));
      expect(redacted, isNot(contains('buyer@example.com')));
    });
  });

  group('SecureLocalStorage', () {
    test('persists, reads, checks, and removes session values', () async {
      final store = _InMemoryKeyValueStore();
      final storage = SecureLocalStorage(
        persistSessionKey: 'tugtog_dev_supabase_session',
        store: store,
      );

      await storage.initialize();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);

      await storage.persistSession('{"access_token":"tok"}');
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"access_token":"tok"}');

      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);
    });

    test('clears corrupted entry and returns null on read failure', () async {
      final store = _InMemoryKeyValueStore();
      final storage = SecureLocalStorage(
        persistSessionKey: 'tugtog_prod_supabase_session',
        store: store,
      );
      await storage.persistSession('corrupt-value');

      store.throwOnRead = true;
      expect(await storage.accessToken(), isNull);

      store.throwOnRead = false;
      expect(await storage.accessToken(), isNull);
    });
  });

  group('SecureGotrueAsyncStorage', () {
    test('scopes PKCE keys with configured prefix', () async {
      final store = _InMemoryKeyValueStore();
      final storage = SecureGotrueAsyncStorage(
        keyPrefix: 'tugtog_staging_pkce_',
        store: store,
      );

      await storage.setItem(key: 'verifier', value: 'secret-verifier');
      expect(await storage.getItem(key: 'verifier'), 'secret-verifier');
      expect(
        await store.read('tugtog_staging_pkce_verifier'),
        'secret-verifier',
      );

      await storage.removeItem(key: 'verifier');
      expect(await storage.getItem(key: 'verifier'), isNull);
    });
  });
}
