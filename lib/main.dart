import 'dart:async' show unawaited;
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/services.dart' show MethodChannel;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'data/api_credential_store.dart';
import 'data/fact_source.dart';
import 'data/legacy_model_cleanup.dart';
import 'data/method_channel_fact_source.dart';
import 'data/settings_store.dart';
import 'data/story_archive.dart';
import 'domain/story.dart';
import 'domain/tone.dart';
import 'llm/openrouter_text_engine.dart';
import 'llm/story_generator.dart';
import 'scheduler/generation_window.dart';
import 'scheduler/nightly_scheduler.dart';
import 'share/card_sharer.dart';
import 'share/story_card.dart';
import 'ui/app_theme.dart';
import 'ui/loading_page.dart';
import 'ui/onboarding_page.dart';
import 'ui/settings_page.dart';
import 'ui/story_page.dart';

/// Channel name shared with the Android plugin. The pairing is guarded by a
/// test that reads both the Dart constant and the Kotlin registration source.
const String notificationsChannelName = 'com.phonebiography/notifications';

void main() {
  runApp(const PhoneBiographyApp());
}

/// Injectable notification seam. The concrete implementation below is private;
/// this interface exists only so the app shell can accept a test double.
abstract class StoryNotifier {
  Future<void> requestPermission();
  Future<void> show(String title, String body);
}

/// Tiny native-side notifier: one channel, one auto-cancelled "story ready"
/// notification, one permission ask. No foreground service or error notices.
class _MethodChannelStoryNotifier implements StoryNotifier {
  const _MethodChannelStoryNotifier();

  static const MethodChannel _channel = MethodChannel(notificationsChannelName);

  @override
  Future<void> requestPermission() =>
      _channel.invokeMethod<void>('requestPermission');

  @override
  Future<void> show(String title, String body) => _channel.invokeMethod<void>(
    'showStoryNotification',
    <String, Object?>{'title': title, 'body': body},
  );
}

/// One generation attempt, shared by the scheduler, manual retry and the
/// background isolate. Every decision uses the device-local clock, and the
/// archive idempotency key is always the day key returned by the facts source.
///
/// [force] bypasses only the one-story-per-day idempotency gate, for a
/// user-initiated tone rewrite that deliberately overwrites tonight's story.
/// [manual] bypasses the 22:00 start gate for a user-initiated retry, but
/// still respects idempotency unless [force] is set.
/// The background scheduler leaves both false. Quiet days are no longer
/// skipped: [StoryGenerator] always attempts a story and uses the quiet-day
/// prompt when no narrative facts were recorded.
///
/// Public so the whole gate/skip/notify sequence can be tested with seams;
/// [clock] is injectable only to make time-dependent gate tests deterministic.
Future<void> generateStoryOnce({
  required FactRepository repository,
  required StoryArchive archive,
  required SettingsStore settings,
  required StoryGenerator generator,
  required StoryNotifier notifier,
  DateTime Function()? clock,
  bool force = false,
  bool manual = false,
  required bool hasApiKey,
}) async {
  // No key: never call the engine. Missing-key nights stay quiet and are not
  // archived, exactly like a failed generation.
  if (!hasApiKey) return;
  final now = (clock ?? DateTime.now)();
  final facts = await repository.collectForDate(now);
  final dayKey = facts.dayKey;
  final alreadyGenerated = await archive.forDay(dayKey) != null;

  final gateAllows = shouldGenerateNow(
    now: now,
    alreadyGenerated: alreadyGenerated && !force,
  );
  if (!manual && !gateAllows) return;
  if (manual && alreadyGenerated && !force) return;

  final tone = await settings.loadTone();
  final story = await generator.generate(facts: facts, tone: tone, now: now);
  if (story == null) {
    // Sparse day, validation failure or engine error: skip quietly. There is
    // deliberately no error notification and no archive write here.
    return;
  }

  // Sequential awaits: the one story per local day cannot race another write.
  await archive.save(story);
  try {
    await notifier.show(
      'Your story is ready',
      '${story.title} - open Phone Biography to read it.',
    );
  } catch (error, stack) {
    // Lightweight diagnostic only: a notification failure must not undo an
    // already archived story, and no user-facing error notification is sent.
    debugPrint('PhoneBiography: story notification failed: $error\n$stack');
  }
}

