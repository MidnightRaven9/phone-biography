import 'dart:async';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path_provider/path_provider.dart';

import '../config/model_config.dart';

/// Process-wide handle to the installed-model future.
///
/// Lives in the lower layer so [ModelManager.deleteModel] can invalidate it
/// without importing the engine. Typed as [Object?] deliberately: tests can
/// prove invalidation with a sentinel without constructing a native
/// `InferenceModel`.
class InstalledModelCache {
  const InstalledModelCache._();

  /// Public so tests can prove invalidation with a plain sentinel object.
  static Object? value;

  /// Called after the artifact is deleted so no in-process engine can keep
  /// using weights that no longer exist on disk.
  static void invalidate() => value = null;
}

/// Observable state of the on-device model artifact.
enum ModelStatus { unsupported, notDownloaded, downloading, ready, error }

/// Thrown when the downloaded bytes do not match the pinned digest.
class ChecksumMismatch implements Exception {
  const ChecksumMismatch(this.expected, this.actual);

  final String expected;
  final String actual;

  @override
  String toString() =>
      'ChecksumMismatch(expected: $expected, actual: $actual)';
}

/// Minimal byte source for the one-time artifact download.
///
/// Real clients wrap an HTTP response; tests inject a deterministic stream.
/// The manager only ever calls [download] when the caller's
/// [ModelManager.canDownload] predicate allows it.
/// [resumeFrom] is the byte offset of an existing `.part` file: clients that
/// support range requests continue from there, others restart at zero and the
/// manager's whole-file digest gate rejects the resulting duplicate bytes.
abstract class DownloadClient {
  Stream<List<int>> download(String url, {int resumeFrom = 0});
}

/// Returns whether this device can actually run LiteRT-LM.
///
/// The [ModelManager.isSupported] callback is injectable so tests never touch
/// the host device. This default is synchronous because that callback is a
/// plain `bool Function()`. It checks the three hard requirements: Android
/// arm64, API level 30 or newer, and enough free internal storage for the
/// pinned artifact. Android's `getprop` and `df` system binaries are used to
/// keep the check self-contained; any failure fails closed as unsupported.
bool defaultSupportCheck() {
  if (!Platform.isAndroid) return false;
  if (Abi.current() != Abi.androidArm64) return false;

  final sdk = _androidSdkInt();
  if (sdk == null || sdk < 30) return false;

  final freeBytes = _freeInternalStorageBytes();
  if (freeBytes == null || freeBytes < ModelConfig.expectedSizeBytes) {
    return false;
  }
  return true;
}

int? _androidSdkInt() {
  try {
    final result = Process.runSync('getprop', <String>['ro.build.version.sdk']);
    if (result.exitCode != 0) return null;
    return int.tryParse((result.stdout as String).trim());
  } catch (_) {
    return null;
  }
}

int? _freeInternalStorageBytes() {
  try {
    final result = Process.runSync('df', <String>['-k', '/data']);
    if (result.exitCode != 0) return null;
    final lines = (result.stdout as String).trim().split(RegExp(r'\r?\n'));
    if (lines.length < 2) return null;
    // df -k columns: Filesystem, 1024-blocks, Used, Available, ...
    final columns = lines.last.trim().split(RegExp(r'\s+'));
    if (columns.length < 4) return null;
    final availableKb = int.tryParse(columns[3]);
    return availableKb == null ? null : availableKb * 1024;
  } catch (_) {
    return null;
  }
}

/// Collects the single digest produced by a chunked SHA-256 conversion.
class _DigestCollector implements Sink<crypto.Digest> {
  crypto.Digest? value;

  @override
  void add(crypto.Digest data) => value = data;

  @override
  void close() {}
}

/// Downloads, verifies, deletes and locates the pinned model artifact.
///
/// Consent is deliberately **not** checked here: the onboarding/settings UI
/// decides whether [download] may be called. There is no background or
/// automatic download. The caller supplies the network gate through
/// [canDownload], so consent alone never overrides the chosen network.
class ModelManager {
  ModelManager({
    required this.client,
    required this.canDownload,
    required this.sha256,
    this.isSupported = defaultSupportCheck,
  });

  final DownloadClient client;
  final bool Function() canDownload;
  final String sha256;
  final bool Function() isSupported;

  /// Active byte stream, held so a user-initiated cancel can stop it. The
  /// manager's existing `finally` then removes the `.part` file.
  StreamIterator<List<int>>? _activeDownload;
  bool _cancelRequested = false;

