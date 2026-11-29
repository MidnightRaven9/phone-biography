import 'package:flutter_edge_ai/flutter_edge_ai.dart' show ModelType;
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/model_config.dart';

void main() {
  test('ModelConfig pins the public LFM2.5 230M int8 artifact', () {
    expect(
      ModelConfig.artifactUrl,
      'https://huggingface.co/litert-community/LFM2.5-230M/resolve/'
      '58f0603b4576964013c87bbd75124a358d48cd44/'
      'LFM2.5-230M_int8.litertlm',
    );
    expect(ModelConfig.expectedSizeBytes, 270 * 1024 * 1024);
    expect(
      ModelConfig.modelSha256,
      '3c891cb3ab299385b11d04b45b32593a2002f9a45abeb30b4be2385c09878179',
    );
    expect(ModelConfig.modelType, ModelType.general);
  });
}
