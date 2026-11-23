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
  Stream<List<int>> download(String url) async* {
    final uri = Uri.parse(url);
    final client = http.Client();
    try {
      final response = await client.send(http.Request('GET', uri));
      if (response.statusCode != 200) {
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
/// Public so the whole gate/skip/notify sequence can be tested with seams;
/// [clock] is injectable only to make time-dependent gate tests deterministic.
Future<void> generateStoryOnce({
  required FactRepository repository,
  required StoryArchive archive,
  required SettingsStore settings,
  required StoryGenerator generator,
  required Future<Map<String, dynamic>> Function() deviceState,
  required StoryNotifier notifier,
  DateTime Function()? clock,
}) async {
  final now = (clock ?? DateTime.now)();
  final facts = await repository.collectForDate(now);
  final dayKey = facts.dayKey;
  final alreadyGenerated = await archive.forDay(dayKey) != null;
  final state = await deviceState();

  if (!shouldGenerateNow(
    now: now,
    isCharging: state['isCharging'] == true,
    isIdle: state['isIdle'] == true,
    alreadyGenerated: alreadyGenerated,
  )) {
    return;
  }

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
      final state = await source.deviceState();
      final modelManager = ModelManager(
        client: const _HttpDownloadClient(),
        isWifi: () => state['isWifi'] == true,
        sha256: ModelConfig.modelSha256,
      );
      await generateStoryOnce(
        repository: FactRepository(source),
        archive: StoryArchive(prefs),
        settings: SettingsStore(prefs),
        generator: StoryGenerator(LiteRTTextEngine(modelManager)),
        deviceState: source.deviceState,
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
          isWifi: () => _lastIsWifi,
          sha256: ModelConfig.modelSha256,
        );
    final generator =
        widget.generator ?? StoryGenerator(LiteRTTextEngine(modelManager));
    final sharer = widget.sharer ?? const SystemCardSharer();
    final notifier = widget.notifier ?? const _MethodChannelStoryNotifier();
    final deviceState = widget.deviceState ?? source.deviceState;

    final onboardingComplete = await settings.loadOnboardingComplete();
    final consentAnswered = settings.hasModelConsentAnswer;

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
      _generateTonight,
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

  /// Shared by the nightly scheduler and the StoryPage "Try again" button.
  Future<void> _generateTonight() async {
    final repository = _repository;
    final archive = _archive;
    final settings = _settings;
    final generator = _generator;
    final deviceState = _deviceState;
    final notifier = _notifier;
    if (repository == null ||
        archive == null ||
        settings == null ||
        generator == null ||
        deviceState == null ||
        notifier == null) {
      return;
    }
    try {
      await generateStoryOnce(
        repository: repository,
        archive: archive,
        settings: settings,
        generator: generator,
        deviceState: deviceState,
        notifier: notifier,
      );
    } catch (_) {
      // Best-effort nightly generation: no error notification on failure.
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

  Future<void> _startModelDownloadIfNeeded() async {
    final settings = _settings;
    final modelManager = _modelManager;
    final deviceState = _deviceState;
    if (settings == null || modelManager == null || deviceState == null) return;
    if (!_onboardingComplete || !settings.hasModelConsentAnswer) return;
    if (!await settings.loadModelConsent()) return;

    await _refreshDeviceState(deviceState);
    if (!_lastIsWifi) {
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

    setState(() {
      _modelStatus = ModelStatus.downloading;
      _downloadProgress = 0;
    });
    try {
      await for (final progress in modelManager.download()) {
        if (!mounted) return;
        setState(() => _downloadProgress = progress);
      }
      if (!mounted) return;
      setState(() {
        _modelStatus = ModelStatus.ready;
        _downloadProgress = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _modelStatus = ModelStatus.error;
        _downloadProgress = null;
      });
    }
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
    if (settings == null || archive == null || modelManager == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          settings: settings,
          archive: archive,
          onDeleteModel: modelManager.deleteModel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(title: 'Phone Biography', home: _buildHome(context));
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
            onRetry: _generateTonight,
            onSave: _saveStory,
            onShare: _shareStory,
            onSettings: () => _openSettings(context),
          )
        : OnboardingPage(
            settings: _settings!,
            factSource: _factSource!,
            onFinished: _onOnboardingFinished,
          );

    return Column(
      children: <Widget>[
        if (_modelStatus == ModelStatus.downloading)
          LinearProgressIndicator(value: _downloadProgress),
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
