import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/data/fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/llm/story_generator.dart';
import 'package:phone_biography/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fact_fixtures.dart';
import 'helpers/fake_fact_source.dart';
import 'helpers/fake_text_engine.dart';

/// A response that satisfies the 100-180 word validator.
String _validResponse() {
  return 'A Quiet Day\n\nYou came back later in the day. '
      '${List.filled(140, 'word').join(' ')}';
}

class RecordingNotifier implements StoryNotifier {
  RecordingNotifier({List<String>? trace}) : trace = trace ?? <String>[];

  final List<String> events = <String>[];

  /// Optional shared trace so tests can observe the real save/notify order.
  final List<String> trace;
  bool throwOnShow = false;
  int permissionRequests = 0;

  @override
  Future<void> requestPermission() async {
    permissionRequests++;
  }

  @override
  Future<void> show(String title, String body) async {
    events.add('notify');
    trace.add('notify');
    if (throwOnShow) throw StateError('notification channel unavailable');
  }
}

class RecordingArchive extends StoryArchive {
  RecordingArchive(super.prefs, {List<String>? trace})
    : trace = trace ?? <String>[];

  final List<String> events = <String>[];
  final List<String> trace;
  Story? preloaded;

  @override
  Future<void> save(Story story) async {
    events.add('save');
    trace.add('save');
    await super.save(story);
  }

  @override
  Future<Story?> forDay(String dayKey) async {
    if (preloaded != null && preloaded!.dayKey == dayKey) return preloaded;
    return super.forDay(dayKey);
  }
}

class _Case {
  const _Case({
    required this.name,
    required this.clock,
    required this.deviceState,
    this.preload = false,
    this.engineResponses = const <String>[],
    this.sparse = false,
    this.notifierThrows = false,
    required this.expectedEngineCalls,
    required this.expectedSaves,
    required this.expectedNotifications,
  });

  final String name;
  final DateTime Function() clock;
  final Map<String, dynamic> deviceState;
  final bool preload;
  final List<String> engineResponses;
  final bool sparse;
  final bool notifierThrows;
  final int expectedEngineCalls;
  final int expectedSaves;
  final int expectedNotifications;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cases = <_Case>[
    _Case(
      name: 'before the 21:00 window skips without generating or writing',
      clock: () => DateTime(2026, 11, 23, 12),
      deviceState: <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
    _Case(
      name: 'an already generated day is idempotent',
      clock: () => DateTime(2026, 11, 23, 22),
      deviceState: <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      preload: true,
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
    _Case(
      name: 'a null story skips quietly with no notification or write',
      clock: () => DateTime(2026, 11, 23, 22),
      deviceState: <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      sparse: true,
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
    _Case(
      name: 'a due day saves the story and then notifies',
      clock: () => DateTime(2026, 11, 23, 22),
      deviceState: <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
    ),
    _Case(
      name: 'a failing notifier leaves the archived story intact',
      clock: () => DateTime(2026, 11, 23, 22),
      deviceState: <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      engineResponses: <String>[_validResponse()],
      notifierThrows: true,
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
    ),
    _Case(
      name: 'a not-charging early evening is skipped',
      clock: () => DateTime(2026, 11, 23, 22),
      deviceState: <String, dynamic>{
        'isCharging': false,
        'isIdle': true,
        'isWifi': true,
      },
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
  ];

  for (final testCase in cases) {
    test('generateStoryOnce: ${testCase.name}', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final archive = RecordingArchive(prefs);
      if (testCase.preload) {
        archive.preloaded = story('2026-11-23', 'already archived');
      }
      final engine = FakeTextEngine(responses: testCase.engineResponses);
      final notifier = RecordingNotifier()..throwOnShow = testCase.notifierThrows;

      await generateStoryOnce(
        repository: FactRepository(
          FakeFactSource(
            response: testCase.sparse ? sparseFacts() : sampleFacts(),
          ),
        ),
        archive: archive,
        settings: SettingsStore(prefs),
        generator: StoryGenerator(engine),
        deviceState: () async => testCase.deviceState,
        notifier: notifier,
        clock: testCase.clock,
      );

      expect(engine.calls, testCase.expectedEngineCalls);
      expect(archive.events.where((event) => event == 'save').length,
          testCase.expectedSaves);
      expect(notifier.events.length, testCase.expectedNotifications);
      if (testCase.expectedSaves == 1) {
        expect(await archive.forDay('2026-11-23'), isNotNull);
      } else {
        expect(await archive.forDay('2026-11-23'),
            testCase.preload ? isNotNull : isNull);
      }
    });
  }

  test('generateStoryOnce saves before it notifies', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // ONE shared trace: both overrides append as their call happens, so a
    // notify-before-save regression can no longer hide behind concatenation.
    final trace = <String>[];
    final archive = RecordingArchive(prefs, trace: trace);
    final notifier = RecordingNotifier(trace: trace);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(FakeTextEngine(responses: [_validResponse()])),
      deviceState: () async => <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      notifier: notifier,
      clock: () => DateTime(2026, 11, 23, 23),
    );

    expect(trace, <String>['save', 'notify']);
  });

  test('usage-access denial still produces a story from the remaining facts',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final deniedFacts = facts(
      pickups: 0,
      screenOnMinutes: 0,
      screenOffMinutes: 0,
      faceDownMinutes: 0,
      movingMinutes: 0,
      lightBucket: 2,
      batteryLevel: 87,
      wasCharging: true,
    );
    expect(deniedFacts.factCount, 3);
    expect(deniedFacts.hasEnoughFacts, isTrue);
    expect(facts().hasEnoughFacts, isFalse, reason: 'all-zero days stay quiet');

    final archive = RecordingArchive(prefs);
    final engine = FakeTextEngine(responses: [_validResponse()]);
    await generateStoryOnce(
      repository: FactRepository(FakeFactSource(response: deniedFacts)),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(engine),
      deviceState: () async => <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
    );

    expect(engine.calls, 1);
    expect(await archive.forDay('2026-11-23'), isNotNull);
  });

