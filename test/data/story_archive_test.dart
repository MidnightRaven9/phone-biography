import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fact_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'stories are stored as a JSON map of day keys to encoded stories',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final archive = StoryArchive(prefs);

      await archive.save(story('2026-11-23', 'body'));

      final stored = prefs.getString('stories');
      expect(stored, isNotNull);
      final outer = jsonDecode(stored!) as Map<String, dynamic>;
      expect(outer.keys, <String>{'2026-11-23'});
      expect(outer['2026-11-23'], isA<String>());
      final inner =
          jsonDecode(outer['2026-11-23'] as String) as Map<String, dynamic>;
      expect(inner['dayKey'], '2026-11-23');
      expect(inner['body'], 'body');
    },
  );

  test(
    'stories are keyed by day and replacing a day does not duplicate',
    () async {
      SharedPreferences.setMockInitialValues({});
      final archive = StoryArchive(await SharedPreferences.getInstance());
      await archive.save(story('2026-11-23', 'first'));
      await archive.save(story('2026-11-23', 'second'));
      expect((await archive.all()).length, 1);
      expect((await archive.forDay('2026-11-23'))!.body, 'second');
    },
  );

  test('forDay returns null for an unknown day', () async {
    SharedPreferences.setMockInitialValues({});
    final archive = StoryArchive(await SharedPreferences.getInstance());
    await archive.save(story('2026-11-23', 'first'));

    expect(await archive.forDay('2026-11-22'), isNull);
  });

  test('all returns stories in ascending day key order', () async {
    SharedPreferences.setMockInitialValues({});
    final archive = StoryArchive(await SharedPreferences.getInstance());
    await archive.save(story('2026-11-23', 'third'));
    await archive.save(story('2026-11-21', 'first'));
    await archive.save(story('2026-11-22', 'second'));

    final all = await archive.all();
    expect(all.map((s) => s.dayKey), <String>[
      '2026-11-21',
      '2026-11-22',
      '2026-11-23',
    ]);
    expect(all.map((s) => s.body), <String>['first', 'second', 'third']);
  });

  test('remove deletes only the requested day', () async {
    SharedPreferences.setMockInitialValues({});
    final archive = StoryArchive(await SharedPreferences.getInstance());
    await archive.save(story('2026-11-23', 'first'));
    await archive.save(story('2026-11-24', 'second'));

    await archive.remove('2026-11-23');

    expect(await archive.forDay('2026-11-23'), isNull);
    expect((await archive.forDay('2026-11-24'))!.body, 'second');
    expect(await allDayKeys(archive), <String>['2026-11-24']);
  });

  test('remove of a missing day is a no-op', () async {
    SharedPreferences.setMockInitialValues({});
    final archive = StoryArchive(await SharedPreferences.getInstance());
    await archive.save(story('2026-11-23', 'first'));

    await archive.remove('2026-11-22');

    expect((await archive.all()).length, 1);
  });

  test('corrupt entries are tolerated without losing other stories', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stories': jsonEncode(<String, String>{
        '2026-11-21': 'not json',
        '2026-11-22': jsonEncode(<String>['a', 'list', 'not', 'a', 'map']),
        '2026-11-23': jsonEncode(story('2026-11-23', 'good').toJson()),
      }),
    });
    final archive = StoryArchive(await SharedPreferences.getInstance());

    final all = await archive.all();
    expect(all.map((s) => s.dayKey), <String>['2026-11-23']);
    expect(await archive.forDay('2026-11-21'), isNull);
    expect(await archive.forDay('2026-11-22'), isNull);
    expect((await archive.forDay('2026-11-23'))!.body, 'good');
  });

  test('a wrong-type stored value reads as empty and can be overwritten', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{'stories': 42});
    final archive = StoryArchive(await SharedPreferences.getInstance());

    expect(await archive.all(), isEmpty);
    expect(await archive.forDay('2026-11-23'), isNull);

    await archive.save(story('2026-11-23', 'fresh'));

    expect((await archive.forDay('2026-11-23'))!.body, 'fresh');
  });

  test('a corrupt stored blob reads as empty and can be overwritten', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stories': '{not json',
    });
    final archive = StoryArchive(await SharedPreferences.getInstance());

    expect(await archive.all(), isEmpty);
    expect(await archive.forDay('2026-11-23'), isNull);

    await archive.save(story('2026-11-23', 'fresh'));

    expect((await archive.forDay('2026-11-23'))!.body, 'fresh');
  });
}

Future<List<String>> allDayKeys(StoryArchive archive) async {
  final stories = await archive.all();
  return stories.map((s) => s.dayKey).toList();
}
