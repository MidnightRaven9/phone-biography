import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/fact_source.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/fake_fact_source.dart';

void main() {
  test('repository passes the local calendar day key', () async {
    final source = FakeFactSource()
      ..response = sampleFacts(dayKey: '2026-11-23');
    final repo = FactRepository(source);

    await repo.collectForDate(DateTime(2026, 11, 23, 23, 30));

    expect(source.lastDayKey, '2026-11-23');
  });

  test('repository zero-pads single digit months and days', () async {
    final source = FakeFactSource()
      ..response = sampleFacts(dayKey: '2026-01-05');
    final repo = FactRepository(source);

    await repo.collectForDate(DateTime(2026, 1, 5, 7));

    expect(source.lastDayKey, '2026-01-05');
  });

  test('repository propagates collection errors', () async {
    final source = FakeFactSource()..error = StateError('permission denied');

    expect(
      FactRepository(source).collectForDate(DateTime(2026)),
      throwsStateError,
    );
  });
}
