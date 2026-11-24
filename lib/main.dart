import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/services.dart' show MethodChannel;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'config/model_config.dart';
import 'data/fact_source.dart';
import 'data/method_channel_fact_source.dart';
import 'data/settings_store.dart';
import 'data/story_archive.dart';
import 'domain/story.dart';
import 'domain/tone.dart';
import 'llm/litert_text_engine.dart';
import 'llm/model_manager.dart';
import 'llm/story_generator.dart';
import 'scheduler/generation_window.dart';
import 'scheduler/nightly_scheduler.dart';
import 'share/card_sharer.dart';
import 'share/story_card.dart';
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

  static const MethodChannel _channel =
      MethodChannel(notificationsChannelName);

  @override
  Future<void> requestPermission() =>
      _channel.invokeMethod<void>('requestPermission');

  @override
  Future<void> show(String title, String body) => _channel.invokeMethod<void>(
    'showStoryNotification',
    <String, Object?>{'title': title, 'body': body},
  );
}

/// Real [DownloadClient]: streams the pinned artifact with `http.Client.send`.
class _HttpDownloadClient implements DownloadClient {
  const _HttpDownloadClient();

  @override
  Stream<List<int>> download(String url, {int resumeFrom = 0}) async* {
    final uri = Uri.parse(url);
    final client = http.Client();
    try {
      final request = http.Request('GET', uri);
      if (resumeFrom > 0) {
        request.headers['Range'] = 'bytes=$resumeFrom-';
      }
      final response = await client.send(request);
      // 206 is a resumed range; 200 means the server ignored Range and sent
      // the whole artifact. Accept both so the manager's whole-file digest
      // remains the single source of truth about what gets installed.
      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.stream.drain<void>();
        throw http.ClientException(
          'Model download failed with HTTP ${response.statusCode}',
          uri,
        );
      }
      yield* response.stream;
    } finally {
      client.close();
    }
  }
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
}) async {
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
      final source = MethodChannelFactSource();
      final modelManager = ModelManager(
        client: const _HttpDownloadClient(),
        // The background job only generates stories; it never downloads.
        canDownload: () => false,
        sha256: ModelConfig.modelSha256,
      );
      await generateStoryOnce(
        repository: FactRepository(source),
        archive: StoryArchive(prefs),
        settings: SettingsStore(prefs),
        generator: StoryGenerator(LiteRTTextEngine(modelManager)),
        notifier: const _MethodChannelStoryNotifier(),
      );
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
    this.deviceState,
    this.notifier,
    this.factSource,
    this.modelManager,
    super.key,
  });

  final FactRepository? repository;
  final StoryArchive? archive;
  final SettingsStore? settings;
  final StoryGenerator? generator;
  final CardSharer? sharer;
  final Future<Map<String, dynamic>> Function()? deviceState;
  final StoryNotifier? notifier;
  final MethodChannelFactSource? factSource;
  final ModelManager? modelManager;

  @override
  State<PhoneBiographyApp> createState() => _PhoneBiographyAppState();
}

class _PhoneBiographyAppState extends State<PhoneBiographyApp> {
  bool _booting = true;
  bool _onboardingComplete = false;
  bool _consentAnswered = false;
  bool _usageAccessSettled = false;
  bool _lastIsWifi = false;
  bool _networkAllowsDownload = false;

  SettingsStore? _settings;
  FactRepository? _repository;
  StoryArchive? _archive;
  StoryGenerator? _generator;
  CardSharer? _sharer;
  MethodChannelFactSource? _factSource;
  ModelManager? _modelManager;
  StoryNotifier? _notifier;
  Future<Map<String, dynamic>> Function()? _deviceState;

  Story? _story;
  ModelStatus _modelStatus = ModelStatus.notDownloaded;
  double? _downloadProgress;
  bool _downloadCancelled = false;
  Tone? _tone;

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
    final modelManager = widget.modelManager ??
        ModelManager(
          client: const _HttpDownloadClient(),
          canDownload: () => _lastIsWifi || _networkAllowsDownload,
          sha256: ModelConfig.modelSha256,
        );
    final generator =
        widget.generator ?? StoryGenerator(LiteRTTextEngine(modelManager));
    final sharer = widget.sharer ?? const SystemCardSharer();
    final notifier = widget.notifier ?? const _MethodChannelStoryNotifier();
    final deviceState = widget.deviceState ?? source.deviceState;

    final onboardingComplete = await settings.loadOnboardingComplete();
    final consentAnswered = settings.hasModelConsentAnswer;
    final tone = await settings.loadTone();

