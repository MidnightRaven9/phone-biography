import 'package:flutter_test/flutter_test.dart';
import 'package:phone_biography/config/story_service_config.dart';

void main() {
  test('StoryServiceConfig pins the OpenRouter free service', () {
    expect(
      StoryServiceConfig.endpoint,
      'https://openrouter.ai/api/v1/chat/completions',
    );
    expect(StoryServiceConfig.model, 'openrouter/free');
    expect(StoryServiceConfig.maxOutputTokens, 2000);
  });
}
