import 'package:material_ui/material_ui.dart';

import '../data/api_credential_store.dart';
import '../data/settings_store.dart';
import '../data/story_archive.dart';
import '../domain/story.dart';
import '../domain/tone.dart';
import 'app_chrome.dart';
import 'app_theme.dart';
import 'day_label.dart';
import 'story_page.dart';
import 'tone_selector.dart';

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
    required this.onSaveStory,
    required this.onShareStory,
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

  /// Reuses the app shell's card renderer and platform sharer for an archived
  /// entry, so the selected story is the one that is saved or shared.
  final Future<void> Function(Story story) onSaveStory;
  final Future<void> Function(Story story) onShareStory;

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
    // the Settings page is the moment to re-read the grant. Stories can also
    // have been generated in the background while Settings was covered, so the
    // archive is refreshed at the same time.
    if (state == AppLifecycleState.resumed && mounted) {
      _loadUsageAccess();
      _loadArchive();
    }
  }

  Future<void> _load() async {
    final tone = await widget.settings.loadTone();
    String? key;
    try {
      key = await widget.credentials.loadKey();
    } catch (_) {
      // A secure-storage read failure is treated as "no saved key"; the page
      // still renders and the owner can save a new key.
      key = null;
    }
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't open battery settings. Try Settings > Apps > "
            'Phone Biography > Battery.',
          ),
        ),
      );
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
      // Only a successful save clears the field and reports the key as saved.
      _apiKeyController.clear();
      setState(() => _hasSavedKey = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't save the key. Try again.")),
      );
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
      body: AppBackdrop(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              AppPageHeader(
                eyebrow: 'PHONE BIOGRAPHY',
                title: 'Settings',
                leading: TextButton.icon(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Back'),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.gutter,
                    AppTheme.space5,
                    AppTheme.gutter,
                    AppTheme.space10,
                  ),
                  children: <Widget>[
                    _section(
                      'Usage access',
                      children: <Widget>[
                        StatusLine(
                          text: _usageAccess
                              ? 'On. Screen pickups can add detail to your stories.'
                              : 'Off. Stories still work with the remaining facts.',
                          active: _usageAccess,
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
                    const SizedBox(height: AppTheme.space4),
                    _section(
                      'Battery',
                      children: <Widget>[
                        Text(
                          'Doze can delay the nightly story on an unplugged '
                          "phone. This opens this app's battery settings; "
                          'choose Unrestricted for the most reliable timing.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppTheme.space4),
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : _openBatteryOptimizationSettings,
                          icon: const Icon(Icons.battery_saver_rounded, size: 18),
                          label: const Text('Battery reliability'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.space4),
                    _section(
                      'Voice',
                      children: <Widget>[
                        ToneSelector(value: _tone, onChanged: _setTone),
                      ],
                    ),
                    const SizedBox(height: AppTheme.space4),
                    _section(
                      'Story service',
                      children: <Widget>[
                        StatusLine(
                          text: _hasSavedKey
                              ? 'API key saved'
                              : 'No API key saved',
                          active: _hasSavedKey,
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
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.space4),
                        FilledButton(
                          onPressed:
                              (_busy || _apiKeyController.text.trim().isEmpty)
                              ? null
                              : _saveKey,
                          child: const Text('Save key'),
                        ),
                        if (_hasSavedKey) ...<Widget>[
                          const SizedBox(height: AppTheme.space1),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _busy ? null : _removeKey,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Remove key'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.danger,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppTheme.space4),
                    _section(
                      'Past stories',
                      children: <Widget>[
                        if (_stories.isEmpty)
                          Text(
                            'No saved stories yet.',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (var i = 0; i < _stories.length; i++)
                                ...<Widget>[
                                  if (i > 0) const Hairline(),
                                  _storyRow(_stories[i]),
                                ],
                            ],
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
    );
  }

  Widget _section(String label, {required List<Widget> children}) {
    return AppPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionLabel(label: label),
          const SizedBox(height: AppTheme.space4),
          ...children,
        ],
      ),
    );
  }

  Future<void> _openStory(Story story) async {
    // Key removal and other Settings writes own the route stack while they
    // run; opening a reader then would race the shell's unwind to key setup.
    if (_busy) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => StoryPage(
          story: story,
          fromArchive: true,
          onSave: () => widget.onSaveStory(story),
          onShare: () => widget.onShareStory(story),
          onBack: () {
            Navigator.of(routeContext).maybePop();
          },
        ),
      ),
    );
  }

  /// One archive entry: an editorial title over its date, voice and word
  /// count, with a chevron that opens the full story.
  Widget _storyRow(Story story) {
    final textTheme = Theme.of(context).textTheme;
    final title = story.title.trim().isEmpty
        ? longDayLabel(story.dayKey)
        : story.title;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => _openStory(story),
        borderRadius: AppRadius.controlAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.space3),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontFamily: AppTheme.displayFont,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppTheme.space1),
                    Text(
                      '${shortDayLabel(story.dayKey)} · ${story.tone.label} · '
                      '${story.wordCount} words',
                      style: AppType.metadata,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTheme.space3),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