    // Usage access is "settled" once sampled: denial degrades the story but
    // never blocks routing (spec: no all-day service, no blocking).
    try {
      await source.hasUsageAccess();
    } catch (_) {}
    await _refreshDeviceState(deviceState);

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
      _modelManager = modelManager;
      _notifier = notifier;
      _deviceState = deviceState;
      _onboardingComplete = onboardingComplete;
      _consentAnswered = consentAnswered;
      _usageAccessSettled = true;
      _story = tonight;
      _tone = tone;
      _booting = false;
    });

    await _initializeScheduler();
    // A consented install that was interrupted by cellular can finish on the
    // next launch. Consent is still explicitly re-checked before any download.
    if (onboardingComplete && consentAnswered) {
      await _startModelDownloadIfNeeded();
    }
  }

  Future<void> _refreshDeviceState(
    Future<Map<String, dynamic>> Function() deviceState,
  ) async {
    try {
      final state = await deviceState();
      _lastIsWifi = state['isWifi'] == true;
    } catch (_) {}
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
  Future<void> _generateTonight({bool force = false, bool manual = false}) async {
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
    if (settings == null || notifier == null) return;

    // Onboarding completion is the one place that asks for notification
    // permission, regardless of the download consent answer.
    try {
      await notifier.requestPermission();
    } catch (_) {}

    final completed = await settings.loadOnboardingComplete();
    final consented = await settings.loadModelConsent();
    if (!mounted) return;
    setState(() {
      _onboardingComplete = completed;
      _consentAnswered = settings.hasModelConsentAnswer;
    });

    // Never download unless consent was explicitly granted.
    if (!consented) return;
    await _startModelDownloadIfNeeded();
  }

  /// Settings persisted a new network choice. Refresh the shell's cached
  /// predicate and re-enter the download flow without waiting for a relaunch.
  Future<void> _onNetworkChoiceChanged() async {
    final settings = _settings;
    if (settings == null) return;
    final allowsDownload = await settings.loadDownloadOnAnyNetwork();
    if (!mounted) return;
    setState(() => _networkAllowsDownload = allowsDownload);
    await _startModelDownloadIfNeeded();
  }

  Future<void> _startModelDownloadIfNeeded() async {
    final settings = _settings;
    final modelManager = _modelManager;
    final deviceState = _deviceState;
    if (settings == null || modelManager == null || deviceState == null) return;
    if (!_onboardingComplete || !settings.hasModelConsentAnswer) return;
    if (!await settings.loadModelConsent()) return;
    // A choice change mid-download must not start a second byte stream.
    if (_modelStatus == ModelStatus.downloading) return;

    // Boot and onboarding refresh the stored choice here; Settings pushes it
    // through _onNetworkChoiceChanged when the owner switches chips in-session.
    _networkAllowsDownload = await settings.loadDownloadOnAnyNetwork();
    await _refreshDeviceState(deviceState);
    if (!_lastIsWifi && !_networkAllowsDownload) {
      if (mounted) setState(() => _modelStatus = ModelStatus.notDownloaded);
      return;
    }

    final ModelStatus status;
    try {
      status = await modelManager.checkSupport();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    if (status != ModelStatus.notDownloaded) {
      setState(() => _modelStatus = status);
      return;
    }

    _downloadCancelled = false;
    setState(() {
      _modelStatus = ModelStatus.downloading;
      _downloadProgress = 0;
    });
    try {
      await for (final progress in modelManager.download()) {
        if (_downloadCancelled) break;
        if (!mounted) return;
        setState(() => _downloadProgress = progress);
      }
      if (_downloadCancelled || !mounted) return;
      setState(() {
        _modelStatus = ModelStatus.ready;
        _downloadProgress = null;
      });
    } catch (_) {
      if (_downloadCancelled || !mounted) return;
      setState(() {
        _modelStatus = ModelStatus.error;
        _downloadProgress = null;
      });
    }
  }

  /// User-initiated download cancellation. The manager stops the byte stream
  /// and its `finally` removes the `.part` file; no final artifact is
  /// installed and the UI goes straight back to `notDownloaded`.
  void _cancelDownload() {
    _modelManager?.cancel();
    _downloadCancelled = true;
    if (mounted) {
      setState(() {
        _modelStatus = ModelStatus.notDownloaded;
        _downloadProgress = null;
      });
    }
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

  Future<void> _saveStory() async {
    final story = _story;
    final sharer = _sharer;
    if (story == null || sharer == null) return;
    // Render and share on the main isolate; never from the WorkManager job.
    final bytes = await renderStoryCard(story);
    await sharer.saveToGallery(bytes);
  }

  Future<void> _shareStory() async {
    final story = _story;
    final sharer = _sharer;
    if (story == null || sharer == null) return;
    final bytes = await renderStoryCard(story);
    await sharer.share(bytes);
  }

  void _openSettings(BuildContext context) {
    final settings = _settings;
    final archive = _archive;
    final modelManager = _modelManager;
    final factSource = _factSource;
    if (settings == null ||
        archive == null ||
        modelManager == null ||
        factSource == null) {
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          settings: settings,
          archive: archive,
          onDeleteModel: modelManager.deleteModel,
          hasUsageAccess: factSource.hasUsageAccess,
          openUsageSettings: factSource.openUsageSettings,
          openBatteryOptimizationSettings:
              factSource.openBatteryOptimizationSettings,
          onNetworkChoiceChanged: _onNetworkChoiceChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The Builder puts _buildHome's context inside MaterialApp, below its
    // Navigator. Passing the PhoneBiographyApp context instead makes the gear
    // tap throw "Navigator operation requested with a context that does not
    // include a Navigator" instead of opening Settings.
    return MaterialApp(
      title: 'Phone Biography',
      home: Builder(builder: _buildHome),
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
        _modelManager == null ||
        _notifier == null ||
        _deviceState == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final ready = _onboardingComplete && _consentAnswered && _usageAccessSettled;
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
            onFinished: _onOnboardingFinished,
          );

    return Column(
      children: <Widget>[
        if (_modelStatus == ModelStatus.downloading)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: LinearProgressIndicator(value: _downloadProgress),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: _cancelDownload,
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        Expanded(child: page),
      ],
    );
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
