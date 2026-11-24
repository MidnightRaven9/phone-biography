import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/model_config.dart';
import 'package:phone_biography/llm/model_manager.dart';

/// Pinned digest from the ledgered ruling. It deliberately does not match any
/// payload used by the fake client, so it is a mismatch digest in these tests.
const String validDigest =
    'b1baab462f6be49d70eada79d715c2c52cd9ece0cad00bddf6a2c097d23498e9';

const String payloadDigest =
    'e4fde89f39bc53b90e9935a8015b80dd6e4135485e894094a3517fa250e344ae';

class FakeDownloadClient implements DownloadClient {
  FakeDownloadClient({this.bytes, this.chunkSize});

  /// The full artifact payload. When the manager resumes from a byte offset,
  /// only the bytes after that offset are streamed.
  final List<int>? bytes;
  final int? chunkSize;
  int calls = 0;
  String? lastUrl;
  int lastResumeFrom = -1;

  @override
  Stream<List<int>> download(String url, {int resumeFrom = 0}) async* {
    calls++;
    lastUrl = url;
    lastResumeFrom = resumeFrom;
    final payload = bytes;
    if (payload == null || payload.isEmpty) return;
    final start = resumeFrom.clamp(0, payload.length);
    final size = chunkSize ?? payload.length;
    for (var i = start; i < payload.length; i += size) {
      yield payload.sublist(i, min(i + size, payload.length));
    }
  }
}

/// Lets a test hold a download open so [ModelManager.cancel] can be exercised.
class _ControlledDownloadClient implements DownloadClient {
  _ControlledDownloadClient(this.controller);

  final StreamController<List<int>> controller;
  int calls = 0;

