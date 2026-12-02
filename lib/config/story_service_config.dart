/// Pinned configuration for the online-only OpenRouter story service.
///
/// The values are compile-time constants: no model picker and no
/// environment override exist for the story service.
class StoryServiceConfig {
  StoryServiceConfig._();

  static const String endpoint =
      'https://openrouter.ai/api/v1/chat/completions';

  static const String model = 'openrouter/free';

  static const int maxOutputTokens = 2000;
}
