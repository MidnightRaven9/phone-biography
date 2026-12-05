import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../domain/day_facts.dart';
import 'fact_source.dart';

/// Reads one day of coarse facts from the native facts channel.
class MethodChannelFactSource implements FactSource {
  MethodChannelFactSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(factsChannelName);

  final MethodChannel _channel;

  @override
  Future<DayFacts> collect(String dayKey) async {
    final Object? response = await _channel.invokeMethod<Object?>(
      'collectDayFacts',
      <String, Object?>{'dayKey': dayKey},
    );
    final nativeMap = (response as Map<Object?, Object?>)
        .cast<String, dynamic>();
    return DayFacts.fromJson(nativeMap);
  }

  /// Whether the user has granted Android usage access to this app.
  Future<bool> hasUsageAccess() async {
    final Object? response = await _channel.invokeMethod<Object?>(
      'hasUsageAccess',
    );
    return response == true;
  }

  /// Opens the system usage access settings screen.
  Future<void> openUsageSettings() {
    return _channel.invokeMethod<void>('openUsageSettings');
  }

  /// Opens this app's system battery settings, where the owner chooses
  /// between Optimized and Unrestricted for the nightly job.
  ///
  /// Throws a [PlatformException] when no settings screen answered, so the
  /// caller can tell the owner instead of failing silently.
  Future<void> openBatteryOptimizationSettings() async {
    final opened = await _channel.invokeMethod<bool>(
      'openBatteryOptimizationSettings',
    );
    if (opened != true) {
      throw PlatformException(
        code: 'BATTERY_SETTINGS_UNAVAILABLE',
        message: 'No battery settings screen answered',
      );
    }
  }

  /// Samples charging, idle and Wi-Fi state from the native channel.
  ///
  /// Additive seam used by the nightly gate. The legacy device-state channel no
  /// longer gates a model download. The cast mirrors [collect] because Android
  /// method channels deliver a `Map<Object?, Object?>` across the bridge.
  Future<Map<String, dynamic>> deviceState() async {
    final Object? response = await _channel.invokeMethod<Object?>('deviceState');
    return (response as Map<Object?, Object?>).cast<String, dynamic>();
  }
}
