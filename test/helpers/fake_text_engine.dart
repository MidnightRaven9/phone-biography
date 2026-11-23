import 'package:phone_biography/llm/story_generator.dart';

/// Deterministic [TextEngine] for orchestration tests.
///
/// Each call consumes one entry of [responses] and records the prompt and
/// timeout it was given. Set [error] to make every call fail, which is how the
/// generator's "any engine exception means no story" rule is exercised.
class FakeTextEngine implements TextEngine {
  FakeTextEngine({List<String> responses = const []})
    : responses = List<String>.of(responses);

  /// Replies returned in call order. Settable so a test can queue a retry.
  List<String> responses;

  /// Number of times [generate] was called.
  int calls = 0;

  /// Last prompt handed to the engine by the generator.
  String? lastPrompt;

  /// Every prompt handed to the engine, in call order.
  final List<String> prompts = <String>[];

  /// Last timeout handed to the engine by the generator.
  Duration? lastTimeout;

  /// When set, [generate] throws this instead of returning a response.
  Object? error;

  @override
  Future<String> generate(String prompt, {required Duration timeout}) async {
    calls++;
    lastPrompt = prompt;
    prompts.add(prompt);
    lastTimeout = timeout;

    if (error != null) throw error!;
    if (calls > responses.length) {
      throw StateError('FakeTextEngine has no response for call $calls');
    }
    return responses[calls - 1];
  }
}
