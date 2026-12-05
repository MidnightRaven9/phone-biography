import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:phone_biography/config/story_service_config.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/llm/openrouter_text_engine.dart';

import '../helpers/in_memory_secure_store.dart';

String _response(String content) => jsonEncode(<String, dynamic>{
  'choices': <dynamic>[
    <String, dynamic>{
      'message': <String, dynamic>{'content': content},
    },
  ],
});

void main() {
  test('engine posts the sanitized prompt with the bearer key', () async {
    final credentials = ApiCredentialStore(
      store: InMemorySecureStore()
        ..values[ApiCredentialStore.apiKeyKey] = 'sk-secret',
    );
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), StoryServiceConfig.endpoint);
      expect(request.headers['Authorization'], 'Bearer sk-secret');
      expect(request.headers['Content-Type'], 'application/json');

      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'openrouter/free');
      expect(body['max_tokens'], StoryServiceConfig.maxOutputTokens);
      expect(body['reasoning'], <String, dynamic>{'effort': 'none'});
      final messages = body['messages'] as List<dynamic>;
      expect(messages, hasLength(1));
      expect(messages.first['role'], 'user');
      expect(messages.first['content'], 'only sanitized counts');
      expect(request.body, isNot(contains('sk-secret')));
      expect(request.body, isNot(contains('87')));

      return http.Response(_response('A title\n\nA valid body.'), 200);
    });

    final engine = OpenRouterTextEngine(
      client: client,
      credentials: credentials,
    );
    expect(
      await engine.generate(
        'only sanitized counts',
        timeout: const Duration(seconds: 90),
      ),
      'A title\n\nA valid body.',
    );
  });

  test('engine throws when there is no key', () async {
    final engine = OpenRouterTextEngine(
      client: MockClient((_) async => http.Response(_response('unused'), 200)),
      credentials: ApiCredentialStore(store: InMemorySecureStore()),
    );
    await expectLater(
      engine.generate('prompt', timeout: const Duration(seconds: 90)),
      throwsA(isA<MissingApiKeyException>()),
    );
  });

  test('engine throws on a non-2xx response', () async {
    final client = MockClient((_) async => http.Response('rate limited', 429));
    final engine = OpenRouterTextEngine(
      client: client,
      credentials: ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
      ),
    );
    await expectLater(
      engine.generate('prompt', timeout: const Duration(seconds: 90)),
      throwsA(
        isA<OpenRouterRequestException>().having(
          (error) => error.statusCode,
          'statusCode',
          429,
        ),
      ),
    );
  });

  test('engine throws on malformed or empty content', () async {
    final credentials = ApiCredentialStore(
      store: InMemorySecureStore()
        ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
    );

    final malformed = OpenRouterTextEngine(
      client: MockClient((_) async => http.Response('not json', 200)),
      credentials: credentials,
    );
    await expectLater(
      malformed.generate('prompt', timeout: const Duration(seconds: 90)),
      throwsA(isA<FormatException>()),
    );

    final empty = OpenRouterTextEngine(
      client: MockClient((_) async => http.Response(_response(''), 200)),
      credentials: credentials,
    );
    await expectLater(
      empty.generate('prompt', timeout: const Duration(seconds: 90)),
      throwsA(isA<FormatException>()),
    );
  });

  test('engine errors never carry the API key', () async {
    final engine = OpenRouterTextEngine(
      client: MockClient((_) async => http.Response('rate limited', 429)),
      credentials: ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-secret',
      ),
    );

    try {
      await engine.generate('prompt', timeout: const Duration(seconds: 90));
      fail('expected OpenRouterRequestException');
    } on OpenRouterRequestException catch (error) {
      expect(error.toString(), isNot(contains('sk-secret')));
    }
  });

  test(
    'engine rejects empty choices, a null message and non-text content',
    () async {
      final credentials = ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
      );

      Future<void> expectFormatException(String body) async {
        final engine = OpenRouterTextEngine(
          client: MockClient((_) async => http.Response(body, 200)),
          credentials: credentials,
        );
        await expectLater(
          engine.generate('prompt', timeout: const Duration(seconds: 90)),
          throwsA(isA<FormatException>()),
        );
      }

      await expectFormatException(jsonEncode(<String, dynamic>{'choices': []}));
      await expectFormatException(
        jsonEncode(<String, dynamic>{
          'choices': <dynamic>[
            <String, dynamic>{'message': null},
          ],
        }),
      );
      await expectFormatException(
        jsonEncode(<String, dynamic>{
          'choices': <dynamic>[
            <String, dynamic>{
              'message': <String, dynamic>{'content': 42},
            },
          ],
        }),
      );
    },
  );

  test('engine decodes UTF-8 story text from raw bytes', () async {
    const content = '“quoted” — dash';
    final engine = OpenRouterTextEngine(
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(_response(content)),
          200,
          headers: const {'content-type': 'application/json'},
        ),
      ),
      credentials: ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
      ),
    );

    expect(
      await engine.generate('prompt', timeout: const Duration(seconds: 90)),
      content,
    );
  });

  test('engine decodes UTF-8 regardless of the declared charset', () async {
    const content = '“quoted” — dash';
    final engine = OpenRouterTextEngine(
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(_response(content)),
          200,
          // JSON is UTF-8 by definition (RFC 8259); a stale charset parameter
          // must not corrupt the story text.
          headers: const {'content-type': 'application/json; charset=latin1'},
        ),
      ),
      credentials: ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
      ),
    );

    expect(
      await engine.generate('prompt', timeout: const Duration(seconds: 90)),
      content,
    );
  });

  test('engine enforces the supplied timeout', () async {
    final completer = Completer<http.Response>();
    final engine = OpenRouterTextEngine(
      client: MockClient((_) => completer.future),
      credentials: ApiCredentialStore(
        store: InMemorySecureStore()
          ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
      ),
    );

    await expectLater(
      engine.generate('prompt', timeout: const Duration(milliseconds: 10)),
      throwsA(isA<TimeoutException>()),
    );
    if (!completer.isCompleted) completer.complete(http.Response('{}', 200));
  });
}
