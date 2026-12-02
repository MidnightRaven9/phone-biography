import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phone_biography/data/api_credential_store.dart';
import 'package:phone_biography/data/fact_source.dart';
import 'package:phone_biography/data/story_archive.dart';
import 'package:phone_biography/main.dart';
import 'package:phone_biography/ui/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_fact_source.dart';
import 'helpers/in_memory_secure_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The app samples these once at boot. Without a handler a MethodChannel
    // call never completes in a widget test, so provide deterministic values.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.phonebiography/facts'),
          (call) async {
            return switch (call.method) {
              'hasUsageAccess' => false,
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

  testWidgets('app shell renders', (tester) async {
    await tester.pumpWidget(
      PhoneBiographyApp(
        credentials: ApiCredentialStore(
          store: InMemorySecureStore()
            ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
        ),
      ),
    );
    expect(find.byType(MaterialApp), findsOneWidget);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme, same(AppTheme.dark));
  });

  testWidgets('wired app starts on onboarding or story page', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      PhoneBiographyApp(
        credentials: ApiCredentialStore(
          store: InMemorySecureStore()
            ..values[ApiCredentialStore.apiKeyKey] = 'sk-test',
        ),
        repository: FactRepository(FakeFactSource()),
        archive: StoryArchive(await SharedPreferences.getInstance()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.text('Welcome'), findsOneWidget);
  });
}
