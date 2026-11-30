import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over platform secure storage so the credential store can be
/// tested without a platform channel.
///
/// Implementations must store values only in platform secure storage —
/// never in SharedPreferences, logs, or any other plain-text sink.
abstract class SecureKeyValueStore {
  Future<String?> read({required String key});

  Future<void> write({required String key, required String value});

  Future<void> delete({required String key});
}

/// Adapter that routes [SecureKeyValueStore] calls to [FlutterSecureStorage].
///
/// The default options use flutter_secure_storage v11's Keystore-backed
/// AES-GCM storage (the supported replacement for the removed
/// `encryptedSharedPreferences` option).
class _FlutterSecureKeyValueStore implements SecureKeyValueStore {
  _FlutterSecureKeyValueStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// Stores the OpenRouter API key in platform secure storage.
///
/// The key is never logged and never written to SharedPreferences. A blank
/// key is rejected with an [ArgumentError]; loading a missing or blank value
/// returns `null` so callers can treat "no key" as "no story".
class ApiCredentialStore {
  ApiCredentialStore({SecureKeyValueStore? store})
    : _store =
          store ??
          _FlutterSecureKeyValueStore(
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            ),
          );

  /// Stable storage key for the OpenRouter API key.
  static const String apiKeyKey = 'openrouter_api_key';

  final SecureKeyValueStore _store;

  /// Returns the stored key trimmed, or `null` when absent or blank.
  Future<String?> loadKey() async {
    final value = await _store.read(key: apiKeyKey);
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Persists [key] trimmed; throws [ArgumentError] when [key] is blank.
  Future<void> saveKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      // Plain ArgumentError (no value embedded) so the error message can
      // never carry key material.
      throw ArgumentError('API key must not be blank');
    }
    await _store.write(key: apiKeyKey, value: trimmed);
  }

  /// Removes the stored key.
  Future<void> clearKey() => _store.delete(key: apiKeyKey);
}
