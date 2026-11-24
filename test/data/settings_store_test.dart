import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:phone_biography/domain/tone.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('settings store persists tone', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());
    await store.saveTone(Tone.quiet);
    expect(await store.loadTone(), Tone.quiet);
  });

  test('settings store persists model consent', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());

    expect(await store.loadModelConsent(), isFalse);
    await store.saveModelConsent(true);
    expect(await store.loadModelConsent(), isTrue);
    await store.saveModelConsent(false);
    expect(await store.loadModelConsent(), isFalse);
  });

  test('tone is stored as its enum name under a stable key', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);

    await store.saveTone(Tone.sarcastic);

    expect(prefs.getString(SettingsStore.toneKey), 'sarcastic');
    expect(prefs.getString(SettingsStore.toneKey), Tone.sarcastic.name);
  });

  test('consent is stored as a bool under a stable key', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);

    await store.saveModelConsent(true);

    expect(prefs.getBool(SettingsStore.modelConsentKey), isTrue);
  });

  test('onboarding completion is a separate gate from consent', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);

    expect(await store.loadOnboardingComplete(), isFalse);
    expect(await store.isOnboarded, isFalse);

    await store.saveModelConsent(true);
    // Consent alone never counts as finished onboarding.
    expect(await store.isOnboarded, isFalse);

    await store.saveOnboardingComplete(true);
    expect(await store.loadOnboardingComplete(), isTrue);
    expect(await store.isOnboarded, isTrue);
  });

  test('the network choice defaults to Wi-Fi only', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());

    expect(await store.loadDownloadOnAnyNetwork(), isFalse);
  });

  test('an any-network choice survives a fresh store over the same prefs',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await SettingsStore(prefs).saveDownloadOnAnyNetwork(true);

    final reloaded = SettingsStore(await SharedPreferences.getInstance());
    expect(await reloaded.loadDownloadOnAnyNetwork(), isTrue);
  });

  test('a fresh store reads values written by another store instance', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await SettingsStore(prefs).saveTone(Tone.funny);
    await SettingsStore(prefs).saveModelConsent(true);

    final reloaded = SettingsStore(await SharedPreferences.getInstance());
    expect(await reloaded.loadTone(), Tone.funny);
    expect(await reloaded.loadModelConsent(), isTrue);
  });
}
