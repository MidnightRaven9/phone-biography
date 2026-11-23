import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tone.dart';

/// Persists the small set of user choices the app needs across launches.
///
/// The tone is stored as the [Tone] enum **name** (for example `quiet`) and
/// model consent as a bool, each under a stable SharedPreferences key, so a
/// future reordering of the enum cannot silently change stored preferences.
class SettingsStore {
  SettingsStore(this.prefs);

  /// SharedPreferences key holding [Tone.name].
  static const String toneKey = 'tone';

  /// SharedPreferences key holding the explicit model-download answer.
  static const String modelConsentKey = 'modelConsent';

  /// Voice used when no tone has been chosen yet.
  static const Tone defaultTone = Tone.honest;

  /// Consent is opt-in: an unanswered prompt means "not allowed".
  static const bool defaultModelConsent = false;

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

  Future<bool> loadModelConsent() async =>
      prefs.getBool(modelConsentKey) ?? defaultModelConsent;

  Future<void> saveModelConsent(bool consent) =>
      prefs.setBool(modelConsentKey, consent);

  /// Whether the user has given an explicit answer to the consent prompt.
  ///
  /// Additive helper for onboarding: a stored `false` is a real answer and
  /// must not be re-asked on every launch, while a missing key means the
  /// onboarding gate is still open.
  bool get hasModelConsentAnswer => prefs.containsKey(modelConsentKey);
}
