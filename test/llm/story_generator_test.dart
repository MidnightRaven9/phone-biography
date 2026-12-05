import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/llm/story_generator.dart';
import 'package:phone_biography/llm/story_validator.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/fake_text_engine.dart';

/// A response that actually satisfies Task 7's 100-180 word validator: a
/// three-word title, a blank line, then a 147-word body.
String validResponse({String title = 'A Quiet Day'}) {
  final validBody =
      'You came back later in the day. ${List.filled(140, 'word').join(' ')}';
  return '$title\n\n$validBody';
}

void main() {
  test('a bad first response is regenerated once', () async {
    final validBody =
        'You came back later in the day. ${List.filled(140, 'word').join(' ')}';
    final engine = FakeTextEngine(
      responses: ['At 13:40 you came back.', 'A Quiet Day\n\n$validBody'],
    );
    final story = await StoryGenerator(engine).generate(
      facts: enoughFacts(),
      tone: Tone.honest,
      now: DateTime(2026, 11, 23),
    );
    expect(story!.body, contains('later in the day'));
    expect(engine.calls, 2);
    expect(engine.prompts[0], engine.prompts[1]);
  });

  test('two invalid responses produce no story', () async {
    final engine = FakeTextEngine(
      responses: ['At 13:40 you came back.', 'You went to the gym.'],
    );
    expect(
      await StoryGenerator(
        engine,
      ).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026)),
      isNull,
    );
    expect(engine.calls, 2);
  });

  test('a placeholder title is regenerated once', () async {
    final engine = FakeTextEngine(
      responses: [
        validResponse(title: 'TITLE'),
        validResponse(title: 'A Real Title'),
      ],
    );
    final story = await StoryGenerator(engine).generate(
      facts: enoughFacts(),
      tone: Tone.honest,
      now: DateTime(2026, 11, 23),
    );
    expect(story!.title, 'A Real Title');
    expect(engine.calls, 2);
  });

  test('two placeholder titles produce no story', () async {
    final engine = FakeTextEngine(
      responses: [
        validResponse(title: 'TITLE'),
        validResponse(title: 'BODY:'),
      ],
    );
    expect(
      await StoryGenerator(
        engine,
      ).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026)),
      isNull,
    );
    expect(engine.calls, 2);
  });

  test('a zero-fact day still generates a story', () async {
    final engine = FakeTextEngine(responses: [validResponse()]);
    final story = await StoryGenerator(engine).generate(
      facts: allZeroFacts(),
      tone: Tone.honest,
      now: DateTime(2026, 11, 23),
    );

    expect(story, isNotNull);
    expect(engine.calls, 1);
    expect(story!.dayKey, '2026-11-23');
  });

  test(
    'a valid response becomes a story split on the first blank line',
    () async {
      final now = DateTime(2026, 11, 23, 23, 15);
      final engine = FakeTextEngine(
        responses: [validResponse(title: 'The Long Wait')],
      );
      final story = await StoryGenerator(engine)
          .generate(facts: enoughFacts(), tone: Tone.sarcastic, now: now);

      expect(story, isNotNull);
      expect(story!.dayKey, '2026-11-23');
      expect(story.tone, Tone.sarcastic);
      expect(story.title, 'The Long Wait');
      expect(story.body, startsWith('You came back later in the day.'));
      expect(story.body, isNot(contains('The Long Wait')));
      expect(story.createdAt, now);
      expect(engine.calls, 1);
    },
  );

  test(
    'the engine receives a sanitized prompt and a 90 second timeout',
    () async {
      final engine = FakeTextEngine(responses: [validResponse()]);
      await StoryGenerator(engine).generate(
        facts: enoughFacts(),
        tone: Tone.sarcastic,
        now: DateTime(2026, 11, 23),
      );

      final prompt = engine.lastPrompt!;
      expect(engine.lastTimeout, const Duration(seconds: 90));
      expect(prompt, contains('sarcastic'));
      expect(prompt, contains('11'));
      expect(prompt, contains('battery bucket'));
      // The raw 87% battery level is not part of the sanitized facts.
      expect(prompt, isNot(contains('87')));
    },
  );

  test('an engine exception produces no story and no retry', () async {
    final engine = FakeTextEngine()..error = StateError('model load failed');
    expect(
      await StoryGenerator(
        engine,
      ).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026)),
      isNull,
    );
    expect(engine.calls, 1);
  });

  test('an exception on the retry produces no story', () async {
    final engine = FakeTextEngine(responses: ['At 13:40 you came back.']);
    expect(
      await StoryGenerator(
        engine,
      ).generate(facts: enoughFacts(), tone: Tone.honest, now: DateTime(2026)),
      isNull,
    );
    expect(engine.calls, 2);
  });

  test('the injected validator decides acceptance', () async {
    final engine = FakeTextEngine(responses: ['short']);
    final permissive = StoryGenerator(
      engine,
      validate: (_) => const ValidationResult(<ValidationIssue>[]),
    );
    expect(
      await permissive.generate(
        facts: enoughFacts(),
        tone: Tone.honest,
        now: DateTime(2026),
      ),
      isNotNull,
    );

    final strictEngine = FakeTextEngine(responses: [validResponse()]);
    final strict = StoryGenerator(
      strictEngine,
      validate: (_) => const ValidationResult(<ValidationIssue>[
        ValidationIssue.locationClaim,
      ]),
    );
    expect(
      await strict.generate(
        facts: enoughFacts(),
        tone: Tone.honest,
        now: DateTime(2026),
      ),
      isNull,
    );
    expect(strictEngine.calls, 2);
  });
}
