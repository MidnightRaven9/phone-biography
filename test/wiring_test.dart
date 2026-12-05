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
      name: 'before the 22:00 window skips without generating or writing',
      clock: () => DateTime(2026, 11, 23, 12),
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
    _Case(
      name: 'an already generated day is idempotent',
      clock: () => DateTime(2026, 11, 23, 22),
      preload: true,
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 0,
      expectedSaves: 0,
      expectedNotifications: 0,
    ),
    _Case(
      name: 'a sparse day now saves and notifies',
      clock: () => DateTime(2026, 11, 23, 22),
      sparse: true,
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
    ),
    _Case(
      name: 'a due day saves the story and then notifies',
      clock: () => DateTime(2026, 11, 23, 22),
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
    ),
    _Case(
      name: 'a failing notifier leaves the archived story intact',
      clock: () => DateTime(2026, 11, 23, 22),
      engineResponses: <String>[_validResponse()],
      notifierThrows: true,
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
    ),
    _Case(
      name: 'an unplugged 22:00 day still generates',
      clock: () => DateTime(2026, 11, 23, 22),
      engineResponses: <String>[_validResponse()],
      expectedEngineCalls: 1,
      expectedSaves: 1,
      expectedNotifications: 1,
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
        notifier: notifier,
        clock: testCase.clock,
        hasApiKey: true,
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

  test('missing API key skips generation without calling the engine', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final archive = RecordingArchive(prefs);
    final engine = FakeTextEngine(responses: [_validResponse()]);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(engine),
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      hasApiKey: false,
    );

    expect(engine.calls, 0);
    expect(archive.events, isEmpty);
    expect(await archive.forDay('2026-11-23'), isNull);
  });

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
      notifier: notifier,
      clock: () => DateTime(2026, 11, 23, 23),
      hasApiKey: true,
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

    final archive = RecordingArchive(prefs);
    final engine = FakeTextEngine(responses: [_validResponse()]);
    await generateStoryOnce(
      repository: FactRepository(FakeFactSource(response: deniedFacts)),
      archive: archive,
      settings: SettingsStore(prefs),
      generator: StoryGenerator(engine),
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      hasApiKey: true,
    );

    expect(engine.calls, 1);
    expect(await archive.forDay('2026-11-23'), isNotNull);
  });

  test('manual retry before 22:00 generates while the scheduler would skip',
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
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 12),
      manual: true,
      hasApiKey: true,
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
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      manual: true,
      hasApiKey: true,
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
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      manual: true,
      hasApiKey: true,
    );
    expect(engine.calls, 0);

    await generateStoryOnce(
      repository: FactRepository(FakeFactSource()),
      archive: archive,
      settings: settings,
      generator: StoryGenerator(engine),
      notifier: RecordingNotifier(),
      clock: () => DateTime(2026, 11, 23, 22),
      force: true,
      manual: true,
      hasApiKey: true,
    );

    expect(engine.calls, 1);
    expect(engine.prompts.single, contains('sarcastic voice'));
    final rewritten = await archive.forDay('2026-11-23');
    expect(rewritten, isNotNull);
    expect(rewritten!.tone, Tone.sarcastic);
    expect(rewritten.body, isNot('original body'));
    expect(await archive.all(), hasLength(1));
  });

  test('no source file imports the deleted local model stack', () {
    const files = <String>[
      'lib/main.dart',
      'lib/ui/onboarding_page.dart',
      'lib/ui/settings_page.dart',
    ];
    // Split literals so this guard itself never trips the removal grep gate.
    const forbidden = <String>[
      'flutter_edge_ai',
      'Model' 'Manager',
      'LiteRT' 'TextEngine',
      'downloadOn' 'AnyNetwork',
      'model' 'Consent',
    ];
    for (final file in files) {
      final source = File(file).readAsStringSync();
      for (final token in forbidden) {
        expect(source, isNot(contains(token)), reason: '$file contains $token');
      }
    }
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
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      final dartSource = File('lib/main.dart').readAsStringSync();

      expect(factsSource, contains('const val CHANNEL_NAME = "$factsChannelName"'));
      expect(notifier,
          contains('const val CHANNEL_NAME = "$notificationsChannelName"'));
      // The notifier must use the same shared constant, not a literal copy.
      expect(dartSource, contains('MethodChannel(notificationsChannelName)'));

      // The battery shortcut and heads-up channel are native-only contracts,
      // so their method/permission/importance names are asserted at the source
      // boundary the Dart side cannot exercise in a widget test.
      expect(
        factsSource,
        contains('METHOD_OPEN_BATTERY_SETTINGS = "openBatteryOptimizationSettings"'),
      );
      expect(
        factsSource,
        contains('Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS'),
      );
      expect(
        factsSource,
        contains('Settings.ACTION_APPLICATION_DETAILS_SETTINGS'),
      );
      // The one-shot exemption dialog (ACTION_REQUEST_IGNORE_BATTERY_
      // OPTIMIZATIONS) needs the package as intent data, is a no-op once the
      // app is exempt, and cannot turn the exemption back off. The button
      // opens Settings instead, so the dialog action must not come back.
      expect(
        factsSource,
        isNot(contains('Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS')),
      );
      // The settings screen needs no permission; the exemption-dialog
      // permission must stay undeclared now that nothing requests it.
      expect(
        manifest,
        isNot(
          matches(
            RegExp(
              r'<uses-permission\s+android:name="android\.permission\.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"\s*/>',
            ),
          ),
        ),
      );
      expect(notifier, contains('NotificationManager.IMPORTANCE_HIGH'));

      // Android never raises an existing channel's importance, so installed
      // apps need a fresh high-importance ID. The old channel is left alone.
      expect(
        notifier,
        matches(RegExp(r'CHANNEL_ID\s*=\s*"phone_biography_stories_high"')),
      );
      expect(
        notifier,
        isNot(matches(RegExp(r'CHANNEL_ID\s*=\s*"phone_biography_stories"'))),
      );
      expect(notifier, isNot(contains('deleteNotificationChannel')));
    });
  });
}
