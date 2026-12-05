import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/story_service_config.dart';
import '../data/api_credential_store.dart';
import 'story_generator.dart';

/// Thrown when no OpenRouter API key is stored.
///
/// The message never carries key material.
class MissingApiKeyException implements Exception {
  const MissingApiKeyException();

  @override
  String toString() =>
      'MissingApiKeyException: no OpenRouter API key is stored';
}

/// Thrown when OpenRouter answers with a non-2xx status.
class OpenRouterRequestException implements Exception {
  const OpenRouterRequestException(this.statusCode);

  /// HTTP status returned by OpenRouter.
  final int statusCode;

  @override
  String toString() =>
      'OpenRouterRequestException: OpenRouter responded with $statusCode';
}

/// Online-only [TextEngine] backed by OpenRouter's chat completions endpoint.
///
/// Every call loads the key from [ApiCredentialStore], posts only the prompt it
/// is given, and returns the first choice's content unchanged. Any failure —
/// missing key, non-2xx status, malformed payload, timeout — throws so the
/// caller can treat it as "no story tonight".
class OpenRouterTextEngine implements TextEngine {
  OpenRouterTextEngine({required this.client, required this.credentials});

  final http.Client client;
  final ApiCredentialStore credentials;

  @override
  Future<String> generate(String prompt, {required Duration timeout}) async {
    final key = await credentials.loadKey();
    if (key == null) throw const MissingApiKeyException();

    final response = await client
        .post(
          Uri.parse(StoryServiceConfig.endpoint),
          headers: <String, String>{
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'model': StoryServiceConfig.model,
            'max_tokens': StoryServiceConfig.maxOutputTokens,
            // This is a short creative writing task, not a reasoning task.
            // Reasoning tokens count against max_tokens, and the free router can
            // pick a reasoning model that spends the whole budget thinking and
            // returns empty content. Disable reasoning where the selected model
            // supports it; the router can avoid models that cannot comply.
            'reasoning': <String, dynamic>{'effort': 'none'},
            'messages': <dynamic>[
              <String, dynamic>{'role': 'user', 'content': prompt},
            ],
          }),
        )
        // The timeout covers only the POST, not the secure-storage key read
        // above: the network round trip is the unbounded part.
        .timeout(timeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OpenRouterRequestException(response.statusCode);
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('OpenRouter response is not an object');
    }
    final choices = decoded['choices'];
    if (choices is! List<dynamic> || choices.isEmpty) {
      throw const FormatException('OpenRouter response has no choices');
    }
    final first = choices.first;
    if (first is! Map<String, dynamic>) {
      throw const FormatException(
        'OpenRouter response choice is not an object',
      );
    }
    final message = first['message'];
    if (message is! Map<String, dynamic>) {
      throw const FormatException('OpenRouter response choice has no message');
    }
    final content = message['content'];
    if (content is! String || content.isEmpty) {
      throw const FormatException('OpenRouter response has no content');
    }
    return content;
  }
}
