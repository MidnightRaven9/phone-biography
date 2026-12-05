import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:phone_biography/ui/day_label.dart';
import 'package:phone_biography/ui/onboarding_page.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:phone_biography/ui/story_surface.dart';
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
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: null,
          onRetry: () async {
            retries++;
          },
          onSave: () async {},
          onShare: () async {},
        ),
      ),
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(retries, 1);
  });

  testWidgets('a story shows the reading surface and save/share actions', (
    tester,
  ) async {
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

    expect(find.byType(StorySurface), findsOneWidget);
    expect(find.byType(StoryCard), findsNothing);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(shares, 1);
  });

  testWidgets('a past story opens read-only with back, save and share', (
    tester,
  ) async {
    final story = sampleStory();
    var backs = 0;
    var saves = 0;
    var shares = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: story,
          fromArchive: true,
          onBack: () => backs++,
          onSave: () async {
            saves++;
          },
          onShare: () async {
            shares++;
          },
          onSettings: () {},
          currentTone: Tone.honest,
          onToneChanged: (_) {},
          onRewrite: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text(shortDayLabel(story.dayKey)), findsOneWidget);
    expect(find.text('Tonight'), findsNothing);
    expect(find.text('Narrator voice'), findsNothing);
    expect(find.text('Rewrite in this voice'), findsNothing);
    expect(find.byTooltip('Settings'), findsNothing);
    expect(find.byType(StorySurface), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(backs, 1);
    expect(saves, 1);
    expect(shares, 1);
  });

  testWidgets('a failed save or share keeps the action available', (
    tester,
  ) async {
    final story = sampleStory();
    var saves = 0;
    var shares = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoryPage(
          story: story,
          fromArchive: true,
          onSave: () async {
            saves++;
            throw StateError('gallery unavailable');
          },
          onShare: () async {
            shares++;
            throw StateError('share sheet unavailable');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save the card. Try again.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Could not share the card. Try again.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saves, 2);
    expect(shares, 1);
  });

  testWidgets('the story page can change tone and rewrite in that voice', (
    tester,
  ) async {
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
    await tester.pumpAndSettle();
    await tester.tap(find.text('funny'));
    await tester.pumpAndSettle();
    expect(chosen, Tone.funny);

    await tester.tap(find.text('Rewrite in this voice'));
    await tester.pumpAndSettle();
    expect(rewrites, 1);
  });

  testWidgets('story page reading surface is not scaled into a card', (
    tester,
  ) async {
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
    // Neither the actions nor tonight's story live inside a scaled box: the
    // export card is the only thing rendered at a fixed size, and it is not
    // part of this screen.
    expect(
      find.ancestor(of: find.text('Save'), matching: find.byType(FittedBox)),
      findsNothing,
    );
    expect(find.byType(StorySurface), findsOneWidget);
    expect(find.byType(StoryCard), findsNothing);
    expect(
      find.ancestor(
        of: find.byType(StorySurface),
        matching: find.byType(FittedBox),
      ),
      findsNothing,
    );

    final surfaceContext = tester.element(find.byType(StorySurface));
    final surface = surfaceContext.widget as StorySurface;
    expect(surface.story.title, 'The day I was mostly a paperweight');
  });

  testWidgets('story page fits a narrow phone without overflow', (
    tester,
  ) async {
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

  testWidgets('onboarding requires an API key before continuing', (
    tester,
  ) async {
    final store = await freshStore();
    final credentials = ApiCredentialStore(store: InMemorySecureStore());
    var finished = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: OnboardingPage(
          settings: store,
          factSource: MethodChannelFactSource(),
          credentials: credentials,
          onFinished: () => finished++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PHONE BIOGRAPHY'), findsOneWidget);
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(find.text('03'), findsOneWidget);
    expect(find.text('Usage access'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    expect(find.text('Story service'), findsOneWidget);
    expect(find.textContaining('Writing happens online.'), findsOneWidget);
    expect(find.text('OpenRouter API key'), findsOneWidget);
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
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(finished, 0);

    await tester.enterText(find.byType(TextField), 'sk-onboarding');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Continue'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(finished, 1);
    expect(await credentials.loadKey(), 'sk-onboarding');
    expect(await store.loadOnboardingComplete(), isTrue);
  });

  testWidgets(
    'onboarding keeps the owner on the page when the key save fails',
    (tester) async {
      final store = await freshStore();
      final secure = ThrowingSecureStore()..failWrites = true;
      var finished = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: OnboardingPage(
            settings: store,
            factSource: MethodChannelFactSource(),
            credentials: ApiCredentialStore(store: secure),
            onFinished: () => finished++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'sk-onboarding');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Continue'),
        200,
        scrollable: find.byWidgetPredicate(
          (Widget widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(finished, 0);
      expect(await store.loadOnboardingComplete(), isFalse);
      expect(find.text('Welcome'), findsOneWidget);
      expect(find.text("Couldn't save the key. Try again."), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('onboarding survives large text without a layout overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: OnboardingPage(
          settings: await freshStore(),
          factSource: MethodChannelFactSource(),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          onFinished: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Usage access'), findsOneWidget);
    expect(find.text('Story service'), findsOneWidget);
  });

  testWidgets('onboarding tone selector persists the chosen voice', (
    tester,
  ) async {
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

    await tester.scrollUntilVisible(
      find.text('quiet'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('quiet'));
    await tester.pumpAndSettle();
    expect(await store.loadTone(), Tone.quiet);
  });

  testWidgets('onboarding offers to open Android usage settings', (
    tester,
  ) async {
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

    await tester.scrollUntilVisible(
      find.text('Open usage settings'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open usage settings'));
    await tester.pumpAndSettle();
    expect(calls.map((call) => call.method), contains('openUsageSettings'));
  });

  testWidgets('settings keeps the typed key when the save fails', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final secure = ThrowingSecureStore()..failWrites = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: secure),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(TextField),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sk-new');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Save key'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    expect(find.text('No API key saved'), findsOneWidget);
    expect(find.text("Couldn't save the key. Try again."), findsOneWidget);
    expect(secure.values, isEmpty);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'sk-new',
    );
  });

  testWidgets('settings treats an unreadable key as no saved key', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final secure = ThrowingSecureStore()..failReadFromCall = 1;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: secure),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Story service'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No API key saved'), findsOneWidget);
  });

  testWidgets('settings refreshes the archive when the app resumes', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final archive = StoryArchive(prefs);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: archive,
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Past stories'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('No saved stories yet.'), findsOneWidget);

    await archive.save(
      Story(
        dayKey: '2026-12-02',
        tone: Tone.honest,
        title: 'Written while away',
        body: 'one two three',
        createdAt: DateTime(2026, 12, 2, 22),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Written while away'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Written while away'), findsOneWidget);
  });

  testWidgets('settings opens a past story and its actions use that story', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final archive = StoryArchive(prefs);
    await archive.save(
      Story(
        dayKey: '2026-12-01',
        tone: Tone.funny,
        title: 'The older entry',
        body: 'The body that belongs to the older entry.',
        createdAt: DateTime(2026, 12, 1, 22),
      ),
    );
    Story? saved;
    Story? shared;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: archive,
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (value) async {
            saved = value;
          },
          onShareStory: (value) async {
            shared = value;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('The older entry'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final row = find
        .ancestor(
          of: find.text('The older entry'),
          matching: find.byType(InkWell),
        )
        .first;
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('The older entry'));
    await tester.pumpAndSettle();

    expect(find.text('1 December 2026'), findsOneWidget);
    expect(find.text('Tonight'), findsNothing);
    expect(find.text('Rewrite in this voice'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(StorySurface),
        matching: find.text('The body that belongs to the older entry.'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(saved?.dayKey, '2026-12-01');
    expect(shared?.dayKey, '2026-12-01');

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Past stories'), findsOneWidget);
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
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Story service'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Story service'), findsOneWidget);
    expect(find.text('API key saved'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(TextField),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sk-new');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Save key'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(await credentials.loadKey(), 'sk-new');

    await tester.scrollUntilVisible(
      find.text('Remove key'),
      200,
      scrollable: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove key'));
    await tester.pumpAndSettle();
    expect(await credentials.loadKey(), isNull);
    expect(removed, 1);
  });

  testWidgets('settings shows sections and a readable archive row', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await StoryArchive(prefs).save(
      Story(
        dayKey: '2026-12-01',
        tone: Tone.funny,
        title: 'A very long title that should be clipped before it ever reaches the edge of the row',
        body: 'one two three',
        createdAt: DateTime(2026, 12, 1, 22),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Usage access'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Voice'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Voice'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Story service'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Story service'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Past stories'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Past stories'), findsOneWidget);
    expect(find.textContaining('A very long title'), findsOneWidget);
    expect(
      find.textContaining('1 December 2026 · funny · 3 words'),
      findsOneWidget,
    );
    final row = find
        .ancestor(
          of: find.textContaining('A very long title'),
          matching: find.byType(InkWell),
        )
        .first;
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings scrolls the key field and actions above the keyboard', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(TextField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sk-test');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Save key'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save key'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<SettingsStore> freshStore() async {
  SharedPreferences.setMockInitialValues({});
  return SettingsStore(await SharedPreferences.getInstance());
}
