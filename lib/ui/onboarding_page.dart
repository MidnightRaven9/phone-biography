import 'package:material_ui/material_ui.dart';

import '../data/api_credential_store.dart';
import '../data/method_channel_fact_source.dart';
import '../data/settings_store.dart';
import '../domain/tone.dart';
import 'app_chrome.dart';
import 'app_theme.dart';
import 'tone_selector.dart';

/// First-run screen: explains the online story service, takes the owner's
/// OpenRouter API key, lets the owner pick the narrator's voice and records
/// onboarding completion.
///
/// No local model is involved: stories are written online by OpenRouter, so
/// the only thing the owner supplies here is the API key. Continue stays
/// disabled until a key is available — either saved from a previous run or
/// typed into the field.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    required this.settings,
    required this.factSource,
    required this.credentials,
    required this.onFinished,
    super.key,
  });

  final SettingsStore settings;
  final MethodChannelFactSource factSource;
  final ApiCredentialStore credentials;
  final VoidCallback onFinished;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late Tone _tone;
  bool _busy = false;
  bool _obscureKey = true;
  bool _hasSavedKey = false;
  final TextEditingController _apiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tone = SettingsStore.defaultTone;
    _apiKeyController.addListener(_onApiKeyChanged);
    _load();
  }

  void _onApiKeyChanged() {
    // The Continue button's enabled state derives from the controller text,
    // so every edit must rebuild the page.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final tone = await widget.settings.loadTone();
    String? key;
    try {
      key = await widget.credentials.loadKey();
    } catch (_) {
      // A secure-storage read failure is treated as "no saved key"; the owner
      // can still type one, and the page must never crash on load.
      key = null;
    }
    if (!mounted) return;
    setState(() {
      _tone = tone;
      _hasSavedKey = key != null;
    });
  }

  Future<void> _setTone(Tone tone) async {
    await widget.settings.saveTone(tone);
    if (!mounted) return;
    setState(() => _tone = tone);
  }

  Future<void> _openUsageSettings() async {
    setState(() => _busy = true);
    try {
      await widget.factSource.openUsageSettings();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Persists the trimmed key when present, then marks onboarding complete
  /// before handing control back to the shell.
  ///
  /// A storage failure keeps the owner on this page with the Continue button
  /// re-enabled and a visible message; completion is never marked on failure.
  Future<void> _finish() async {
    setState(() => _busy = true);
    try {
      final key = _apiKeyController.text.trim();
      if (key.isNotEmpty) {
        await widget.credentials.saveKey(key);
      }
      await widget.settings.saveOnboardingComplete(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't save the key. Try again.")),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onFinished();
  }

  /// Continue unlocks with a saved key or a freshly typed key; it stays
  /// disabled only when both are absent.
  bool get _canContinue =>
      _hasSavedKey || _apiKeyController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const AppPageHeader(
                  eyebrow: 'PHONE BIOGRAPHY',
                  title: 'Welcome',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.gutter,
                    0,
                    AppTheme.gutter,
                    AppTheme.space10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SizedBox(height: AppTheme.space6),
                      Text(
                        'Every night your phone gathers a few rough details '
                        'about its day and turns them into a short, '
                        'first-person story. Writing happens online.',
                        style: textTheme.bodyLarge,
                      ),
                      const SizedBox(height: AppTheme.space8),
                      _step(
                        index: '01',
                        label: 'Usage access',
                        children: <Widget>[
                          Text(
                            'Lets the app count screen pickups. No app content, '
                            'exact times or places are kept. Denying it just '
                            'leaves fewer details for the story.',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppTheme.space4),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _openUsageSettings,
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 18,
                            ),
                            label: const Text('Open usage settings'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space8),
                      _step(
                        index: '02',
                        label: 'Voice',
                        children: <Widget>[
                          ToneSelector(value: _tone, onChanged: _setTone),
                        ],
                      ),
                      const SizedBox(height: AppTheme.space8),
                      _step(
                        index: '03',
                        label: 'Story service',
                        children: <Widget>[
                          Text(
                            'Stories are written online by OpenRouter. Only '
                            'sanitized counts and rough context are sent. Your '
                            'API key stays on this device.',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppTheme.space4),
                          TextField(
                            controller: _apiKeyController,
                            obscureText: _obscureKey,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: 'OpenRouter API key',
                              prefixIcon: const Icon(Icons.key_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscureKey
                                    ? 'Show API key'
                                    : 'Hide API key',
                                icon: Icon(
                                  _obscureKey
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed: () => setState(
                                  () => _obscureKey = !_obscureKey,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTheme.space4),
                          FilledButton.icon(
                            onPressed: (_canContinue && !_busy)
                                ? _finish
                                : null,
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            label: const Text('Continue'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A numbered editorial step: violet index, serif label, then its controls.
  Widget _step({
    required String index,
    required String label,
    required List<Widget> children,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.accentWash,
                borderRadius: AppRadius.controlAll,
                border: Border.all(
                  color: AppTheme.accent.withValues(alpha: 0.35),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    index,
                    style: AppType.eyebrow.copyWith(
                      color: AppTheme.accent,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppTheme.space3),
            Flexible(
              child: Text(
                label,
                style: textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.space3),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}
