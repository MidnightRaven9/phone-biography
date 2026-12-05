import 'package:phone_biography/data/api_credential_store.dart';

class InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

/// Secure store whose reads/writes/deletes can be made to throw, for exercising
/// the UI's failure paths without a platform channel.
class ThrowingSecureStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  bool failWrites = false;
  bool failDeletes = false;

  /// When set, reads from this one-based call number onward throw.
  int? failReadFromCall;

  int readCalls = 0;

  @override
  Future<String?> read({required String key}) async {
    readCalls++;
    final from = failReadFromCall;
    if (from != null && readCalls >= from) {
      throw StateError('secure storage read failed');
    }
    return values[key];
  }

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) throw StateError('secure storage write failed');
    values[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    if (failDeletes) throw StateError('secure storage delete failed');
    values.remove(key);
  }
}
