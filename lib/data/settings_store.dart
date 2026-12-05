import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tone.dart';

/// Persists the small set of user choices the app needs across launches.
///
/// The tone is stored as the [Tone] enum **name** (for example `quiet`) under a
/// stable SharedPreferences key, so a future reordering of the enum cannot
/// silently change stored preferences. The OpenRouter API key is deliberately
/// not stored here; it lives in the platform secure store.
class SettingsStore {
  SettingsStore(this.prefs);

  /// SharedPreferences key holding [Tone.name].
  static const String toneKey = 'tone';

  /// SharedPreferences key marking that onboarding was finished.
  static const String onboardingCompleteKey = 'onboardingComplete';

  /// SharedPreferences key marking that the one-time legacy model cleanup has
  /// completed.
  static const String legacyCleanupCompleteKey = 'legacyCleanupComplete';

  /// Voice used when no tone has been chosen yet.
  static const Tone defaultTone = Tone.honest;

  /// A fresh install has not completed onboarding yet.
  static const bool defaultOnboardingComplete = false;

  final SharedPreferences prefs;

  Future<Tone> loadTone() async {
    final name = prefs.getString(toneKey);
    if (name == null) return defaultTone;
    for (final tone in Tone.values) {
      if (tone.name == name) return tone;
    }
    return defaultTone;
  }

  Future<void> saveTone(Tone tone) => prefs.setString(toneKey, tone.name);

  Future<bool> loadOnboardingComplete() async =>
      prefs.getBool(onboardingCompleteKey) ?? defaultOnboardingComplete;

  Future<void> saveOnboardingComplete(bool complete) =>
      prefs.setBool(onboardingCompleteKey, complete);

  /// Whether the one-time legacy model cleanup has run to completion.
  Future<bool> loadLegacyCleanupComplete() async =>
      prefs.getBool(legacyCleanupCompleteKey) ?? false;

  Future<void> saveLegacyCleanupComplete(bool complete) =>
      prefs.setBool(legacyCleanupCompleteKey, complete);

  /// Whether onboarding finished.
  ///
  /// Completion alone is the gate. The API key has its own secure store, so a
  /// missing key is handled by the shell rather than re-opening onboarding.
  Future<bool> get isOnboarded => loadOnboardingComplete();
}
