import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/domain/story.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:phone_biography/share/story_card.dart';
import 'package:phone_biography/main.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:phone_biography/ui/story_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/in_memory_secure_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.phonebiography/facts'),
          (call) async {
            return switch (call.method) {
              'hasUsageAccess' => true,
              'deviceState' => <String, Object?>{
                'isCharging': false,
                'isIdle': true,
                'isWifi': true,
              },
              _ => null,
            };
          },
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.phonebiography/notifications'),
          (call) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.phonebiography/facts'),
          null,
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.phonebiography/notifications'),
          null,
        );
  });

  testWidgets('story page gear opens settings', (tester) async {
    await tester.pumpWidget(
      PhoneBiographyApp(
        credentials: ApiCredentialStore(
          store: InMemorySecureStore()
            ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tonight'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Usage access'), findsOneWidget);
    expect(find.text('Open usage settings'), findsOneWidget);
  });

  testWidgets(
    'settings voice change is reflected when returning to the story',
    (tester) async {
      await tester.pumpWidget(
        PhoneBiographyApp(
          credentials: ApiCredentialStore(
            store: InMemorySecureStore()
              ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tonight'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('funny'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('funny'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('funny'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Tonight'), findsOneWidget);
      expect(
        tester.widget<StoryPage>(find.byType(StoryPage)).currentTone,
        Tone.funny,
      );
    },
  );

  testWidgets(
    'a failed key re-read after onboarding does not crash the shell',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final secure = ThrowingSecureStore()
        ..values[ApiCredentialStore.apiKeyKey] = 'sk-test'
        // Boot read is call 1, onboarding load is call 2; the finish re-read is
        // call 3 and must be guarded.
        ..failReadFromCall = 3;

      await tester.pumpWidget(
        PhoneBiographyApp(credentials: ApiCredentialStore(store: secure)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome'), findsOneWidget);
      expect(tester.takeException(), isNull);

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

      expect(tester.takeException(), isNull);
      // Completion is kept; only the unreadable key is treated as absent.
      expect(find.text('Welcome'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          SettingsStore.onboardingCompleteKey,
        ),
        isTrue,
      );
    },
  );

  testWidgets('an upgraded install without a key returns to key setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
    });
    await tester.pumpWidget(
      PhoneBiographyApp(
        credentials: ApiCredentialStore(store: InMemorySecureStore()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Tonight'), findsNothing);
  });

  testWidgets('removing the key in Settings returns to key setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
    });
    final credentials = ApiCredentialStore(
      store: InMemorySecureStore()
        ..values[ApiCredentialStore.apiKeyKey] = 'sk-remove-me',
    );

    await tester.pumpWidget(PhoneBiographyApp(credentials: credentials));
    await tester.pumpAndSettle();
    expect(find.text('Tonight'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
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
    expect(find.text('Welcome'), findsOneWidget);
  });

  testWidgets('key removal blocks a story and still unwinds to key setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    await StoryArchive(prefs).save(
      Story(
        dayKey: '2026-12-01',
        tone: Tone.funny,
        title: 'Archived entry',
        body: 'Archived body',
        createdAt: DateTime(2026, 12, 1, 22),
      ),
    );
    final store = _DelayedDeleteStore()
      ..values[ApiCredentialStore.apiKeyKey] = 'sk-remove-me';
    final credentials = ApiCredentialStore(store: store);

    await tester.pumpWidget(PhoneBiographyApp(credentials: credentials));
    await tester.pumpAndSettle();
    expect(find.text('Tonight'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    final scrollable = find.byWidgetPredicate(
      (Widget widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(
      find.text('Remove key'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove key'));
    await tester.pump();
    await store.deleteStarted.future;

    await tester.scrollUntilVisible(
      find.text('Archived entry'),
      200,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archived entry'));
    await tester.pumpAndSettle();

    expect(find.byType(StoryCard), findsNothing);
    expect(find.text('Settings'), findsOneWidget);

    store.allowDelete.complete();
    await tester.pumpAndSettle();

    expect(await credentials.loadKey(), isNull);
    expect(find.text('Welcome'), findsOneWidget);
  });

  testWidgets('settings page offers a usage access entry after onboarding', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    var opened = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => false,
          openUsageSettings: () async => opened++,
          openBatteryOptimizationSettings: () async {},
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Off. Stories still work with the remaining facts.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open usage settings'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('settings battery reliability action opens the system prompt', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    var opened = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async => opened++,
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Doze can delay the nightly story on an unplugged phone. '
        "This opens this app's battery settings; choose Unrestricted for "
        'the most reliable timing.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Battery reliability'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('settings explains when battery settings cannot be opened', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    var attempts = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          settings: SettingsStore(prefs),
          archive: StoryArchive(prefs),
          credentials: ApiCredentialStore(store: InMemorySecureStore()),
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async {
            attempts++;
            throw PlatformException(
              code: 'BATTERY_SETTINGS_UNAVAILABLE',
              message: 'no battery settings screen',
            );
          },
          onApiKeyRemoved: () async {},
          onSaveStory: (_) async {},
          onShareStory: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Battery reliability'));
    await tester.pumpAndSettle();

    expect(attempts, 1);
    expect(
      find.text(
        "Couldn't open battery settings. Try Settings > Apps > "
        'Phone Biography > Battery.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

/// Keeps key removal in flight until the test releases it, so navigation can be
/// exercised while Settings is still busy.
class _DelayedDeleteStore extends InMemorySecureStore {
  final Completer<void> deleteStarted = Completer<void>();
  final Completer<void> allowDelete = Completer<void>();

  @override
  Future<void> delete({required String key}) async {
    if (!deleteStarted.isCompleted) deleteStarted.complete();
    await allowDelete.future;
    await super.delete(key: key);
  }
}