  @override
  Stream<List<int>> download(String url, {int resumeFrom = 0}) {
    calls++;
    return controller.stream;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  final channel = MethodChannel('plugins.flutter.io/path_provider');

  String artifactPath() {
    final name = Uri.parse(ModelConfig.artifactUrl).pathSegments.last;
    return '${tempDir.path}${Platform.pathSeparator}models'
        '${Platform.pathSeparator}$name';
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pb-model-manager-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tempDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('download does not start when the caller denies network access',
      () async {
    final client = FakeDownloadClient();
    final manager = ModelManager(
      client: client,
      canDownload: () => false,
      sha256: validDigest,
    );
    expect(await manager.download().isEmpty, isTrue);
    expect(client.calls, 0);
  });

  test('a cellular download proceeds when the owner opted in', () async {
    // The caller's predicate is now the only network gate: no Wi-Fi-only
    // check is consulted, so an opted-in cellular download streams bytes.
    final payload = List<int>.filled(1024, 3);
    final client = FakeDownloadClient(bytes: payload, chunkSize: 128);
    final manager = ModelManager(
      client: client,
      canDownload: () => true,
      sha256: crypto.sha256.convert(payload).toString(),
    );

    final progress = await manager.download().toList();

    expect(client.calls, 1);
    expect(progress.last, 1.0);
    expect(File(artifactPath()).existsSync(), isTrue);
  });

  test('a checksum mismatch fails the download', () async {
    final manager = ModelManager(
      client: FakeDownloadClient(bytes: <int>[1, 2, 3]),
      canDownload: () => true,
      sha256: validDigest,
    );
    await expectLater(
      manager.download().toList(),
      throwsA(isA<ChecksumMismatch>()),
    );
    expect(File(artifactPath()).existsSync(), isFalse);
    expect(File('${artifactPath()}.part').existsSync(), isFalse);
  });

  test('an unsupported device reports unsupported', () async {
    final manager = ModelManager(
      client: FakeDownloadClient(),
      canDownload: () => true,
      sha256: validDigest,
      isSupported: () => false,
    );
    expect(await manager.checkSupport(), ModelStatus.unsupported);
  });

  test('model config pins a 64 character hex digest', () {
    expect(ModelConfig.modelSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
  });

  test('a supported device without an artifact is notDownloaded', () async {
    final manager = ModelManager(
      client: FakeDownloadClient(),
      canDownload: () => true,
      sha256: validDigest,
      isSupported: () => true,
    );
    expect(await manager.checkSupport(), ModelStatus.notDownloaded);
  });

  test('download streams bounded progress and writes a verified artifact',
      () async {
    final client = FakeDownloadClient(
      bytes: List<int>.filled(2048, 7),
      chunkSize: 256,
    );
    final manager = ModelManager(
      client: client,
      canDownload: () => true,
      sha256: payloadDigest,
      isSupported: () => true,
    );

    final progress = await manager.download().toList();

    expect(client.calls, 1);
    expect(client.lastUrl, ModelConfig.artifactUrl);
    expect(progress.length, greaterThan(1));
    expect(progress.every((p) => p >= 0 && p <= 1), isTrue);
    expect(progress.last, 1.0);
    expect(File(artifactPath()).existsSync(), isTrue);
    expect(File(artifactPath()).readAsBytesSync().length, 2048);
    expect(File('${artifactPath()}.part').existsSync(), isFalse);
    expect(await manager.localModelPath(), artifactPath());
    expect(await manager.checkSupport(), ModelStatus.ready);
  });

  test('deleteModel removes the artifact and is safe when absent', () async {
    final manager = ModelManager(
      client: FakeDownloadClient(),
      canDownload: () => true,
      sha256: validDigest,
      isSupported: () => true,
    );
    final artifact = File(artifactPath());
    await artifact.create(recursive: true);
    await artifact.writeAsString('stale model');

    final sentinel = Object();
    InstalledModelCache.value = sentinel;
    expect(InstalledModelCache.value, same(sentinel));

    await manager.deleteModel();

    expect(artifact.existsSync(), isFalse);
    expect(InstalledModelCache.value, isNull);
    await manager.deleteModel();
    expect(artifact.existsSync(), isFalse);
    expect(InstalledModelCache.value, isNull);
  });

  test('deleteModel invalidates the process-wide installed-model cache', () async {
    final manager = ModelManager(
      client: FakeDownloadClient(),
      canDownload: () => true,
      sha256: validDigest,
      isSupported: () => true,
    );
    final cached = Object();
    InstalledModelCache.value = cached;

    await manager.deleteModel();

    expect(InstalledModelCache.value, isNot(same(cached)));
    expect(InstalledModelCache.value, isNull);
  });

  test('cancel stops an in-flight download and leaves no artifact or part',
      () async {
    final controller = StreamController<List<int>>();
    final client = _ControlledDownloadClient(controller);
    final manager = ModelManager(
      client: client,
      canDownload: () => true,
      sha256: validDigest,
    );
    final firstProgress = Completer<void>();
    final done = Completer<void>();
    final subscription = manager.download().listen(
      (_) {
        if (!firstProgress.isCompleted) firstProgress.complete();
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.completeError(error, stack);
      },
    );
    addTearDown(() async {
      await subscription.cancel();
      if (!controller.isClosed) await controller.close();
    });

    for (var i = 0; i < 20 && client.calls == 0; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(client.calls, 1);
    controller.add(List<int>.filled(32, 9));
    await firstProgress.future.timeout(const Duration(seconds: 2));
    expect(File('${artifactPath()}.part').existsSync(), isTrue);

    manager.cancel();

    await done.future.timeout(const Duration(seconds: 2));
    expect(File(artifactPath()).existsSync(), isFalse);
    expect(File('${artifactPath()}.part').existsSync(), isFalse);
  });

  test('a resumed download hashes the existing bytes and verifies the whole file',
      () async {
    final payload = List<int>.generate(2048, (index) => index % 251);
    final half = payload.length ~/ 2;
    final partial = File('${artifactPath()}.part');
    await partial.create(recursive: true);
    await partial.writeAsBytes(payload.sublist(0, half));

    final client = FakeDownloadClient(bytes: payload, chunkSize: 128);
    final digest = crypto.sha256.convert(payload).toString();
    final manager = ModelManager(
      client: client,
      canDownload: () => true,
      sha256: digest,
      isSupported: () => true,
    );

    final progress = await manager.download().toList();

    expect(client.calls, 1);
    expect(client.lastResumeFrom, half);
    expect(progress.last, 1.0);
    expect(await File(artifactPath()).readAsBytes(), payload);
    expect(File('${artifactPath()}.part').existsSync(), isFalse);
  });

  test('a corrupt .part with a good tail digest still fails verification',
      () async {
    final payload = List<int>.filled(1024, 4);
    final tail = payload.sublist(512);
    final partial = File('${artifactPath()}.part');
    await partial.create(recursive: true);
    await partial.writeAsBytes(List<int>.filled(512, 1));

    final manager = ModelManager(
      client: FakeDownloadClient(bytes: tail),
      canDownload: () => true,
      sha256: crypto.sha256.convert(payload).toString(),
      isSupported: () => true,
    );

    await expectLater(
      manager.download().toList(),
      throwsA(isA<ChecksumMismatch>()),
    );
    expect(File(artifactPath()).existsSync(), isFalse);
    expect(File('${artifactPath()}.part').existsSync(), isFalse);
  });
}
