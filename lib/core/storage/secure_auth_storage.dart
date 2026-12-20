import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tugtog/core/logging/app_logger.dart';

/// Minimal async key-value interface backing secure auth storage so unit tests
/// can swap in an in-memory fake without platform channels.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

final class _FlutterSecureKeyValueStore implements SecureKeyValueStore {
  const _FlutterSecureKeyValueStore()
    : _storage = const FlutterSecureStorage(
        iOptions: IOSOptions(
          accessibility: KeychainAccessibility.first_unlock_this_device,
        ),
        aOptions: AndroidOptions(resetOnError: true),
      );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Hardware-backed [LocalStorage] implementation for Supabase Auth sessions
/// (iOS Keychain / Android Keystore) replacing unencrypted SharedPreferences.
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage({
    required this.persistSessionKey,
    SecureKeyValueStore? store,
  }) : _store = store ?? const _FlutterSecureKeyValueStore();

  final String persistSessionKey;
  final SecureKeyValueStore _store;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await accessToken()) != null;

  @override
  Future<String?> accessToken() async {
    try {
      return await _store.read(persistSessionKey);
    } catch (e, st) {
      AppLogger.warning(
        'Failed to read secure auth session; clearing corrupted entry: $e',
      );
      AppLogger.debug(st.toString());
      try {
        await _store.delete(persistSessionKey);
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _store.write(persistSessionKey, persistSessionString);
  }

  @override
  Future<void> removePersistedSession() async {
    await _store.delete(persistSessionKey);
  }
}

/// Hardware-backed [GotrueAsyncStorage] for PKCE code verifiers.
class SecureGotrueAsyncStorage extends GotrueAsyncStorage {
  SecureGotrueAsyncStorage({
    this.keyPrefix = 'tugtog_pkce_',
    SecureKeyValueStore? store,
  }) : _store = store ?? const _FlutterSecureKeyValueStore();

  final String keyPrefix;
  final SecureKeyValueStore _store;

  String _scopedKey(String key) => '$keyPrefix$key';

  @override
  Future<String?> getItem({required String key}) async {
    final scoped = _scopedKey(key);
    try {
      return await _store.read(scoped);
    } catch (e) {
      AppLogger.warning(
        'Failed to read secure PKCE entry; clearing corrupted key: $e',
      );
      try {
        await _store.delete(scoped);
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<void> removeItem({required String key}) async {
    await _store.delete(_scopedKey(key));
  }

  @override
  Future<void> setItem({required String key, required String value}) async {
    await _store.write(_scopedKey(key), value);
  }
}
