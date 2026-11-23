import 'package:phone_biography/config/app_config.dart';
import 'package:workmanager/workmanager.dart';

/// Unique WorkManager name and task name for the nightly generation job.
const String generationTaskUniqueName = 'com.phonebiography.nightly_generation';
const String generationTaskName = 'nightlyGeneration';

/// WorkManager floors periodic intervals at 15 minutes. Starting the periodic
/// job at 21:00 with this interval gives repeated checks at 21:00, 21:15, ...
/// through the deadline at 23:00; [shouldGenerateNow] remains the authority on
/// whether any given check actually generates a story.
const Duration generationRetryInterval = Duration(minutes: 15);

/// Thin seam over the workmanager plugin so the scheduler can be unit tested
/// without a native plugin, a background isolate or platform channels.
abstract class WorkmanagerBridge {
  Future<void> initialize(void Function() callbackDispatcher);

  void executeTask(
    Future<bool> Function(String taskName, Map<String, dynamic>? inputData)
        handler,
  );

  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required bool requiresBatteryNotLow,
    required bool updateExisting,
    required bool linearBackoff,
    required Duration backoffPolicyDelay,
  });
}

/// The only production implementation that talks to the native workmanager.
class WorkmanagerBridgeImpl implements WorkmanagerBridge {
  const WorkmanagerBridgeImpl();

  @override
  Future<void> initialize(void Function() callbackDispatcher) =>
      Workmanager().initialize(callbackDispatcher);

  @override
  void executeTask(
    Future<bool> Function(String taskName, Map<String, dynamic>? inputData)
        handler,
  ) =>
      Workmanager().executeTask(handler);

  @override
  Future<void> registerPeriodicTask({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required bool requiresBatteryNotLow,
    required bool updateExisting,
    required bool linearBackoff,
    required Duration backoffPolicyDelay,
  }) {
    return Workmanager().registerPeriodicTask(
      uniqueName,
      taskName,
      frequency: frequency,
      initialDelay: initialDelay,
      // Only a low-battery guard is applied at the OS level. Charging and idle
      // are deliberately NOT workmanager constraints: after 23:00 the story
      // must be generated even when the device is neither charging nor idle.
      // [Constraints] fields are mutable, so this cannot be a const.
      constraints: Constraints(requiresBatteryNotLow: requiresBatteryNotLow),
      existingWorkPolicy: updateExisting
          ? ExistingPeriodicWorkPolicy.update
          : ExistingPeriodicWorkPolicy.keep,
      backoffPolicy:
          linearBackoff ? BackoffPolicy.linear : BackoffPolicy.exponential,
      backoffPolicyDelay: backoffPolicyDelay,
    );
  }
}

/// Registers the workmanager callback and the nightly periodic job.
///
/// [onDue] is the generation callback wired by Task 12. It is responsible for
/// reading the device's local time, charging and idle state and the archive,
/// then calling [shouldGenerateNow] with a device-local `DateTime`.
///
/// On Android, workmanager runs the registered callback in a fresh headless
/// Flutter engine, so main-isolate state is not present there. The default
/// dispatcher therefore only reaches [onDue] when work runs on the main engine
/// (and in unit tests, which drive the bridge directly). For on-device periodic
/// work, Task 12 should pass a top-level, `@pragma('vm:entry-point')`
/// [callbackDispatcher] that rebuilds its dependencies in the background
/// isolate and calls `Workmanager().executeTask(...)` itself.
class NightlyScheduler {
  NightlyScheduler(
    this.onDue, {
    WorkmanagerBridge? bridge,
    DateTime Function()? now,
    void Function()? callbackDispatcher,
  })  : _bridge = bridge ?? const WorkmanagerBridgeImpl(),
        _now = now ?? DateTime.now,
        _callbackDispatcher = callbackDispatcher ?? _generationCallbackDispatcher;

  final Future<void> Function() onDue;
  final WorkmanagerBridge _bridge;
  final DateTime Function() _now;
  final void Function() _callbackDispatcher;

  // The callback dispatcher runs as a background isolate entry point, so it
  // cannot capture instance state. These statics are populated by initialize()
  // on the main isolate and read by the top-level dispatcher below.
  static WorkmanagerBridge? _activeBridge;
  static Future<void> Function()? _activeOnDue;

  /// Registers the workmanager callback that invokes [onDue] when a job runs.
  Future<void> initialize() async {
    _activeBridge = _bridge;
    _activeOnDue = onDue;
    await _bridge.initialize(_callbackDispatcher);
  }

  /// Schedules the repeating job so its first run lands at 21:00 device-local.
  ///
  /// WorkManager retries on [generationRetryInterval] until and past the
  /// deadline; [shouldGenerateNow] decides whether each check generates.
  /// Missed nights are skipped rather than made up because the next run is
  /// aligned to the next local 21:00, not to the previous window.
  Future<void> scheduleDaily() async {
    final sampled = _now();
    final local = sampled.isUtc ? sampled.toLocal() : sampled;
    final start = DateTime(local.year, local.month, local.day, windowStartHour);
    var initialDelay = start.difference(local);
    if (initialDelay.isNegative) {
      initialDelay += const Duration(days: 1);
    }

    await _bridge.registerPeriodicTask(
      uniqueName: generationTaskUniqueName,
      taskName: generationTaskName,
      frequency: generationRetryInterval,
      initialDelay: initialDelay,
      requiresBatteryNotLow: true,
      updateExisting: true,
      linearBackoff: true,
      backoffPolicyDelay: generationRetryInterval,
    );
  }
}

/// Default background entry point registered with workmanager.
///
/// Kept at file scope (not an instance method or closure) so the native side
/// can resolve it as a Dart callback handle. It reads the main-isolate
/// registrations above, which makes the default path work for in-process jobs
/// and unit tests; Task 12 can pass its own top-level dispatcher for real
/// headless-isolate work where these statics are not populated.
@pragma('vm:entry-point')
void _generationCallbackDispatcher() {
  final bridge = NightlyScheduler._activeBridge;
  final onDue = NightlyScheduler._activeOnDue;
  if (bridge == null || onDue == null) return;

  bridge.executeTask((taskName, inputData) async {
    try {
      await onDue();
      // A successful check (including "not due yet") is not a failed job;
      // the periodic interval provides the next retry inside the window.
      return true;
    } catch (_) {
      // Let workmanager apply its linear backoff if generation itself failed.
      return false;
    }
  });
}
