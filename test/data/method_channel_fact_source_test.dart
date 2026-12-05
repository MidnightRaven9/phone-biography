import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/app_config.dart';
import 'package:phone_biography/data/method_channel_fact_source.dart';
import 'package:phone_biography/domain/day_facts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final channel = MethodChannel(factsChannelName);
  late List<MethodCall> calls;
  late Map<Object?, Object?> nativeFacts;

  setUp(() {
    calls = <MethodCall>[];
    nativeFacts = <Object?, Object?>{
      'dayKey': '2026-11-23',
      'pickups': 11,
      'screenOnMinutes': 210,
      'screenOffMinutes': 1230,
      'faceDownMinutes': 42,
      'movingMinutes': 65,
      'lightBucket': 2,
      'batteryLevel': 87,
      'wasCharging': true,
      'busiestPhase': 0,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'collectDayFacts':
              return nativeFacts;
            case 'hasUsageAccess':
              return true;
            case 'openUsageSettings':
              return null;
            case 'openBatteryOptimizationSettings':
              return true;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('collect casts the native map into DayFacts', () async {
    final source = MethodChannelFactSource();

    final facts = await source.collect('2026-11-23');

    expect(facts.pickups, 11);
    expect(facts.wasCharging, isTrue);
    expect(facts.dayKey, '2026-11-23');
    expect(facts.screenOnMinutes, 210);
    expect(facts.screenOffMinutes, 1230);
    expect(facts.faceDownMinutes, 42);
    expect(facts.movingMinutes, 65);
    expect(facts.lightBucket, 2);
    expect(facts.batteryLevel, 87);
    expect(facts.busiestPhase, TimePhase.early);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'collectDayFacts');
    expect(calls.single.arguments, <String, Object?>{'dayKey': '2026-11-23'});
  });

  test('exposes usage access helpers on the facts channel', () async {
    final source = MethodChannelFactSource();

    expect(await source.hasUsageAccess(), isTrue);
    await source.openUsageSettings();

    expect(calls.map((call) => call.method), <String>[
      'hasUsageAccess',
      'openUsageSettings',
    ]);
  });

  test('opens the Android battery settings through the facts channel', () async {
    final source = MethodChannelFactSource();

    await source.openBatteryOptimizationSettings();

    expect(calls.single.method, 'openBatteryOptimizationSettings');
    expect(calls.single.arguments, isNull);
  });

  test('a native refusal to open battery settings throws', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return false;
        });
    final source = MethodChannelFactSource();

    await expectLater(
      source.openBatteryOptimizationSettings(),
      throwsA(
        isA<PlatformException>().having(
          (error) => error.code,
          'code',
          'BATTERY_SETTINGS_UNAVAILABLE',
        ),
      ),
    );
  });

  test('deviceState casts the native map into Dart booleans', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return <Object?, Object?>{
        'isCharging': true,
        'isIdle': false,
        'isWifi': true,
      };
    });
    final source = MethodChannelFactSource();

    final state = await source.deviceState();

    expect(state['isCharging'], isTrue);
    expect(state['isIdle'], isFalse);
    expect(state['isWifi'], isTrue);
    expect(calls.single.method, 'deviceState');
  });
}
