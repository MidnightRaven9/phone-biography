import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/api_credential_store.dart';

import '../helpers/in_memory_secure_store.dart';

void main() {
  test('credential store saves, loads and clears the key', () async {
    final store = InMemorySecureStore();
    final credentials = ApiCredentialStore(store: store);

    expect(await credentials.loadKey(), isNull);

    await credentials.saveKey('sk-test-key');
    expect(await credentials.loadKey(), 'sk-test-key');
    expect(store.values.keys, <String>[ApiCredentialStore.apiKeyKey]);

    await credentials.clearKey();
    expect(await credentials.loadKey(), isNull);
    expect(store.values, isEmpty);
  });

  test('credential store trims the key and rejects an empty key', () async {
    final store = InMemorySecureStore();
    final credentials = ApiCredentialStore(store: store);

    await credentials.saveKey('  sk-trimmed  ');
    expect(store.values[ApiCredentialStore.apiKeyKey], 'sk-trimmed');

    await expectLater(
      credentials.saveKey('   '),
      throwsA(isA<ArgumentError>()),
    );
    expect(store.values[ApiCredentialStore.apiKeyKey], 'sk-trimmed');
  });
}
