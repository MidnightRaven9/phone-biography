import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/data/legacy_model_cleanup.dart';

void main() {
  test(
    'cleanup deletes both legacy artifacts and the plugin cache subtree',
    () async {
      final docs = await Directory.systemTemp.createTemp('pb-cleanup-docs-');
      final cache = await Directory.systemTemp.createTemp('pb-cleanup-cache-');
      addTearDown(() async {
        await docs.delete(recursive: true);
        await cache.delete(recursive: true);
      });

      final modelDir = Directory('${docs.path}/models')
        ..createSync(recursive: true);
      for (final name in <String>[
        'qwen3_0_6b_mixed_int4.litertlm',
        'qwen3_0_6b_mixed_int4.litertlm.part',
        'LFM2.5-230M_int8.litertlm',
        'LFM2.5-230M_int8.litertlm.part',
      ]) {
        File('${modelDir.path}/$name').writeAsStringSync('old bytes');
      }
      final pluginCache = Directory('${cache.path}/flutter_edge_ai')
        ..createSync(recursive: true);
      File('${pluginCache.path}/weight_cache.bin')
          .writeAsStringSync('old cache');
      File('${docs.path}/stories.json').writeAsStringSync('keep');

      await LegacyModelCleanup(
        documentsDirectory: () async => docs,
        cacheDirectory: () async => cache,
      ).run();

      for (final name in <String>[
        'qwen3_0_6b_mixed_int4.litertlm',
        'qwen3_0_6b_mixed_int4.litertlm.part',
        'LFM2.5-230M_int8.litertlm',
        'LFM2.5-230M_int8.litertlm.part',
      ]) {
        expect(File('${modelDir.path}/$name').existsSync(), isFalse);
      }
      expect(pluginCache.existsSync(), isFalse);
      expect(File('${docs.path}/stories.json').existsSync(), isTrue);
    },
  );

  test('cleanup is idempotent and best-effort', () async {
    final docs = await Directory.systemTemp.createTemp(
      'pb-cleanup-idempotent-',
    );
    final cache = await Directory.systemTemp.createTemp(
      'pb-cleanup-idempotent-',
    );
    addTearDown(() async {
      await docs.delete(recursive: true);
      await cache.delete(recursive: true);
    });

    final cleanup = LegacyModelCleanup(
      documentsDirectory: () async => docs,
      cacheDirectory: () async => cache,
    );
    await cleanup.run();
    await cleanup.run();

    final failing = LegacyModelCleanup(
      documentsDirectory: () async => throw StateError('path unavailable'),
      cacheDirectory: () async => throw StateError('path unavailable'),
    );
    await failing.run();
  });
}