  /// Stops an in-flight download. Safe to call when none is active.
  ///
  /// The underlying subscription is cancelled and the stream closes without
  /// an error, so callers return to `notDownloaded` rather than `error`.
  void cancel() {
    final active = _activeDownload;
    if (active == null) return;
    _cancelRequested = true;
    _activeDownload = null;
    active.cancel();
  }

  String get _artifactFileName =>
      Uri.parse(ModelConfig.artifactUrl).pathSegments.last;

  /// Directory holding the verified artifact and its in-flight `.part` file.
  Future<Directory> _modelDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory(
      '${documents.path}${Platform.pathSeparator}models',
    );
  }

  Future<File> _artifactFile() async {
    final directory = await _modelDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}$_artifactFileName',
    );
  }

  /// Returns `unsupported` when the device cannot run the model, `ready` when
  /// an artifact is already installed (its digest was verified by [download]),
  /// otherwise `notDownloaded`.
  Future<ModelStatus> checkSupport() async {
    if (!isSupported()) return ModelStatus.unsupported;
    final file = await _artifactFile();
    if (file.existsSync() && file.lengthSync() > 0) return ModelStatus.ready;
    return ModelStatus.notDownloaded;
  }

  /// Streams download progress in `0..1` and installs the verified artifact.
  ///
  /// Emits nothing at all and does not call [DownloadClient] when
  /// [canDownload] refuses. An existing `.part` file is resumed: its bytes
  /// are hashed first, new bytes are appended, and the digest of the WHOLE
  /// accumulated file must match [sha256] before the atomic rename. A mismatch
  /// (or any stream error) deletes the partial file and throws
  /// [ChecksumMismatch] for a digest mismatch. [cancel] closes the stream
  /// cleanly and leaves neither an artifact nor a stale partial behind.
  Stream<double> download() async* {
    if (!canDownload()) return;

    _cancelRequested = false;
    final directory = await _modelDirectory();
    await directory.create(recursive: true);
    final artifact = File(
      '${directory.path}${Platform.pathSeparator}$_artifactFileName',
    );
    final partial = File('${artifact.path}.part');

    final existingBytes = partial.existsSync() ? partial.lengthSync() : 0;
    final writer = partial.openWrite(
      mode: existingBytes > 0 ? FileMode.append : FileMode.write,
    );
    final collector = _DigestCollector();
    final hashSink = crypto.sha256.startChunkedConversion(collector);
    final expectedDigest = sha256.toLowerCase();

    var received = existingBytes;
    var lastProgress = 0.0;
    var writerClosed = false;
    var installed = false;
    final iterator = StreamIterator<List<int>>(
      client.download(ModelConfig.artifactUrl, resumeFrom: existingBytes),
    );
    _activeDownload = iterator;
    try {
      if (existingBytes > 0) {
        // A resumed download must verify the bytes already on disk too.
        await partial.openRead().forEach(hashSink.add);
      }
      while (await iterator.moveNext()) {
        final chunk = iterator.current;
        if (chunk.isEmpty) continue;
        writer.add(chunk);
        hashSink.add(chunk);
        received += chunk.length;
        final progress = (received / ModelConfig.expectedSizeBytes)
            .clamp(0.0, 1.0)
            .toDouble();
        if (progress > lastProgress) {
          lastProgress = progress;
          yield progress;
        }
      }
      if (_cancelRequested) return;
      await writer.close();
      writerClosed = true;
      hashSink.close();

      final actualDigest = collector.value!.bytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();
      if (actualDigest != expectedDigest) {
        throw ChecksumMismatch(sha256, actualDigest);
      }

      if (artifact.existsSync()) await artifact.delete();
      await partial.rename(artifact.path);
      installed = true;
      if (lastProgress < 1.0) yield 1.0;
    } finally {
      _activeDownload = null;
      _cancelRequested = false;
      if (!writerClosed) await writer.close();
      if (!installed && partial.existsSync()) await partial.delete();
    }
  }

  /// Removes the artifact and any leftover partial download.
  ///
  /// Also invalidates the process-wide engine cache: without this, a later
  /// generation in the same process could reuse already-installed weights
  /// after the on-disk artifact was deleted.
  Future<void> deleteModel() async {
    final artifact = await _artifactFile();
    if (artifact.existsSync()) await artifact.delete();
    final partial = File('${artifact.path}.part');
    if (partial.existsSync()) await partial.delete();
    InstalledModelCache.invalidate();
  }

  /// Path of the verified artifact, or `null` when it has not been installed.
  ///
  /// Additive to the planned interface so the later LiteRT engine task can
  /// load the file the manager downloaded.
  Future<String?> localModelPath() async {
    final artifact = await _artifactFile();
    return artifact.existsSync() && artifact.lengthSync() > 0
        ? artifact.path
        : null;
  }
}
