import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/scheduler/generation_window.dart';
import 'package:phone_biography/scheduler/nightly_scheduler.dart';

void main() {
  group('shouldGenerateNow', () {
    test('before 21:00 never generates', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 20, 59),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isFalse,
      );
    });

    test('between 21:00 and 23:00 requires charging and idle', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 22, 0),
          isCharging: false,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isFalse,
      );
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 22, 0),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isTrue,
      );
    });

    test('at deadline generates regardless of charging, but not for a generated day', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 23, 0),
          isCharging: false,
          isIdle: false,
          alreadyGenerated: false,
        ),
        isTrue,
      );
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 23, 0),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: true,
        ),
        isFalse,
      );
    });

    test('the window opens at 21:00 and closes at midnight', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 21, 0),
          isCharging: false,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isFalse,
      );
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 21, 0),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isTrue,
      );
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 22, 59),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isTrue,
      );
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 23, 59),
          isCharging: false,
          isIdle: false,
          alreadyGenerated: false,
        ),
        isTrue,
      );
    });

    test('after midnight a new day never generates early', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 24, 0, 30),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: false,
        ),
        isFalse,
      );
    });

    test('an already generated day never generates inside the window', () {
      expect(
        shouldGenerateNow(
          now: DateTime(2026, 11, 23, 21, 30),
          isCharging: true,
          isIdle: true,
          alreadyGenerated: true,
        ),
        isFalse,
      );
    });
  });

  group('NightlyScheduler', () {
    test('initialize registers a callback that invokes onDue', () async {
      var dueCalls = 0;
      final bridge = FakeWorkmanagerBridge();
      final scheduler = NightlyScheduler(
        () async {
          dueCalls++;
        },
        bridge: bridge,
      );

      await scheduler.initialize();

      expect(bridge.initializeCalls, 1);
      expect(bridge.callbackDispatcher, isNotNull);
      expect(await bridge.runDueTask(), isTrue);
      expect(bridge.executeTaskCalls, 1);
      expect(dueCalls, 1);
    });

    test('the background callback reports failure when onDue throws', () async {
      final bridge = FakeWorkmanagerBridge();
      final scheduler = NightlyScheduler(
        () async => throw StateError('generation failed'),
        bridge: bridge,
      );

      await scheduler.initialize();

      expect(await bridge.runDueTask(), isFalse);
    });

    test('initialize uses a supplied background entry point when given', () async {
      final bridge = FakeWorkmanagerBridge();
      void customDispatcher() {}
      final scheduler = NightlyScheduler(
        () async {},
        bridge: bridge,
        callbackDispatcher: customDispatcher,
      );

      await scheduler.initialize();

      expect(identical(bridge.callbackDispatcher, customDispatcher), isTrue);
    });

    test('scheduleDaily registers a window-aligned periodic job', () async {
      final bridge = FakeWorkmanagerBridge();
      final scheduler = NightlyScheduler(
        () async {},
        bridge: bridge,
        now: () => DateTime(2026, 11, 23, 20, 0),
      );

      await scheduler.scheduleDaily();

      expect(bridge.registerCalls, 1);
      expect(bridge.uniqueName, generationTaskUniqueName);
      expect(bridge.taskName, generationTaskName);
      expect(bridge.frequency, generationRetryInterval);
      expect(bridge.initialDelay, const Duration(hours: 1));
      expect(bridge.requiresBatteryNotLow, isTrue);
      expect(bridge.updateExisting, isTrue);
      expect(bridge.linearBackoff, isTrue);
      expect(bridge.backoffPolicyDelay, generationRetryInterval);
    });

    test('scheduleDaily targets the next window when already past the start',
        () async {
      final bridge = FakeWorkmanagerBridge();
      final scheduler = NightlyScheduler(
        () async {},
        bridge: bridge,
        now: () => DateTime(2026, 11, 23, 22, 30),
      );

      await scheduler.scheduleDaily();

      expect(
        bridge.initialDelay,
        const Duration(hours: 22, minutes: 30),
      );
    });
  });
}

/// Records workmanager calls so the scheduler can be tested without any
/// native plugin or background isolate.
class FakeWorkmanagerBridge implements WorkmanagerBridge {
  int initializeCalls = 0;
  int executeTaskCalls = 0;
  int registerCalls = 0;

  void Function()? callbackDispatcher;
  Future<bool> Function(String, Map<String, dynamic>?)? taskHandler;

  String? uniqueName;
  String? taskName;
  Duration? frequency;
  Duration? initialDelay;
  bool? requiresBatteryNotLow;
  bool? updateExisting;
  bool? linearBackoff;
  Duration? backoffPolicyDelay;

  @override
  Future<void> initialize(void Function() callbackDispatcher) async {
    initializeCalls++;
    this.callbackDispatcher = callbackDispatcher;
  }

  @override
  void executeTask(
    Future<bool> Function(String taskName, Map<String, dynamic>? inputData)
        handler,
  ) {
    executeTaskCalls++;
    taskHandler = handler;
  }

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
  }) async {
    registerCalls++;
    this.uniqueName = uniqueName;
    this.taskName = taskName;
    this.frequency = frequency;
    this.initialDelay = initialDelay;
    this.requiresBatteryNotLow = requiresBatteryNotLow;
    this.updateExisting = updateExisting;
    this.linearBackoff = linearBackoff;
    this.backoffPolicyDelay = backoffPolicyDelay;
  }

  /// Simulates the platform starting the background task.
  Future<bool> runDueTask() async {
    callbackDispatcher?.call();
    final handler = taskHandler;
    if (handler == null) throw StateError('no task handler registered');
    return handler(generationTaskName, null);
  }
}
