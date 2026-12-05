import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'settings_store.dart';

/// One-time, best-effort cleanup of artifacts left behind by installs that
/// shipped the on-device model path.
///
/// Deleting a legacy file must never block onboarding or story generation:
/// every directory lookup and delete runs in its own `try/catch`, so a single
/// failure neither stops the other cleanup nor propagates to the caller.
class LegacyModelCleanup {
  LegacyModelCleanup({
    Future<Directory> Function()? documentsDirectory,
    Future<Directory> Function()? supportDirectory,
    Future<Directory> Function()? cacheDirectory,
  }) : _documentsDirectory =
           documentsDirectory ?? getApplicationDocumentsDirectory,
       _supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
       _cacheDirectory = cacheDirectory ?? getApplicationCacheDirectory;

  final Future<Directory> Function() _documentsDirectory;
  final Future<Directory> Function() _supportDirectory;
  final Future<Directory> Function() _cacheDirectory;

  /// The model file names shared by the retired downloads and the LiteRT
  /// delegate's compiled caches. On a real upgrade the delegate leaves files
  /// named like `qwen3_0_6b_mixed_int4.litertlm_<hash>_<size>.xnnpack_cache`
  /// and `..._mldrift_program_cache.bin` in the app's support and documents
  /// directories, so a prefix match removes the artifact, its `.part` file and
  /// every cache.
  static const List<String> legacyModelBaseNames = <String>[
    'qwen3_0_6b_mixed_int4.litertlm',
    'LFM2.5-230M_int8.litertlm',
  ];

  /// The LiteRT plugin cache subtree under the application cache directory.
  static const String pluginCacheDirName = 'flutter_edge_ai';

  /// Deletes the legacy artifacts, their caches and the plugin cache subtree.
  ///
  /// Safe to call repeatedly and safe to call when nothing exists to delete.
  Future<void> run() async {
    await _deleteModelFiles();
    await _deletePluginCache();
  }

  Future<void> _deleteModelFiles() async {
    // The native delegate writes its compiled caches straight into the app
    // support directory. Older builds kept the artifacts themselves under the
    // documents directory's `models` folder, so scan both layouts.
    await _deleteLegacyArtifacts(
      () async => <Directory>[await _supportDirectory()],
    );
    await _deleteLegacyArtifacts(() async {
      final documents = await _documentsDirectory();
      return <Directory>[documents, Directory('${documents.path}/models')];
    });
  }

  Future<void> _deleteLegacyArtifacts(
    Future<List<Directory>> Function() resolveDirectories,
  ) async {
    try {
      for (final directory in await resolveDirectories()) {
        await _deleteMatching(directory);
      }
    } catch (_) {
      // Directory lookup failed; nothing to clean up here.
    }
  }

  Future<void> _deleteMatching(Directory directory) async {
    try {
      if (!directory.existsSync()) return;
      await for (final entity in directory.list(followLinks: false)) {
        final name = entity.uri.pathSegments.last;
        if (!_isLegacyArtifactName(name)) continue;
        try {
          await entity.delete(recursive: true);
        } catch (_) {
          // Best effort: keep removing the remaining artifacts.
        }
      }
    } catch (_) {
      // Listing failed; keep going with the other locations.
    }
  }

  bool _isLegacyArtifactName(String name) =>
      legacyModelBaseNames.any(name.startsWith);

  Future<void> _deletePluginCache() async {
    try {
      final cache = await _cacheDirectory();
      final pluginCache = Directory('${cache.path}/$pluginCacheDirName');
      if (pluginCache.existsSync()) {
        await pluginCache.delete(recursive: true);
      }
    } catch (_) {
      // Directory lookup failed; nothing to clean up here.
    }
  }
}

/// Runs [LegacyModelCleanup] at most once, persisting a completion flag only
/// after the best-effort pass returns without throwing.
///
/// The cleanup remains non-blocking and best-effort: a failure leaves the flag
/// absent so a later boot retries, and callers may fire-and-forget this future.
Future<void> runLegacyModelCleanupOnce({
  required SettingsStore settings,
  Future<void> Function()? cleanup,
}) async {
  if (await settings.loadLegacyCleanupComplete()) return;
  try {
    await (cleanup ?? LegacyModelCleanup().run)();
  } catch (_) {
    // Leave the flag absent so a later boot can retry.
    return;
  }
  try {
    await settings.saveLegacyCleanupComplete(true);
  } catch (_) {
    // A flag write failure only means the cleanup runs again next boot.
  }
}
