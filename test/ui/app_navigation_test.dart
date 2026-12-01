import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/main.dart';
import 'package:phone_biography/ui/settings_page.dart';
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

  testWidgets('an upgraded install without a key returns to key setup',
      (tester) async {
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

  testWidgets('removing the key in Settings returns to key setup', (tester) async {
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
    await tester.tap(find.text('Remove key'));
    await tester.pumpAndSettle();

    expect(await credentials.loadKey(), isNull);
    expect(find.text('Welcome'), findsOneWidget);
  });

  testWidgets('settings page offers a usage access entry after onboarding',
      (tester) async {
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

  testWidgets('settings battery reliability action opens the system prompt',
      (tester) async {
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
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Doze can delay the nightly story on an unplugged phone. '
        "This opens Android's battery prompt; declining is safe.",
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Battery reliability'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });
}
