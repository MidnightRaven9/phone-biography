/// Exact, pinned values for the one-time on-device model download.
///
/// The URL is the public `litert-community/Qwen3-0.6B` LiteRT-LM artifact at a
/// fixed commit, not a moving branch. [modelSha256] is that file's published
/// SHA-256 digest; [expectedSizeBytes] is the plan's upper bound used both for
/// download progress and for the device free-storage check. The artifact is
/// 497664000 bytes, which fits inside the bound.
class ModelConfig {
  const ModelConfig._();

  static const String artifactUrl =
      'https://huggingface.co/litert-community/Qwen3-0.6B/resolve/'
      '4c10a88c1f3245f73346488f3414ffc94efb65e9/'
      'qwen3_0_6b_mixed_int4.litertlm';

  static const int expectedSizeBytes = 500 * 1024 * 1024;

  static const String modelSha256 =
      'b1baab462f6be49d70eada79d715c2c52cd9ece0cad00bddf6a2c097d23498e9';
}
