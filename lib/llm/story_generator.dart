import '../domain/day_facts.dart';
import '../domain/fact_sanitizer.dart';
import '../domain/story.dart';
import '../domain/tone.dart';
import 'prompt_builder.dart';
import 'story_validator.dart';

/// How long one model call may take before it is treated as a failure.
const Duration storyGenerationTimeout = Duration(seconds: 90);

/// Anything that can turn a prompt into generated text.
///
/// The OpenRouter engine and the test-only `FakeTextEngine` both implement this
/// contract, so orchestration never touches the network or a native engine.
abstract class TextEngine {
  Future<String> generate(String prompt, {required Duration timeout});
}

typedef StoryValidator = ValidationResult Function(String text);

/// Turns one local day of facts into at most one validated story.
///
/// Every day gets an attempt, quiet ones included. Two rejected generations or
/// any engine failure mean "no story tonight": the caller shows its empty
/// state rather than an error.
class StoryGenerator {
  StoryGenerator(this.engine, {this.validate = validateStory});

  final TextEngine engine;
  final StoryValidator validate;

  Future<Story?> generate({
    required DayFacts facts,
    required Tone tone,
    required DateTime now,
  }) async {
    final prompt = buildStoryPrompt(facts: sanitizeFacts(facts), tone: tone);

    for (var attempt = 0; attempt < 2; attempt++) {
      final String response;
      try {
        response = await engine.generate(
          prompt,
          timeout: storyGenerationTimeout,
        );
      } catch (_) {
        // Timeout, model load failure or any other engine error: skip quietly.
        return null;
      }

      if (!validate(response).isValid) continue;

      final parts = _splitTitleAndBody(response);
      if (_isPlaceholderTitle(parts.title)) continue;
      return Story(
        dayKey: facts.dayKey,
        tone: tone,
        title: parts.title,
        body: parts.body,
        createdAt: now,
      );
    }
    return null;
  }
}

bool _isPlaceholderTitle(String title) {
  final normalized = title.replaceAll(RegExp('[^A-Za-z]'), '').toUpperCase();
  return normalized == 'TITLE' || normalized == 'BODY' || normalized == 'STORY';
}

({String title, String body}) _splitTitleAndBody(String response) {
  final text = response.trim();
  final blankLine = RegExp(r'\r?\n[ \t]*\r?\n').firstMatch(text);
  if (blankLine != null) {
    return (
      title: text.substring(0, blankLine.start).trim(),
      body: text.substring(blankLine.end).trim(),
    );
  }

  // A model that ignored the requested shape still gets a usable story: treat
  // the first line as the title and leave the rest as the body.
  final newline = RegExp(r'\r?\n').firstMatch(text);
  if (newline != null) {
    return (
      title: text.substring(0, newline.start).trim(),
      body: text.substring(newline.end).trim(),
    );
  }
  return (title: '', body: text);
}
