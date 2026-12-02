import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fact_fixtures.dart';
import '../helpers/in_memory_secure_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Reset shared preferences for every widget test: the settings-page test
  // must not inherit tone/consent values written by an earlier test.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('empty story state offers retry', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: StoryPage(
        story: null,
        onRetry: () async {
          retries++;
        },
        onSave: () async {},
        onShare: () async {},
      ),
    ));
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
        theme: AppTheme.dark,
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
        theme: AppTheme.dark,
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
    await tester.scrollUntilVisible(
      find.text('Rewrite in this voice'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(chosen, Tone.funny);

    await tester.tap(find.text('Rewrite in this voice'));
    await tester.pumpAndSettle();
    expect(rewrites, 1);
  });

  testWidgets('story page keeps actions outside the scaled card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: sampleStory(),
          onRetry: () async {},
          onSave: () async {},
          onShare: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Tonight'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('Save'), matching: find.byType(FittedBox)),
      findsNothing,
    );
    expect(
      find.ancestor(of: find.byType(StoryCard), matching: find.byType(FittedBox)),
      findsOneWidget,
    );

    final cardDefaults = tester.widgetList<DefaultTextStyle>(
      find.ancestor(
        of: find.byType(StoryCard),
        matching: find.byType(DefaultTextStyle),
      ),
    );
    expect(
      cardDefaults.any((style) => style.style.fontFamily == 'Roboto'),
      isTrue,
    );
  });

  testWidgets('story page fits a narrow phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: sampleStory(),
          onRetry: () async {},
          onSave: () async {},
          onShare: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
  });

  testWidgets('onboarding requires an API key before continuing', (tester) async {
    final store = await freshStore();
    final credentials = ApiCredentialStore(store: InMemorySecureStore());
    var finished = 0;

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: OnboardingPage(
        settings: store,
        factSource: MethodChannelFactSource(),
        credentials: credentials,
        onFinished: () => finished++,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('OpenRouter API key'), findsOneWidget);
    expect(find.textContaining('Writing happens online.'), findsOneWidget);
    expect(find.textContaining('It all happens on this device.'), findsNothing);
    expect(
      find.text(
        'Stories are written online by OpenRouter. Only sanitized counts and '
        'rough context are sent. Your API key stays on this device.',
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Continue'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(finished, 0);

    await tester.enterText(find.byType(TextField), 'sk-onboarding');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Continue'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(finished, 1);
    expect(await credentials.loadKey(), 'sk-onboarding');
    expect(await store.loadOnboardingComplete(), isTrue);
  });

  testWidgets('onboarding tone selector persists the chosen voice',
      (tester) async {
    final store = await freshStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: OnboardingPage(
          settings: store,
          factSource: MethodChannelFactSource(),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          onFinished: () => {},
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
        theme: AppTheme.dark,
        home: OnboardingPage(
          settings: await freshStore(),
          factSource: MethodChannelFactSource(),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          onFinished: () => {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open usage settings'));
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('openUsageSettings'));
  });

  testWidgets('settings replaces and removes the API key', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);
    final credentials = ApiCredentialStore(
      store: InMemorySecureStore()
        ..values[ApiCredentialStore.apiKeyKey] = 'sk-old',
    );
    var removed = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: store,
          archive: StoryArchive(prefs),
          credentials: credentials,
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {
            removed++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Story service'), findsOneWidget);
    expect(find.text('API key saved'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sk-new');
    await tester.scrollUntilVisible(
      find.text('Save key'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(await credentials.loadKey(), 'sk-new');

    await tester.scrollUntilVisible(
      find.text('Remove key'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.tap(find.text('Remove key'));
    await tester.pumpAndSettle();
    expect(await credentials.loadKey(), isNull);
    expect(removed, 1);
  });
}

Future<SettingsStore> freshStore() async {
  SharedPreferences.setMockInitialValues({});
  return SettingsStore(await SharedPreferences.getInstance());
}