/// Background entry point for WorkManager.
///
/// A headless engine has no main-isolate state, so dependencies are rebuilt
/// here and Flutter plugins are registered before any channel call. This job
/// only saves a story; card rendering, gal and share_plus stay on the main
/// isolate. The two app-local channels come from `PhoneBiographyChannelsPlugin`,
/// which the generated registrant attaches to every engine, including this one.
@pragma('vm:entry-point')
void _nightlyCallbackDispatcher() {
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((taskName, inputData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final credentials = ApiCredentialStore();
      final key = await credentials.loadKey();
      // No key means no story tonight: succeed quietly and let the periodic
      // interval supply the next attempt inside the window.
      if (key == null) {
        return true;
      }
      final client = http.Client();
      try {
        final generator = StoryGenerator(
          OpenRouterTextEngine(client: client, credentials: credentials),
        );
        await generateStoryOnce(
          repository: FactRepository(MethodChannelFactSource()),
          archive: StoryArchive(prefs),
          settings: SettingsStore(prefs),
          generator: generator,
          notifier: const _MethodChannelStoryNotifier(),
          hasApiKey: true,
        );
      } finally {
        client.close();
      }
      // "Not due" and "skipped quietly" are both successful checks; the
      // periodic interval supplies the next attempt inside the window.
      return true;
    } catch (error, stack) {
      // WorkManager only sees a bool. Leave a diagnostic in the log so a real
      // cold-engine or inference failure is observable without an error notice.
      debugPrint('PhoneBiography: nightly generation failed: $error\n$stack');
      return false;
    }
  });
}

/// Wired app shell. All dependencies are optional so tests can inject fakes;
/// `main()` keeps using the `const PhoneBiographyApp()` form.
class PhoneBiographyApp extends StatefulWidget {
  const PhoneBiographyApp({
    this.repository,
    this.archive,
    this.settings,
    this.generator,
    this.sharer,
    this.notifier,
    this.factSource,
    this.credentials,
    super.key,
  });

  final FactRepository? repository;
  final StoryArchive? archive;
  final SettingsStore? settings;
  final StoryGenerator? generator;
  final CardSharer? sharer;
  final StoryNotifier? notifier;
  final MethodChannelFactSource? factSource;
  final ApiCredentialStore? credentials;

  @override
  State<PhoneBiographyApp> createState() => _PhoneBiographyAppState();
}

class _PhoneBiographyAppState extends State<PhoneBiographyApp> {
  bool _booting = true;
  bool _onboardingComplete = false;
  bool _hasApiKey = false;
  bool _usageAccessSettled = false;

  SettingsStore? _settings;
  FactRepository? _repository;
  StoryArchive? _archive;
  StoryGenerator? _generator;
  CardSharer? _sharer;
  MethodChannelFactSource? _factSource;
  ApiCredentialStore? _credentials;
  StoryNotifier? _notifier;

  Story? _story;
  Tone? _tone;
  BuildContext? _settingsEntryContext;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final prefs = await SharedPreferences.getInstance();
    final source = widget.factSource ?? MethodChannelFactSource();
    final settings = widget.settings ?? SettingsStore(prefs);
    final archive = widget.archive ?? StoryArchive(prefs);
    final repository = widget.repository ?? FactRepository(source);
    final credentials = widget.credentials ?? ApiCredentialStore();
    final generator =
        widget.generator ??
        StoryGenerator(
          OpenRouterTextEngine(client: http.Client(), credentials: credentials),
        );
    final sharer = widget.sharer ?? const SystemCardSharer();
    final notifier = widget.notifier ?? const _MethodChannelStoryNotifier();

