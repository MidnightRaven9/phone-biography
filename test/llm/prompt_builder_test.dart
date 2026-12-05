import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/domain/day_facts.dart';
import 'package:phone_biography/domain/fact_sanitizer.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/llm/prompt_builder.dart';

import '../helpers/fact_fixtures.dart';

SanitizedFacts sanitizedWithPhase(TimePhase phase) {
  return SanitizedFacts(
    pickups: 11,
    screenOnMinutes: 210,
    screenOffMinutes: 1230,
    faceDownMinutes: 42,
    movingMinutes: 65,
    lightBucket: 2,
    busiestPhase: phase,
    batteryBucket: 2,
  );
}

void main() {
  group('buildStoryPrompt', () {
    test('prompt contains facts, tone and hard rules', () {
      final prompt = buildStoryPrompt(
        facts: sanitized(pickups: 11),
        tone: Tone.sarcastic,
      );
      expect(prompt, contains('11'));
      expect(prompt, contains('sarcastic'));
      expect(prompt, contains('never invent'));
    });

    test('fixes the phone as first-person narrator', () {
      final prompt = buildStoryPrompt(
        facts: sanitized(pickups: 3),
        tone: Tone.funny,
      );
      expect(prompt, contains('first person'));
      expect(prompt, contains('the phone'));
    });

    test('uses the selected tone label', () {
      for (final tone in Tone.values) {
        final prompt = buildStoryPrompt(facts: sanitized(), tone: tone);
        expect(prompt, contains(tone.label), reason: tone.label);
      }
    });

    test('includes every sanitized fact and the word limits', () {
      final prompt = buildStoryPrompt(
        facts: sanitizedWithPhase(TimePhase.evening),
        tone: Tone.honest,
      );
      for (final value in ['11', '210', '1230', '42', '65', '2', 'evening']) {
        expect(prompt, contains(value), reason: value);
      }
      expect(prompt, contains('100'));
      expect(prompt, contains('180'));
    });

    test('renders busiestPhase as a human label, not an enum index', () {
      final labels = {
        TimePhase.early: 'early',
        TimePhase.afternoon: 'afternoon',
        TimePhase.evening: 'evening',
        TimePhase.afterDark: 'after dark',
      };
      for (final entry in labels.entries) {
        final prompt = buildStoryPrompt(
          facts: sanitizedWithPhase(entry.key),
          tone: Tone.quiet,
        );
        expect(prompt, contains(entry.value), reason: entry.value);
        expect(prompt, isNot(contains("'busiestPhase': ${entry.key.index}")));
        expect(prompt, isNot(contains('busiestPhase: ${entry.key.index}')));
      }
      expect(
        buildStoryPrompt(
          facts: sanitizedWithPhase(TimePhase.afterDark),
          tone: Tone.quiet,
        ),
        isNot(contains('afterDark')),
      );
    });

    test('asks for the quiet when every narrative count is zero', () {
      final quietPrompt = buildStoryPrompt(
        facts: sanitizeFacts(allZeroFacts()),
        tone: Tone.quiet,
      );
      expect(
        quietPrompt,
        contains(
          'Almost nothing was recorded today; write about the quiet.\n\n'
          'Hard rules:',
        ),
      );

      final busyPrompt = buildStoryPrompt(
        facts: sanitizeFacts(sampleFacts()),
        tone: Tone.quiet,
      );
      expect(busyPrompt, isNot(contains('Almost nothing was recorded today')));
    });

    test('light, phase and battery buckets are context, not narrative', () {
      final contextOnly = SanitizedFacts(
        pickups: 0,
        screenOnMinutes: 0,
        screenOffMinutes: 0,
        faceDownMinutes: 0,
        movingMinutes: 0,
        lightBucket: 3,
        busiestPhase: TimePhase.afterDark,
        batteryBucket: 3,
      );
      expect(
        buildStoryPrompt(facts: contextOnly, tone: Tone.quiet),
        contains('Almost nothing was recorded today; write about the quiet.'),
      );
    });

    test('states the hard rules and the output shape', () {
      final prompt = buildStoryPrompt(
        facts: sanitized(pickups: 11),
        tone: Tone.honest,
      );
      for (final rule in [
        'never invent',
        'no exact clock times',
        'no locations',
        'first line',
        'blank line',
      ]) {
        expect(prompt, contains(rule), reason: rule);
      }
      expect(prompt, isNot(contains('TITLE')));
      expect(prompt, isNot(contains('BODY')));
    });
  });
}
