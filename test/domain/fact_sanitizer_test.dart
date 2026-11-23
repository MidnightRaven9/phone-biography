import 'package:flutter_test/flutter_test.dart';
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
}