    // One-time best-effort cleanup of artifacts left behind by installs that
    // shipped the retired on-device model path. Never blocks boot; the
    // completion flag is only written after a pass that did not throw.
    unawaited(runLegacyModelCleanupOnce(settings: settings));

    final onboardingComplete = await settings.loadOnboardingComplete();
    final tone = await settings.loadTone();
    String? key;
    try {
      key = await credentials.loadKey();
    } catch (_) {
      key = null;
    }

    // Usage access is "settled" once sampled: denial degrades the story but
    // never blocks routing (spec: no all-day service, no blocking).
    try {
      await source.hasUsageAccess();
    } catch (_) {}

    Story? tonight;
    final dayKey = _localDayKey(DateTime.now());
    for (final candidate in await archive.all()) {
      if (candidate.dayKey == dayKey) {
        tonight = candidate;
        break;
      }
    }

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _repository = repository;
      _archive = archive;
      _generator = generator;
      _sharer = sharer;
      _factSource = source;
      _credentials = credentials;
      _notifier = notifier;
      _onboardingComplete = onboardingComplete;
      _hasApiKey = key != null;
      _usageAccessSettled = true;
      _story = tonight;
      _tone = tone;
      _booting = false;
    });

    await _initializeScheduler();
  }

  Future<void> _initializeScheduler() async {
    // WorkManager retains the dispatcher handle; the scheduler itself need not
    // be kept alive on the main isolate.
    final scheduler = NightlyScheduler(
      () => _generateTonight(),
      callbackDispatcher: _nightlyCallbackDispatcher,
    );
    try {
      await scheduler.initialize();
      await scheduler.scheduleDaily();
    } catch (_) {
      // Hosts and widget tests have no WorkManager plugin; the shell still
      // renders and manual retry remains available.
    }
  }

  /// Shared by the nightly scheduler, the StoryPage "Try again" button and
  /// the tone rewrite action. Only user-initiated calls set [manual] or
  /// [force]; the scheduler always calls with the defaults.
  Future<void> _generateTonight({
    bool force = false,
    bool manual = false,
  }) async {
    final repository = _repository;
    final archive = _archive;
    final settings = _settings;
    final generator = _generator;
    final notifier = _notifier;
    if (repository == null ||
        archive == null ||
        settings == null ||
        generator == null ||
        notifier == null) {
      return;
    }
    try {
      await generateStoryOnce(
        repository: repository,
        archive: archive,
        settings: settings,
        generator: generator,
        notifier: notifier,
        force: force,
        manual: manual,
        hasApiKey: _hasApiKey,
      );
    } catch (_) {
      // Best-effort generation: no error notification on failure.
    }
    final latest = await archive.all();
    final dayKey = _localDayKey(DateTime.now());
    for (final candidate in latest) {
      if (candidate.dayKey == dayKey) {
        if (mounted) setState(() => _story = candidate);
        return;
      }
    }
  }

  Future<void> _onOnboardingFinished() async {
    final settings = _settings;
    final notifier = _notifier;
    final credentials = _credentials;
    if (settings == null || notifier == null) return;

    // Onboarding completion is the one place that asks for notification
    // permission, regardless of the story service state.
    try {
      await notifier.requestPermission();
    } catch (_) {}

    final completed = await settings.loadOnboardingComplete();
    String? key;
    if (credentials != null) {
      try {
        key = await credentials.loadKey();
      } catch (_) {
        // A failed re-read must not strand the shell: treat it as no key, but
        // keep the completion state so routing still settles.
        key = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _onboardingComplete = completed;
      _hasApiKey = key != null;
    });
  }

  /// Rebuilds tonight's story in the voice currently stored in settings.
  /// Unlike the nightly job this is user-initiated, so it bypasses both the
  /// one-story-per-day and the 22:00 start gates; quiet days get a story too.
  Future<void> _rewriteTonight() async {
    final settings = _settings;
    if (settings == null) return;
    final tone = await settings.loadTone();
    if (!mounted) return;
    setState(() => _tone = tone);
    await _generateTonight(force: true, manual: true);
  }

  Future<void> _saveStoryFor(Story story) async {
    final sharer = _sharer;
    if (sharer == null) return;
    // Render and share on the main isolate; never from the WorkManager job.
    final bytes = await renderStoryCard(story);
    await sharer.saveToGallery(bytes);
  }

  Future<void> _shareStoryFor(Story story) async {
    final sharer = _sharer;
    if (sharer == null) return;
    final bytes = await renderStoryCard(story);
    await sharer.share(bytes);
  }

  Future<void> _saveStory() async {
    final story = _story;
    if (story != null) await _saveStoryFor(story);
  }

  Future<void> _shareStory() async {
    final story = _story;
    if (story != null) await _shareStoryFor(story);
  }

  Future<void> _openSettings(BuildContext context) async {
    final settings = _settings;
    final archive = _archive;
    final factSource = _factSource;
    final credentials = _credentials;
    if (settings == null ||
        archive == null ||
        factSource == null ||
        credentials == null) {
      return;
    }
    _settingsEntryContext = context;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          settings: settings,
          archive: archive,
          credentials: credentials,
          hasUsageAccess: factSource.hasUsageAccess,
          openUsageSettings: factSource.openUsageSettings,
          openBatteryOptimizationSettings:
              factSource.openBatteryOptimizationSettings,
          onApiKeyRemoved: _onApiKeyRemoved,
          onSaveStory: _saveStoryFor,
          onShareStory: _shareStoryFor,
        ),
      ),
    );
    // A voice change made in Settings must be reflected in the shell as soon
    // as the route pops; the story page would otherwise show a stale choice.
    if (!mounted) return;
    final tone = await settings.loadTone();
    if (mounted) setState(() => _tone = tone);
  }

  /// Key removal in Settings: drop the shell into key setup again without
  /// crashing. The popped route reveals the onboarding/key-setup screen.
  Future<void> _onApiKeyRemoved() async {
    if (mounted) {
      setState(() => _hasApiKey = false);
    }
    final entryContext = _settingsEntryContext;
    if (entryContext != null && mounted) {
      // Key setup is the home route. Unwind every pushed screen, not just the
      // topmost one, so a reader opened from Settings can never be left over
      // onboarding without a key.
      Navigator.of(entryContext).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    // The Builder puts _buildHome's context inside MaterialApp, below its
    // Navigator. Passing the PhoneBiographyApp context instead makes the gear
    // tap throw "Navigator operation requested with a context that does not
    // include a Navigator" instead of opening Settings.
    return MaterialApp(
      title: 'Phone Biography',
      theme: AppTheme.dark,
      home: Builder(builder: _buildHome),
      builder: (context, child) =>
          AppSystemBars(child: child ?? const SizedBox.shrink()),
    );
  }

  Widget _buildHome(BuildContext context) {
    if (_booting ||
        _settings == null ||
        _repository == null ||
        _archive == null ||
        _generator == null ||
        _sharer == null ||
        _factSource == null ||
        _credentials == null ||
        _notifier == null) {
      return const LoadingPage();
    }

    final ready = _onboardingComplete && _hasApiKey && _usageAccessSettled;
    final Widget page = ready
        ? StoryPage(
            story: _story,
            onRetry: () => _generateTonight(manual: true),
            onSave: _saveStory,
            onShare: _shareStory,
            onSettings: () => _openSettings(context),
            currentTone: _tone,
            onToneChanged: (tone) async {
              await _settings!.saveTone(tone);
              if (mounted) setState(() => _tone = tone);
            },
            onRewrite: _rewriteTonight,
          )
        : OnboardingPage(
            settings: _settings!,
            factSource: _factSource!,
            credentials: _credentials!,
            onFinished: _onOnboardingFinished,
          );

    return Column(children: <Widget>[Expanded(child: page)]);
  }
}

/// Device-local `yyyy-MM-dd` used only to pick tonight's story for display.
/// Generation idempotency always uses `DayFacts.dayKey` from the facts source.
String _localDayKey(DateTime date) {
  final local = date.isUtc ? date.toLocal() : date;
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
