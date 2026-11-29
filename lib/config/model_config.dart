import 'package:flutter_edge_ai/flutter_edge_ai.dart' show ModelType;

/// Exact, pinned values for the one-time on-device model download.
///
/// The URL is the public `litert-community/LFM2.5-230M` int8 LiteRT-LM artifact
/// at a fixed commit, not a moving branch. [modelSha256] is that file's
/// published SHA-256 digest; [expectedSizeBytes] is the plan's upper bound used
/// both for download progress and for the device free-storage check.
/// [modelType] is the model family the LiteRT engine installs from that file.
class ModelConfig {
  const ModelConfig._();

  static const String artifactUrl =
      'https://huggingface.co/litert-community/LFM2.5-230M/resolve/'
      '58f0603b4576964013c87bbd75124a358d48cd44/'
      'LFM2.5-230M_int8.litertlm';

  static const int expectedSizeBytes = 270 * 1024 * 1024;

  static const String modelSha256 =
      '3c891cb3ab299385b11d04b45b32593a2002f9a45abeb30b4be2385c09878179';

  static const ModelType modelType = ModelType.general;
}
