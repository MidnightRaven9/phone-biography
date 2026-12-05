import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/domain/day_facts.dart';
import 'package:phone_biography/domain/fact_sanitizer.dart';
import 'package:phone_biography/domain/tone.dart';

/// Builds the one prompt handed to the online OpenRouter story service.
///
/// The narrator is always the phone speaking in the first person. Only the
/// [facts] supplied here may be used: they are already sanitized, so no clock
/// time, place name or address is ever shown to the model.
String buildStoryPrompt({required SanitizedFacts facts, required Tone tone}) {
  // Only narrative counts decide whether the day was quiet. Light, phase and
  // battery are context the phone always observes, even on a silent day.
  final quietDay =
      facts.pickups == 0 &&
      facts.screenOnMinutes == 0 &&
      facts.screenOffMinutes == 0 &&
      facts.faceDownMinutes == 0 &&
      facts.movingMinutes == 0;

  return [
    'You are the phone telling the story of your own day in the first person.',
    'Speak as I, the phone: notice small physical details and admit what you cannot know.',
    'Never speak for the owner or give the owner advice.',
    'Write in a ${tone.label} voice.',
    '',
    'These sanitized facts are the only material for the story:',
    '- pickups: ${facts.pickups}',
    '- screen-on minutes: ${facts.screenOnMinutes}',
    '- screen-off minutes: ${facts.screenOffMinutes}',
    '- face-down minutes: ${facts.faceDownMinutes}',
    '- moving minutes: ${facts.movingMinutes}',
    '- ambient light bucket (0 darkest, 3 brightest): ${facts.lightBucket}',
    '- busiest phase of the day: ${_phaseLabel(facts.busiestPhase)}',
    '- battery bucket (0 empty, 3 full): ${facts.batteryBucket}',
    '',
    if (quietDay) ...[
      'Almost nothing was recorded today; write about the quiet.',
      '',
    ],
    'Hard rules:',
    '- Use only these facts: never invent people, events, numbers or details.',
    '- no exact clock times or times of day more precise than the rough phase above.',
    '- no locations, no place names, no addresses, no streets, no cities, no neighborhoods.',
    '- No guesses about routines, schedules or where the owner went.',
    '- English only, rich first-person prose, $storyMinWords to $storyMaxWords words.',
    '',
    'Output a short, specific title on the first line, then a blank line, then the body.',
    'Use real text for the title and body: no placeholders, labels or headings.',
  ].join('\n');
}

/// Human-readable label for the rough phase; never the enum index or raw name.
String _phaseLabel(TimePhase phase) {
  return switch (phase) {
    TimePhase.early => 'early',
    TimePhase.afternoon => 'afternoon',
    TimePhase.evening => 'evening',
    TimePhase.afterDark => 'after dark',
  };
}
