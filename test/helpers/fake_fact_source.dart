import 'package:phone_biography/data/fact_source.dart';
import 'package:phone_biography/domain/day_facts.dart';

import 'fact_fixtures.dart';

/// In-memory [FactSource] for repository and app-level tests.
class FakeFactSource implements FactSource {
  FakeFactSource({DayFacts? response}) : response = response ?? sampleFacts();

  /// Facts returned by the next [collect] call.
  DayFacts response;

  /// When set, [collect] throws this instead of returning [response].
  Object? error;

  /// Day key passed to the most recent [collect] call.
  String? lastDayKey;

  @override
  Future<DayFacts> collect(String dayKey) async {
    lastDayKey = dayKey;
    final failure = error;
    if (failure != null) throw failure;
    return response;
  }
}
