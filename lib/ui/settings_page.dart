import 'package:material_ui/material_ui.dart';

import '../data/api_credential_store.dart';
import '../data/settings_store.dart';
import '../data/story_archive.dart';
import '../domain/story.dart';
import '../domain/tone.dart';

/// Change the narrator voice, manage the online story service API key, and
/// browse stories kept in the local-only archive.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.settings,
    required this.archive,
    required this.credentials,
    required this.hasUsageAccess,
    required this.openUsageSettings,
    required this.openBatteryOptimizationSettings,
    required this.onApiKeyRemoved,
    super.key,
  });

  final SettingsStore settings;
  final StoryArchive archive;
  final ApiCredentialStore credentials;

  /// Usage-access status is sampled fresh because the system screen may have
  /// been left open when the owner returns to the app.
  final Future<bool> Function() hasUsageAccess;
  final Future<void> Function() openUsageSettings;

  /// Seam for the Android battery-optimization prompt; declining is safe and
  /// never disables story generation.
  final Future<void> Function() openBatteryOptimizationSettings;

  /// Notifies the app shell after the owner removed the API key, so the shell
  /// can drop back into key setup without crashing.
  final Future<void> Function() onApiKeyRemoved;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  late Tone _tone;
  bool _usageAccess = false;
  bool _busy = false;
  bool _obscureKey = true;
  bool _hasSavedKey = false;
  final TextEditingController _apiKeyController = TextEditingController();
  List<Story> _stories = const <Story>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tone = SettingsStore.defaultTone;
    _apiKeyController.addListener(_onApiKeyChanged);
    _load();
    _loadArchive();
  }

  void _onApiKeyChanged() {
    // The Save/Remove key controls derive from the controller text, so every
    // edit must rebuild the page.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The system usage-access screen lives outside this app, so returning to
    // the Settings page is the moment to re-read the grant.
    if (state == AppLifecycleState.resumed && mounted) _loadUsageAccess();
  }

  Future<void> _load() async {
    final tone = await widget.settings.loadTone();
    final key = await widget.credentials.loadKey();
    if (!mounted) return;
    setState(() {
      _tone = tone;
      _hasSavedKey = key != null;
    });
    await _loadUsageAccess();
  }

  Future<void> _loadUsageAccess() async {
    final granted = await widget.hasUsageAccess();
    if (!mounted) return;
    setState(() => _usageAccess = granted);
  }

  Future<void> _openUsageSettings() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.openUsageSettings();
      await _loadUsageAccess();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openBatteryOptimizationSettings() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.openBatteryOptimizationSettings();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadArchive() async {
    final stories = await widget.archive.all();
    if (!mounted) return;
    setState(() => _stories = stories);
  }

  Future<void> _setTone(Tone tone) async {
    await widget.settings.saveTone(tone);
    if (!mounted) return;
    setState(() => _tone = tone);
  }

  Future<void> _saveKey() async {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.credentials.saveKey(key);
      if (!mounted) return;
      setState(() => _hasSavedKey = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeKey() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.credentials.clearKey();
      if (!mounted) return;
      setState(() => _hasSavedKey = false);
      await widget.onApiKeyRemoved();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const Text(
              'Usage access',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _usageAccess
                  ? 'On. Screen pickups can add detail to your stories.'
                  : 'Off. Stories still work with the remaining facts.',
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _openUsageSettings,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Open usage settings'),
            ),
            const Divider(height: 32),
            const Text(
              'Doze can delay the nightly story on an unplugged phone. '
              "This opens Android's battery prompt; declining is safe.",
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _openBatteryOptimizationSettings,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Battery reliability'),
            ),
            const Divider(height: 32),
            const Text(
              'Voice',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _ToneSelector(tone: _tone, onChanged: _setTone),
            const Divider(height: 32),
            const Text(
              'Story service',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(_hasSavedKey ? 'API key saved' : 'No API key saved'),
            const SizedBox(height: 8),
            TextField(
              controller: _apiKeyController,
              obscureText: _obscureKey,
              decoration: InputDecoration(
                labelText: 'OpenRouter API key',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureKey ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: (_busy || _apiKeyController.text.trim().isEmpty)
                    ? null
                    : _saveKey,
                icon: const Icon(Icons.save),
                label: const Text('Save key'),
              ),
            ),
            if (_hasSavedKey) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _busy ? null : _removeKey,
                  child: const Text('Remove key'),
                ),
              ),
            ],
            const Divider(height: 32),
            const Text(
              'Past stories',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (_stories.isEmpty)
              const Text('No saved stories yet.')
            else
              for (final story in _stories)
                ListTile(
                  leading: const Icon(Icons.auto_stories),
                  title: Text(story.dayKey),
                  subtitle: Text(
                    '${story.tone.label} - ${story.wordCount} words',
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// Wrapping tone chips, kept local to this page so both screens can offer the
/// same four v1 voices without a new public type.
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
