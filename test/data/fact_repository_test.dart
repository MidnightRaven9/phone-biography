import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/fact_source.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/fake_fact_source.dart';

void main() {
  test('repository passes the local calendar day key', () async {
    final source = FakeFactSource()
      ..response = sampleFacts(dayKey: '2026-11-23');
    final repo = FactRepository(source);

    final facts = await repo.collectForDate(DateTime(2026, 11, 23, 23, 30));

    expect(facts, same(source.response));
    expect(source.lastDayKey, '2026-11-23');
  });

  test('repository zero-pads single digit months and days', () async {
    final source = FakeFactSource()
      ..response = sampleFacts(dayKey: '2026-01-05');
    final repo = FactRepository(source);

    final facts = await repo.collectForDate(DateTime(2026, 1, 5, 7));

    expect(facts, same(source.response));
    expect(source.lastDayKey, '2026-01-05');
  });

  test('repository normalizes a UTC input to its local calendar day', () async {
    final source = FakeFactSource();
    final repo = FactRepository(source);
    final utc = DateTime.utc(2026, 11, 23, 23, 30);
    final local = utc.toLocal();
    final expected =
        '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';

    await repo.collectForDate(utc);

    expect(source.lastDayKey, expected);
  });

  test('repository keeps a local midnight boundary on the new day', () async {
    final source = FakeFactSource();
    final repo = FactRepository(source);

    await repo.collectForDate(DateTime(2026, 11, 24, 0, 0));

    expect(source.lastDayKey, '2026-11-24');
  });

  test('repository propagates collection errors', () async {
    final source = FakeFactSource()..error = StateError('permission denied');

    await expectLater(
      FactRepository(source).collectForDate(DateTime(2026)),
      throwsStateError,
    );
  });
}
