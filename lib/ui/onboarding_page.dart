import 'package:material_ui/material_ui.dart';

import '../data/api_credential_store.dart';
import '../data/method_channel_fact_source.dart';
import '../data/settings_store.dart';
import '../domain/tone.dart';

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
    final key = await widget.credentials.loadKey();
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
  Future<void> _finish() async {
    setState(() => _busy = true);
    try {
      final key = _apiKeyController.text.trim();
      if (key.isNotEmpty) {
        await widget.credentials.saveKey(key);
      }
      await widget.settings.saveOnboardingComplete(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    widget.onFinished();
  }

  /// Continue unlocks with a saved key or a freshly typed key; it stays
  /// disabled only when both are absent.
  bool get _canContinue =>
      _hasSavedKey || _apiKeyController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Welcome')),
      body: SafeArea(
        // Kept compact so every decision is at most one short scroll away on
        // a small screen.
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Phone Biography',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'Every night your phone gathers a few rough details about its '
                'day and turns them into a short, first-person story. Writing '
                'happens online.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Usage access',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Lets the app count screen pickups. No app content, exact '
                'times or places are kept. Denying it just leaves fewer '
                'details for the story.',
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _busy ? null : _openUsageSettings,
                icon: const Icon(Icons.settings),
                label: const Text('Open usage settings'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Voice',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              _ToneSelector(tone: _tone, onChanged: _setTone),
              const SizedBox(height: 12),
              const Text(
                'Story service',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Stories are written online by OpenRouter. Only sanitized '
                'counts and rough context are sent. Your API key stays on '
                'this device.',
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _apiKeyController,
                obscureText: _obscureKey,
                decoration: InputDecoration(
                  labelText: 'OpenRouter API key',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureKey ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () =>
                        setState(() => _obscureKey = !_obscureKey),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: (_canContinue && !_busy) ? _finish : null,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact, wrapping selector shared by onboarding and settings.
class _ToneSelector extends StatelessWidget {
  const _ToneSelector({required this.tone, required this.onChanged});

  final Tone tone;
  final ValueChanged<Tone> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: <Widget>[
        for (final option in Tone.values)
          ChoiceChip(
            label: Text(option.label),
            selected: option == tone,
            onSelected: (_) => onChanged(option),
          ),
      ],
    );
  }
}
