import 'dart:async' show TimeoutException;

// flutter_edge_ai is a direct dependency (see pubspec.yaml) because this engine
// drives its core API directly.
import 'package:flutter_edge_ai/flutter_edge_ai.dart'
    show
        FlutterEdgeAi,
        InferenceModel,
        InferenceModelSession,
        Message,
        ModelFileType;
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart'
    show LiteRtLmEngine;

import '../config/model_config.dart';
import 'model_manager.dart';
import 'story_generator.dart';

/// Maximum generated tokens: enough for a 180-word body plus a title, while
/// leaving the rest of the model's 1024-token context window for the prompt.
const int _maxOutputTokens = 320;

/// The on-device [TextEngine] backed by LiteRT-LM.
///
/// Native inference cannot run in a Dart unit test, so it stays behind the
/// [TextEngine] contract: tests inject `FakeTextEngine` instead. This class is
/// the only place that knows the `flutter_edge_ai` / `flutter_edge_ai_litertlm`
/// API; no other production code imports either package.
class LiteRTTextEngine implements TextEngine {
  LiteRTTextEngine(this.modelManager);

  final ModelManager modelManager;

  /// Engine registration is process-wide, so it happens at most once even if
  /// several generators share this engine (or a later one is constructed).
  static Future<void>? _registration;

  /// Loaded model weights are cached by the core; this process-wide future also
  /// prevents re-installing the ~498 MB artifact on every nightly call or on a
  /// newly constructed engine.
  ///
  /// The value is stored in [InstalledModelCache] (the lower layer) so that
  /// `ModelManager.deleteModel()` can invalidate it after deleting the artifact
  /// without importing this engine.
  static Future<InferenceModel>? get _model {
    final cached = InstalledModelCache.value;
    return cached is Future<InferenceModel>? ? cached : null;
  }

  static set _model(Future<InferenceModel>? value) =>
      InstalledModelCache.value = value;

  static Future<void> _registerEngineOnce() {
    final pending = _registration;
    if (pending != null) return pending;

    final registering = FlutterEdgeAi.initialize(
      inferenceEngines: const <LiteRtLmEngine>[LiteRtLmEngine()],
    ).catchError((Object error, StackTrace stack) {
      // A failed registration must not poison every later attempt.
      _registration = null;
      throw error;
    });
    _registration = registering;
    return registering;
  }

  Future<InferenceModel> _loadModelOnce() {
    final pending = _model;
    if (pending != null) return pending;

    final loading = _createModel().catchError((Object error, StackTrace stack) {
      _model = null;
      throw error;
    });
    _model = loading;
    return loading;
  }

  Future<InferenceModel> _createModel() async {
    await _registerEngineOnce();

    // Consume the verified artifact installed by Task 6. Support, storage and
    // download consent are checked before generation by the app's wiring.
    final path = await modelManager.localModelPath();
    if (path == null || path.isEmpty) {
      throw StateError('No verified LiteRT-LM model artifact is available');
    }

    await FlutterEdgeAi.installModel(
      modelType: ModelConfig.modelType,
      fileType: ModelFileType.litertlm,
    ).fromFile(path).install();
    return FlutterEdgeAi.getActiveModel();
  }

  @override
  Future<String> generate(String prompt, {required Duration timeout}) async {
    InferenceModelSession? session;
    var abandoned = false;

    Future<String> run() async {
      final model = await _loadModelOnce();
      final opened = await model.openSession(maxOutputTokens: _maxOutputTokens);
      // A timeout during model load must not leak a session opened afterwards.
      if (abandoned) {
        await opened.close();
        throw StateError('LiteRT-LM generation timed out during model load');
      }
      session = opened;
      await opened.addQueryChunk(Message(text: prompt, isUser: true));
      return opened.getResponse();
    }

    try {
      return await run().timeout(
        timeout,
        onTimeout: () async {
          abandoned = true;
          final active = session;
          if (active != null) await active.stopGeneration();
          throw TimeoutException('LiteRT-LM generation exceeded $timeout', timeout);
        },
      );
    } finally {
      final active = session;
      if (active != null) await active.close();
    }
  }
}
