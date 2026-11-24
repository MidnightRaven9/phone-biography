import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fact_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Reset shared preferences for every widget test: the settings-page test
  // must not inherit tone/consent values written by an earlier test.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('empty story state offers retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(home: StoryPage(story: null, onRetry: () async { retries++; }, onSave: () async {}, onShare: () async {})));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(retries, 1);
  });

  testWidgets('a story shows the card preview and save/share actions',
      (tester) async {
    var saves = 0;
    var shares = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StoryPage(
          story: sampleStory(),
          onRetry: () async {},
          onSave: () async {
            saves++;
          },
          onShare: () async {
            shares++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StoryCard), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(shares, 1);
  });

  testWidgets('the story page can change tone and rewrite in that voice',
      (tester) async {
    var rewrites = 0;
    Tone? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: StoryPage(
          story: sampleStory(),
          onRetry: () async {},
          onSave: () async {},
          onShare: () async {},
          currentTone: Tone.honest,
          onToneChanged: (tone) => chosen = tone,
          onRewrite: () async {
            rewrites++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rewrite in this voice'), findsOneWidget);
    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(chosen, Tone.funny);

    await tester.tap(find.text('Rewrite in this voice'));
    await tester.pumpAndSettle();
    expect(rewrites, 1);
  });

  testWidgets('onboarding requires an explicit consent answer before continuing',
      (tester) async {
    final store = await freshStore();
    var finished = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingPage(
          settings: store,
          factSource: MethodChannelFactSource(),
          onFinished: () => finished++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open usage settings'), findsOneWidget);
    expect(find.text('Allow download'), findsOneWidget);
    expect(find.text('Skip download'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Continue'), 200);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(finished, 0);

    await tester.tap(find.text('Allow download'));
    await tester.pumpAndSettle();
    expect(await store.loadModelConsent(), isTrue);

    await tester.scrollUntilVisible(find.text('Continue'), 200);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(finished, 1);
    expect(await store.loadOnboardingComplete(), isTrue);
    expect(await store.isOnboarded, isTrue);
  });

  testWidgets('onboarding warns before storing an any-network choice',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingPage(
          settings: store,
          factSource: MethodChannelFactSource(),
          onFinished: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Wi-Fi only'), findsOneWidget);
    expect(find.text('Any network'), findsOneWidget);

    await tester.tap(find.text('Wi-Fi only'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsNothing);
    expect(await store.loadDownloadOnAnyNetwork(), isFalse);

    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsOneWidget);
    expect(
      find.text(
        'Downloading the writing model uses about 500 MB and may incur '
        'carrier charges. Wi-Fi is recommended.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await store.loadDownloadOnAnyNetwork(), isFalse);

    // Cancelling does not consume the warning: the next attempt asks again.
    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsOneWidget);
    await tester.tap(find.text('Use mobile data'));
    await tester.pumpAndSettle();
    expect(await store.loadDownloadOnAnyNetwork(), isTrue);

    // Once stored, the choice is not re-warned.
    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsNothing);
    expect(await store.loadDownloadOnAnyNetwork(), isTrue);
  });

  testWidgets('onboarding tone selector persists the chosen voice',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingPage(
          settings: store,
          factSource: MethodChannelFactSource(),
          onFinished: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('quiet'));
    await tester.pumpAndSettle();
    expect(await store.loadTone(), Tone.quiet);
  });

  testWidgets('onboarding offers to open Android usage settings', (tester) async {
    final channel = MethodChannel(factsChannelName);
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingPage(
          settings: await freshStore(),
          factSource: MethodChannelFactSource(),
          onFinished: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open usage settings'));
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('openUsageSettings'));
  });

  testWidgets(
      'settings changes tone, toggles consent, deletes model and lists archive',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);
    final archive = StoryArchive(prefs);
    await archive.save(story('2026-11-23', 'first body'));
    await archive.save(story('2026-11-24', 'second body'));
    var deletes = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          settings: store,
          archive: archive,
          onDeleteModel: () async {
            deletes++;
          },
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Model download consent'), findsOneWidget);

    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(await store.loadTone(), Tone.funny);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(await store.loadModelConsent(), isTrue);

    // The usage-access and battery sections push this button below the fold.
    await tester.scrollUntilVisible(find.text('Delete model'), 200);
    await tester.tap(find.text('Delete model'));
    await tester.pumpAndSettle();
    expect(deletes, 1);

    // The usage-access and battery sections push the archive below the fold;
    // scroll each entry into view before asserting it is listed.
    await tester.scrollUntilVisible(find.text('2026-11-23'), 200);
    expect(find.text('2026-11-23'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('2026-11-24'), 200);
    expect(find.text('2026-11-24'), findsOneWidget);
  });
}

Future<SettingsStore> freshStore() async {
  SharedPreferences.setMockInitialValues({});
  return SettingsStore(await SharedPreferences.getInstance());
}
