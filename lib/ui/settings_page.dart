import 'package:material_ui/material_ui.dart';

import '../data/settings_store.dart';
import '../data/story_archive.dart';
import '../domain/story.dart';
import '../domain/tone.dart';

/// Change the narrator voice and consent, remove the downloaded model, and
/// browse stories kept in the local-only archive.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.settings,
    required this.archive,
    required this.onDeleteModel,
    required this.hasUsageAccess,
    required this.openUsageSettings,
    super.key,
  });

  final SettingsStore settings;
  final StoryArchive archive;

  /// Seam for model deletion. Task 12 injects
  /// `ModelManager.deleteModel`; tests inject a counter.
  final Future<void> Function() onDeleteModel;

  /// Usage-access status is sampled fresh because the system screen may have
  /// been left open when the owner returns to the app.
  final Future<bool> Function() hasUsageAccess;
  final Future<void> Function() openUsageSettings;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  late Tone _tone;
  bool _consent = false;
  bool _usageAccess = false;
  bool _busy = false;
  List<Story> _stories = const <Story>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tone = SettingsStore.defaultTone;
    _load();
    _loadArchive();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    final consent = await widget.settings.loadModelConsent();
    if (!mounted) return;
    setState(() {
      _tone = tone;
      _consent = consent;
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

  Future<void> _setConsent(bool consent) async {
    await widget.settings.saveModelConsent(consent);
    if (!mounted) return;
    setState(() => _consent = consent);
  }

  Future<void> _deleteModel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onDeleteModel();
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
              'Voice',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _ToneSelector(tone: _tone, onChanged: _setTone),
            const Divider(height: 32),
            const Text(
              'Model',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SwitchListTile(
              title: const Text('Model download consent'),
              subtitle: const Text(
                'The on-device writing model is only downloaded over Wi-Fi '
                'and only after you agree.',
              ),
              value: _consent,
              onChanged: _setConsent,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _deleteModel,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete model'),
              ),
            ),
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
