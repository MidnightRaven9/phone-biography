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

  test('tone is stored as its enum name under a stable key', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);

    await store.saveTone(Tone.sarcastic);

    expect(prefs.getString(SettingsStore.toneKey), 'sarcastic');
    expect(prefs.getString(SettingsStore.toneKey), Tone.sarcastic.name);
  });

  test('onboarding completion is independent of the API key', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());

    expect(await store.loadOnboardingComplete(), isFalse);
    expect(await store.isOnboarded, isFalse);

    await store.saveOnboardingComplete(true);
    expect(await store.isOnboarded, isTrue);
  });

  test('a fresh store reads values written by another store instance', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await SettingsStore(prefs).saveTone(Tone.funny);

    final reloaded = SettingsStore(await SharedPreferences.getInstance());
    expect(await reloaded.loadTone(), Tone.funny);
  });
}
