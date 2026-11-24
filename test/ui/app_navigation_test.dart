import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/config/model_config.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/llm/model_manager.dart';
import 'package:phone_biography/main.dart';
import 'package:phone_biography/ui/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Byte source that is never reached by the shell-level gate test.
class _UnusedDownloadClient implements DownloadClient {
  const _UnusedDownloadClient();

  @override
  Stream<List<int>> download(String url, {int resumeFrom = 0}) async* {}
}

/// Counts download starts without touching the filesystem or network, so a
/// test can observe the shell's cached network predicate flipping in-session.
class _DownloadProbeManager extends ModelManager {
  _DownloadProbeManager()
      : super(
          client: const _UnusedDownloadClient(),
          canDownload: () => true,
          sha256: ModelConfig.modelSha256,
        );

  int downloadStarts = 0;

  @override
  Future<ModelStatus> checkSupport() async => ModelStatus.notDownloaded;

  @override
  Stream<double> download() async* {
    downloadStarts++;
    yield 1.0;
  }
}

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

  testWidgets('a Settings network choice starts the download without a restart',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsStore.onboardingCompleteKey: true,
      SettingsStore.modelConsentKey: true,
      SettingsStore.downloadOnAnyNetworkKey: false,
    });
    final store = SettingsStore(await SharedPreferences.getInstance());
    final manager = _DownloadProbeManager();

    await tester.pumpWidget(PhoneBiographyApp(
      settings: store,
      modelManager: manager,
      // Stay on cellular: only the stored opt-in may open the byte stream.
      deviceState: () async => <String, dynamic>{'isWifi': false},
    ));
    await tester.pumpAndSettle();

    expect(await store.loadDownloadOnAnyNetwork(), isFalse);
    expect(manager.downloadStarts, 0);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Any network'), 200);
    await tester.tap(find.text('Any network'));
    await tester.pumpAndSettle();
    expect(find.text('Use mobile data?'), findsOneWidget);
    await tester.tap(find.text('Use mobile data'));
    await tester.pumpAndSettle();

    expect(await store.loadDownloadOnAnyNetwork(), isTrue);
    // The shell refreshed its cached predicate via onNetworkChoiceChanged and
    // re-entered the download flow while this same widget tree was alive.
    expect(manager.downloadStarts, 1);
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