  test('manual retry before 21:00 generates while the scheduler would skip',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final archive = RecordingArchive(prefs);
    final engine = FakeTextEngine(responses: [_validResponse()]);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(engine),
      deviceState: () async => <String, dynamic>{
        'isCharging': false,
        'isIdle': false,
        'isWifi': true,
      },
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 12),
      manual: true,
    );

    expect(engine.calls, 1);
    expect(await archive.forDay('2026-11-23'), isNotNull);
  });

  test('manual retry still respects the one-story-per-day idempotency gate',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final archive = RecordingArchive(prefs)
      ..preloaded = story('2026-11-23', 'already archived');
    final engine = FakeTextEngine(responses: [_validResponse()]);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(engine),
      deviceState: () async => <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      manual: true,
    );

    expect(engine.calls, 0);
    expect((await archive.forDay('2026-11-23'))!.body, 'already archived');
  });

  test('a forced rewrite with a new tone replaces the stored story', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsStore(prefs);
    final archive = RecordingArchive(prefs);
    await archive.save(story('2026-11-23', 'original body'));
    expect((await archive.forDay('2026-11-23'))!.tone, Tone.honest);

    await settings.saveTone(Tone.sarcastic);
    final engine = FakeTextEngine(responses: [_validResponse()]);

    // Without force the day is still idempotent, even on the manual path.
    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: settings,
      generator: StoryGenerator(engine),
      deviceState: () async => <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      manual: true,
    );
    expect(engine.calls, 0);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: settings,
      generator: StoryGenerator(engine),
      deviceState: () async => <String, dynamic>{
        'isCharging': true,
        'isIdle': true,
        'isWifi': true,
      },
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      force: true,
      manual: true,
    );

    expect(engine.calls, 1);
    expect(engine.prompts.single, contains('sarcastic voice'));
    final rewritten = await archive.forDay('2026-11-23');
    expect(rewritten, isNotNull);
    expect(rewritten!.tone, Tone.sarcastic);
    expect(rewritten.body, isNot('original body'));
    expect(await archive.all(), hasLength(1));
  });

  group('native channel registration guards', () {
    test('GeneratedPluginRegistrant registers the local channels plugin', () {
      final registrant = File(
        'android/app/src/main/java/io/flutter/plugins/'
        'GeneratedPluginRegistrant.java',
      );
      // Generated by `flutter pub get` and gitignored. A fresh checkout that
      // runs `flutter test` first must not fail for a build artifact.
      if (!registrant.existsSync()) {
        markTestSkipped(
          'GeneratedPluginRegistrant.java is a gitignored build artifact; '
          'run flutter pub get to generate it before asserting its contents.',
        );
      }
      expect(
        registrant.readAsStringSync(),
        contains(
          'new com.phonebiography.phone_biography_channels.'
          'PhoneBiographyChannelsPlugin()',
        ),
      );
    });

    test('Dart channel names match the Kotlin plugin registrations', () {
      expect(factsChannelName, 'com.phonebiography/facts');
      expect(notificationsChannelName, 'com.phonebiography/notifications');

      final factsSource =
          File('native/phone_biography_channels/android/src/main/kotlin/'
              'com/phonebiography/phone_biography_channels/FactCollector.kt')
              .readAsStringSync();
      final notifier =
          File('native/phone_biography_channels/android/src/main/kotlin/'
              'com/phonebiography/phone_biography_channels/NotificationHelper.kt')
              .readAsStringSync();
      final dartSource = File('lib/main.dart').readAsStringSync();

      expect(factsSource, contains('const val CHANNEL_NAME = "$factsChannelName"'));
      expect(notifier,
          contains('const val CHANNEL_NAME = "$notificationsChannelName"'));
      // The notifier must use the same shared constant, not a literal copy.
      expect(dartSource, contains('MethodChannel(notificationsChannelName)'));
    });
  });
}
