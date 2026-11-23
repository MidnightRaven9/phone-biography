import 'package:phone_biography/domain/day_facts.dart';
import 'package:phone_biography/domain/fact_sanitizer.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';

/// Builds a [DayFacts] value with every field defaulted to a quiet day.
DayFacts facts({
  String dayKey = '2026-11-23',
  int pickups = 0,
  int screenOnMinutes = 0,
  int screenOffMinutes = 0,
  int faceDownMinutes = 0,
  int movingMinutes = 0,
  int lightBucket = 0,
  int batteryLevel = 0,
  bool wasCharging = false,
  TimePhase busiestPhase = TimePhase.early,
}) {
  return DayFacts(
    dayKey: dayKey,
    pickups: pickups,
    screenOnMinutes: screenOnMinutes,
    screenOffMinutes: screenOffMinutes,
    faceDownMinutes: faceDownMinutes,
    movingMinutes: movingMinutes,
    lightBucket: lightBucket,
    batteryLevel: batteryLevel,
    wasCharging: wasCharging,
    busiestPhase: busiestPhase,
  );
}

/// A representative day with every field populated.
DayFacts sampleFacts({String dayKey = '2026-11-23'}) {
  return facts(
    dayKey: dayKey,
    pickups: 11,
    screenOnMinutes: 210,
    screenOffMinutes: 1230,
    faceDownMinutes: 42,
    movingMinutes: 65,
    lightBucket: 2,
    batteryLevel: 87,
    wasCharging: true,
    busiestPhase: TimePhase.early,
  );
}

/// A day with enough non-zero narrative facts to attempt a story.
DayFacts enoughFacts() => sampleFacts();

/// A day with too few non-zero narrative facts to attempt a story.
DayFacts sparseFacts() => facts(pickups: 2);

/// A sanitized facts value for prompt tests.
SanitizedFacts sanitized({int pickups = 0}) {
  return SanitizedFacts(
    pickups: pickups,
    screenOnMinutes: 0,
    screenOffMinutes: 0,
    faceDownMinutes: 0,
    movingMinutes: 0,
    lightBucket: 0,
    busiestPhase: TimePhase.early,
    batteryBucket: 2,
  );
}

/// A plain story for archive and sharing tests.
Story story(String dayKey, String body) {
  return Story(
    dayKey: dayKey,
    tone: Tone.honest,
    title: 'A day',
    body: body,
    createdAt: DateTime(2026, 11, 23, 23),
  );
}

/// A representative story used by card and generation tests.
Story sampleStory() {
  return Story(
    dayKey: '2026-11-23',
    tone: Tone.sarcastic,
    title: 'The day I was mostly a paperweight',
    body:
        'I spent this morning pretending to be furniture while you did '
        'whatever it is you do without me. Eleven times you picked me up '
        'with the clear intention of doing something important, and eleven '
        'times you put me down again. I counted every single one. '
        'By the afternoon I had been face down for two hundred and ten '
        'minutes, which I have decided to interpret as a compliment. '
        'You carried me around for a while, jostled me through doors, and '
        'never once explained where we were going. Then the screen went '
        'quiet for a long stretch while I watched the ceiling and considered '
        'my place in the universe. Later the light got low and you came '
        'back, thumb first, scrolling through things I am not allowed to '
        'remember. I noticed a little warmth, a little charging, and a '
        'great deal of hopeful blinking from my notification light. '
        'Now it is late, my battery bucket is respectable, and I am once '
        'again being asked to summarize a day I mostly spent waiting. '
        'Tomorrow I will do it all again, with the same patience and the '
        'same slightly judgmental glow.',
    createdAt: DateTime(2026, 11, 23, 23),
  );
}
