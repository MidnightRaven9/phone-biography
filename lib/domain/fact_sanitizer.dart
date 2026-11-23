import 'day_facts.dart';

/// Facts that are safe to put in a prompt or share card.
///
/// Keeps counts, durations and the rough phase of day. Drops the day key, the
/// raw battery percentage and anything resembling a clock time or place.
class SanitizedFacts {
  const SanitizedFacts({
    required this.pickups,
    required this.screenOnMinutes,
    required this.screenOffMinutes,
    required this.faceDownMinutes,
    required this.movingMinutes,
    required this.lightBucket,
    required this.busiestPhase,
    required this.batteryBucket,
  });

  final int pickups;
  final int screenOnMinutes;
  final int screenOffMinutes;
  final int faceDownMinutes;
  final int movingMinutes;
  final int lightBucket;
  final TimePhase busiestPhase;

  /// Battery expressed as a quarter bucket, `0` empty to `3` full.
  final int batteryBucket;

  Map<String, dynamic> toJson() {
    return {
      'pickups': pickups,
      'screenOnMinutes': screenOnMinutes,
      'screenOffMinutes': screenOffMinutes,
      'faceDownMinutes': faceDownMinutes,
      'movingMinutes': movingMinutes,
      'lightBucket': lightBucket,
      'busiestPhase': busiestPhase.index,
      'batteryBucket': batteryBucket,
    };
  }
}

/// Reduces [facts] to the counts, durations and buckets safe to prompt with.
SanitizedFacts sanitizeFacts(DayFacts facts) {
  return SanitizedFacts(
    pickups: facts.pickups,
    screenOnMinutes: facts.screenOnMinutes,
    screenOffMinutes: facts.screenOffMinutes,
    faceDownMinutes: facts.faceDownMinutes,
    movingMinutes: facts.movingMinutes,
    lightBucket: facts.lightBucket,
    busiestPhase: facts.busiestPhase,
    batteryBucket: _batteryBucket(facts.batteryLevel),
  );
}

int _batteryBucket(int batteryLevel) {
  return (batteryLevel / 25).floor().clamp(0, 3).toInt();
}
