import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/legacy_model_cleanup.dart';
import 'package:phone_biography/data/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('cleanup deletes legacy artifacts, caches and the plugin cache', () async {
    final documents = await Directory.systemTemp.createTemp('pb-cleanup-docs-');
    final support = await Directory.systemTemp.createTemp(
      'pb-cleanup-support-',
    );
    final cache = await Directory.systemTemp.createTemp('pb-cleanup-cache-');
    addTearDown(() async {
      await documents.delete(recursive: true);
      await support.delete(recursive: true);
      await cache.delete(recursive: true);
    });

    final modelDir = Directory('${documents.path}/models')
      ..createSync(recursive: true);
    final legacyNames = <String>[
      'qwen3_0_6b_mixed_int4.litertlm',
      'qwen3_0_6b_mixed_int4.litertlm.part',
      'LFM2.5-230M_int8.litertlm',
      'LFM2.5-230M_int8.litertlm.part',
    ];
    for (final name in legacyNames) {
      File('${modelDir.path}/$name').writeAsStringSync('old bytes');
    }

    // Real upgrades leave the LiteRT delegate's compiled caches in the app
    // support directory, named after the model file.
    final cacheNames = <String>[
      'qwen3_0_6b_mixed_int4.litertlm_1795467619_497664000.xnnpack_cache',
      'qwen3_0_6b_mixed_int4.litertlm_1795467619_497664000_mldrift_program_cache.bin',
      'LFM2.5-230M_int8.litertlm_1796044881_266053344_mldrift_weight_cache.bin',
    ];
    for (final name in cacheNames) {
      File('${support.path}/$name').writeAsStringSync('old cache');
    }

    final pluginCache = Directory('${cache.path}/flutter_edge_ai')
      ..createSync(recursive: true);
    File('${pluginCache.path}/weight_cache.bin').writeAsStringSync('old cache');
    File('${support.path}/stories.json').writeAsStringSync('keep');
    File('${support.path}/unrelated.cache').writeAsStringSync('keep');
    File('${documents.path}/stories.json').writeAsStringSync('keep');

    await LegacyModelCleanup(
      documentsDirectory: () async => documents,
      supportDirectory: () async => support,
      cacheDirectory: () async => cache,
    ).run();

    for (final name in legacyNames) {
      expect(File('${modelDir.path}/$name').existsSync(), isFalse);
    }
    for (final name in cacheNames) {
      expect(File('${support.path}/$name').existsSync(), isFalse);
    }
    expect(pluginCache.existsSync(), isFalse);
    expect(File('${support.path}/stories.json').existsSync(), isTrue);
    expect(File('${support.path}/unrelated.cache').existsSync(), isTrue);
    expect(File('${documents.path}/stories.json').existsSync(), isTrue);
  });

  test('cleanup is idempotent and best-effort', () async {
    final documents = await Directory.systemTemp.createTemp(
      'pb-cleanup-idempotent-',
    );
    final support = await Directory.systemTemp.createTemp(
      'pb-cleanup-idempotent-',
    );
    final cache = await Directory.systemTemp.createTemp(
      'pb-cleanup-idempotent-',
    );
    addTearDown(() async {
      await documents.delete(recursive: true);
      await support.delete(recursive: true);
      await cache.delete(recursive: true);
    });

    final cleanup = LegacyModelCleanup(
      documentsDirectory: () async => documents,
      supportDirectory: () async => support,
      cacheDirectory: () async => cache,
    );
    await cleanup.run();
    await cleanup.run();

    final failing = LegacyModelCleanup(
      documentsDirectory: () async => throw StateError('path unavailable'),
      supportDirectory: () async => throw StateError('path unavailable'),
      cacheDirectory: () async => throw StateError('path unavailable'),
    );
    await failing.run();
  });

  test('cleanup runs once and persists its completion flag', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsStore(await SharedPreferences.getInstance());
    var runs = 0;

    await runLegacyModelCleanupOnce(
      settings: settings,
      cleanup: () async => runs++,
    );
    expect(runs, 1);
    expect(await settings.loadLegacyCleanupComplete(), isTrue);

    await runLegacyModelCleanupOnce(
      settings: settings,
      cleanup: () async => runs++,
    );
    expect(runs, 1);
  });

  test('a failed cleanup is retried on the next boot', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsStore(await SharedPreferences.getInstance());
    var runs = 0;

    await runLegacyModelCleanupOnce(
      settings: settings,
      cleanup: () async {
        runs++;
        throw StateError('path unavailable');
      },
    );
    expect(runs, 1);
    expect(await settings.loadLegacyCleanupComplete(), isFalse);

    await runLegacyModelCleanupOnce(
      settings: settings,
      cleanup: () async => runs++,
    );
    expect(runs, 2);
    expect(await settings.loadLegacyCleanupComplete(), isTrue);
  });
}
