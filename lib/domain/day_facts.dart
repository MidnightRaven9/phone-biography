/// Rough phase of the local day. Never a clock time.
enum TimePhase { early, afternoon, evening, afterDark }

/// One local calendar day of facts as observed by the phone.
///
/// Counts and buckets only: no timeline, no place names, no exact clock times.
class DayFacts {
  const DayFacts({
    required this.dayKey,
    this.pickups = 0,
    this.screenOnMinutes = 0,
    this.screenOffMinutes = 0,
    this.faceDownMinutes = 0,
    this.movingMinutes = 0,
    this.lightBucket = 0,
    this.batteryLevel = 0,
    this.wasCharging = false,
    this.busiestPhase = TimePhase.early,
  });

  /// Local calendar day formatted `yyyy-MM-dd`.
  final String dayKey;

  /// Number of background-to-foreground transitions.
  final int pickups;

  final int screenOnMinutes;
  final int screenOffMinutes;
  final int faceDownMinutes;
  final int movingMinutes;

  /// Coarse ambient light bucket, `0` darkest to `3` brightest.
  final int lightBucket;

  /// Raw battery percentage, `0` to `100`. Sanitized before prompting.
  final int batteryLevel;

  final bool wasCharging;
  final TimePhase busiestPhase;

  /// Non-zero values among the facts that make good narrative material.
  ///
  /// Includes [batteryLevel] and [wasCharging] because they are collected
  /// without usage access: declining that optional permission degrades the
  /// story to the remaining sensors, it must not block story generation.
  /// Deliberately excludes [screenOffMinutes] and [busiestPhase]: those are
  /// not evidence that the day had a story.
  int get factCount {
    var count = 0;
    if (pickups != 0) count++;
    if (screenOnMinutes != 0) count++;
    if (faceDownMinutes != 0) count++;
    if (movingMinutes != 0) count++;
    if (lightBucket != 0) count++;
    if (batteryLevel > 0) count++;
    if (wasCharging) count++;
    return count;
  }

  /// Whether the day recorded at least three narrative facts.
  ///
  /// Quiet days are no longer skipped: the story generator deliberately writes
  /// a quiet-day story when fewer facts exist. This getter therefore describes
  /// fact density only and is test-only; it never gates generation.
  bool get hasEnoughFacts => factCount >= 3;

  Map<String, dynamic> toJson() {
    return {
      'dayKey': dayKey,
      'pickups': pickups,
      'screenOnMinutes': screenOnMinutes,
      'screenOffMinutes': screenOffMinutes,
      'faceDownMinutes': faceDownMinutes,
      'movingMinutes': movingMinutes,
      'lightBucket': lightBucket,
      'batteryLevel': batteryLevel,
      'wasCharging': wasCharging,
      'busiestPhase': busiestPhase.index,
    };
  }

  factory DayFacts.fromJson(Map<String, dynamic> json) {
    return DayFacts(
      dayKey: json['dayKey'] as String? ?? '',
      pickups: _asInt(json['pickups']),
      screenOnMinutes: _asInt(json['screenOnMinutes']),
      screenOffMinutes: _asInt(json['screenOffMinutes']),
      faceDownMinutes: _asInt(json['faceDownMinutes']),
      movingMinutes: _asInt(json['movingMinutes']),
      lightBucket: _asInt(json['lightBucket']),
      batteryLevel: _asInt(json['batteryLevel']),
      wasCharging: _asBool(json['wasCharging']),
      busiestPhase: _asTimePhase(json['busiestPhase']),
    );
  }
}

int _asInt(Object? value) {
  return switch (value) {
    final int number => number,
    final num number => number.toInt(),
    final String text => int.tryParse(text) ?? 0,
    _ => 0,
  };
}

bool _asBool(Object? value) {
  return switch (value) {
    final bool flag => flag,
    final num number => number != 0,
    final String text => text.toLowerCase() == 'true',
    _ => false,
  };
}

TimePhase _asTimePhase(Object? value) {
  if (value is int && value >= 0 && value < TimePhase.values.length) {
    return TimePhase.values[value];
  }
  if (value is String) {
    for (final phase in TimePhase.values) {
      if (phase.name == value) return phase;
    }
    final index = int.tryParse(value);
    if (index != null && index >= 0 && index < TimePhase.values.length) {
      return TimePhase.values[index];
    }
  }
  return TimePhase.early;
}
