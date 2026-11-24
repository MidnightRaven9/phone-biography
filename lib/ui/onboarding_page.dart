import 'package:material_ui/material_ui.dart';

import '../data/method_channel_fact_source.dart';
import '../data/settings_store.dart';
import '../domain/tone.dart';
import 'mobile_data_confirmation.dart';

/// First-run screen: explains usage access, lets the owner choose the
/// narrator's voice, and records an explicit model-download answer.
///
/// No download is started here. Task 12 owns the actual download; this page
/// only persists the consent decision that authorises it.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    required this.settings,
    required this.factSource,
    required this.onFinished,
    super.key,
  });

  final SettingsStore settings;
  final MethodChannelFactSource factSource;
  final VoidCallback onFinished;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late Tone _tone;
  bool _consent = false;
  bool _consentAnswered = false;
  bool _anyNetwork = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tone = SettingsStore.defaultTone;
    _consentAnswered = widget.settings.hasModelConsentAnswer;
    _load();
  }

  Future<void> _load() async {
    final tone = await widget.settings.loadTone();
    final consent = await widget.settings.loadModelConsent();
    final anyNetwork = await widget.settings.loadDownloadOnAnyNetwork();
    if (!mounted) return;
    setState(() {
      _tone = tone;
      _consent = consent;
      _anyNetwork = anyNetwork;
    });
  }

  Future<void> _setTone(Tone tone) async {
    await widget.settings.saveTone(tone);
    if (!mounted) return;
    setState(() => _tone = tone);
  }

  Future<void> _setConsent(bool consent) async {
    await widget.settings.saveModelConsent(consent);
    if (!mounted) return;
    setState(() {
      _consent = consent;
      _consentAnswered = true;
    });
  }

  /// Persists the network choice. The warning is shown on every attempt to
  /// switch from Wi-Fi only until the owner confirms; cancelling leaves both
  /// the stored value and the chip on Wi-Fi only.
  Future<void> _setNetwork(bool anyNetwork) async {
    if (anyNetwork && !_anyNetwork && !await confirmMobileData(context)) {
      return;
    }
    await widget.settings.saveDownloadOnAnyNetwork(anyNetwork);
    if (!mounted) return;
    setState(() => _anyNetwork = anyNetwork);
  }

  Future<void> _openUsageSettings() async {
    setState(() => _busy = true);
    try {
      await widget.factSource.openUsageSettings();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Persists the completion flag before handing control back to the shell.
  ///
  /// Task 12 gates both routing and the one-time model download on
  /// `onboardingComplete && consentAnswered`, so pressing Continue is what
  /// makes the app leave onboarding — answering the consent chip alone is not.
  Future<void> _finish() async {
    setState(() => _busy = true);
    try {
      await widget.settings.saveOnboardingComplete(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    widget.onFinished();
  }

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
                'Every night your phone writes a short, first-person story '
                'about its day. It all happens on this device.',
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
                'Writing model',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'A small on-device model writes the stories (about 500 MB). '
                'It downloads only with your consent; choose the network below.',
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Allow download'),
                    selected: _consentAnswered && _consent,
                    onSelected: (_) => _setConsent(true),
                  ),
                  ChoiceChip(
                    label: const Text('Skip download'),
                    selected: _consentAnswered && !_consent,
                    onSelected: (_) => _setConsent(false),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('Wi-Fi only'),
                    selected: !_anyNetwork,
                    onSelected: (_) => _setNetwork(false),
                  ),
                  ChoiceChip(
                    label: const Text('Any network'),
                    selected: _anyNetwork,
                    onSelected: (_) => _setNetwork(true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: !_consentAnswered || _busy ? null : _finish,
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
