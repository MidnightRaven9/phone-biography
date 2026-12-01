import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// One-time, best-effort cleanup of artifacts left behind by installs that
/// shipped the on-device model path.
///
/// Deleting a legacy file must never block onboarding or story generation:
/// every directory lookup and delete runs in its own `try/catch`, so a single
/// failure neither stops the other cleanup nor propagates to the caller.
class LegacyModelCleanup {
  LegacyModelCleanup({
    Future<Directory> Function()? documentsDirectory,
    Future<Directory> Function()? cacheDirectory,
  }) : _documentsDirectory =
           documentsDirectory ?? getApplicationDocumentsDirectory,
       _cacheDirectory = cacheDirectory ?? getApplicationCacheDirectory;

  final Future<Directory> Function() _documentsDirectory;
  final Future<Directory> Function() _cacheDirectory;

  /// The legacy model artifacts and their partial downloads, under the
  /// application documents `models` directory.
  static const List<String> legacyModelFiles = <String>[
    'qwen3_0_6b_mixed_int4.litertlm',
    'qwen3_0_6b_mixed_int4.litertlm.part',
    'LFM2.5-230M_int8.litertlm',
    'LFM2.5-230M_int8.litertlm.part',
  ];

  /// The LiteRT plugin cache subtree under the application cache directory.
  static const String pluginCacheDirName = 'flutter_edge_ai';

  /// Deletes the legacy artifacts and the plugin cache subtree.
  ///
  /// Safe to call repeatedly and safe to call when nothing exists to delete.
  Future<void> run() async {
    await _deleteModelFiles();
    await _deletePluginCache();
  }

  Future<void> _deleteModelFiles() async {
    try {
      final docs = await _documentsDirectory();
      final modelDir = Directory('${docs.path}/models');
      for (final name in legacyModelFiles) {
        final file = File('${modelDir.path}/$name');
        try {
          if (file.existsSync()) {
            file.deleteSync();
          }
        } catch (_) {
          // Best effort: keep removing the remaining artifacts.
        }
      }
    } catch (_) {
      // Directory lookup failed; nothing to clean up here.
    }
  }

  Future<void> _deletePluginCache() async {
    try {
      final cache = await _cacheDirectory();
      final pluginCache = Directory('${cache.path}/$pluginCacheDirName');
      if (pluginCache.existsSync()) {
        pluginCache.deleteSync(recursive: true);
      }
    } catch (_) {
      // Directory lookup failed; nothing to clean up here.
    }
  }
}
