import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/domain/day_facts.dart';
import 'package:phone_biography/domain/fact_sanitizer.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';

import '../helpers/fact_fixtures.dart';

void main() {
  test('sanitizer drops the day key and raw battery level', () {
    final result = sanitizeFacts(
      facts(dayKey: '2026-11-23', batteryLevel: 87),
    );
    expect(result.toJson().containsKey('dayKey'), isFalse);
    expect(result.toJson().containsKey('batteryLevel'), isFalse);
    expect(result.batteryBucket, 3);
  });

  test('sanitizer preserves counts, durations and rough phase', () {
    final result = sanitizeFacts(
      facts(
        pickups: 11,
        faceDownMinutes: 42,
        busiestPhase: TimePhase.early,
      ),
    );
    expect(result.pickups, 11);
    expect(result.faceDownMinutes, 42);
    expect(result.busiestPhase, TimePhase.early);
  });

  test('enough facts requires at least three non-zero narrative facts', () {
    expect(facts(pickups: 1).hasEnoughFacts, isFalse);
    expect(
      facts(pickups: 1, movingMinutes: 20, faceDownMinutes: 10).hasEnoughFacts,
      isTrue,
    );
  });

  test('story word count trims and splits on whitespace', () {
    expect(
      Story(
        dayKey: 'd',
        tone: Tone.honest,
        title: 't',
        body: 'one  two\nthree',
        createdAt: DateTime(2026),
      ).wordCount,
      3,
    );
  });

  test('sample story word count is within the configured range', () {
    expect(
      sampleStory().wordCount,
      inInclusiveRange(storyMinWords, storyMaxWords),
    );
  });

  test('day facts survive a JSON round trip for every phase', () {
    for (final phase in TimePhase.values) {
      final original = facts(
        dayKey: '2026-11-23',
        pickups: 11,
        screenOnMinutes: 210,
        screenOffMinutes: 1230,
        faceDownMinutes: 42,
        movingMinutes: 65,
        lightBucket: 2,
        batteryLevel: 87,
        wasCharging: true,
        busiestPhase: phase,
      );

      final restored = DayFacts.fromJson(original.toJson());

      expect(restored.dayKey, original.dayKey);
      expect(restored.pickups, original.pickups);
      expect(restored.screenOnMinutes, original.screenOnMinutes);
      expect(restored.screenOffMinutes, original.screenOffMinutes);
      expect(restored.faceDownMinutes, original.faceDownMinutes);
      expect(restored.movingMinutes, original.movingMinutes);
      expect(restored.lightBucket, original.lightBucket);
      expect(restored.batteryLevel, original.batteryLevel);
      expect(restored.wasCharging, original.wasCharging);
      expect(restored.busiestPhase, phase);
    }
  });

  test('story survives a JSON round trip for every tone', () {
    final createdAt = DateTime(2026, 11, 23, 23, 5, 6);

    for (final tone in Tone.values) {
      final original = Story(
        dayKey: '2026-11-23',
        tone: tone,
        title: 'The day I was mostly a paperweight',
        body: 'A body that still has enough words to be a story.',
        createdAt: createdAt,
      );

      final restored = Story.fromJson(original.toJson());

      expect(restored.dayKey, original.dayKey);
      expect(restored.tone, tone);
      expect(restored.title, original.title);
      expect(restored.body, original.body);
      expect(restored.createdAt, createdAt);
    }
  });

  test('sanitized facts expose exactly the sanitized key set', () {
    final keys = sanitizeFacts(sampleFacts()).toJson().keys.toSet();

    expect(keys, {
      'pickups',
      'screenOnMinutes',
      'screenOffMinutes',
      'faceDownMinutes',
      'movingMinutes',
      'lightBucket',
      'busiestPhase',
      'batteryBucket',
    });
  });
}
