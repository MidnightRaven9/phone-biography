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

  /// SharedPreferences key holding the persistent download network choice.
  static const String downloadOnAnyNetworkKey = 'downloadOnAnyNetwork';

  /// SharedPreferences key marking that onboarding was finished.
  ///
  /// A recorded consent answer alone is not enough: the user may answer the
  /// consent chip and leave the page without pressing Continue. Routing and
  /// the one-time model download both require this flag as well.
  static const String onboardingCompleteKey = 'onboardingComplete';

  /// Voice used when no tone has been chosen yet.
  static const Tone defaultTone = Tone.honest;

  /// Consent is opt-in: an unanswered prompt means "not allowed".
  static const bool defaultModelConsent = false;

  /// Downloads stay on Wi-Fi until the owner explicitly opts into any network.
  static const bool defaultDownloadOnAnyNetwork = false;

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

  Future<bool> loadModelConsent() async =>
      prefs.getBool(modelConsentKey) ?? defaultModelConsent;

  Future<void> saveModelConsent(bool consent) =>
      prefs.setBool(modelConsentKey, consent);

  /// Whether the owner allowed the model download over any network.
  Future<bool> loadDownloadOnAnyNetwork() async =>
      prefs.getBool(downloadOnAnyNetworkKey) ?? defaultDownloadOnAnyNetwork;

  Future<void> saveDownloadOnAnyNetwork(bool anyNetwork) =>
      prefs.setBool(downloadOnAnyNetworkKey, anyNetwork);

  /// Whether the user has given an explicit answer to the consent prompt.
  ///
  /// Additive helper for onboarding: a stored `false` is a real answer and
  /// must not be re-asked on every launch, while a missing key means the
  /// onboarding gate is still open.
  bool get hasModelConsentAnswer => prefs.containsKey(modelConsentKey);

  Future<bool> loadOnboardingComplete() async =>
      prefs.getBool(onboardingCompleteKey) ?? defaultOnboardingComplete;

  Future<void> saveOnboardingComplete(bool complete) =>
      prefs.setBool(onboardingCompleteKey, complete);

  /// The full gate used by routing and the one-time download.
  ///
  /// Both flags must be present: consent without pressing Continue must never
  /// be treated as a finished onboarding.
  Future<bool> get isOnboarded async =>
      await loadOnboardingComplete() && hasModelConsentAnswer;
}
