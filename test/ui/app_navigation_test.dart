import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/main.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
      SettingsStore.modelConsentKey: false,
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
    await tester.pumpWidget(const PhoneBiographyApp());
    await tester.pumpAndSettle();
    expect(find.text('Tonight'), findsOneWidget);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Usage access'), findsOneWidget);
    expect(find.text('Open usage settings'), findsOneWidget);
  });

  testWidgets('settings warns before allowing any-network downloads',
      (tester) async {
    final store = SettingsStore(await SharedPreferences.getInstance());

    await tester.pumpWidget(const PhoneBiographyApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    // The persistent usage-access section must survive the new choice row.
    expect(find.text('Usage access'), findsOneWidget);
    expect(find.text('Open usage settings'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Any network'), 200);
    expect(find.text('Wi-Fi only'), findsOneWidget);
    expect(await store.loadDownloadOnAnyNetwork(), isFalse);

    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await store.loadDownloadOnAnyNetwork(), isFalse);

    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use mobile data'));
    await tester.pumpAndSettle();
    expect(await store.loadDownloadOnAnyNetwork(), isTrue);

    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsNothing);
    expect(await store.loadDownloadOnAnyNetwork(), isTrue);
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
          onDeleteModel: () async {},
          hasUsageAccess: () async => false,
          openUsageSettings: () async => opened++,
          openBatteryOptimizationSettings: () async {},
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
          onDeleteModel: () async {},
          hasUsageAccess: () async => true,
          openUsageSettings: () async {},
          openBatteryOptimizationSettings: () async => opened++,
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
